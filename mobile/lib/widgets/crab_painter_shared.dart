/// Primitivas compartidas de dibujo del cangrejo color cobre de RArchiver.
///
/// Centraliza la silueta, patas articuladas, tenazas, ojos expresivos y chispas
/// para que todas las animaciones (inicio, escaneo con lupa y compresión con
/// archivo de cierre) mantengan exactamente el mismo estilo visual sin duplicar
/// código de `CustomPainter`.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rarchiver/core/theme/app_theme.dart';

/// Interpola linealmente `t` en el tramo `[start, end]` devolviendo `0.0..1.0`.
double crabSegment(double t, double start, double end) {
  if (t <= start) return 0.0;
  if (t >= end) return 1.0;
  return (t - start) / (end - start);
}

/// Dibuja la mascota cangrejo de RArchiver centrada en el origen actual del canvas.
///
/// Permite controlar de forma independiente el levantamiento y rotación de cada
/// tenaza para que el personaje pueda saludar, sostener una lupa o tirar del
/// cierre de un archivo comprimido.
void drawRArchiverCrab(
  Canvas canvas, {
  required double legPhase,
  bool waving = false,
  bool crouching = false,
  required double lookX,
  required double lookY,
  required bool blink,
  double? leftClawLift,
  double? rightClawLift,
  double? leftClawAngle,
  double? rightClawAngle,
  bool drawLeftClawTip = true,
  bool drawRightClawTip = true,
  double smileHeight = 8.0,
}) {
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
      final swing = crouching
          ? 0.0
          : math.sin(legPhase + i * 1.4 + (side > 0 ? math.pi : 0)) * 3.5;
      final legPath = Path()
        ..moveTo(side * 15, 2 + i * 2.0)
        ..quadraticBezierTo(
          side * (23 + i * 2.2),
          4 + offset + swing * 0.4,
          side * (25 + i * 2.6),
          15 + swing,
        );
      canvas.drawPath(legPath, limbPaint);
    }
  }

  // Tenazas animadas
  for (final side in const [-1.0, 1.0]) {
    final defaultLift = waving
        ? -7.5
        : crouching
            ? -2.5
            : math.sin(legPhase * 0.7) * 2.0;
    final clawLift = side < 0
        ? (leftClawLift ?? defaultLift)
        : (rightClawLift ?? defaultLift);
    final clawAngle = side < 0
        ? (leftClawAngle ?? (waving ? -0.60 : -0.22))
        : (rightClawAngle ?? (waving ? -0.60 : -0.22));
    final showTip = side < 0 ? drawLeftClawTip : drawRightClawTip;

    canvas.save();
    canvas.translate(side * 18, -2 + clawLift * 0.4);
    canvas.rotate(side * clawAngle);
    canvas.drawLine(Offset.zero, Offset(side * 8, -10), limbPaint);

    if (showTip) {
      final clawCenter = Offset(side * 11, -14);
      canvas.drawArc(
        Rect.fromCenter(center: clawCenter, width: 15, height: 15),
        side > 0 ? 0.55 : math.pi - 0.55 - 4.7,
        4.7,
        true,
        bodyPaint,
      );
    }
    canvas.restore();
  }

  // Caparazón ovalado cálido
  canvas.drawOval(
    Rect.fromCenter(center: Offset.zero, width: 42, height: 28),
    bodyPaint,
  );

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
    Paint()..color = Colors.white.withValues(alpha: 0.24),
  );

  // Ojos expresivos que siguen la dirección indicada (con parpadeo opcional)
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
      canvas.drawCircle(Offset(dx + lookX, -4 + lookY), 2.3, pupilPaint);
      canvas.drawCircle(Offset(dx + lookX - 0.8, -5.0 + lookY), 0.9, whitePaint);
    }
  }

  // Sonrisa amigable
  canvas.drawArc(
    Rect.fromCenter(center: const Offset(0, 2), width: 12, height: smileHeight),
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

/// Dibuja una estrella de 4 puntas para destellos y celebraciones.
void drawCrabSparkleStar(Canvas canvas, Offset center, double r, Paint paint) {
  final inner = r * 0.28;
  final path = Path()
    ..moveTo(center.dx, center.dy - r)
    ..lineTo(center.dx + inner, center.dy - inner)
    ..lineTo(center.dx + r, center.dy)
    ..lineTo(center.dx + inner, center.dy + inner)
    ..lineTo(center.dx, center.dy + r)
    ..lineTo(center.dx - inner, center.dy + inner)
    ..lineTo(center.dx - r, center.dy)
    ..lineTo(center.dx - inner, center.dy - inner)
    ..close();
  canvas.drawPath(path, paint);
}

/// Dibuja una nubecita suave de polvo cálido para saltos e impactos.
void drawCrabDustPuff(Canvas canvas, Offset origin, double t, {double direction = -1.0}) {
  final eased = Curves.easeOut.transform(t);
  final opacity = (1.0 - t) * 0.45;
  final paint = Paint()..color = const Color(0xFFFDE68A).withValues(alpha: opacity);

  for (var i = 0; i < 4; i++) {
    final spread = direction * (8.0 + i * 6.0);
    final cx = origin.dx + spread * eased;
    final cy = origin.dy - (i.isEven ? 6.0 : 12.0) * eased;
    final radius = (4.5 - i * 0.5) * (0.6 + eased * 0.8);
    canvas.drawCircle(Offset(cx, cy), radius, paint);
  }
}

/// Dibuja una ráfaga de estrellas brillantes alrededor de `center`.
void drawCrabSparkleBurst(Canvas canvas, Offset center, double t, {double scale = 1.0}) {
  final eased = Curves.easeOutCubic.transform(t);
  final opacity = (1.0 - Curves.easeIn.transform(t)).clamp(0.0, 1.0);

  const specs = [
    (angle: -2.65, dist: 62.0, size: 7.5, color: Color(0xFFFFF7ED)),
    (angle: -2.18, dist: 78.0, size: 9.0, color: Color(0xFFFDE68A)),
    (angle: -1.72, dist: 66.0, size: 6.2, color: Color(0xFFFFEDD5)),
    (angle: -1.32, dist: 82.0, size: 9.5, color: Color(0xFFFDE68A)),
    (angle: -0.92, dist: 68.0, size: 7.0, color: Color(0xFFFFF7ED)),
    (angle: -0.46, dist: 58.0, size: 6.0, color: AppPalette.rustBright),
  ];

  for (final spec in specs) {
    final dist = (20.0 + spec.dist * eased) * scale;
    final pt = Offset(
      center.dx + math.cos(spec.angle) * dist,
      center.dy + math.sin(spec.angle) * dist,
    );
    final r = spec.size * (0.85 - t * 0.35) * scale;
    drawCrabSparkleStar(
      canvas,
      pt,
      r,
      Paint()..color = spec.color.withValues(alpha: opacity),
    );
  }
}
