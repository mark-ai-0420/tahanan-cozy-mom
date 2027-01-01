import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';

/// World-space anchor for a warm light source (floor/table/pendant lamp,
/// fairy lights, laptop glow, stove warmth).
class LampAnchor {
  const LampAnchor({
    required this.position,
    required this.radius,
    this.color = CozyPalette.warmAmber,
    this.strength = 1.0,
  });

  final Offset position;
  final double radius;
  final Color color;
  final double strength;
}

/// Computes cozy sunrise -> noon -> golden sunset -> warm amber night lighting.
///
/// The room is NEVER dark, muddy, or unreadable: even at midnight, soft
/// lavender-indigo twilight blends with luminous golden-amber lamp pools
/// controlled by `settings.nightWarmth` (`0.5 .. 1.0`).
abstract final class LightingOverlay {
  /// Smooth Hermite interpolation in `[0, 1]` between [edge0] and [edge1].
  static double smoothstep(double edge0, double edge1, double x) {
    if (edge1 == edge0) return x >= edge1 ? 1.0 : 0.0;
    final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  /// Continuous dawn brightness ramp (`0.0` before 5:30 AM -> `1.0` at 7:30 AM).
  static double dawnRamp(int minuteOfDay) =>
      smoothstep(330.0, 450.0, minuteOfDay.toDouble().clamp(0.0, 1439.0));

  /// Continuous dusk progression ramp (`0.0` before 4:00 PM -> `1.0` at 7:00 PM).
  static double duskRamp(int minuteOfDay) =>
      smoothstep(960.0, 1140.0, minuteOfDay.toDouble().clamp(0.0, 1439.0));

  /// Smooth night factor (`1.0` at night, `0.0` midday), zero boolean snaps.
  static double nightRamp(int minuteOfDay) {
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    final beforeDawn = 1.0 - smoothstep(330.0, 450.0, m);
    final afterSunset = smoothstep(960.0, 1140.0, m);
    return (beforeDawn + afterSunset).clamp(0.0, 1.0);
  }

  /// Warm peach-gold horizon factor peaking at dawn (`330..450`) and dusk (`960..1140`).
  static double goldenHourFactor(int minuteOfDay) {
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    final dawnPeak = math.sin(smoothstep(330.0, 480.0, m) * math.pi);
    final duskPeak = math.sin(smoothstep(940.0, 1160.0, m) * math.pi);
    return math.max(dawnPeak, duskPeak).clamp(0.0, 1.0);
  }

  /// Returns continuous `(topColor, bottomColor)` for the sky seen through windows & balcony.
  static (Color, Color) windowSkyColors(int minuteOfDay) {
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    const nightTop = Color(0xFF4A4E79);
    const nightBot = Color(0xFF7B6F9C);
    const sunriseMidTop = Color(0xFF7D93BD);
    const sunriseMidBot = Color(0xFFEDB69F);
    const morningTop = Color(0xFF9AC6E5);
    const morningBot = Color(0xFFFDE3BA);
    const dayTop = Color(0xFF91C9EA);
    const dayBot = Color(0xFFEAF7FC);
    const sunsetTop = Color(0xFFD69CB2);
    const sunsetBot = Color(0xFFF9C88E);

    if (m < 330) return (nightTop, nightBot);
    if (m < 390) {
      final t = smoothstep(330.0, 390.0, m);
      return (
        Color.lerp(nightTop, sunriseMidTop, t)!,
        Color.lerp(nightBot, sunriseMidBot, t)!,
      );
    }
    if (m < 450) {
      final t = smoothstep(390.0, 450.0, m);
      return (
        Color.lerp(sunriseMidTop, morningTop, t)!,
        Color.lerp(sunriseMidBot, morningBot, t)!,
      );
    }
    if (m < 600) {
      final t = smoothstep(450.0, 600.0, m);
      return (
        Color.lerp(morningTop, dayTop, t)!,
        Color.lerp(morningBot, dayBot, t)!,
      );
    }
    if (m < 960) return (dayTop, dayBot);
    if (m < 1140) {
      final t = smoothstep(960.0, 1140.0, m);
      return (
        Color.lerp(dayTop, sunsetTop, t)!,
        Color.lerp(dayBot, sunsetBot, t)!,
      );
    }
    if (m < 1260) {
      final t = smoothstep(1140.0, 1260.0, m);
      return (
        Color.lerp(sunsetTop, nightTop, t)!,
        Color.lerp(sunsetBot, nightBot, t)!,
      );
    }
    return (nightTop, nightBot);
  }

  /// Returns continuous ambient viewport backdrop gradient outside the cutaway diorama.
  /// All boundary endpoints match cleanly (eliminating the 7:00 AM jump!).
  static (Color, Color) backdropColors(
    int minuteOfDay,
    double nightWarmth, {
    double weatherDim = 0.0,
  }) {
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    final warmth = ((nightWarmth - 0.5) * 2.0).clamp(0.0, 1.0);
    final warmNightTop = Color.lerp(
      const Color(0xFF232446),
      const Color(0xFF2D2A52),
      warmth,
    )!;
    final warmNightBot = Color.lerp(
      const Color(0xFF363360),
      const Color(0xFF473963),
      warmth,
    )!;
    const dawnCreamTop = Color(0xFFFFF5DF);
    const dawnCreamBot = Color(0xFFFADAB7);
    const dayTop = Color(0xFFFFF8EE);
    const dayBot = Color(0xFFF5E6D3);
    const duskTop = Color(0xFFF7D6BF);
    const duskBot = Color(0xFFE7B3A4);

    Color top;
    Color bot;
    if (m < 330 || m >= 1200) {
      top = warmNightTop;
      bot = warmNightBot;
    } else if (m < 420) {
      final t = smoothstep(330.0, 420.0, m);
      top = Color.lerp(warmNightTop, dawnCreamTop, t)!;
      bot = Color.lerp(warmNightBot, dawnCreamBot, t)!;
    } else if (m < 630) {
      final t = smoothstep(420.0, 630.0, m);
      top = Color.lerp(dawnCreamTop, dayTop, t)!;
      bot = Color.lerp(dawnCreamBot, dayBot, t)!;
    } else if (m < 960) {
      top = dayTop;
      bot = dayBot;
    } else if (m < 1080) {
      final t = smoothstep(960.0, 1080.0, m);
      top = Color.lerp(dayTop, duskTop, t)!;
      bot = Color.lerp(dayBot, duskBot, t)!;
    } else {
      final t = smoothstep(1080.0, 1200.0, m);
      top = Color.lerp(duskTop, warmNightTop, t)!;
      bot = Color.lerp(duskBot, warmNightBot, t)!;
    }

    final dim = weatherDim.clamp(0.0, 1.0);
    if (dim > 0.01) {
      top = Color.lerp(top, const Color(0xFFBAC4D6), dim * 0.34)!;
      bot = Color.lerp(bot, const Color(0xFF9EA6BA), dim * 0.32)!;
    }
    return (top, bot);
  }

  /// Paints sunlit morning warmth, golden-hour wash, rainy overcast softness, or
  /// smooth room-scoped twilight veil punched out by tinted warm halos around
  /// every lit [LampAnchor].
  static void paintRoomLighting(
    Canvas canvas,
    Size size, {
    required int minuteOfDay,
    required double daylightFactor,
    required double nightWarmth,
    required double timeSeconds,
    required List<LampAnchor> lampAnchors,
    Path? roomClipPath,
    double weatherDim = 0.0,
  }) {
    final rect = Offset.zero & size;
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    final dawn = dawnRamp(minuteOfDay);
    final dusk = duskRamp(minuteOfDay);
    final nightMask = ((1.0 - dawn) + dusk).clamp(0.0, 1.0);
    final eveningBlend = (nightMask *
            (0.35 + 0.65 * (1.0 - daylightFactor).clamp(0.0, 1.0)))
        .clamp(0.0, 1.0);
    final warmthFactor = nightWarmth.clamp(0.5, 1.0);
    final pulse = 1.0 + math.sin(timeSeconds * 1.9) * 0.04;
    final dim = weatherDim.clamp(0.0, 1.0);

    // 1. Subtle overcast wash for tropical rainstorms
    if (dim > 0.01) {
      canvas.save();
      if (roomClipPath != null) canvas.clipPath(roomClipPath);
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFF7B8AA8).withValues(alpha: dim * 0.16)
          ..blendMode = BlendMode.multiply,
      );
      canvas.restore();
    }

    // 2. Smooth golden morning & sunset washes (zero sudden snaps)
    final morningKiss = math.sin(smoothstep(340.0, 640.0, m) * math.pi) *
        (1.0 - dim * 0.7);
    final sunsetKiss = math.sin(smoothstep(930.0, 1120.0, m) * math.pi) *
        (1.0 - dim * 0.65);

    if (morningKiss > 0.02 || sunsetKiss > 0.02) {
      canvas.save();
      if (roomClipPath != null) canvas.clipPath(roomClipPath);
      if (morningKiss > 0.02) {
        canvas.drawRect(
          rect,
          Paint()
            ..color = const Color(0xFFFFE4A8)
                .withValues(alpha: (morningKiss * 0.09).clamp(0.0, 0.10))
            ..blendMode = BlendMode.multiply,
        );
      }
      if (sunsetKiss > 0.02) {
        canvas.drawRect(
          rect,
          Paint()
            ..color = const Color(0xFFFFBE7B)
                .withValues(alpha: (sunsetKiss * 0.18).clamp(0.0, 0.20))
            ..blendMode = BlendMode.multiply,
        );
      }
      canvas.restore();
    }

    // 3. Smooth darkened twilight veil punched out by lit lamps (room-scoped saveLayer!)
    if (eveningBlend > 0.06) {
      final veilFactor = smoothstep(0.06, 0.96, eveningBlend);
      final veilAlpha = (veilFactor * 0.58).clamp(0.0, 0.58);
      final veilColor = Color.lerp(
        const Color(0xFF1F1E3E),
        const Color(0xFF282346),
        (warmthFactor - 0.5) * 0.45,
      )!;

      final layerBounds = roomClipPath != null
          ? roomClipPath.getBounds().inflate(6.0).intersect(rect)
          : rect;
      if (!layerBounds.isEmpty) {
        canvas.save();
        if (roomClipPath != null) {
          canvas.clipPath(roomClipPath);
        }
        canvas.saveLayer(layerBounds, Paint());
        canvas.drawRect(
          layerBounds,
          Paint()..color = veilColor.withValues(alpha: veilAlpha),
        );
        // Punch soft feathered light cutouts for every LIT lamp anchor!
        for (final lamp in lampAnchors) {
          final wideR = lamp.radius * 1.48 * pulse;
          final strength = lamp.strength.clamp(0.35, 1.0);
          final punch = (0.94 * strength).clamp(0.0, 0.96);
          final cutoutShader = RadialGradient(
            colors: [
              Colors.black.withValues(alpha: punch),
              Colors.black.withValues(alpha: punch * 0.62),
              Colors.transparent,
            ],
            stops: const [0.0, 0.48, 1.0],
          ).createShader(Rect.fromCircle(center: lamp.position, radius: wideR));
          canvas.drawCircle(
            lamp.position,
            wideR,
            Paint()
              ..shader = cutoutShader
              ..blendMode = BlendMode.dstOut,
          );
        }
        canvas.restore();
        canvas.restore();
      }
    }

    // 4. Luminous lamp pools tinted by each LampAnchor.color
    final lampGlowIntensity =
        (0.14 + eveningBlend * 0.86 + dim * 0.14) * warmthFactor;
    if (lampGlowIntensity > 0.08 && lampAnchors.isNotEmpty) {
      canvas.save();
      if (roomClipPath != null) {
        // Allow a soft spill around lamps just outside room walls (e.g. porch bulb)
        final spillBounds = roomClipPath.getBounds().inflate(36.0).intersect(rect);
        canvas.clipRect(spillBounds);
      }
      for (final lamp in lampAnchors) {
        final wideR = lamp.radius * 1.48 * pulse;
        final strength = lamp.strength.clamp(0.25, 1.0);
        final outerAlpha = (0.30 * lampGlowIntensity * strength).clamp(0.0, 0.36);
        final midAlpha = (0.40 * lampGlowIntensity * strength).clamp(0.0, 0.46);
        final coreAlpha = (0.56 * lampGlowIntensity * strength).clamp(0.0, 0.60);

        final baseTint = lamp.color;
        final outerWarm = Color.lerp(baseTint, const Color(0xFFFFB24F), 0.38)!;
        final midWarm = Color.lerp(baseTint, const Color(0xFFFFF1B3), 0.34)!;
        final coreWarm = Color.lerp(baseTint, const Color(0xFFFFFCE3), 0.72)!;

        // Soft wide wash cast onto surrounding walls & furniture
        final outerShader = RadialGradient(
          colors: [
            baseTint.withValues(alpha: outerAlpha),
            outerWarm.withValues(alpha: outerAlpha * 0.55),
            outerWarm.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(Rect.fromCircle(center: lamp.position, radius: wideR));
        canvas.drawCircle(
          lamp.position,
          wideR,
          Paint()..shader = outerShader,
        );

        // Crisp mid halo right around the lampshade / pendant / fairy lights
        final midR = lamp.radius * 0.62 * pulse;
        final midShader = RadialGradient(
          colors: [
            midWarm.withValues(alpha: coreAlpha),
            baseTint.withValues(alpha: midAlpha),
            baseTint.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(Rect.fromCircle(center: lamp.position, radius: midR));
        canvas.drawCircle(
          lamp.position,
          midR,
          Paint()..shader = midShader,
        );

        // Warm incandescent center bloom for floor/table/pendant/porch bulbs
        if (strength >= 0.7) {
          final coreR = lamp.radius * 0.20 * pulse;
          final coreShader = RadialGradient(
            colors: [
              coreWarm.withValues(
                alpha: (0.78 * lampGlowIntensity).clamp(0.0, 0.82),
              ),
              midWarm.withValues(
                alpha: (0.42 * lampGlowIntensity).clamp(0.0, 0.46),
              ),
              midWarm.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: lamp.position, radius: coreR));
          canvas.drawCircle(
            lamp.position,
            coreR,
            Paint()..shader = coreShader,
          );
        }
      }
      canvas.restore();
    }

    // 5. Soft cozy twilight frame vignette around viewport edges
    if (eveningBlend > 0.16) {
      final vigAlpha = (smoothstep(0.16, 1.0, eveningBlend) * 0.24).clamp(0.0, 0.26);
      final vigShader = RadialGradient(
        radius: 0.92,
        colors: [
          Colors.transparent,
          const Color(0xFF473E6E).withValues(alpha: vigAlpha * 0.28),
          const Color(0xFF1A1936).withValues(alpha: vigAlpha),
        ],
        stops: const [0.48, 0.78, 1.0],
      ).createShader(rect);
      canvas.drawRect(rect, Paint()..shader = vigShader);
    }
  }
}
