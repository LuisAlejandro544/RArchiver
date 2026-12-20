/// Animación de compresión con el cangrejo de RArchiver llenando un archivo con cierre.
///
/// Muestra al cangrejo junto a un contenedor de archivo estilizado con borde
/// cosido cobre/ámbar y una cremallera metálica central: los archivos entran en
/// arco al interior generando un pequeño rebote y, al llenarse, el cangrejo tira
/// del cierre hacia arriba dejando el paquete sellado con chispas brillantes.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/widgets/crab_painter_shared.dart';

class CrabZipperCompressOverlay extends StatefulWidget {
  const CrabZipperCompressOverlay({
    super.key,
    required this.formatLabel,
    required this.fileName,
    this.progressFraction,
    this.statusLine,
    this.onCancel,
    this.isCancelling = false,
  });

  final String formatLabel;
  final String fileName;
  final double? progressFraction;
  final String? statusLine;
  final VoidCallback? onCancel;
  final bool isCancelling;

  @override
  State<CrabZipperCompressOverlay> createState() =>
      _CrabZipperCompressOverlayState();
}

class _CrabZipperCompressOverlayState extends State<CrabZipperCompressOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = widget.progressFraction != null
        ? (widget.progressFraction!.clamp(0.0, 1.0) * 100).round()
        : null;

    return ColoredBox(
      color: AppPalette.darkBg.withValues(alpha: 0.90),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 340),
          margin: const EdgeInsets.symmetric(horizontal: 22),
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: BoxDecoration(
            color: AppPalette.darkCard,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: AppPalette.rustPrimary.withValues(alpha: 0.45),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: AppPalette.rustPrimary.withValues(alpha: 0.14),
                blurRadius: 36,
              ),
            ],
          ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 280,
                    height: 192,
                    child: CustomPaint(
                      painter: _CrabZipperPainter(
                        progress: t,
                        formatLabel: widget.formatLabel,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isCancelling
                        ? 'Cancelando compresión...'
                        : 'Empaquetando archivo...',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFF8FAFC),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppPalette.rustBright,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: widget.progressFraction,
                      minHeight: 7,
                      backgroundColor: const Color(0xFF232B39),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppPalette.rustPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.statusLine ??
                        (pct != null ? '$pct% completado' : 'Comprimiendo en Rust...'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (widget.onCancel != null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFCA5A5),
                        side: BorderSide(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.45),
                        ),
                      ),
                      onPressed: widget.isCancelling ? null : widget.onCancel,
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: Text(
                        widget.isCancelling ? 'Cancelando...' : 'Abortar',
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FlyingFileSpec {
  const _FlyingFileSpec({
    required this.start,
    required this.end,
    required this.color,
    required this.isFolder,
  });

  final double start;
  final double end;
  final Color color;
  final bool isFolder;
}

class _CrabZipperPainter extends CustomPainter {
  _CrabZipperPainter({
    required this.progress,
    required this.formatLabel,
  });

  final double progress;
  final String formatLabel;

  static const _files = [
    _FlyingFileSpec(
      start: 0.04,
      end: 0.28,
      color: AppPalette.document,
      isFolder: false,
    ),
    _FlyingFileSpec(
      start: 0.19,
      end: 0.43,
      color: AppPalette.image,
      isFolder: false,
    ),
    _FlyingFileSpec(
      start: 0.34,
      end: 0.58,
      color: AppPalette.folder,
      isFolder: true,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress;
    final groundY = size.height * 0.85;

    // Halo cálido detrás del archivo con cierre y el cangrejo
    canvas.drawCircle(
      Offset(size.width * 0.52, size.height * 0.48),
      96,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppPalette.rustPrimary.withValues(alpha: 0.22),
            AppPalette.rustDeep.withValues(alpha: 0.08),
            Colors.transparent,
          ],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(
          Rect.fromCircle(
            center: Offset(size.width * 0.52, size.height * 0.48),
            radius: 96,
          ),
        ),
    );

    // Posiciones principales
    final crabBase = Offset(size.width * 0.27, groundY - 19);
    const pouchW = 102.0;
    const pouchH = 112.0;
    final pouchCenterX = size.width * 0.67;

    // Fases de cremallera: abierta mientras entran archivos, se cierra 0.57..0.82, se abre suave al reiniciar
    final zipUp = Curves.easeInOutCubic.transform(crabSegment(t, 0.57, 0.82));
    final reopen = Curves.easeInOut.transform(crabSegment(t, 0.90, 1.0));
    final zipClosed = (zipUp * (1.0 - reopen)).clamp(0.0, 1.0);

    // Rebotes cada vez que entra un archivo y cuando se sella el cierre
    double pouchSquash = 0.0;
    double pouchHop = 0.0;
    for (final spec in _files) {
      final hitT = crabSegment(t, spec.end - 0.04, spec.end + 0.08);
      if (hitT > 0 && hitT < 1) {
        pouchSquash += math.sin(hitT * math.pi) * 0.08;
        pouchHop += math.sin(hitT * math.pi) * 4.0;
      }
    }
    final sealT = crabSegment(t, 0.79, 0.90);
    if (sealT > 0 && sealT < 1) {
      pouchSquash += math.sin(sealT * math.pi) * 0.11;
      pouchHop -= math.sin(sealT * math.pi) * 9.0;
    }

    final pouchCenter = Offset(
      pouchCenterX,
      groundY - pouchH * 0.50 + pouchHop,
    );

    // Sombra bajo el contenedor de archivo
    final pouchShadowScale = (1.0 + pouchHop * 0.02).clamp(0.76, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(pouchCenterX, groundY + 4),
        width: pouchW * (0.94 + pouchSquash) * pouchShadowScale,
        height: 12 * pouchShadowScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.44),
    );

    // Sombra bajo el cangrejo
    final crabBob = math.sin(t * math.pi * 6).abs() * -3.2;
    final crabPos = Offset(crabBase.dx, crabBase.dy + crabBob);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(crabPos.dx, groundY + 4),
        width: 52,
        height: 10,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.36),
    );

    // 1. Parte trasera / interior del archivo (se ve al estar la cremallera abierta)
    canvas.save();
    canvas.translate(pouchCenter.dx, pouchCenter.dy + pouchH * 0.5);
    canvas.scale(1.0 + pouchSquash, 1.0 - pouchSquash * 0.75);
    canvas.translate(0, -pouchH * 0.5);
    _drawPouchShell(canvas, pouchW, pouchH, zipClosed);
    canvas.restore();

    // 2. Archivos entrando en arco dentro de la boca abierta del archivo
    for (final spec in _files) {
      final ft = crabSegment(t, spec.start, spec.end);
      if (ft <= 0 || ft >= 1) continue;
      final eased = Curves.easeInOut.transform(ft);
      final startPt = Offset(crabPos.dx + 16, crabPos.dy - 26);
      final endPt = Offset(pouchCenter.dx, pouchCenter.dy - pouchH * 0.24);
      final arcHeight = 56.0;
      final fx = startPt.dx + (endPt.dx - startPt.dx) * eased;
      final fy = startPt.dy +
          (endPt.dy - startPt.dy) * eased -
          math.sin(eased * math.pi) * arcHeight;
      final rot = eased * 0.9 - 0.3;
      final scale = 1.0 - crabSegment(ft, 0.72, 1.0) * 0.45;
      final alpha = (1.0 - crabSegment(ft, 0.80, 1.0)).clamp(0.0, 1.0);
      _drawFlyingFile(canvas, Offset(fx, fy), rot, scale, alpha, spec);
    }

    // 3. Frente del archivo con borde cosido, dientes de cremallera y etiqueta de formato
    final zipperPullY = _zipperPullWorldY(pouchCenter, pouchH, zipClosed);
    canvas.save();
    canvas.translate(pouchCenter.dx, pouchCenter.dy + pouchH * 0.5);
    canvas.scale(1.0 + pouchSquash, 1.0 - pouchSquash * 0.75);
    canvas.translate(0, -pouchH * 0.5);
    _drawPouchZipperAndBorder(canvas, pouchW, pouchH, zipClosed);
    canvas.restore();

    // 4. Cangrejo animando los lanzamientos y jalando la pestaña del cierre
    final isZipping = t >= 0.56 && t <= 0.84;
    final lookTarget = isZipping
        ? Offset(pouchCenter.dx, zipperPullY)
        : Offset(pouchCenter.dx - 16, pouchCenter.dy - 36);
    final dir = lookTarget - crabPos;
    final len = dir.distance.clamp(1.0, 1000.0);
    final blink = t > 0.48 && t < 0.52;

    canvas.save();
    canvas.translate(crabPos.dx, crabPos.dy);
    canvas.rotate(isZipping ? 0.08 : math.sin(t * math.pi * 4) * 0.05);
    canvas.scale(1.12);
    drawRArchiverCrab(
      canvas,
      legPhase: t * math.pi * 10,
      lookX: (dir.dx / len) * 1.9,
      lookY: (dir.dy / len) * 1.3,
      blink: blink,
      leftClawLift: isZipping ? -2.0 : -11.0 + math.sin(t * math.pi * 8) * 5.0,
      leftClawAngle: isZipping ? -0.18 : -0.58,
      rightClawLift: isZipping ? -8.0 : -7.0 + math.cos(t * math.pi * 8) * 5.0,
      rightClawAngle: isZipping ? -0.35 : -0.45,
      drawRightClawTip: !isZipping,
      smileHeight: isZipping ? 10.0 : 8.5,
    );
    canvas.restore();

    // Brazo derecho extendiéndose hasta la pestaña del cierre mientras lo sube
    if (isZipping) {
      final shoulder = Offset(crabPos.dx + 20, crabPos.dy - 4);
      final pullPos = Offset(pouchCenter.dx, zipperPullY);
      final ctrl = Offset(
        (shoulder.dx + pullPos.dx) * 0.5,
        (shoulder.dy + pullPos.dy) * 0.5 + 10,
      );
      canvas.drawPath(
        Path()
          ..moveTo(shoulder.dx, shoulder.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, pullPos.dx - 7, pullPos.dy),
        Paint()
          ..color = AppPalette.rustPrimary
          ..strokeWidth = 4.6
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
      canvas.drawCircle(
        Offset(pullPos.dx - 7, pullPos.dy),
        5.8,
        Paint()..color = AppPalette.rustPrimary,
      );
    }

    // 5. Chispas al terminar de cerrar la cremallera
    final burstT = crabSegment(t, 0.78, 0.94);
    if (burstT > 0 && burstT < 1) {
      drawCrabSparkleBurst(
        canvas,
        Offset(pouchCenter.dx, pouchCenter.dy - pouchH * 0.42 + pouchHop),
        burstT,
        scale: 0.85,
      );
    }
  }

  double _zipperPullWorldY(Offset pouchCenter, double h, double zipClosed) {
    const bottomZipY = 20.0;
    const topZipY = -36.0;
    return pouchCenter.dy + (bottomZipY + (topZipY - bottomZipY) * zipClosed);
  }

  void _drawPouchShell(Canvas canvas, double w, double h, double zipClosed) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w / 2, -h / 2, w, h),
      const Radius.circular(18),
    );
    // Cuerpo oscuro-cobre con degradado cálido
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B1D14), Color(0xFF1A1412), Color(0xFF141820)],
        ).createShader(Rect.fromLTWH(-w / 2, -h / 2, w, h)),
    );

    // Boca superior abierta mientras entran archivos
    final mouthSpread = (1.0 - zipClosed) * 10.0;
    if (mouthSpread > 0.6) {
      final mouth = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -h / 2 + 12),
          width: w * 0.74,
          height: 10 + mouthSpread,
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(mouth, Paint()..color = const Color(0xFF0A0C10));
    }
  }

  void _drawPouchZipperAndBorder(
    Canvas canvas,
    double w,
    double h,
    double zipClosed,
  ) {
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w / 2, -h / 2, w, h),
      const Radius.circular(18),
    );

    // Borde exterior sólido ámbar/cobre
    canvas.drawRRect(
      outerRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFCD34D), AppPalette.rustPrimary, Color(0xFFB45309)],
        ).createShader(Rect.fromLTWH(-w / 2, -h / 2, w, h))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0,
    );

    // Costura punteada interior (efecto "archivo con borde")
    _drawDashedRRect(
      canvas,
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-w / 2 + 7, -h / 2 + 7, w - 14, h - 14),
        const Radius.circular(12),
      ),
      Paint()
        ..color = const Color(0xFFFDE68A).withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // Pista central de la cremallera
    const topY = -36.0;
    const bottomY = 20.0;
    final sliderY = bottomY + (topY - bottomY) * zipClosed;

    // Separación en V de los dientes por encima del deslizador
    const toothCount = 10;
    final closedToothPaint = Paint()..color = const Color(0xFFE2E8F0);
    final openToothPaint = Paint()..color = const Color(0xFFFCD34D);

    for (var i = 0; i < toothCount; i++) {
      final frac = i / (toothCount - 1);
      final ty = bottomY - frac * (bottomY - topY);
      final isOpen = ty < sliderY;
      final openSpread = isOpen ? ((sliderY - ty) / 38.0).clamp(0.0, 1.0) * 10.5 : 0.0;
      final leftOffset = i.isEven ? -3.0 : -1.2;
      final rightOffset = i.isEven ? 1.2 : 3.0;
      final paint = isOpen ? openToothPaint : closedToothPaint;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(-openSpread + leftOffset - 2.0, ty),
            width: 5.8,
            height: 3.4,
          ),
          const Radius.circular(1.4),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(openSpread + rightOffset + 2.0, ty),
            width: 5.8,
            height: 3.4,
          ),
          const Radius.circular(1.4),
        ),
        paint,
      );
    }

    // Deslizador y tirador metálico de la cremallera
    final sliderRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, sliderY), width: 14, height: 13),
      const Radius.circular(4),
    );
    canvas.drawRRect(sliderRect, Paint()..color = const Color(0xFFFDE68A));
    canvas.drawRRect(
      sliderRect,
      Paint()
        ..color = const Color(0xFF7C2D12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final pullTab = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, sliderY + 9.5), width: 9, height: 12),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(pullTab, Paint()..color = const Color(0xFFF59E0B));
    canvas.drawCircle(
      Offset(0, sliderY + 12.0),
      1.9,
      Paint()..color = const Color(0xFF1A1412),
    );

    // Etiqueta del formato actual en la esquina inferior del archivo
    final cleanLabel = formatLabel.toUpperCase();
    final badgeRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-26, 36, 52, 16),
      const Radius.circular(5),
    );
    canvas.drawRRect(badgeRect, Paint()..color = AppPalette.rustPrimary);
    final textPainter = TextPainter(
      text: TextSpan(
        text: cleanLabel.length > 7 ? cleanLabel.substring(0, 7) : cleanLabel,
        style: const TextStyle(
          color: Color(0xFFFFF7ED),
          fontSize: 8.8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(-textPainter.width / 2, 44 - textPainter.height / 2),
    );
  }

  void _drawDashedRRect(Canvas canvas, RRect rrect, Paint paint) {
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      const dash = 6.0;
      const gap = 5.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  void _drawFlyingFile(
    Canvas canvas,
    Offset center,
    double rotation,
    double scale,
    double alpha,
    _FlyingFileSpec spec,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(scale);

    if (spec.isFolder) {
      final paint = Paint()..color = spec.color.withValues(alpha: alpha);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12, -11, 11, 6),
          const Radius.circular(2.5),
        ),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-12, -7, 24, 17),
          const Radius.circular(4),
        ),
        paint,
      );
    } else {
      final rect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, -13, 20, 26),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = const Color(0xFF1E293B).withValues(alpha: alpha),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = spec.color.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
      final linePaint = Paint()
        ..color = spec.color.withValues(alpha: alpha * 0.9)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-5, -5), const Offset(5, -5), linePaint);
      canvas.drawLine(const Offset(-5, 0), const Offset(5, 0), linePaint);
      canvas.drawLine(const Offset(-5, 5), const Offset(2, 5), linePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CrabZipperPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.formatLabel != formatLabel;
}
