/// Animación inicial de bienvenida de RArchiver (CustomPainter puro en Flutter).
///
/// Muestra un pequeño cangrejo color cobre caminando por delante de una carpeta
/// abierta, agachándose con anticipación, saltando en un arco amplio sobre el
/// borde superior para entrar en su interior y cerrando la carpeta con un rebote
/// y chispas brillantes. Incluye una pausa limpia para leer el título antes de
/// revelar la aplicación y puede omitirse en cualquier momento tocando la pantalla.
/// No usa `Tooltip` para poder montarse dentro de `MaterialApp.router.builder`.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';
import 'package:rarchiver/widgets/crab_painter_shared.dart';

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
      duration: const Duration(milliseconds: 3050),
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
            // Pausa limpia entre 0.80 y 0.90 para leer título y subtítulo sin transparencia.
            final overlayOpacity =
                1.0 - Curves.easeInOut.transform(_segment(t, 0.90, 1.0));
            final titleProgress =
                Curves.easeOutCubic.transform(_segment(t, 0.69, 0.81));

            return Opacity(
              opacity: overlayOpacity.clamp(0.0, 1.0),
              child: ColoredBox(
                color: AppPalette.darkBg,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Halo radial amplio con caída suave para evitar bandas u óvalo estrecho.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.08),
                          radius: 0.98,
                          stops: const [0.0, 0.34, 0.68, 1.0],
                          colors: [
                            AppPalette.rustPrimary.withValues(alpha: 0.20),
                            AppPalette.rustDeep.withValues(alpha: 0.11),
                            AppPalette.rustDeep.withValues(alpha: 0.03),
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
                            width: 300,
                            height: 210,
                            child: CustomPaint(
                              painter: _CrabFolderPainter(progress: t),
                            ),
                          ),
                          const SizedBox(height: 10),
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
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    'Gestor de archivos eficiente',
                                    style: TextStyle(
                                      color: AppPalette.rustBright,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.25,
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
                      bottom: 30,
                      child: Opacity(
                        opacity: (0.68 * (1 - _segment(t, 0.78, 0.90)))
                            .clamp(0.0, 1.0),
                        child: const Text(
                          'Toca para omitir',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.2,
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
    final centerX = size.width * 0.57;
    final groundY = size.height * 0.80;

    // 1. Entrada, apertura y cierre con rebote de la carpeta
    final folderIn = Curves.easeOutBack.transform(_seg(0.0, 0.16));
    final openAmt = Curves.easeOutCubic.transform(_seg(0.10, 0.25));
    final closeAmt = Curves.easeInOutCubic.transform(_seg(0.67, 0.77));
    final flapOpen = (openAmt * (1.0 - closeAmt)).clamp(0.0, 1.0);

    // Rebote + squash al cerrarse con el cangrejo dentro
    final snapT = _seg(0.73, 0.84);
    final squash = math.sin(snapT * math.pi) * 0.10;
    final folderHop = -math.sin(_seg(0.73, 0.82) * math.pi) * 9.0;

    // Ligero desplazamiento final para centrar visualmente la carpeta tras desaparecer el cangrejo
    final recenterT = Curves.easeInOutCubic.transform(_seg(0.68, 0.82));
    final drawCenterX = centerX + (size.width * 0.50 - centerX) * recenterT;

    const folderW = 114.0;
    const folderH = 82.0;
    final folderCenter = Offset(drawCenterX, groundY - folderH * 0.48 + folderHop);

    // Sombra suave bajo la carpeta
    final hopShadowFactor = (1.0 + folderHop * 0.025).clamp(0.75, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(drawCenterX, groundY + 4),
        width: folderW * (0.94 + squash) * folderIn * hopShadowFactor,
        height: 14 * hopShadowFactor,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.42 * folderIn),
    );

    // 2. Cinemática del cangrejo: camina despejado, se agacha, salta alto y entra
    final walkT = Curves.easeOutQuad.transform(_seg(0.06, 0.40));
    final crouchT = _seg(0.40, 0.48);
    final jumpT = _seg(0.48, 0.71);
    final tuckT = Curves.easeIn.transform(_seg(0.65, 0.74));

    const startWalkX = 30.0;
    const readyX = 80.0; // Margen limpio a la izquierda del borde de la carpeta (114.0)

    double crabX = startWalkX + (readyX - startWalkX) * walkT;
    double crabY = groundY - 17;
    double crabScaleX = 0.96;
    double crabScaleY = 0.96;
    double crabTilt = 0.0;
    double lookX = 1.0;
    double lookY = 0.0;
    final legPhase = walkT * 20.0;

    if (progress >= 0.06 && progress < 0.40) {
      crabY += math.sin(legPhase * 1.4).abs() * -3.8;
      crabTilt = math.sin(legPhase) * 0.065;
      lookY = -0.3 * _seg(0.24, 0.40);
    }

    // Fase de anticipación (agache con los pies apoyados en el suelo)
    if (crouchT > 0 && jumpT == 0) {
      final squat = math.sin(crouchT * math.pi * 0.65);
      crabScaleX = 0.96 + squat * 0.16;
      crabScaleY = 0.96 - squat * 0.22;
      crabY = groundY - 17 * crabScaleY;
      crabTilt = -squat * 0.08;
      lookX = 1.3;
      lookY = -1.2;
    }

    // Salto parabólico alto por encima del borde de la carpeta
    if (jumpT > 0) {
      final endX = centerX;
      crabX = readyX + (endX - readyX) * jumpT;
      final arc = math.sin(jumpT * math.pi) * 86.0;
      crabY = (groundY - 17) - arc + (jumpT * 10.0);

      // Estiramiento al despegar, recogida suave al caer dentro
      final stretch = math.sin(_seg(0.48, 0.58) * math.pi) * 0.12;
      final shrink = 1.0 - (0.34 * tuckT);
      crabScaleX = (0.96 - stretch * 0.5) * shrink;
      crabScaleY = (0.96 + stretch) * shrink;
      crabTilt = (0.48 - jumpT) * -0.52;
      lookX = 1.1;
      lookY = jumpT < 0.48 ? -0.9 : 0.9;
    }

    final crabVisible = progress >= 0.05 && progress < 0.74;
    // Hasta la mitad del salto se dibuja POR DELANTE de la carpeta; al caer pasa dentro.
    final crabInFront = jumpT < 0.50;

    // 3. Parte trasera de la carpeta
    canvas.save();
    canvas.translate(folderCenter.dx, folderCenter.dy + folderH * 0.5);
    canvas.scale(folderIn * (1.0 + squash), folderIn * (1.0 - squash * 0.8));
    canvas.translate(0, -folderH * 0.5);
    _drawFolderBack(canvas, folderW, folderH);
    canvas.restore();

    // 4. Cangrejo cuando ya desciende hacia el bolsillo interior
    if (crabVisible && !crabInFront) {
      _drawCrabAt(
        canvas,
        crabX: crabX,
        crabY: crabY,
        groundY: groundY,
        scaleX: crabScaleX,
        scaleY: crabScaleY,
        tilt: crabTilt,
        legPhase: legPhase,
        waving: jumpT > 0.12 && jumpT < 0.78,
        crouching: false,
        lookX: lookX,
        lookY: lookY,
        clipToPocket: true,
        pocketLeft: drawCenterX - folderW / 2 + 4,
        pocketRight: drawCenterX + folderW / 2 - 4,
        tightHorizontalClip: jumpT >= 0.70,
      );
    }

    // 5. Tapa delantera de la carpeta
    canvas.save();
    canvas.translate(folderCenter.dx, folderCenter.dy + folderH * 0.5);
    canvas.scale(folderIn * (1.0 + squash), folderIn * (1.0 - squash * 0.8));
    canvas.translate(0, -folderH * 0.5);
    _drawFolderFront(canvas, folderW, folderH, flapOpen);
    canvas.restore();

    // 6. Cangrejo POR DELANTE mientras camina, se agacha y despega (sin recortarse)
    if (crabVisible && crabInFront) {
      final shadowScale = (1.0 - math.sin(jumpT * math.pi) * 0.48).clamp(0.32, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(crabX, groundY + 3),
          width: 36 * shadowScale * crabScaleX,
          height: 7.5 * shadowScale,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.36 * shadowScale),
      );

      _drawCrabAt(
        canvas,
        crabX: crabX,
        crabY: crabY,
        groundY: groundY,
        scaleX: crabScaleX,
        scaleY: crabScaleY,
        tilt: crabTilt,
        legPhase: legPhase,
        waving: jumpT > 0.08,
        crouching: crouchT > 0 && jumpT == 0,
        lookX: lookX,
        lookY: lookY,
        clipToPocket: false,
        pocketLeft: 0,
        pocketRight: size.width,
        tightHorizontalClip: false,
      );
    }

    // 7. Nubecita de polvo al despegar
    final puffT = _seg(0.47, 0.62);
    if (puffT > 0 && puffT < 1) {
      drawCrabDustPuff(canvas, Offset(readyX - 6, groundY + 1), puffT);
    }

    // 8. Chispas de 4 puntas de alto contraste al cerrarse la carpeta
    final burstT = _seg(0.72, 0.90);
    if (burstT > 0 && burstT < 1) {
      drawCrabSparkleBurst(
        canvas,
        Offset(drawCenterX, groundY - folderH * 0.74 + folderHop),
        burstT,
      );
    }
  }

  void _drawCrabAt(
    Canvas canvas, {
    required double crabX,
    required double crabY,
    required double groundY,
    required double scaleX,
    required double scaleY,
    required double tilt,
    required double legPhase,
    required bool waving,
    required bool crouching,
    required double lookX,
    required double lookY,
    required bool clipToPocket,
    required double pocketLeft,
    required double pocketRight,
    required bool tightHorizontalClip,
  }) {
    canvas.save();
    if (clipToPocket) {
      canvas.clipRect(
        Rect.fromLTRB(
          tightHorizontalClip ? pocketLeft : 0,
          0,
          tightHorizontalClip ? pocketRight : 1000,
          groundY - 8,
        ),
      );
    }
    canvas.translate(crabX, crabY);
    canvas.rotate(tilt);
    canvas.scale(scaleX, scaleY);
    drawRArchiverCrab(
      canvas,
      legPhase: legPhase,
      waving: waving,
      crouching: crouching,
      lookX: lookX,
      lookY: lookY,
      blink: progress > 0.33 && progress < 0.37,
    );
    canvas.restore();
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
      Paint()..color = const Color(0xFF3A1809),
    );
  }

  void _drawFolderFront(Canvas canvas, double w, double h, double flapOpen) {
    // La tapa gira levemente desde el borde inferior simulando apertura 3D.
    final frontHeight = h * (0.76 - flapOpen * 0.23);
    final skewOffset = flapOpen * 11.0;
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
        colors: [Color(0xFFFCD34D), Color(0xFFF59E0B), Color(0xFFD97706)],
      ).createShader(Rect.fromLTWH(-w / 2, topY, w, frontHeight));

    canvas.drawPath(path, frontPaint);

    // Brillo superior sutil en el borde de la solapa
    canvas.drawLine(
      Offset(-w / 2 - skewOffset + 14, topY + 2),
      Offset(w / 2 + skewOffset - 14, topY + 2),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.34)
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );

    // Sello geométrico cobre en el centro de la carpeta
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, topY + frontHeight * 0.56), width: 30, height: 18),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()..color = AppPalette.rustDeep.withValues(alpha: 0.28),
    );
    canvas.drawRRect(
      badgeRect,
      Paint()
        ..color = const Color(0xFF7C2D12).withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _CrabFolderPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
