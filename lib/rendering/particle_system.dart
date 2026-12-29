import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';

/// A transient burst emitted when the player taps chores, Milo, laptop, or stove.
class TapBurst {
  TapBurst({
    required this.origin,
    required this.spawnTime,
    this.isHeart = false,
    this.color = CozyPalette.goldStar,
  });

  final Offset origin;
  final double spawnTime;
  final bool isHeart;
  final Color color;

  static const double lifetime = 0.85;

  bool isAlive(double now) => (now - spawnTime) < lifetime;
}

/// Pure procedural particle helpers (steam wisps, soap bubbles, hearts,
/// golden sparkles, and sunlit dust motes) driven cleanly by [timeSeconds].
abstract final class ParticleSystem {
  static void paintSteam(
    Canvas canvas,
    Offset base,
    double scale,
    double timeSeconds, {
    int count = 3,
  }) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0 * scale;

    for (var i = 0; i < count; i++) {
      final phase = ((timeSeconds * 0.55) + i / count) % 1.0;
      final fade = math.sin(phase * math.pi).clamp(0.0, 1.0);
      final xOff = (i - (count - 1) * 0.5) * 6.5 * scale +
          math.sin(phase * math.pi * 2.0 + i * 1.4) * 3.5 * scale;
      final yBase = base.dy - phase * 26.0 * scale;

      final path = Path()
        ..moveTo(base.dx + xOff, yBase)
        ..quadraticBezierTo(
          base.dx + xOff - 4.0 * scale,
          yBase - 6.0 * scale,
          base.dx + xOff + 2.5 * scale,
          yBase - 12.0 * scale,
        );

      paint.color = Colors.white.withValues(alpha: fade * 0.72);
      canvas.drawPath(path, paint);
    }
  }

  static void paintSoapBubbles(
    Canvas canvas,
    Offset base,
    double scale,
    double timeSeconds, {
    int count = 4,
  }) {
    final fill = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 * scale;

    for (var i = 0; i < count; i++) {
      final phase = ((timeSeconds * 0.42) + i * 0.27) % 1.0;
      final fade = math.sin(phase * math.pi).clamp(0.0, 1.0);
      final radius = (2.4 + (i % 3) * 1.2) * scale * (0.7 + phase * 0.3);
      final x = base.dx +
          (i - 1.5) * 6.0 * scale +
          math.sin(timeSeconds * 2.2 + i * 1.7) * 3.0 * scale;
      final y = base.dy - phase * 24.0 * scale;

      fill.color = const Color(0xFFD9F3FA).withValues(alpha: fade * 0.65);
      stroke.color = Colors.white.withValues(alpha: fade * 0.9);
      canvas.drawCircle(Offset(x, y), radius, fill);
      canvas.drawCircle(Offset(x, y), radius, stroke);
      // Tiny highlight speck
      canvas.drawCircle(
        Offset(x - radius * 0.32, y - radius * 0.32),
        radius * 0.26,
        Paint()..color = Colors.white.withValues(alpha: fade * 0.92),
      );
    }
  }

  static void paintHeart(
    Canvas canvas,
    Offset center,
    double size,
    Color color,
  ) {
    final path = Path();
    final s = size;
    path.moveTo(center.dx, center.dy + s * 0.45);
    path.cubicTo(
      center.dx - s * 0.72,
      center.dy - s * 0.05,
      center.dx - s * 0.52,
      center.dy - s * 0.65,
      center.dx,
      center.dy - s * 0.22,
    );
    path.cubicTo(
      center.dx + s * 0.52,
      center.dy - s * 0.65,
      center.dx + s * 0.72,
      center.dy - s * 0.05,
      center.dx,
      center.dy + s * 0.45,
    );
    canvas.drawPath(path, Paint()..color = color);
  }

  static void paintSparkle(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + radius * 0.18,
        center.dy - radius * 0.18,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + radius * 0.18,
        center.dy + radius * 0.18,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.18,
        center.dy + radius * 0.18,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - radius * 0.18,
        center.dy - radius * 0.18,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  static void paintChoreSparkles(
    Canvas canvas,
    Offset center,
    double scale,
    double timeSeconds,
  ) {
    for (var i = 0; i < 3; i++) {
      final pulse = (math.sin(timeSeconds * 3.4 + i * 2.1) + 1.0) * 0.5;
      final angle = i * (math.pi * 2 / 3) + timeSeconds * 0.7;
      final r = (12.0 + pulse * 3.0) * scale;
      final p = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r * 0.65,
      );
      paintSparkle(
        canvas,
        p,
        (2.4 + pulse * 2.8) * scale,
        CozyPalette.goldStar.withValues(alpha: 0.45 + pulse * 0.5),
      );
    }
  }

  static void paintAmbientMotes(
    Canvas canvas,
    Rect bounds,
    double timeSeconds,
    double intensity,
  ) {
    if (intensity <= 0.02) return;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 10; i++) {
      final seed = i * 1.93;
      final u = (seed * 0.37 + timeSeconds * 0.014) % 1.0;
      final v = (seed * 0.61 + math.sin(timeSeconds * 0.35 + seed) * 0.04) % 1.0;
      final twinkle = (math.sin(timeSeconds * 1.8 + seed * 3.0) + 1.0) * 0.5;
      final pos = Offset(
        bounds.left + bounds.width * (0.12 + u * 0.76),
        bounds.top + bounds.height * (0.14 + v * 0.70),
      );
      paint.color =
          CozyPalette.capizGlow.withValues(alpha: intensity * (0.15 + twinkle * 0.35));
      canvas.drawCircle(pos, 1.5 + twinkle * 1.6, paint);
    }
  }

  static void paintTapBursts(
    Canvas canvas,
    List<TapBurst> bursts,
    double timeSeconds,
  ) {
    for (final burst in bursts) {
      final t = ((timeSeconds - burst.spawnTime) / TapBurst.lifetime)
          .clamp(0.0, 1.0);
      final alpha = (1.0 - t).clamp(0.0, 1.0);
      for (var i = 0; i < 5; i++) {
        final angle = -math.pi * 0.5 + (i - 2) * 0.48;
        final dist = 8.0 + t * 28.0 + (i.isEven ? 6.0 : 0.0);
        final p = Offset(
          burst.origin.dx + math.cos(angle) * dist,
          burst.origin.dy + math.sin(angle) * dist - t * 10.0,
        );
        if (burst.isHeart) {
          paintHeart(
            canvas,
            p,
            6.5 * (1.0 - t * 0.28),
            CozyPalette.roseHeart.withValues(alpha: alpha),
          );
        } else {
          paintSparkle(
            canvas,
            p,
            5.5 * (1.0 - t * 0.25),
            burst.color.withValues(alpha: alpha),
          );
        }
      }
    }
  }
}
