/// Animación de carga con el cangrejo de RArchiver buscando con una lupa.
///
/// Reemplaza el spinner circular genérico en la pantalla de análisis de
/// almacenamiento (`Espacio y categorías`), mostrando al cangrejo inspeccionar
/// pequeños archivos flotantes con una lupa de lente luminosa y destellos suaves
/// cuando la lente pasa por encima de cada elemento.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/widgets/crab_painter_shared.dart';

class CrabMagnifierLoader extends StatefulWidget {
  const CrabMagnifierLoader({
    super.key,
    this.title = 'Escaneando tu espacio...',
    this.subtitle = 'Clasificando archivos por categoría en Rust',
  });

  final String title;
  final String subtitle;

  @override
  State<CrabMagnifierLoader> createState() => _CrabMagnifierLoaderState();
}

class _CrabMagnifierLoaderState extends State<CrabMagnifierLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mutedColor =
        textTheme.bodySmall?.color ?? const Color(0xFF94A3B8);

    return Semantics(
      label: '${widget.title} ${widget.subtitle}',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final dotCount = (t * 4).floor() % 4;
          final animatedTitle = widget.title.endsWith('...')
              ? '${widget.title.substring(0, widget.title.length - 3)}${'.' * dotCount}'
              : widget.title;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 250,
                  height: 185,
                  child: CustomPaint(
                    painter: _CrabMagnifierPainter(progress: t),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  animatedTitle,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.subtitle,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: mutedColor,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FloatingChipSpec {
  const _FloatingChipSpec({
    required this.baseOffset,
    required this.phaseOffset,
    required this.color,
    required this.isFolder,
  });

  final Offset baseOffset;
  final double phaseOffset;
  final Color color;
  final bool isFolder;
}

class _CrabMagnifierPainter extends CustomPainter {
  _CrabMagnifierPainter({required this.progress});

  final double progress;

  static const _chips = [
    _FloatingChipSpec(
      baseOffset: Offset(-68, -28),
      phaseOffset: 0.0,
      color: AppPalette.folder,
      isFolder: true,
    ),
    _FloatingChipSpec(
      baseOffset: Offset(0, -56),
      phaseOffset: 2.1,
      color: AppPalette.image,
      isFolder: false,
    ),
    _FloatingChipSpec(
      baseOffset: Offset(70, -24),
      phaseOffset: 4.0,
      color: AppPalette.document,
      isFolder: false,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width * 0.5;
    final groundY = size.height * 0.80;
    final angle = progress * math.pi * 2;

    // Halo cálido suave detrás del personaje
    canvas.drawCircle(
      Offset(centerX, groundY - 58),
      84,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppPalette.rustPrimary.withValues(alpha: 0.20),
            AppPalette.rustDeep.withValues(alpha: 0.07),
            Colors.transparent,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(
          Rect.fromCircle(center: Offset(centerX, groundY - 58), radius: 84),
        ),
    );

    // Trayectoria en "ocho" suave de la lupa explorando alrededor
    final lensOffset = Offset(
      math.sin(angle) * 58.0,
      -40.0 + math.sin(angle * 2.0) * 18.0,
    );
    final lensCenter = Offset(centerX + lensOffset.dx, groundY + lensOffset.dy);

    // Tarjetitas de archivo/carpeta que flotan y brillan cuando la lupa las inspecciona
    for (final chip in _chips) {
      final bobY = math.sin(angle + chip.phaseOffset) * 5.0;
      final chipCenter = Offset(
        centerX + chip.baseOffset.dx,
        groundY + chip.baseOffset.dy + bobY,
      );
      final dist = (lensCenter - chipCenter).distance;
      final highlight = (1.0 - (dist / 48.0)).clamp(0.0, 1.0);
      _drawMiniFileChip(canvas, chipCenter, chip.color, chip.isFolder, highlight);
    }

    // Sombra suave bajo el cangrejo
    final swayX = math.sin(angle) * 8.0;
    final bobBody = math.sin(angle * 2.0).abs() * -3.5;
    final crabCenter = Offset(centerX + swayX, groundY - 19 + bobBody);
    final shadowScale = (1.0 + bobBody * 0.025).clamp(0.84, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(crabCenter.dx, groundY + 4),
        width: 58 * shadowScale,
        height: 11 * shadowScale,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.40 * shadowScale),
    );

    // Cangrejo inclinando la mirada hacia donde apunta la lupa
    final lookDir = lensCenter - crabCenter;
    final lookLen = lookDir.distance.clamp(1.0, 1000.0);
    final lookX = (lookDir.dx / lookLen) * 1.9;
    final lookY = (lookDir.dy / lookLen) * 1.4;
    final blink = progress > 0.47 && progress < 0.51;
    final tilt = math.sin(angle) * 0.08;

    // Orientación del brazo que sostiene la lupa
    final shoulderWorld = Offset(crabCenter.dx + 22, crabCenter.dy - 4);
    final handTarget = Offset(
      lensCenter.dx - math.cos(math.pi * 0.72) * 18,
      lensCenter.dy - math.sin(math.pi * 0.72) * 18,
    );

    canvas.save();
    canvas.translate(crabCenter.dx, crabCenter.dy);
    canvas.rotate(tilt);
    canvas.scale(1.18);
    drawRArchiverCrab(
      canvas,
      legPhase: angle * 3.0,
      lookX: lookX,
      lookY: lookY,
      blink: blink,
      leftClawLift: -4.0 + math.sin(angle * 2.0) * 3.0,
      leftClawAngle: -0.35 + math.sin(angle) * 0.14,
      rightClawLift: -8.0,
      rightClawAngle: -0.45,
      drawRightClawTip: false,
      smileHeight: 9.0,
    );
    canvas.restore();

    // Brazo derecho extendido hacia el mango de la lupa
    final elbow = Offset(
      (shoulderWorld.dx + handTarget.dx) * 0.5 + 8,
      (shoulderWorld.dy + handTarget.dy) * 0.5 + 4,
    );
    canvas.drawPath(
      Path()
        ..moveTo(shoulderWorld.dx, shoulderWorld.dy)
        ..quadraticBezierTo(elbow.dx, elbow.dy, handTarget.dx, handTarget.dy),
      Paint()
        ..color = AppPalette.rustPrimary
        ..strokeWidth = 4.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // Lupa pulida en cobre y cristal translúcido
    _drawMagnifyingGlass(canvas, lensCenter, handTarget, progress);
  }

  void _drawMiniFileChip(
    Canvas canvas,
    Offset center,
    Color color,
    bool isFolder,
    double highlight,
  ) {
    final scale = 1.0 + highlight * 0.22;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);

    // Resplandor sutil cuando la lupa detecta el elemento
    if (highlight > 0.08) {
      canvas.drawCircle(
        Offset.zero,
        19,
        Paint()
          ..color = color.withValues(alpha: highlight * 0.26)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }

    if (isFolder) {
      final tab = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-12, -11, 11, 6),
        const Radius.circular(2.5),
      );
      final body = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-12, -7, 24, 17),
        const Radius.circular(4),
      );
      final paint = Paint()..color = color.withValues(alpha: 0.72 + highlight * 0.28);
      canvas.drawRRect(tab, paint);
      canvas.drawRRect(body, paint);
      canvas.drawRRect(
        body,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.16 + highlight * 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    } else {
      final rect = RRect.fromRectAndRadius(
        const Rect.fromLTWH(-10, -13, 20, 26),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = const Color(0xFF1A2230).withValues(alpha: 0.95),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = color.withValues(alpha: 0.72 + highlight * 0.28)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      // Líneas decorativas interiores
      final linePaint = Paint()
        ..color = color.withValues(alpha: 0.65 + highlight * 0.35)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(-5, -5), const Offset(5, -5), linePaint);
      canvas.drawLine(const Offset(-5, 0), const Offset(5, 0), linePaint);
      canvas.drawLine(const Offset(-5, 5), const Offset(2, 5), linePaint);
    }

    if (highlight > 0.45) {
      drawCrabSparkleStar(
        canvas,
        const Offset(12, -12),
        5.5 * highlight,
        Paint()..color = const Color(0xFFFDE68A).withValues(alpha: highlight),
      );
    }

    canvas.restore();
  }

  void _drawMagnifyingGlass(
    Canvas canvas,
    Offset lensCenter,
    Offset handleEnd,
    double t,
  ) {
    const radius = 21.0;

    // Mango de la lupa
    final dir = handleEnd - lensCenter;
    final len = dir.distance.clamp(1.0, 1000.0);
    final unit = dir / len;
    final rimPoint = lensCenter + unit * (radius - 1);
    final tipPoint = rimPoint + unit * 22.0;

    canvas.drawLine(
      rimPoint,
      tipPoint,
      Paint()
        ..color = const Color(0xFF7C2D12)
        ..strokeWidth = 8.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      rimPoint,
      tipPoint,
      Paint()
        ..color = AppPalette.rustBright
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round,
    );

    // Pinza sujetando el mango
    canvas.drawCircle(
      handleEnd,
      5.5,
      Paint()..color = AppPalette.rustPrimary,
    );

    // Lente translúcida con reflejo de escaneo
    canvas.save();
    final lensPath = Path()
      ..addOval(Rect.fromCircle(center: lensCenter, radius: radius - 2));
    canvas.clipPath(lensPath);
    canvas.drawCircle(
      lensCenter,
      radius - 2,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            const Color(0xFFE0F2FE).withValues(alpha: 0.46),
            const Color(0xFF38BDF8).withValues(alpha: 0.16),
            const Color(0xFF0F172A).withValues(alpha: 0.25),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: lensCenter, radius: radius)),
    );

    // Banda brillante diagonal cruzando la lente periódicamente
    final shimmerX = (math.sin(t * math.pi * 4) * radius * 0.9);
    canvas.save();
    canvas.translate(lensCenter.dx + shimmerX, lensCenter.dy);
    canvas.rotate(-0.55);
    canvas.drawRect(
      const Rect.fromLTWH(-4, -radius - 6, 8, (radius + 6) * 2),
      Paint()..color = Colors.white.withValues(alpha: 0.26),
    );
    canvas.restore();
    canvas.restore();

    // Aro metálico cobre/dorado
    canvas.drawCircle(
      lensCenter,
      radius,
      Paint()
        ..color = const Color(0xFFFDE68A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.8,
    );
    canvas.drawCircle(
      lensCenter,
      radius + 1.8,
      Paint()
        ..color = AppPalette.rustDeep.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Reflejo fijo tipo cristal curvo
    canvas.drawArc(
      Rect.fromCircle(center: lensCenter, radius: radius - 6.5),
      math.pi * 1.10,
      math.pi * 0.48,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CrabMagnifierPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
