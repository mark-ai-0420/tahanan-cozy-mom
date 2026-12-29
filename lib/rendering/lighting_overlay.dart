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
  /// Returns `(topColor, bottomColor)` for the sky seen through the capiz window.
  static (Color, Color) windowSkyColors(int minuteOfDay) {
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    if (m < 330) {
      // Cozy night sky (pastel lavender indigo, never black)
      return (const Color(0xFF4A4E79), const Color(0xFF7B6F9C));
    }
    if (m < 450) {
      // Sunrise peach-butter glow
      final t = (m - 330) / 120.0;
      return (
        Color.lerp(const Color(0xFF6A70A3), const Color(0xFF9AC6E5), t)!,
        Color.lerp(const Color(0xFFEAAC9E), const Color(0xFFFDE3BA), t)!,
      );
    }
    if (m < 600) {
      // Bright fresh morning
      final t = (m - 450) / 150.0;
      return (
        Color.lerp(const Color(0xFF9AC6E5), const Color(0xFF91C9EA), t)!,
        Color.lerp(const Color(0xFFFDE3BA), const Color(0xFFEAF7FC), t)!,
      );
    }
    if (m < 960) {
      // Sunny afternoon
      return (const Color(0xFF91C9EA), const Color(0xFFEAF7FC));
    }
    if (m < 1140) {
      // Golden mango sunset
      final t = (m - 960) / 180.0;
      return (
        Color.lerp(const Color(0xFF91C9EA), const Color(0xFFD69CB2), t)!,
        Color.lerp(const Color(0xFFEAF7FC), const Color(0xFFF9C88E), t)!,
      );
    }
    if (m < 1260) {
      // Dusk fading into soft lantern twilight
      final t = (m - 1140) / 120.0;
      return (
        Color.lerp(const Color(0xFFD69CB2), const Color(0xFF4A4E79), t)!,
        Color.lerp(const Color(0xFFF9C88E), const Color(0xFF7B6F9C), t)!,
      );
    }
    return (const Color(0xFF4A4E79), const Color(0xFF7B6F9C));
  }

  /// Returns ambient viewport backdrop gradient outside the cutaway diorama.
  static (Color, Color) backdropColors(int minuteOfDay, double nightWarmth) {
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    final warmth = ((nightWarmth - 0.5) * 2.0).clamp(0.0, 1.0);
    // Dreamy deepened Filipino twilight indigo-navy (cozy evening ambiance)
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

    if (m < 330 || m >= 1200) return (warmNightTop, warmNightBot);
    if (m < 420) {
      // Sunrise transition from deep night into bright morning cream-peach
      final t = (m - 330) / 90.0;
      return (
        Color.lerp(warmNightTop, const Color(0xFFFFF4DC), t)!,
        Color.lerp(warmNightBot, const Color(0xFFFADAB5), t)!,
      );
    }
    if (m < 630) {
      // Bright sunlit morning cream/peach-gold!
      final t = (m - 420) / 210.0;
      return (
        Color.lerp(const Color(0xFFFFF6E2), const Color(0xFFFFF8EE), t)!,
        Color.lerp(const Color(0xFFFADCB9), const Color(0xFFF5E6D3), t)!,
      );
    }
    if (m < 960) {
      return (const Color(0xFFFFF8EE), const Color(0xFFF5E6D3));
    }
    if (m < 1080) {
      final t = (m - 960) / 120.0;
      return (
        Color.lerp(const Color(0xFFFFF8EE), const Color(0xFFF7D6BF), t)!,
        Color.lerp(const Color(0xFFF5E6D3), const Color(0xFFE7B3A4), t)!,
      );
    }
    final t = (m - 1080) / 120.0;
    return (
      Color.lerp(const Color(0xFFF7D6BF), warmNightTop, t)!,
      Color.lerp(const Color(0xFFE7B3A4), warmNightBot, t)!,
    );
  }

  /// Paints sunlit morning warmth, golden-hour wash, or darkened twilight veil
  /// punched out by luminous warm amber halos around every lit [LampAnchor].
  static void paintRoomLighting(
    Canvas canvas,
    Size size, {
    required int minuteOfDay,
    required double daylightFactor,
    required double nightWarmth,
    required double timeSeconds,
    required List<LampAnchor> lampAnchors,
  }) {
    final rect = Offset.zero & size;
    final m = minuteOfDay.toDouble().clamp(0.0, 1439.0);
    final isMorningSun = m >= 360 && m < 630;
    final isDawnFade = m >= 300 && m < 360;
    final isNightWindow = m < 360 || m >= 1050;
    final eveningBlend = isMorningSun
        ? 0.0
        : isDawnFade
            ? ((360 - m) / 60.0).clamp(0.0, 1.0) * (1.0 - daylightFactor).clamp(0.0, 1.0)
            : (1.0 - daylightFactor).clamp(0.0, 1.0);
    final warmthFactor = nightWarmth.clamp(0.5, 1.0);
    final pulse = 1.0 + math.sin(timeSeconds * 1.9) * 0.04;

    // 1. Subtle sunny morning / golden sunset wash OR true darkened twilight veil w/ lamp cutouts
    if (isNightWindow && eveningBlend > 0.12) {
      final veilFactor = ((eveningBlend - 0.12) / 0.88).clamp(0.0, 1.0);
      final veilAlpha = (veilFactor * 0.58).clamp(0.0, 0.58);
      final veilColor = Color.lerp(
        const Color(0xFF1F1E3E),
        const Color(0xFF282346),
        (warmthFactor - 0.5) * 0.45,
      )!;

      canvas.saveLayer(rect, Paint());
      canvas.drawRect(
        rect,
        Paint()..color = veilColor.withValues(alpha: veilAlpha),
      );
      // Punch soft feathered light cutouts for every LIT lamp anchor!
      // Any lamp toggled OFF is excluded by the caller so its corner stays dark.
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
    } else if (m >= 960 && m < 1050) {
      // Golden sunset honey glow
      final t = math.sin(((m - 960) / 90.0) * math.pi);
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFFFFBE7B).withValues(alpha: (0.08 + t * 0.12).clamp(0.0, 0.22))
          ..blendMode = BlendMode.multiply,
      );
    } else if (isMorningSun) {
      // Fresh warm golden morning sunlight kiss
      final t = math.sin(((m - 360) / 270.0) * math.pi);
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFFFFE4A8).withValues(alpha: (0.04 + t * 0.06).clamp(0.0, 0.10))
          ..blendMode = BlendMode.multiply,
      );
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..color = const Color(0xFFFFF4DE).withValues(alpha: 0.03)
          ..blendMode = BlendMode.multiply,
      );
    }

    // 2. Luminous golden-amber lamp pools layered over every lit lamp
    final lampGlowIntensity = (0.14 + eveningBlend * 0.86) * warmthFactor;
    if (lampGlowIntensity > 0.08 && lampAnchors.isNotEmpty) {
      for (final lamp in lampAnchors) {
        final wideR = lamp.radius * 1.48 * pulse;
        final strength = lamp.strength.clamp(0.25, 1.0);
        final outerAlpha = (0.30 * lampGlowIntensity * strength).clamp(0.0, 0.36);
        final midAlpha = (0.40 * lampGlowIntensity * strength).clamp(0.0, 0.46);
        final coreAlpha = (0.56 * lampGlowIntensity * strength).clamp(0.0, 0.60);

        // Soft wide golden wash cast onto surrounding walls & furniture
        final outerShader = RadialGradient(
          colors: [
            const Color(0xFFFFD87A).withValues(alpha: outerAlpha),
            const Color(0xFFFFB24F).withValues(alpha: outerAlpha * 0.55),
            const Color(0xFFFFB24F).withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(Rect.fromCircle(center: lamp.position, radius: wideR));
        canvas.drawCircle(
          lamp.position,
          wideR,
          Paint()..shader = outerShader,
        );

        // Crisp mid honey halo right around the lampshade / pendant / fairy lights
        final midR = lamp.radius * 0.62 * pulse;
        final midShader = RadialGradient(
          colors: [
            const Color(0xFFFFF1B3).withValues(alpha: coreAlpha),
            const Color(0xFFFFCB63).withValues(alpha: midAlpha),
            const Color(0xFFFFCB63).withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(Rect.fromCircle(center: lamp.position, radius: midR));
        canvas.drawCircle(
          lamp.position,
          midR,
          Paint()..shader = midShader,
        );

        // Warm incandescent center bloom for floor/table/pendant bulbs
        if (strength >= 0.7) {
          final coreR = lamp.radius * 0.20 * pulse;
          final coreShader = RadialGradient(
            colors: [
              const Color(0xFFFFFCE3).withValues(alpha: (0.78 * lampGlowIntensity).clamp(0.0, 0.82)),
              const Color(0xFFFFDF85).withValues(alpha: (0.42 * lampGlowIntensity).clamp(0.0, 0.46)),
              const Color(0xFFFFDF85).withValues(alpha: 0.0),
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
    }

    // 3. Soft cozy twilight frame vignette around viewport edges
    if (eveningBlend > 0.20) {
      final vigAlpha = (eveningBlend * 0.24).clamp(0.0, 0.26);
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
