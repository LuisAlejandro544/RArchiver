//! Registro de progreso real y cancelación cooperativa para tareas largas.
//!
//! Usa un `Mutex` ligero para instantáneas de progreso y un `AtomicBool` sin
//! bloqueos para verificar cancelaciones en cada bloque de E/S (~64 KB), lo que
//! resulta seguro y rápido tanto en `armeabi-v7a` (32 bits) como en
//! `arm64-v8a` (64 bits).
//!
//! La UI Flutter consulta `get_task_progress(task_id)` periódicamente y puede
//! invocar `cancel_task(task_id)` desde el botón **Abortar** en la cola.

use std::collections::HashMap;
use std::io::{self, Read, Write};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::Instant;

use crate::error::{RArchiverError, RResult};
use crate::models::TaskProgress;

const MAX_RETAINED_FINISHED_TASKS: usize = 24;
const COPY_BUFFER_BYTES: usize = 64 * 1024;

#[derive(Debug)]
struct TaskSnapshot {
    processed_bytes: u64,
    total_bytes: u64,
    processed_items: u64,
    total_items: u64,
    current_item: String,
    phase: String,
    started_at: Instant,
    finished: bool,
    finished_elapsed_ms: Option<u64>,
}

/// Controlador compartido entre el hilo de trabajo Rust y la consulta FFI.
#[derive(Debug)]
pub struct TaskControl {
    pub task_id: String,
    cancelled: AtomicBool,
    snapshot: Mutex<TaskSnapshot>,
}

impl TaskControl {
    fn new(task_id: String, phase: &str, total_items: u64, total_bytes: u64) -> Self {
        Self {
            task_id,
            cancelled: AtomicBool::new(false),
            snapshot: Mutex::new(TaskSnapshot {
                processed_bytes: 0,
                total_bytes,
                processed_items: 0,
                total_items,
                current_item: String::new(),
                phase: phase.to_string(),
                started_at: Instant::now(),
                finished: false,
                finished_elapsed_ms: None,
            }),
        }
    }

    /// Indica de forma lock-free si la tarea fue abortada por el usuario.
    pub fn is_cancelled(&self) -> bool {
        self.cancelled.load(Ordering::Relaxed)
    }

    /// Devuelve `Err(RArchiverError::Cancelled)` si la tarea fue abortada.
    pub fn check_cancelled(&self) -> RResult<()> {
        if self.is_cancelled() {
            Err(RArchiverError::Cancelled)
        } else {
            Ok(())
        }
    }

    /// Marca la tarea para abortar en el próximo bloque de lectura/escritura.
    pub fn request_cancel(&self) {
        self.cancelled.store(true, Ordering::Relaxed);
    }

    /// Actualiza los totales conocidos (por ejemplo tras escanear carpetas).
    pub fn set_totals(&self, total_items: u64, total_bytes: u64) {
        if let Ok(mut snap) = self.snapshot.lock() {
            snap.total_items = total_items;
            snap.total_bytes = total_bytes;
        }
    }

    /// Actualiza la fase legible (ej. "Comprimiendo", "Extrayendo", "Copiando").
    pub fn set_phase(&self, phase: &str) {
        if let Ok(mut snap) = self.snapshot.lock() {
            snap.phase = phase.to_string();
        }
    }

    /// Registra el nombre del elemento en procesamiento.
    pub fn set_current_item(&self, item: &str) {
        if let Ok(mut snap) = self.snapshot.lock() {
            snap.current_item = item.to_string();
        }
    }

    /// Suma bytes procesados de manera acumulativa y saturante.
    pub fn add_bytes(&self, bytes: u64) {
        if bytes == 0 {
            return;
        }
        if let Ok(mut snap) = self.snapshot.lock() {
            snap.processed_bytes = snap.processed_bytes.saturating_add(bytes);
        }
    }

    /// Suma elementos completados de manera acumulativa y saturante.
    pub fn add_items(&self, count: u64) {
        if count == 0 {
            return;
        }
        if let Ok(mut snap) = self.snapshot.lock() {
            snap.processed_items = snap.processed_items.saturating_add(count);
        }
    }

    /// Marca la tarea como finalizada congelando su tiempo transcurrido.
    pub fn mark_finished(&self) {
        if let Ok(mut snap) = self.snapshot.lock() {
            if !snap.finished {
                snap.finished = true;
                snap.finished_elapsed_ms = Some(snap.started_at.elapsed().as_millis() as u64);
            }
        }
    }

    /// Produce una instantánea serializable hacia Flutter/Dart.
    pub fn to_progress(&self) -> TaskProgress {
        let cancelled = self.is_cancelled();
        let snap = self.snapshot.lock().ok();
        match snap {
            Some(s) => {
                let elapsed_ms = s
                    .finished_elapsed_ms
                    .unwrap_or_else(|| s.started_at.elapsed().as_millis() as u64);
                let bytes_per_second = if elapsed_ms > 0 {
                    s.processed_bytes.saturating_mul(1000) / elapsed_ms
                } else {
                    0
                };
                TaskProgress {
                    task_id: self.task_id.clone(),
                    processed_bytes: s.processed_bytes,
                    total_bytes: s.total_bytes,
                    processed_items: s.processed_items,
                    total_items: s.total_items,
                    bytes_per_second,
                    elapsed_ms,
                    current_item: s.current_item.clone(),
                    phase: s.phase.clone(),
                    cancelled,
                }
            }
            None => TaskProgress {
                task_id: self.task_id.clone(),
                processed_bytes: 0,
                total_bytes: 0,
                processed_items: 0,
                total_items: 0,
                bytes_per_second: 0,
                elapsed_ms: 0,
                current_item: String::new(),
                phase: String::new(),
                cancelled,
            },
        }
    }
}

/// Guarda RAII que marca la tarea como finalizada aunque la función salga por error.
pub struct TaskGuard {
    control: Arc<TaskControl>,
}

impl TaskGuard {
    pub fn control(&self) -> &Arc<TaskControl> {
        &self.control
    }
}

impl Drop for TaskGuard {
    fn drop(&mut self) {
        self.control.mark_finished();
    }
}

fn registry() -> &'static Mutex<HashMap<String, Arc<TaskControl>>> {
    static REGISTRY: OnceLock<Mutex<HashMap<String, Arc<TaskControl>>>> = OnceLock::new();
    REGISTRY.get_or_init(|| Mutex::new(HashMap::new()))
}

fn prune_finished_locked(map: &mut HashMap<String, Arc<TaskControl>>) {
    let mut finished_keys: Vec<(String, u64)> = map
        .iter()
        .filter_map(|(k, ctrl)| {
            let snap = ctrl.snapshot.lock().ok()?;
            if snap.finished {
                Some((k.clone(), snap.finished_elapsed_ms.unwrap_or(0)))
            } else {
                None
            }
        })
        .collect();
    if finished_keys.len() > MAX_RETAINED_FINISHED_TASKS {
        finished_keys.sort_by_key(|(_, elapsed)| *elapsed);
        let to_remove = finished_keys.len() - MAX_RETAINED_FINISHED_TASKS;
        for (key, _) in finished_keys.into_iter().take(to_remove) {
            map.remove(&key);
        }
    }
}

/// Registra una tarea si `task_id` está presente y devuelve su guarda RAII.
pub fn begin_task(
    task_id: Option<&str>,
    phase: &str,
    total_items: u64,
    total_bytes: u64,
) -> Option<TaskGuard> {
    let raw_id = task_id?.trim();
    if raw_id.is_empty() {
        return None;
    }
    let ctrl = Arc::new(TaskControl::new(
        raw_id.to_string(),
        phase,
        total_items,
        total_bytes,
    ));
    if let Ok(mut map) = registry().lock() {
        prune_finished_locked(&mut map);
        map.insert(raw_id.to_string(), Arc::clone(&ctrl));
    }
    Some(TaskGuard { control: ctrl })
}

/// Solicita la cancelación cooperativa de una tarea activa.
pub fn cancel_task(task_id: &str) -> bool {
    let target = registry()
        .lock()
        .ok()
        .and_then(|map| map.get(task_id).cloned());
    if let Some(ctrl) = target {
        ctrl.request_cancel();
        true
    } else {
        false
    }
}

/// Devuelve el progreso actual (bytes, velocidad, elementos, fase) de una tarea.
pub fn get_task_progress(task_id: &str) -> Option<TaskProgress> {
    let target = registry()
        .lock()
        .ok()
        .and_then(|map| map.get(task_id).cloned())?;
    Some(target.to_progress())
}

/// Verifica si existe una cancelación solicitada en el controlador opcional.
pub fn check_cancelled(control: Option<&TaskControl>) -> RResult<()> {
    if let Some(ctrl) = control {
        ctrl.check_cancelled()?;
    }
    Ok(())
}

/// Copia datos de `reader` a `writer` en bloques de 64 KB actualizando progreso
/// y abortando limpiamente si el usuario canceló la operación.
pub fn copy_with_progress<R: Read + ?Sized, W: Write + ?Sized>(
    reader: &mut R,
    writer: &mut W,
    control: Option<&TaskControl>,
) -> RResult<u64> {
    let mut buf = vec![0u8; COPY_BUFFER_BYTES];
    let mut total = 0u64;

    loop {
        check_cancelled(control)?;
        let n = match reader.read(&mut buf) {
            Ok(0) => break,
            Ok(n) => n,
            Err(err) if err.kind() == io::ErrorKind::Interrupted => continue,
            Err(err) => {
                check_cancelled(control)?;
                return Err(RArchiverError::Io(err));
            }
        };
        writer.write_all(&buf[..n])?;
        let chunk = n as u64;
        total = total.saturating_add(chunk);
        if let Some(ctrl) = control {
            ctrl.add_bytes(chunk);
        }
    }

    Ok(total)
}

/// Envoltorio de `Read` para motores que consumen un reader internamente (ej. 7Z).
///
/// Usa `io::ErrorKind::Other` al cancelar para evitar que `std::io::copy`
/// reintente infinitamente como ocurre con `ErrorKind::Interrupted`.
pub struct ProgressReader<R> {
    inner: R,
    control: Option<Arc<TaskControl>>,
}

impl<R> ProgressReader<R> {
    pub fn new(inner: R, control: Option<Arc<TaskControl>>) -> Self {
        Self { inner, control }
    }
}

impl<R: Read> Read for ProgressReader<R> {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        if let Some(ctrl) = self.control.as_ref() {
            if ctrl.is_cancelled() {
                return Err(io::Error::other("Operación cancelada por el usuario"));
            }
        }
        let n = self.inner.read(buf)?;
        if n > 0 {
            if let Some(ctrl) = self.control.as_ref() {
                ctrl.add_bytes(n as u64);
            }
        }
        Ok(n)
    }
}

/// Convierte un error cualquiera en `Cancelled` si el controlador ya fue abortado.
pub fn normalize_cancel_error(err: RArchiverError, control: Option<&TaskControl>) -> RArchiverError {
    if let Some(ctrl) = control {
        if ctrl.is_cancelled() {
            return RArchiverError::Cancelled;
        }
    }
    err
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn registra_progreso_velocidad_y_finalizacion() {
        let id = format!("test-progress-{}", Instant::now().elapsed().as_nanos());
        let guard = begin_task(Some(&id), "Comprimiendo", 2, 1024).expect("guard");
        guard.control().set_current_item("datos.bin");
        guard.control().add_bytes(512);
        guard.control().add_items(1);

        let snap = get_task_progress(&id).expect("snapshot");
        assert_eq!(snap.processed_bytes, 512);
        assert_eq!(snap.total_bytes, 1024);
        assert_eq!(snap.processed_items, 1);
        assert_eq!(snap.total_items, 2);
        assert_eq!(snap.current_item, "datos.bin");
        assert_eq!(snap.phase, "Comprimiendo");
        assert!(!snap.cancelled);

        drop(guard);
        let after = get_task_progress(&id).expect("after drop");
        assert_eq!(after.processed_bytes, 512);
    }

    #[test]
    fn cancelacion_interrumpe_copia_y_reader() {
        let id = format!("test-cancel-{}", Instant::now().elapsed().as_nanos());
        let guard = begin_task(Some(&id), "Copiando", 1, 2048).expect("guard");
        assert!(cancel_task(&id));
        assert!(guard.control().is_cancelled());

        let mut src = Cursor::new(vec![42u8; 2048]);
        let mut dst = Vec::new();
        let err = copy_with_progress(&mut src, &mut dst, Some(guard.control())).unwrap_err();
        assert!(matches!(err, RArchiverError::Cancelled));

        let mut pr = ProgressReader::new(Cursor::new(vec![1u8; 16]), Some(Arc::clone(guard.control())));
        let mut out = [0u8; 8];
        let rerr = pr.read(&mut out).unwrap_err();
        assert_eq!(rerr.kind(), io::ErrorKind::Other);
    }
}
