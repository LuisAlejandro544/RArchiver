/// Burbuja flotante de depuración y rendimiento en tiempo real para RArchiver.
///
/// Muestra dentro de la propia app (sin requerir el permiso invasivo de
/// superposición del sistema `SYSTEM_ALERT_WINDOW`):
/// - FPS reales y tiempo medio por fotograma (vía `SchedulerBinding`).
/// - Latencia real de ida y vuelta FFI Flutter <-> Rust.
/// - Memoria asignada activa, pico y bloques vivos del motor Rust.
/// - Memoria RSS total del proceso RArchiver, hilos activos y núcleos CPU.
/// - RAM libre disponible y RAM total del teléfono Android (`/proc/meminfo`).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rarchiver/core/models/file_models.dart';
import 'package:rarchiver/core/services/rust_service.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/src/rust/models.dart' as rust;
import 'package:rarchiver/state/settings_provider.dart';

class DebugMonitorOverlay extends ConsumerStatefulWidget {
  const DebugMonitorOverlay({super.key});

  @override
  ConsumerState<DebugMonitorOverlay> createState() =>
      _DebugMonitorOverlayState();
}

class _DebugMonitorOverlayState extends ConsumerState<DebugMonitorOverlay> {
  static const Duration _pollInterval = Duration(seconds: 1);
  static const double _collapsedWidth = 132;
  static const double _collapsedHeight = 38;
  static const double _expandedWidth = 276;
  static const double _expandedEstHeight = 310;

  bool _expanded = false;
  bool _paused = false;
  Offset? _position;

  Timer? _timer;
  bool _polling = false;

  rust.RuntimeMetrics? _metrics;
  double _ffiLatencyMs = 0;

  // Cálculo real de FPS usando TimingsCallback dentro de una ventana de 1 s.
  final List<FrameTiming> _recentFrames = [];
  double _fps = 0;
  double _avgFrameMs = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
    _pollMetrics();
    _timer = Timer.periodic(_pollInterval, (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    super.dispose();
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (_paused || timings.isEmpty) return;
    _recentFrames.addAll(timings);
    // Limitamos el búfer para no retener referencias innecesarias.
    if (_recentFrames.length > 180) {
      _recentFrames.removeRange(0, _recentFrames.length - 180);
    }
  }

  void _tick() {
    if (_paused || !mounted) return;
    _computeFps();
    _pollMetrics();
  }

  void _computeFps() {
    if (_recentFrames.isEmpty) {
      return;
    }
    var totalMs = 0.0;
    for (final frame in _recentFrames) {
      totalMs += frame.totalSpan.inMicroseconds / 1000.0;
    }
    final avgMs = totalMs / _recentFrames.length;
    final fps = _recentFrames.length.toDouble().clamp(0.0, 240.0);
    _recentFrames.clear();

    if (mounted) {
      setState(() {
        _avgFrameMs = avgMs;
        _fps = fps;
      });
    }
  }

  Future<void> _pollMetrics() async {
    if (_polling) return;
    _polling = true;
    final sw = Stopwatch()..start();
    try {
      final snap = await RustService.getRuntimeMetrics();
      sw.stop();
      if (!mounted) return;
      setState(() {
        _metrics = snap;
        _ffiLatencyMs = sw.elapsedMicroseconds / 1000.0;
      });
    } catch (_) {
      // Si el motor aún se está inicializando o falla puntualmente, no rompemos la UI.
    } finally {
      _polling = false;
    }
  }

  Color _fpsColor(double fps) {
    if (fps <= 0) return const Color(0xFF94A3B8);
    if (fps >= 50) return const Color(0xFF22C55E);
    if (fps >= 30) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }

  Offset _clampPosition(Offset raw, Size screen, EdgeInsets padding) {
    final width = _expanded ? _expandedWidth : _collapsedWidth;
    final height = _expanded ? _expandedEstHeight : _collapsedHeight;
    final minX = padding.left + 8;
    final maxX = (screen.width - padding.right - width - 8).clamp(minX, screen.width);
    final minY = padding.top + 8;
    final maxY = (screen.height - padding.bottom - height - 8).clamp(minY, screen.height);
    return Offset(raw.dx.clamp(minX, maxX), raw.dy.clamp(minY, maxY));
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);

    final defaultPos = Offset(
      screen.width - _collapsedWidth - 14,
      padding.top + 68,
    );
    final pos = _clampPosition(_position ?? defaultPos, screen, padding);

    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            setState(() {
              _position = _clampPosition(pos + details.delta, screen, padding);
            });
          },
          onTap: _expanded ? null : () => setState(() => _expanded = true),
          child: _expanded
              ? _buildExpandedPanel(context)
              : _buildCollapsedBubble(context),
        ),
      ),
    );
  }

  Widget _buildCollapsedBubble(BuildContext context) {
    final dotColor = _fpsColor(_fps);
    final fpsText = _fps > 0 ? '${_fps.round()}' : '--';
    final rssText = _metrics != null
        ? formatBytes(_metrics!.processRssBytes.toInt())
        : '--';

    return Container(
      height: _collapsedHeight,
      constraints: const BoxConstraints(minWidth: _collapsedWidth),
      padding: const EdgeInsets.symmetric(horizontal: 11),
      decoration: BoxDecoration(
        color: const Color(0xE60B0F17),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: AppPalette.rustBright.withValues(alpha: 0.45),
          width: 0.9,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _paused ? const Color(0xFF94A3B8) : dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '$fpsText FPS',
            style: TextStyle(
              color: dotColor,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 7),
          Text(
            '· $rssText',
            style: const TextStyle(
              color: Color(0xFFE2E8F0),
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedPanel(BuildContext context) {
    final m = _metrics;
    final fpsColor = _fpsColor(_fps);

    final sysTotal = m?.systemRamTotalBytes.toInt() ?? 0;
    final sysAvail = m?.systemRamAvailableBytes.toInt() ?? 0;
    final sysUsed = (sysTotal - sysAvail).clamp(0, sysTotal);
    final sysRatio = sysTotal > 0 ? (sysUsed / sysTotal).clamp(0.0, 1.0) : 0.0;

    return Container(
      width: _expandedWidth,
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xF00B0F17),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppPalette.rustBright.withValues(alpha: 0.4),
          width: 0.9,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x88000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: DefaultTextStyle(
        style: const TextStyle(
          color: Color(0xFFE2E8F0),
          fontSize: 11.5,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.speed_rounded,
                  size: 16,
                  color: AppPalette.rustBright,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Monitor Debug',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                _MiniIconBtn(
                  tooltip: _paused ? 'Reanudar' : 'Pausar',
                  icon: _paused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  onTap: () => setState(() => _paused = !_paused),
                ),
                _MiniIconBtn(
                  tooltip: 'Minimizar',
                  icon: Icons.minimize_rounded,
                  onTap: () => setState(() => _expanded = false),
                ),
                _MiniIconBtn(
                  tooltip: 'Desactivar burbuja',
                  icon: Icons.close_rounded,
                  onTap: () => ref
                      .read(settingsProvider.notifier)
                      .setShowDebugMonitor(false),
                ),
              ],
            ),
            const Divider(color: Color(0xFF232B39), height: 14),
            _MetricRow(
              label: 'Fluidez app',
              value: _fps > 0
                  ? '${_fps.round()} FPS · ${_avgFrameMs.toStringAsFixed(1)} ms'
                  : 'Midiendo...',
              valueColor: fpsColor,
            ),
            _MetricRow(
              label: 'Latencia Rust FFI',
              value: '${_ffiLatencyMs.toStringAsFixed(2)} ms',
            ),
            const SizedBox(height: 6),
            const _MiniSection('Motor Rust'),
            _MetricRow(
              label: 'Heap activo',
              value: m != null ? formatBytes(m.rustAllocatedBytes.toInt()) : '--',
              valueColor: AppPalette.rustBright,
            ),
            _MetricRow(
              label: 'Pico máximo',
              value: m != null ? formatBytes(m.rustPeakBytes.toInt()) : '--',
            ),
            _MetricRow(
              label: 'Bloques / ABI',
              value: m != null
                  ? '${m.rustLiveAllocations} · ${m.rustTargetArch}'
                  : '--',
            ),
            const SizedBox(height: 6),
            const _MiniSection('Proceso y teléfono'),
            _MetricRow(
              label: 'RAM app (RSS)',
              value: m != null ? formatBytes(m.processRssBytes.toInt()) : '--',
              valueColor: const Color(0xFF38BDF8),
            ),
            _MetricRow(
              label: 'Hilos / CPU',
              value: m != null ? '${m.processThreads} · ${m.cpuCores} núcleos' : '--',
            ),
            _MetricRow(
              label: 'RAM libre',
              value: sysTotal > 0 ? formatBytes(sysAvail) : '--',
              valueColor: const Color(0xFF22C55E),
            ),
            _MetricRow(
              label: 'RAM usada / total',
              value: sysTotal > 0
                  ? '${formatBytes(sysUsed)} / ${formatBytes(sysTotal)}'
                  : '--',
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: sysRatio,
                minHeight: 5,
                backgroundColor: const Color(0xFF1F2735),
                valueColor: AlwaysStoppedAnimation<Color>(
                  sysRatio > 0.85
                      ? const Color(0xFFEF4444)
                      : sysRatio > 0.65
                          ? const Color(0xFFF59E0B)
                          : const Color(0xFF22C55E),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniSection extends StatelessWidget {
  const _MiniSection(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: 0.6,
          fontWeight: FontWeight.w700,
          color: Color(0xFF64748B),
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11.2),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? const Color(0xFFF1F5F9),
              fontWeight: FontWeight.w700,
              fontSize: 11.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tooltip,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(icon, size: 16, color: const Color(0xFFCBD5E1)),
        ),
      ),
    );
  }
}
