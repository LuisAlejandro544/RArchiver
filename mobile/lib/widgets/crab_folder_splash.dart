/// Animación inicial de bienvenida de RArchiver (CustomPainter puro en Flutter).
///
/// Muestra un pequeño cangrejo color cobre caminando con sus patas articuladas,
/// saltando en arco hacia el interior de una carpeta que se abre y luego se
/// cierra suavemente antes de revelar la pantalla principal. Se puede omitir
/// al instante tocando la pantalla. No usa `Tooltip` para poder montarse dentro
/// de `MaterialApp.router.builder`.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

class CrabFolderSplash extends StatefulWidget {
  const CrabFolderSplash({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<CrabFolderSplash> createState() => _CrabFolderSplashState();
}

class _CrabFolderSplashState extends State<CrabFolderSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2450),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _finish();
        }
      });
    _controller.forward();
  }

  void _finish() {
    if (_completed) return;
    _completed = true;
    widget.onFinished();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _segment(double t, double start, double end) {
    if (t <= start) return 0.0;
    if (t >= end) return 1.0;
    return (t - start) / (end - start);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Semantics(
        label: 'Animación de inicio de RArchiver. Toca para omitir.',
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = _controller.value;
            final overlayOpacity =
                1.0 - Curves.easeIn.transform(_segment(t, 0.87, 1.0));
            final titleProgress =
                Curves.easeOutCubic.transform(_segment(t, 0.70, 0.86));

            return Opacity(
              opacity: overlayOpacity.clamp(0.0, 1.0),
              child: ColoredBox(
                color: AppPalette.darkBg,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Halo radial cálido detrás de la escena
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.06),
                          radius: 0.78,
                          colors: [
                            AppPalette.rustPrimary.withValues(alpha: 0.22),
                            AppPalette.darkBg,
                          ],
                        ),
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 280,
                            height: 200,
                            child: CustomPaint(
                              painter: _CrabFolderPainter(progress: t),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Transform.translate(
                            offset: Offset(0, (1 - titleProgress) * 14),
                            child: Opacity(
                              opacity: titleProgress.clamp(0.0, 1.0),
                              child: const Column(
                                children: [
                                  Text(
                                    'RArchiver',
                                    style: TextStyle(
                                      color: Color(0xFFF8FAFC),
                                      fontSize: 28,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Motor nativo en Rust',
                                    style: TextStyle(
                                      color: AppPalette.rustBright,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 28,
                      child: Opacity(
                        opacity: (0.45 * (1 - _segment(t, 0.78, 0.92)))
                            .clamp(0.0, 1.0),
                        child: const Text(
                          'Toca para omitir',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CrabFolderPainter extends CustomPainter {
  _CrabFolderPainter({required this.progress});

  final double progress;

  double _seg(double start, double end) {
    if (progress <= start) return 0.0;
    if (progress >= end) return 1.0;
    return (progress - start) / (end - start);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width * 0.54;
    final groundY = size.height * 0.80;

    // 1. Entrada y apertura de la carpeta
    final folderIn = Curves.easeOutBack.transform(_seg(0.0, 0.22));
    final openAmt = Curves.easeOutCubic.transform(_seg(0.14, 0.30));
    final closeAmt = Curves.easeInOutCubic.transform(_seg(0.68, 0.82));
    final flapOpen = (openAmt * (1.0 - closeAmt)).clamp(0.0, 1.0);

    // Pequeño aplastamiento/rebote al cerrarse la carpeta
    final snapT = _seg(0.75, 0.86);
    final squash = math.sin(snapT * math.pi) * 0.08;

    final folderW = 112.0;
    final folderH = 82.0;
    final folderCenter = Offset(centerX, groundY - folderH * 0.48);

    // Sombra suave en el suelo bajo la carpeta
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.42 * folderIn);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, groundY + 4),
        width: folderW * (0.95 + squash) * folderIn,
        height: 14,
      ),
      shadowPaint,
    );

    // 2. Transformación del cangrejo (camina, salta y se mete a la carpeta)
    final walkT = Curves.easeOutQuad.transform(_seg(0.10, 0.48));
    final jumpT = _seg(0.48, 0.71);
    final tuckT = Curves.easeIn.transform(_seg(0.66, 0.75));

    double crabX = 36 + (centerX - 68 - 36) * walkT;
    double crabY = groundY - 18;
    double crabScale = 1.0;
    double crabTilt = 0.0;
    final legPhase = walkT * 18.0;

    if (progress >= 0.10 && progress < 0.48) {
      crabY += math.sin(legPhase * 1.4).abs() * -3.5;
      crabTilt = math.sin(legPhase) * 0.06;
    }

    if (jumpT > 0) {
      final startX = centerX - 68;
      final endX = centerX + 2;
      crabX = startX + (endX - startX) * jumpT;
      // Arco parabólico limpio hacia la boca abierta de la carpeta
      final arc = math.sin(jumpT * math.pi) * 68.0;
      crabY = (groundY - 18) - arc + (jumpT * 6.0);
      crabTilt = (0.5 - jumpT) * -0.45;
      crabScale = 1.0 - (0.34 * tuckT);
    }

    final crabVisible = progress >= 0.08 && progress < 0.76;

    // 3. Dibujamos la parte trasera de la carpeta
    canvas.save();
    canvas.translate(folderCenter.dx, folderCenter.dy + folderH * 0.5);
    canvas.scale(folderIn * (1.0 + squash), folderIn * (1.0 - squash * 0.8));
    canvas.translate(0, -folderH * 0.5);
    _drawFolderBack(canvas, folderW, folderH);
    canvas.restore();

    // 4. Dibujamos el cangrejo (por delante cuando camina/sube, recortado al entrar)
    if (crabVisible) {
      if (jumpT < 0.52) {
        // Sombra del cangrejo en el piso
        final crabShadowFactor = (1.0 - math.sin(jumpT * math.pi) * 0.45).clamp(0.3, 1.0);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(crabX, groundY + 3),
            width: 34 * crabShadowFactor,
            height: 7 * crabShadowFactor,
          ),
          Paint()..color = Colors.black.withValues(alpha: 0.35 * crabShadowFactor),
        );
      }

      canvas.save();
      if (jumpT > 0.58) {
        // Recorte para que el cangrejo entre limpiamente dentro del bolsillo de la carpeta
        canvas.clipRect(
          Rect.fromLTWH(0, 0, size.width, groundY - 10),
        );
      }
      canvas.translate(crabX, crabY);
      canvas.rotate(crabTilt);
      canvas.scale(crabScale);
      _drawCrab(canvas, legPhase: legPhase, waving: jumpT > 0.1 && jumpT < 0.8);
      canvas.restore();
    }

    // 5. Dibujamos la tapa delantera de la carpeta (cubre al cangrejo al entrar)
    canvas.save();
    canvas.translate(folderCenter.dx, folderCenter.dy + folderH * 0.5);
    canvas.scale(folderIn * (1.0 + squash), folderIn * (1.0 - squash * 0.8));
    canvas.translate(0, -folderH * 0.5);
    _drawFolderFront(canvas, folderW, folderH, flapOpen);
    canvas.restore();

    // 6. Destellos cobre al cerrarse la carpeta
    final burstT = _seg(0.75, 0.94);
    if (burstT > 0 && burstT < 1) {
      _drawSparkles(canvas, Offset(centerX, groundY - folderH * 0.72), burstT);
    }
  }

  void _drawFolderBack(Canvas canvas, double w, double h) {
    final backRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w / 2, -h / 2 + 10, w, h - 10),
      const Radius.circular(14),
    );

    final tabPath = Path()
      ..moveTo(-w / 2, -h / 2 + 22)
      ..lineTo(-w / 2, -h / 2 + 8)
      ..quadraticBezierTo(-w / 2, -h / 2, -w / 2 + 10, -h / 2)
      ..lineTo(-w / 2 + 36, -h / 2)
      ..quadraticBezierTo(-w / 2 + 44, -h / 2, -w / 2 + 48, -h / 2 + 6)
      ..lineTo(-w / 2 + 54, -h / 2 + 14)
      ..lineTo(-w / 2, -h / 2 + 22)
      ..close();

    final backPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFD97706), Color(0xFFB45309)],
      ).createShader(Rect.fromLTWH(-w / 2, -h / 2, w, h));

    canvas.drawPath(tabPath, backPaint);
    canvas.drawRRect(backRect, backPaint);

    // Interior oscuro cálido de la carpeta
    final innerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w / 2 + 6, -h / 2 + 16, w - 12, h - 22),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      innerRect,
      Paint()..color = const Color(0xFF3F1D0B),
    );
  }

  void _drawFolderFront(Canvas canvas, double w, double h, double flapOpen) {
    // La tapa gira levemente desde el borde inferior simulando apertura 3D.
    final frontHeight = h * (0.76 - flapOpen * 0.22);
    final skewOffset = flapOpen * 10.0;
    final bottomY = h / 2;
    final topY = bottomY - frontHeight;

    final path = Path()
      ..moveTo(-w / 2 - skewOffset + 12, topY)
      ..lineTo(w / 2 + skewOffset - 12, topY)
      ..quadraticBezierTo(w / 2 + skewOffset, topY, w / 2 + skewOffset - 1, topY + 12)
      ..lineTo(w / 2, bottomY - 12)
      ..quadraticBezierTo(w / 2, bottomY, w / 2 - 12, bottomY)
      ..lineTo(-w / 2 + 12, bottomY)
      ..quadraticBezierTo(-w / 2, bottomY, -w / 2, bottomY - 12)
      ..lineTo(-w / 2 - skewOffset + 1, topY + 12)
      ..quadraticBezierTo(-w / 2 - skewOffset, topY, -w / 2 - skewOffset + 12, topY)
      ..close();

    final frontPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFBBF24), Color(0xFFF59E0B), Color(0xFFD97706)],
      ).createShader(Rect.fromLTWH(-w / 2, topY, w, frontHeight));

    canvas.drawPath(path, frontPaint);

    // Brillo superior sutil en el borde de la solapa
    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(-w / 2 - skewOffset + 14, topY + 2),
      Offset(w / 2 + skewOffset - 14, topY + 2),
      highlightPaint,
    );

    // Sello geométrico cobre en el centro de la carpeta
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, topY + frontHeight * 0.56), width: 28, height: 18),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()..color = AppPalette.rustDeep.withValues(alpha: 0.30),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..color = const Color(0xFF7C2D12).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _drawCrab(Canvas canvas, {required double legPhase, required bool waving}) {
    final bodyPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.2, -0.35),
        radius: 1.0,
        colors: [AppPalette.rustBright, AppPalette.rustPrimary, AppPalette.rustDeep],
      ).createShader(const Rect.fromLTWH(-26, -18, 52, 34));

    final limbPaint = Paint()
      ..color = AppPalette.rustPrimary
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Patas articuladas (3 pares laterales)
    for (final side in const [-1.0, 1.0]) {
      for (var i = 0; i < 3; i++) {
        final offset = (i - 1) * 5.0;
        final swing = math.sin(legPhase + i * 1.4 + (side > 0 ? math.pi : 0)) * 3.5;
        final legPath = Path()
          ..moveTo(side * 15, 2 + i * 2.0)
          ..quadraticBezierTo(
            side * (24 + i * 2.5),
            4 + offset + swing * 0.4,
            side * (26 + i * 3.0),
            15 + swing,
          );
        canvas.drawPath(legPath, limbPaint);
      }
    }

    // Tenazas animadas
    for (final side in const [-1.0, 1.0]) {
      final clawLift = waving ? -6.5 : math.sin(legPhase * 0.7) * 2.0;
      canvas.save();
      canvas.translate(side * 18, -2 + clawLift * 0.4);
      canvas.rotate(side * (waving ? -0.55 : -0.22));
      canvas.drawLine(Offset.zero, Offset(side * 8, -10), limbPaint);

      final clawCenter = Offset(side * 11, -14);
      canvas.drawArc(
        Rect.fromCenter(center: clawCenter, width: 15, height: 15),
        side > 0 ? 0.55 : math.pi - 0.55 - 4.7,
        4.7,
        true,
        bodyPaint,
      );
      canvas.restore();
    }

    // Caparazón ovalado cálido
    final shellRect = Rect.fromCenter(center: Offset.zero, width: 42, height: 28);
    canvas.drawOval(shellRect, bodyPaint);

    // Púas sutiles en la parte superior del caparazón
    final spikePaint = Paint()..color = AppPalette.rustPrimary;
    for (final dx in const [-11.0, 0.0, 11.0]) {
      final spike = Path()
        ..moveTo(dx - 4, -12)
        ..lineTo(dx, -17)
        ..lineTo(dx + 4, -12)
        ..close();
      canvas.drawPath(spike, spikePaint);
    }

    // Brillo suave superior
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(-6, -6), width: 16, height: 6),
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );

    // Ojos expresivos (con parpadeo rápido antes del salto)
    final blink = progress > 0.36 && progress < 0.41;
    final whitePaint = Paint()..color = Colors.white;
    final pupilPaint = Paint()..color = const Color(0xFF0F172A);
    for (final dx in const [-7.5, 7.5]) {
      if (blink) {
        canvas.drawLine(
          Offset(dx - 3.5, -4),
          Offset(dx + 3.5, -4),
          Paint()
            ..color = const Color(0xFF0F172A)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      } else {
        canvas.drawCircle(Offset(dx, -4), 4.6, whitePaint);
        canvas.drawCircle(Offset(dx + 1.0, -4), 2.3, pupilPaint);
        canvas.drawCircle(Offset(dx + 0.1, -5.1), 0.9, whitePaint);
      }
    }

    // Sonrisa amigable
    canvas.drawArc(
      Rect.fromCenter(center: const Offset(0, 2), width: 12, height: 8),
      0.2,
      math.pi - 0.4,
      false,
      Paint()
        ..color = const Color(0xFF431407)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  void _drawSparkles(Canvas canvas, Offset center, double t) {
    final opacity = (1.0 - t).clamp(0.0, 1.0);
    final paint = Paint()
      ..color = AppPalette.rustBright.withValues(alpha: opacity * 0.9)
      ..strokeCap = StrokeCap.round;

    const rays = 6;
    for (var i = 0; i < rays; i++) {
      final angle = -math.pi * 0.9 + (math.pi * 0.8 * i / (rays - 1));
      final dist = 24.0 + t * 44.0;
      final pt = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      final r = (1.0 - t * 0.5) * 3.8;
      canvas.drawCircle(pt, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CrabFolderPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
