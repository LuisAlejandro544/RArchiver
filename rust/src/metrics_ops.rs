//! Métricas de rendimiento en tiempo real del núcleo Rust, del proceso y de la
//! memoria RAM del dispositivo Android para la burbuja de depuración interna.
//!
//! Incluye un `GlobalAlloc` ligero (`TrackingAllocator`) basado únicamente en
//! contadores atómicos `Relaxed` para medir con precisión cuántos bytes mantiene
//! asignados Rust sin dependencias externas y compatible con ARM de 32 y 64 bits.

use std::alloc::{GlobalAlloc, Layout, System};
use std::fs;
use std::sync::atomic::{AtomicUsize, Ordering};

use crate::models::RuntimeMetrics;

static RUST_ALLOC_BYTES: AtomicUsize = AtomicUsize::new(0);
static RUST_PEAK_BYTES: AtomicUsize = AtomicUsize::new(0);
static RUST_LIVE_ALLOCS: AtomicUsize = AtomicUsize::new(0);

/// Asignador global transparente que registra memoria activa, pico y bloques de Rust.
pub struct TrackingAllocator;

fn record_alloc(size: usize) {
    let prev = RUST_ALLOC_BYTES.fetch_add(size, Ordering::Relaxed);
    let current = prev.saturating_add(size);
    RUST_PEAK_BYTES.fetch_max(current, Ordering::Relaxed);
    RUST_LIVE_ALLOCS.fetch_add(1, Ordering::Relaxed);
}

fn record_sub_bytes(size: usize) {
    let _ = RUST_ALLOC_BYTES.fetch_update(Ordering::Relaxed, Ordering::Relaxed, |v| {
        Some(v.saturating_sub(size))
    });
}

fn record_dealloc(size: usize) {
    record_sub_bytes(size);
    let _ = RUST_LIVE_ALLOCS.fetch_update(Ordering::Relaxed, Ordering::Relaxed, |v| {
        Some(v.saturating_sub(1))
    });
}

unsafe impl GlobalAlloc for TrackingAllocator {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc(layout) };
        if !ptr.is_null() {
            record_alloc(layout.size());
        }
        ptr
    }

    unsafe fn alloc_zeroed(&self, layout: Layout) -> *mut u8 {
        let ptr = unsafe { System.alloc_zeroed(layout) };
        if !ptr.is_null() {
            record_alloc(layout.size());
        }
        ptr
    }

    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) {
        unsafe { System.dealloc(ptr, layout) };
        record_dealloc(layout.size());
    }

    unsafe fn realloc(&self, ptr: *mut u8, layout: Layout, new_size: usize) -> *mut u8 {
        let next = unsafe { System.realloc(ptr, layout, new_size) };
        if !next.is_null() {
            let old_size = layout.size();
            if new_size >= old_size {
                let delta = new_size - old_size;
                let prev = RUST_ALLOC_BYTES.fetch_add(delta, Ordering::Relaxed);
                let current = prev.saturating_add(delta);
                RUST_PEAK_BYTES.fetch_max(current, Ordering::Relaxed);
            } else {
                record_sub_bytes(old_size - new_size);
            }
        }
        next
    }
}

/// Extrae un valor numérico en KiB de una línea tipo `"MemTotal:   3912340 kB"`.
fn parse_kb_value(line: &str) -> Option<u64> {
    line.split_whitespace().nth(1)?.parse::<u64>().ok()
}

/// Parsea `/proc/meminfo` y devuelve `(ram_total_bytes, ram_disponible_bytes)`.
///
/// Si el kernel no expone `MemAvailable`, calcula un respaldo con
/// `MemFree + Buffers + Cached`.
pub fn parse_proc_meminfo(content: &str) -> (u64, u64) {
    let mut total_kb = 0u64;
    let mut available_kb: Option<u64> = None;
    let mut free_kb = 0u64;
    let mut buffers_kb = 0u64;
    let mut cached_kb = 0u64;

    for line in content.lines() {
        if line.starts_with("MemTotal:") {
            total_kb = parse_kb_value(line).unwrap_or(0);
        } else if line.starts_with("MemAvailable:") {
            available_kb = parse_kb_value(line);
        } else if line.starts_with("MemFree:") {
            free_kb = parse_kb_value(line).unwrap_or(0);
        } else if line.starts_with("Buffers:") {
            buffers_kb = parse_kb_value(line).unwrap_or(0);
        } else if line.starts_with("Cached:") {
            cached_kb = parse_kb_value(line).unwrap_or(0);
        }
    }

    let avail = available_kb
        .unwrap_or_else(|| free_kb.saturating_add(buffers_kb).saturating_add(cached_kb))
        .min(total_kb);

    (total_kb.saturating_mul(1024), avail.saturating_mul(1024))
}

/// Parsea `/proc/self/status` y devuelve `(process_rss_bytes, process_threads)`.
pub fn parse_proc_status(content: &str) -> (u64, u32) {
    let mut rss_kb = 0u64;
    let mut threads = 0u32;

    for line in content.lines() {
        if line.starts_with("VmRSS:") {
            rss_kb = parse_kb_value(line).unwrap_or(0);
        } else if line.starts_with("Threads:") {
            threads = line
                .split_whitespace()
                .nth(1)
                .and_then(|v| v.parse::<u32>().ok())
                .unwrap_or(0);
        }
    }

    (rss_kb.saturating_mul(1024), threads)
}

/// Recolecta una instantánea real de memoria de Rust, del proceso y de Android.
pub fn get_runtime_metrics() -> RuntimeMetrics {
    let meminfo = fs::read_to_string("/proc/meminfo").unwrap_or_default();
    let (system_ram_total_bytes, system_ram_available_bytes) = parse_proc_meminfo(&meminfo);

    let status = fs::read_to_string("/proc/self/status").unwrap_or_default();
    let (process_rss_bytes, process_threads) = parse_proc_status(&status);

    let cpu_cores = std::thread::available_parallelism()
        .map(|n| n.get() as u32)
        .unwrap_or(1);

    RuntimeMetrics {
        rust_allocated_bytes: RUST_ALLOC_BYTES.load(Ordering::Relaxed) as u64,
        rust_peak_bytes: RUST_PEAK_BYTES.load(Ordering::Relaxed) as u64,
        rust_live_allocations: RUST_LIVE_ALLOCS.load(Ordering::Relaxed) as u64,
        process_rss_bytes,
        process_threads,
        system_ram_total_bytes,
        system_ram_available_bytes,
        cpu_cores,
        rust_target_arch: std::env::consts::ARCH.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parsea_meminfo_con_mem_available() {
        let sample = "\
MemTotal:        8000000 kB
MemFree:         1200000 kB
MemAvailable:    3500000 kB
Buffers:          200000 kB
Cached:          1800000 kB
";
        let (total, avail) = parse_proc_meminfo(sample);
        assert_eq!(total, 8_000_000 * 1024);
        assert_eq!(avail, 3_500_000 * 1024);
    }

    #[test]
    fn parsea_meminfo_sin_mem_available_usa_respaldo() {
        let sample = "\
MemTotal:        4000000 kB
MemFree:          500000 kB
Buffers:          100000 kB
Cached:           900000 kB
";
        let (total, avail) = parse_proc_meminfo(sample);
        assert_eq!(total, 4_000_000 * 1024);
        assert_eq!(avail, 1_500_000 * 1024);
    }

    #[test]
    fn parsea_proc_status_rss_y_hilos() {
        let sample = "\
Name:   com.rarchiver.app
VmSize:  1234567 kB
VmRSS:    145600 kB
Threads:  24
";
        let (rss, threads) = parse_proc_status(sample);
        assert_eq!(rss, 145_600 * 1024);
        assert_eq!(threads, 24);
    }

    #[test]
    fn allocator_registra_memoria_rust_activa_y_pico() {
        let buf = std::hint::black_box(vec![42u8; 64 * 1024]);
        let snap = get_runtime_metrics();
        assert!(snap.rust_allocated_bytes >= 64 * 1024);
        assert!(snap.rust_peak_bytes >= snap.rust_allocated_bytes);
        assert!(snap.rust_live_allocations >= 1);
        assert!(snap.cpu_cores >= 1);
        drop(buf);
    }
}
