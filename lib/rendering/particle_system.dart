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

/// Transient cream dust puffs emitted when placing or moving furniture.
class DustPuff {
  DustPuff({
    required this.gridX,
    required this.gridY,
    required this.spawnTime,
    this.seed = 0,
  });

  final double gridX;
  final double gridY;
  final double spawnTime;
  final int seed;

  static const double lifetime = 0.65;

  bool isAlive(double now) => (now - spawnTime) < lifetime;
}

/// Transient golden sparkle trail flying from Robo-Walis toward a cleaned tile.
class SparkleTrail {
  SparkleTrail({
    required this.fromGridX,
    required this.fromGridY,
    required this.toGridX,
    required this.toGridY,
    required this.spawnTime,
  });

  final double fromGridX;
  final double fromGridY;
  final double toGridX;
  final double toGridY;
  final double spawnTime;

  static const double lifetime = 0.90;

  bool isAlive(double now) => (now - spawnTime) < lifetime;
}

/// Pure procedural particle helpers (steam wisps, soap bubbles, hearts,
/// golden sparkles, edge-faded dust motes, drifting clouds, dusk fireflies,
/// tropical rainstorms, dust puffs, and Robo-Walis trails) driven by [timeSeconds].
abstract final class ParticleSystem {
  static double _smoothEdge(double v, double pad) {
    final lo = (v / pad).clamp(0.0, 1.0);
    final hi = ((1.0 - v) / pad).clamp(0.0, 1.0);
    final sLo = lo * lo * (3.0 - 2.0 * lo);
    final sHi = hi * hi * (3.0 - 2.0 * hi);
    return sLo * sHi;
  }

  /// Crisp vector water droplet icon (eliminates emoji tofu glyphs!).
  static void paintWaterDropletIcon(
    Canvas canvas,
    Offset center,
    double size, {
    Color color = CozyPalette.skyBlue,
    double alpha = 1.0,
  }) {
    final r = size * 0.5;
    final path = Path()
      ..moveTo(center.dx, center.dy - r * 1.18)
      ..cubicTo(
        center.dx + r * 0.72,
        center.dy - r * 0.12,
        center.dx + r * 0.96,
        center.dy + r * 0.42,
        center.dx,
        center.dy + r * 1.05,
      )
      ..cubicTo(
        center.dx - r * 0.96,
        center.dy + r * 0.42,
        center.dx - r * 0.72,
        center.dy - r * 0.12,
        center.dx,
        center.dy - r * 1.18,
      )
      ..close();

    final rect = path.getBounds();
    final topCol = Color.lerp(color, Colors.white, 0.34)!.withValues(alpha: alpha);
    final botCol = Color.lerp(color, const Color(0xFF4F9CC4), 0.42)!.withValues(alpha: alpha);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topCol, botCol],
        ).createShader(rect),
    );
    canvas.drawPath(
      path,
      CozyPalette.outlinePaint(strokeWidth: (size * 0.085).clamp(0.7, 1.5), alpha: 0.55 * alpha),
    );
    // Crisp curved specular glint
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(center.dx - r * 0.18, center.dy + r * 0.24),
        width: r * 0.85,
        height: r * 0.82,
      ),
      math.pi * 0.72,
      math.pi * 0.48,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = (size * 0.11).clamp(0.8, 1.8),
    );
  }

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
          (i - (count - 1) * 0.5) * 5.6 * scale +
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
    double timeSeconds, {
    double alphaMultiplier = 1.0,
  }) {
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
        CozyPalette.goldStar.withValues(
          alpha: (0.45 + pulse * 0.5) * alphaMultiplier.clamp(0.0, 1.0),
        ),
      );
    }
  }

  /// Edge-faded sunlit dust motes drifting softly inside the sunbeam/room.
  static void paintAmbientMotes(
    Canvas canvas,
    Rect bounds,
    double timeSeconds,
    double intensity, {
    Color tint = CozyPalette.capizGlow,
  }) {
    if (intensity <= 0.02 || bounds.isEmpty) return;
    final paint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < 12; i++) {
      final seed = i * 1.93 + 0.4;
      final u = (seed * 0.37 + timeSeconds * (0.012 + (i % 3) * 0.004)) % 1.0;
      final v = (seed * 0.61 + math.sin(timeSeconds * 0.35 + seed) * 0.045 + 1.0) % 1.0;
      final edgeFade = _smoothEdge(u, 0.16) * _smoothEdge(v, 0.16);
      final twinkle = (math.sin(timeSeconds * 1.8 + seed * 3.0) + 1.0) * 0.5;
      final alpha = (intensity * edgeFade * (0.14 + twinkle * 0.36)).clamp(0.0, 0.85);
      if (alpha <= 0.01) continue;
      final pos = Offset(
        bounds.left + bounds.width * (0.08 + u * 0.84),
        bounds.top + bounds.height * (0.10 + v * 0.80),
      );
      paint.color = tint.withValues(alpha: alpha);
      canvas.drawCircle(pos, 1.35 + twinkle * 1.45, paint);
    }
  }

  /// Dusk fireflies drifting on organic Lissajous curves with pulsing warm glow.
  static void paintFireflies(
    Canvas canvas,
    Rect bounds,
    double timeSeconds,
    double intensity,
  ) {
    if (intensity <= 0.02 || bounds.isEmpty) return;
    for (var i = 0; i < 8; i++) {
      final seed = i * 2.41 + 0.7;
      final baseX = 0.16 + ((i * 0.37) % 0.68);
      final baseY = 0.22 + ((i * 0.53) % 0.56);
      final fx = baseX +
          math.sin(timeSeconds * (0.42 + (i % 3) * 0.11) + seed) * 0.10 +
          math.sin(timeSeconds * 0.19 + seed * 1.8) * 0.04;
      final fy = baseY +
          math.sin(timeSeconds * (0.58 + (i % 2) * 0.15) + seed * 1.3) * 0.08;
      final pulse = math.pow((math.sin(timeSeconds * (1.7 + (i % 3) * 0.45) + seed * 2.3) + 1.0) * 0.5, 1.5).toDouble();
      final pos = Offset(
        bounds.left + bounds.width * fx.clamp(0.06, 0.94),
        bounds.top + bounds.height * fy.clamp(0.08, 0.92),
      );
      final alpha = (intensity * (0.20 + pulse * 0.80)).clamp(0.0, 0.95);
      final haloR = 5.5 + pulse * 4.5;
      canvas.drawCircle(
        pos,
        haloR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF7B2).withValues(alpha: alpha * 0.58),
              const Color(0xFFF6C65B).withValues(alpha: alpha * 0.18),
              Colors.transparent,
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: pos, radius: haloR)),
      );
      canvas.drawCircle(
        pos,
        1.5 + pulse * 0.9,
        Paint()..color = const Color(0xFFFFFCE2).withValues(alpha: alpha),
      );
    }
  }

  /// Soft multi-puff watercolor clouds drifting smoothly across sky openings.
  static void paintClouds(
    Canvas canvas,
    Rect bounds,
    double timeSeconds, {
    required Color tint,
    required double alpha,
    required double scale,
    int count = 2,
    double speedMultiplier = 1.0,
  }) {
    if (alpha <= 0.02 || bounds.isEmpty) return;
    final fill = Paint()..color = tint.withValues(alpha: alpha);
    final softBase = Paint()
      ..color = Color.lerp(tint, const Color(0xFFE7C7B9), 0.16)!
          .withValues(alpha: alpha * 0.72);

    for (var i = 0; i < count; i++) {
      final span = bounds.width + 44 * scale;
      final speed = (3.0 + i * 1.4) * speedMultiplier;
      final cx = bounds.left -
          22 * scale +
          ((timeSeconds * speed + i * span * 0.48) % span);
      final cy = bounds.top + bounds.height * (0.30 + (i % 2) * 0.22);
      final cs = scale * (i.isEven ? 1.0 : 0.78);

      // Flat cloud underside cushion
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, cy + 2.2 * cs),
            width: 28 * cs,
            height: 7.5 * cs,
          ),
          Radius.circular(4 * cs),
        ),
        softBase,
      );
      // 3-puff overlapping cumulus top
      canvas.drawCircle(Offset(cx - 8.2 * cs, cy + 0.5 * cs), 5.6 * cs, fill);
      canvas.drawCircle(Offset(cx, cy - 2.6 * cs), 7.6 * cs, fill);
      canvas.drawCircle(Offset(cx + 8.6 * cs, cy + 0.8 * cs), 5.0 * cs, fill);
    }
  }

  /// Tropical rainstorm streaks, sliding capiz droplets, and balcony puddle ripples.
  static void paintRainInClip(
    Canvas canvas,
    Rect bounds,
    double timeSeconds,
    double s, {
    bool withGlassDroplets = true,
    int streakCount = 16,
  }) {
    if (bounds.isEmpty) return;
    final streakPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final slantX = -7.5 * s;
    final slantY = 20.0 * s;
    for (var i = 0; i < streakCount; i++) {
      final seed = i * 1.618;
      final speed = 1.45 + (i % 4) * 0.28;
      final progress = ((timeSeconds * speed) + seed) % 1.0;
      final rx = bounds.left +
          (((i * 0.29 + 0.13) - progress * 0.22 + 2.0) % 1.12) * bounds.width;
      final ry = bounds.top - 10 * s + progress * (bounds.height + 24 * s);
      final alpha = 0.26 + (i % 3) * 0.10;
      streakPaint
        ..strokeWidth = (0.9 + (i % 2) * 0.45) * s
        ..color = const Color(0xFFDCEBF7).withValues(alpha: alpha);
      canvas.drawLine(
        Offset(rx, ry),
        Offset(rx + slantX * 0.65, ry + slantY * 0.65),
        streakPaint,
      );
    }

    if (withGlassDroplets) {
      final trailPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * s
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 6; i++) {
        final seed = i * 2.17;
        final slide = ((timeSeconds * (0.14 + (i % 3) * 0.05)) + seed) % 1.0;
        final x = bounds.left +
            bounds.width * (0.14 + (i * 0.16)) +
            math.sin(slide * 14.0 + i) * 1.2 * s;
        final y = bounds.top + slide * bounds.height;
        final fade = _smoothEdge(slide, 0.12);
        trailPaint.color = Colors.white.withValues(alpha: fade * 0.34);
        canvas.drawLine(
          Offset(x, (y - 9 * s).clamp(bounds.top, bounds.bottom)),
          Offset(x, y),
          trailPaint,
        );
        canvas.drawCircle(
          Offset(x, y),
          1.55 * s,
          Paint()..color = const Color(0xFFEAF7FF).withValues(alpha: fade * 0.78),
        );
      }
    }
  }

  /// Expanding concentric puddle ripples on the wet balcony floor.
  static void paintBalconyRipples(
    Canvas canvas,
    List<Offset> centers,
    double timeSeconds,
    double s,
  ) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0 * s;
    for (var i = 0; i < centers.length; i++) {
      final c = centers[i];
      final phase = ((timeSeconds * 0.95) + i * 0.37) % 1.0;
      final fade = (1.0 - phase).clamp(0.0, 1.0);
      final rx = (4.0 + phase * 18.0) * s;
      final ry = rx * 0.5;
      ring.color = const Color(0xFFD8EFFA).withValues(alpha: fade * 0.58);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: rx, height: ry),
        ring,
      );
      if (phase > 0.35) {
        final innerP = phase - 0.35;
        final innerRx = (3.0 + innerP * 14.0) * s;
        ring.color = Colors.white.withValues(alpha: (1.0 - phase) * 0.45);
        canvas.drawOval(
          Rect.fromCenter(center: c, width: innerRx, height: innerRx * 0.5),
          ring,
        );
      }
    }
  }

  /// Renders soft cream dust puffs rising around placed/moved furniture.
  static void paintDustPuffs(
    Canvas canvas,
    List<DustPuff> puffs,
    Offset Function(double gx, double gy) project,
    double s,
    double timeSeconds,
  ) {
    for (final puff in puffs) {
      final t = ((timeSeconds - puff.spawnTime) / DustPuff.lifetime)
          .clamp(0.0, 1.0);
      final base = project(puff.gridX, puff.gridY);
      final alpha = math.sin((1.0 - t) * math.pi * 0.5).clamp(0.0, 1.0) * 0.72;
      for (var i = 0; i < 4; i++) {
        final angle = i * (math.pi * 0.5) + puff.seed * 0.7 + 0.4;
        final dist = (7.0 + t * 18.0) * s;
        final radius = (3.8 + t * 4.2 + (i.isEven ? 1.0 : 0.0)) * s;
        final pos = Offset(
          base.dx + math.cos(angle) * dist,
          base.dy + math.sin(angle) * dist * 0.48 - t * 9.0 * s,
        );
        canvas.drawCircle(
          pos,
          radius,
          Paint()..color = CozyPalette.creamWarm.withValues(alpha: alpha),
        );
      }
    }
  }

  /// Renders a joyful golden sparkle arc traveling from Robo-Walis to a cleaned tile.
  static void paintSparkleTrails(
    Canvas canvas,
    List<SparkleTrail> trails,
    Offset Function(double gx, double gy) project,
    double s,
    double timeSeconds,
  ) {
    for (final trail in trails) {
      final t = ((timeSeconds - trail.spawnTime) / SparkleTrail.lifetime)
          .clamp(0.0, 1.0);
      final p0 = project(trail.fromGridX, trail.fromGridY);
      final p1 = project(trail.toGridX, trail.toGridY);
      for (var i = 0; i < 6; i++) {
        final u = (t * 1.15 - i * 0.09).clamp(0.0, 1.0);
        if (u <= 0.0) continue;
        final arc = math.sin(u * math.pi) * 18.0 * s;
        final pos = Offset.lerp(p0, p1, u)!.translate(0, -arc);
        final fade = ((1.0 - t) * (1.0 - i * 0.11)).clamp(0.0, 1.0);
        paintSparkle(
          canvas,
          pos,
          (4.6 - i * 0.45) * s,
          (i.isEven ? CozyPalette.goldStar : CozyPalette.mint)
              .withValues(alpha: fade),
        );
      }
      if (t > 0.45) {
        final burstT = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
        for (var i = 0; i < 4; i++) {
          final a = i * (math.pi * 0.5) + 0.35;
          final d = burstT * 14.0 * s;
          paintSparkle(
            canvas,
            p1.translate(math.cos(a) * d, math.sin(a) * d * 0.65 - 4 * s),
            (4.8 * (1.0 - burstT * 0.5)) * s,
            CozyPalette.goldStar.withValues(alpha: 1.0 - burstT),
          );
        }
      }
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
