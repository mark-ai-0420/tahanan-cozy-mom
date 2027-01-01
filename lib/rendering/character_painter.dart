import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/particle_system.dart';

/// Animated pose states for Mom (Maya) and Husband (Paolo).
enum CharacterPose {
  idle,
  walking,
  sittingCouchPhone,
  sittingDeskBudget,
  cooking,
  wateringPlants,
  sweeping,
  laundry,
  carryingBayong,
  waving,
  washingDishes,
  tidyingToys,
  sippingKape,
  foldingLaundry,
  carryingMilo,
  huggingMilo,
  readingBook,
}

/// Animated pose states for Toddler (Milo).
enum ToddlerPose {
  toddling,
  playingBlocks,
  huggingPlushie,
  napping,
  waving,
}

/// Measured speech bubble entry used by the post-`drawQueue` overlay pass.
class SpeechBubbleSpec {
  const SpeechBubbleSpec({
    required this.anchor,
    required this.text,
    this.maxGraphemes = 26,
    this.priority = 0,
  });

  final Offset anchor;
  final String text;
  final int maxGraphemes;
  final int priority;
}

/// Expressive '90s Filipino chibi-pastel character painters for Mom (Maya),
/// Toddler (Milo), and Husband (Paolo) styled to harmonize seamlessly with the
/// soft watercolor furniture sprites.
abstract final class CharacterPainter {
  static const Color _skinMom = Color(0xFFF4CEB2);
  static const Color _skinToddler = Color(0xFFF8DAC3);
  static const Color _skinDad = Color(0xFFECC1A0);
  static const Color _hairDark = Color(0xFF4B332A);
  static const Color _hairSoft = Color(0xFF634538);
  static const Color _hairSheen = Color(0xFF8C6652);
  static const Color _eyeCocoa = Color(0xFF442C24);
  static const Color _eyeWarm = Color(0xFF724837);
  static const Color _outlineSepia = Color(0xFF563A2E);

  static Paint _sepiaOutline(double strokeWidth, {double alpha = 0.68}) {
    return Paint()
      ..color = _outlineSepia.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
  }

  /// Grapheme-safe truncation preventing split emoji surrogate pairs.
  static String truncateGraphemes(String text, int maxGraphemes) {
    final trimmed = text.trim();
    final chars = trimmed.characters;
    if (chars.length <= maxGraphemes) return trimmed;
    return '${chars.take(math.max(1, maxGraphemes - 1)).toString()}…';
  }

  /// True during morning (up to 8:04 AM) and evening (from 4:55 PM onward).
  /// Matches Paolo's 8:00 AM – 5:00 PM workday commute.
  static bool isHusbandHome(int minuteOfDay) {
    return minuteOfDay <= 484 || minuteOfDay >= 1015;
  }

  /// Non-periodic natural blink timing with occasional organic double-blinks.
  static bool _isBlinking(double timeSeconds, double seed) {
    const slotLen = 3.7;
    final tAbs = timeSeconds + seed;
    final slot = (tAbs / slotLen).floor();
    final local = tAbs - slot * slotLen;
    final hash = ((math.sin(slot * 12.9898 + seed * 78.233) * 43758.5453).abs()) % 1.0;
    final hash2 = ((math.sin(slot * 39.346 + seed * 11.135) * 24634.6345).abs()) % 1.0;
    final blinkStart = 0.6 + hash * 2.4;
    if (local >= blinkStart && local < blinkStart + 0.12) return true;
    // ~30% chance of a cozy double-blink
    if (hash2 > 0.70 &&
        local >= blinkStart + 0.22 &&
        local < blinkStart + 0.34) {
      return true;
    }
    return false;
  }

  static void _drawWatercolorHeadShade(
    Canvas canvas,
    Offset center,
    double radius,
    Color baseSkin,
  ) {
    // Soft radial watercolor sheen (top-left warm light -> lower peach warmth)
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.28, -0.35),
          radius: 1.05,
          colors: [
            Color.lerp(baseSkin, const Color(0xFFFFF5EA), 0.34)!,
            baseSkin,
            Color.lerp(baseSkin, const Color(0xFFDDA184), 0.22)!,
          ],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
  }

  /// Paints Mom in her customized pastel '90s daster/cardigan with expressive
  /// chibi features, synced limbs, props, mood eyes, and optional speech bubble.
  static void paintMom(
    Canvas canvas,
    Offset footCenter,
    double tileW,
    double timeSeconds, {
    required String outfitColorHex,
    bool holdingMug = false,
    CharacterPose pose = CharacterPose.idle,
    bool facingLeft = false,
    String? speechBubble,
    bool showBubble = true,
    double energy = 75.0,
    bool sparkleEyes = false,
    Offset shadowOffset = Offset.zero,
  }) {
    final s = tileW / 54.0;
    final isWalking = pose == CharacterPose.walking ||
        pose == CharacterPose.carryingBayong ||
        pose == CharacterPose.carryingMilo;
    final isSeated = pose == CharacterPose.sittingCouchPhone ||
        pose == CharacterPose.sittingDeskBudget;
    final isKneeling = pose == CharacterPose.tidyingToys;
    final isSleepy = energy < 25.0 && !sparkleEyes;
    final walkPhase = timeSeconds * 8.2;
    final bob = isWalking
        ? (math.sin(walkPhase).abs() * 2.6 * s)
        : (math.sin(timeSeconds * 2.4) * 1.15 * s);
    final sway = pose == CharacterPose.sweeping
        ? math.sin(timeSeconds * 5.6) * 0.06
        : pose == CharacterPose.wateringPlants
            ? 0.09
            : pose == CharacterPose.tidyingToys
                ? 0.14
                : pose == CharacterPose.washingDishes
                    ? math.sin(timeSeconds * 3.8) * 0.03
                    : pose == CharacterPose.huggingMilo
                        ? math.sin(timeSeconds * 2.6) * 0.035
                        : isWalking
                            ? math.sin(walkPhase) * 0.035
                            : math.sin(timeSeconds * 1.2) * 0.02;
    final outfit = CozyPalette.colorFromHex(
      outfitColorHex,
      fallback: CozyPalette.blush,
    );
    final outline = _sepiaOutline(1.18 * s, alpha: 0.68);
    final seatDrop = isSeated
        ? 5.8 * s
        : isKneeling
            ? 6.4 * s
            : 0.0;

    canvas.save();
    canvas.translate(footCenter.dx, footCenter.dy);

    // Soft grounded shadow leaning slightly away from light source
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(shadowOffset.dx, 1.2 * s + shadowOffset.dy),
        width: (isSeated || isKneeling ? 26 : 23) * s,
        height: 9.2 * s,
      ),
      Paint()..color = CozyPalette.shadowSoft.withValues(alpha: 0.22),
    );

    canvas.save();
    if (facingLeft) {
      canvas.scale(-1, 1);
    }
    canvas.translate(0, seatDrop);
    canvas.rotate(sway);

    // Legs / feet with cozy '90s house tsinelas
    final legSwing = isWalking ? math.sin(walkPhase) * 4.5 * s : 0.0;
    if (isSeated || isKneeling) {
      for (final dx in [-4.5 * s, 4.5 * s]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(dx + 2.5 * s, -6.5 * s),
              width: 7.4 * s,
              height: 6.2 * s,
            ),
            Radius.circular(3.0 * s),
          ),
          Paint()..color = _skinMom,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(dx + 2.5 * s, -6.5 * s),
              width: 7.4 * s,
              height: 6.2 * s,
            ),
            Radius.circular(3.0 * s),
          ),
          outline,
        );
        _drawSlipper(canvas, Offset(dx + 3.2 * s, -3.2 * s), s, outfit);
      }
    } else {
      _drawSlipper(
        canvas,
        Offset(
          -4.5 * s + legSwing,
          -2.0 * s - (isWalking ? math.max(0, math.cos(walkPhase)) * 1.8 * s : 0),
        ),
        s,
        outfit,
      );
      _drawSlipper(
        canvas,
        Offset(
          4.5 * s - legSwing,
          -2.0 * s - (isWalking ? math.max(0, -math.cos(walkPhase)) * 1.8 * s : 0),
        ),
        s,
        outfit,
      );
    }

    // Back arm synced naturally to walis tambo shaft, laundry basket, dishes, Milo, etc.
    final bodyTopY = -28.2 * s - bob;
    final sweep = math.sin(timeSeconds * 6.0);
    final armPaint = Paint()..color = CozyPalette.lighten(outfit, 0.04);
    final (backShoulderX, backArmAngle, backArmLen) = switch (pose) {
      CharacterPose.sweeping => (-4.8 * s, -0.78 + sweep * 0.22, 14.0),
      CharacterPose.laundry => (-6.0 * s, -0.62, 13.5),
      CharacterPose.foldingLaundry => (-6.0 * s, -0.70 + math.sin(timeSeconds * 4.2) * 0.06, 13.2),
      CharacterPose.washingDishes => (-5.6 * s, -0.82 + math.sin(timeSeconds * 5.0) * 0.08, 13.4),
      CharacterPose.tidyingToys => (-6.2 * s, -0.58 + math.sin(timeSeconds * 4.0) * 0.14, 13.0),
      CharacterPose.wateringPlants => (-6.0 * s, -0.46, 12.6),
      CharacterPose.carryingMilo || CharacterPose.huggingMilo => (-5.2 * s, -0.88, 13.0),
      CharacterPose.readingBook => (-5.8 * s, -0.68, 12.8),
      CharacterPose.cooking => (-6.6 * s, -0.32, 12.0),
      CharacterPose.walking || CharacterPose.carryingBayong => (
          -8.2 * s,
          -math.sin(walkPhase) * 0.46,
          12.0,
        ),
      CharacterPose.waving => (-8.2 * s, -0.22, 12.0),
      _ => (-8.2 * s, 0.08, 12.0),
    };
    canvas.save();
    canvas.translate(backShoulderX, -24.0 * s - bob);
    canvas.rotate(backArmAngle);
    final backArm = RRect.fromRectAndRadius(
      Rect.fromLTWH(-2.6 * s, -1.0 * s, 5.2 * s, backArmLen * s),
      Radius.circular(2.6 * s),
    );
    canvas.drawRRect(backArm, armPaint);
    canvas.drawRRect(backArm, outline);
    canvas.drawCircle(
      Offset(0, (backArmLen - 0.8) * s),
      2.3 * s,
      Paint()..color = _skinMom,
    );
    canvas.restore();

    // Cozy '90s homewear daster / pastel dress + watercolor gradient highlight
    final hemY = (isSeated || isKneeling) ? -7.2 * s : -3.8 * s;
    final dress = Path()
      ..moveTo(-7.2 * s, bodyTopY)
      ..quadraticBezierTo(
        -12.2 * s,
        (bodyTopY + hemY) * 0.55,
        -10.8 * s,
        hemY,
      )
      ..quadraticBezierTo(0, hemY + 2.6 * s, 10.8 * s, hemY)
      ..quadraticBezierTo(
        12.2 * s,
        (bodyTopY + hemY) * 0.55,
        7.2 * s,
        bodyTopY,
      )
      ..close();
    canvas.drawPath(
      dress,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(outfit, CozyPalette.cream, 0.24)!,
            outfit,
            CozyPalette.darken(outfit, 0.08),
          ],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(dress.getBounds()),
    );
    canvas.drawPath(dress, outline);

    // Subtle scalloped hem lace trim
    final lacePaint = Paint()..color = CozyPalette.cream.withValues(alpha: 0.85);
    for (var i = -2; i <= 2; i++) {
      canvas.drawCircle(
        Offset(i * 3.8 * s, hemY - 0.8 * s),
        1.7 * s,
        lacePaint,
      );
    }
    if (pose == CharacterPose.cooking || pose == CharacterPose.washingDishes) {
      final apron = Path()
        ..moveTo(-5.8 * s, bodyTopY + 1.5 * s)
        ..lineTo(-7.8 * s, hemY - 1.5 * s)
        ..quadraticBezierTo(0, hemY + 1.2 * s, 7.8 * s, hemY - 1.5 * s)
        ..lineTo(5.8 * s, bodyTopY + 1.5 * s)
        ..close();
      canvas.drawPath(apron, Paint()..color = CozyPalette.cream);
      canvas.drawPath(apron, outline);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, hemY - 8 * s), width: 6.2 * s, height: 4.5 * s),
          Radius.circular(1.5 * s),
        ),
        Paint()..color = pose == CharacterPose.washingDishes
            ? CozyPalette.skyBlue.withValues(alpha: 0.85)
            : CozyPalette.butterYellow,
      );
    } else {
      final inner = Path()
        ..moveTo(-3.2 * s, bodyTopY)
        ..lineTo(-4.0 * s, hemY - 1.4 * s)
        ..lineTo(4.0 * s, hemY - 1.4 * s)
        ..lineTo(3.2 * s, bodyTopY)
        ..close();
      canvas.drawPath(inner, Paint()..color = CozyPalette.cream.withValues(alpha: 0.88));
      for (var i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(0, bodyTopY + (6 + i * 5.2) * s),
          0.95 * s,
          Paint()..color = CozyPalette.honeyWood,
        );
      }
    }

    // Sweet rounded cardigan collar
    canvas.drawArc(
      Rect.fromCenter(center: Offset(0, bodyTopY + 1.2 * s), width: 10.6 * s, height: 6.2 * s),
      0.1,
      math.pi - 0.2,
      false,
      _sepiaOutline(1.2 * s, alpha: 0.52),
    );

    // Front arm & pose-specific props!
    _drawMomFrontArmAndProps(
      canvas,
      s: s,
      bob: bob,
      bodyTopY: bodyTopY,
      outfit: outfit,
      armPaint: armPaint,
      outline: outline,
      pose: pose,
      holdingMug: holdingMug,
      timeSeconds: timeSeconds,
      walkPhase: walkPhase,
    );

    // Hair bun + satin sheen behind head
    final headCenter = Offset(0, -37.5 * s - bob);
    canvas.drawCircle(
      Offset(-2.2 * s, headCenter.dy - 10.2 * s),
      6.6 * s,
      Paint()..color = _hairDark,
    );
    canvas.drawCircle(
      Offset(-2.2 * s, headCenter.dy - 10.2 * s),
      6.6 * s,
      outline,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(-2.4 * s, headCenter.dy - 11.4 * s),
        width: 7.4 * s,
        height: 4.5 * s,
      ),
      math.pi * 1.05,
      math.pi * 0.72,
      false,
      Paint()
        ..color = _hairSheen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..strokeCap = StrokeCap.round,
    );

    // Cute soft neck
    canvas.drawRect(
      Rect.fromCenter(center: Offset(0, bodyTopY + 0.5 * s), width: 5.2 * s, height: 4.2 * s),
      Paint()..color = CozyPalette.darken(_skinMom, 0.04),
    );

    // Chibi head with watercolor warmth shading
    _drawWatercolorHeadShade(canvas, headCenter, 11.2 * s, _skinMom);
    canvas.drawCircle(headCenter, 11.2 * s, outline);

    // Layered framing hair + wispy bangs
    final hair = Path()
      ..moveTo(-11.6 * s, headCenter.dy + 2.0 * s)
      ..quadraticBezierTo(-13.2 * s, headCenter.dy - 11.8 * s, 0, headCenter.dy - 11.8 * s)
      ..quadraticBezierTo(13.2 * s, headCenter.dy - 11.8 * s, 11.6 * s, headCenter.dy + 2.0 * s)
      ..quadraticBezierTo(9.0 * s, headCenter.dy - 4.8 * s, 4.6 * s, headCenter.dy - 4.6 * s)
      ..quadraticBezierTo(1.5 * s, headCenter.dy - 2.6 * s, -0.4 * s, headCenter.dy - 5.2 * s)
      ..quadraticBezierTo(-3.8 * s, headCenter.dy - 2.4 * s, -7.2 * s, headCenter.dy - 4.6 * s)
      ..quadraticBezierTo(-10.0 * s, headCenter.dy - 4.2 * s, -11.6 * s, headCenter.dy + 2.0 * s)
      ..close();
    canvas.drawPath(hair, Paint()..color = _hairDark);
    canvas.drawPath(hair, outline);

    // Glossy layered hair highlight curve
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(0, headCenter.dy - 5.4 * s),
        width: 17.5 * s,
        height: 8.0 * s,
      ),
      math.pi * 1.12,
      math.pi * 0.76,
      false,
      Paint()
        ..color = _hairSheen.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(-4.2 * s, headCenter.dy - 8.4 * s),
      1.2 * s,
      Paint()..color = CozyPalette.cream.withValues(alpha: 0.45),
    );

    // Signature terracotta ribbon bow clip
    final bowC = Offset(6.8 * s, headCenter.dy - 6.6 * s);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(bowC.dx - 2.3 * s, bowC.dy), width: 4.2 * s, height: 2.8 * s),
      Paint()..color = CozyPalette.terracotta,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(bowC.dx + 2.3 * s, bowC.dy), width: 4.2 * s, height: 2.8 * s),
      Paint()..color = CozyPalette.terracotta,
    );
    canvas.drawCircle(bowC, 1.45 * s, Paint()..color = CozyPalette.peach);

    // Expressive eyes with non-periodic double blinks + mood brows
    final happyClose = pose == CharacterPose.waving ||
        pose == CharacterPose.cooking ||
        pose == CharacterPose.huggingMilo;
    final blink = _isBlinking(timeSeconds, 0.7);
    _drawExpressiveFace(
      canvas,
      headCenter: headCenter,
      s: s,
      eyeSpacing: 4.1,
      eyeY: 1.0,
      eyeRadiusX: 1.85,
      eyeRadiusY: 2.3,
      hasLashes: true,
      blink: blink,
      happySquint: happyClose && ((timeSeconds * 0.5) % 3.2 < 0.55),
      sleepy: isSleepy,
      sparkleEyes: sparkleEyes || pose == CharacterPose.sippingKape,
      smileWidth: pose == CharacterPose.waving ? 5.2 : (isSleepy ? 3.4 : 4.2),
      openSmile: pose == CharacterPose.waving || pose == CharacterPose.huggingMilo,
    );

    // Floating rose heart during huggingMilo!
    if (pose == CharacterPose.huggingMilo) {
      final hp = (timeSeconds * 0.85) % 1.0;
      ParticleSystem.paintHeart(
        canvas,
        Offset(10.5 * s, headCenter.dy - 12.0 * s - hp * 10.0 * s),
        5.5 * s,
        CozyPalette.roseHeart.withValues(alpha: (1.0 - hp * 0.6).clamp(0.2, 0.95)),
      );
    }

    canvas.restore(); // undo facing/seat/sway

    // Un-mirrored crisp speech bubble above Mom when inline rendering is enabled
    if (showBubble && speechBubble != null && speechBubble.trim().isNotEmpty) {
      drawSpeechBubble(
        canvas,
        speechBubble.trim(),
        Offset(0, -61.5 * s - bob + seatDrop),
        s,
      );
    }

    canvas.restore();
  }

  static void _drawMomFrontArmAndProps(
    Canvas canvas, {
    required double s,
    required double bob,
    required double bodyTopY,
    required Color outfit,
    required Paint armPaint,
    required Paint outline,
    required CharacterPose pose,
    required bool holdingMug,
    required double timeSeconds,
    required double walkPhase,
  }) {
    final shoulder = Offset(8.0 * s, bodyTopY + 3.2 * s);

    void drawArmTo(double angle, {double len = 12.2}) {
      canvas.save();
      canvas.translate(shoulder.dx, shoulder.dy);
      canvas.rotate(angle);
      final arm = RRect.fromRectAndRadius(
        Rect.fromLTWH(-2.6 * s, -1.0 * s, 5.2 * s, len * s),
        Radius.circular(2.6 * s),
      );
      canvas.drawRRect(arm, armPaint);
      canvas.drawRRect(arm, outline);
      canvas.drawCircle(Offset(0, (len - 0.8) * s), 2.3 * s, Paint()..color = _skinMom);
      canvas.restore();
    }

    switch (pose) {
      case CharacterPose.walking:
        drawArmTo(math.sin(walkPhase) * 0.52);

      case CharacterPose.waving:
        final wave = math.sin(timeSeconds * 11.0) * 0.34;
        drawArmTo(-2.35 + wave, len: 12.8);
        final lp = _sepiaOutline(1.0 * s, alpha: 0.55);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(15.5 * s, bodyTopY - 6.5 * s), width: 10 * s, height: 10 * s),
          -1.1,
          0.9,
          false,
          lp,
        );

      case CharacterPose.sittingCouchPhone:
        drawArmTo(-0.72, len: 11.0);
        final phoneC = Offset(11.5 * s, bodyTopY + 9.2 * s);
        final tap = math.sin(timeSeconds * 6.5) * 0.8 * s;
        canvas.save();
        canvas.translate(phoneC.dx, phoneC.dy);
        canvas.rotate(-0.24);
        final phoneRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 6.2 * s, height: 9.2 * s),
          Radius.circular(1.6 * s),
        );
        canvas.drawRRect(phoneRect, Paint()..color = CozyPalette.blush);
        canvas.drawRRect(phoneRect, outline);
        final screenRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 4.5 * s, height: 6.8 * s),
          Radius.circular(1.0 * s),
        );
        canvas.drawRRect(screenRect, Paint()..color = const Color(0xFFFFF8DF));
        canvas.drawLine(
          Offset(-1.5 * s, -2.5 * s),
          Offset(1.4 * s, 1.5 * s),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.9)
            ..strokeWidth = 1.1 * s,
        );
        canvas.drawCircle(
          Offset.zero,
          7.0 * s,
          Paint()..color = const Color(0xFFFFF3C6).withValues(alpha: 0.28),
        );
        canvas.drawCircle(
          Offset(-1.2 * s, 1.2 * s + tap),
          1.7 * s,
          Paint()..color = _skinMom,
        );
        canvas.restore();

      case CharacterPose.sittingDeskBudget:
        final scribble = math.sin(timeSeconds * 9.0) * 1.4 * s;
        drawArmTo(-0.55 + scribble * 0.04, len: 11.2);
        final pad = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(11.8 * s, bodyTopY + 12.2 * s), width: 10.5 * s, height: 7.4 * s),
          Radius.circular(1.4 * s),
        );
        canvas.drawRRect(pad, Paint()..color = CozyPalette.cream);
        canvas.drawRRect(pad, outline);
        final lineP = Paint()
          ..color = CozyPalette.sage
          ..strokeWidth = 0.9 * s;
        canvas.drawLine(Offset(8.5 * s, bodyTopY + 10.5 * s), Offset(14.5 * s, bodyTopY + 10.5 * s), lineP);
        canvas.drawLine(Offset(8.5 * s, bodyTopY + 12.6 * s), Offset(13.2 * s, bodyTopY + 12.6 * s), lineP);
        canvas.drawLine(
          Offset(12.2 * s + scribble, bodyTopY + 11.6 * s),
          Offset(16.2 * s + scribble, bodyTopY + 5.8 * s),
          Paint()
            ..color = CozyPalette.goldStar
            ..strokeWidth = 1.9 * s
            ..strokeCap = StrokeCap.round,
        );

      case CharacterPose.cooking:
        final stirX = math.cos(timeSeconds * 5.6) * 2.2 * s;
        final stirY = math.sin(timeSeconds * 5.6) * 1.2 * s;
        drawArmTo(-0.58 + stirX * 0.06, len: 11.6);
        canvas.drawLine(
          Offset(12.2 * s + stirX, bodyTopY + 8.5 * s + stirY),
          Offset(18.0 * s + stirX * 0.4, bodyTopY + 18.0 * s + stirY),
          Paint()
            ..color = CozyPalette.honeyWood
            ..strokeWidth = 2.1 * s
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(18.3 * s + stirX * 0.4, bodyTopY + 18.6 * s + stirY),
            width: 5.5 * s,
            height: 3.4 * s,
          ),
          Paint()..color = CozyPalette.darken(CozyPalette.honeyWood, 0.14),
        );

      case CharacterPose.washingDishes:
        final scrub = math.sin(timeSeconds * 6.4) * 1.8 * s;
        final plateBob = math.sin(timeSeconds * 3.8) * 1.4 * s;
        drawArmTo(-0.76 + scrub * 0.03, len: 11.5);
        // Bobbing ceramic plate held in front + golden soapy sponge
        final plateC = Offset(6.8 * s, bodyTopY + 10.6 * s + plateBob);
        canvas.save();
        canvas.translate(plateC.dx, plateC.dy);
        canvas.rotate(-0.18 + scrub * 0.02);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 12.2 * s, height: 10.0 * s),
          Paint()..color = CozyPalette.cream,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 12.2 * s, height: 10.0 * s),
          outline,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 8.2 * s, height: 6.4 * s),
          _sepiaOutline(0.8 * s, alpha: 0.35),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(2.0 * s + scrub, -0.8 * s), width: 5.2 * s, height: 3.6 * s),
            Radius.circular(1.2 * s),
          ),
          Paint()..color = CozyPalette.butterYellow,
        );
        canvas.restore();
        ParticleSystem.paintSoapBubbles(
          canvas,
          Offset(plateC.dx + 2 * s, plateC.dy - 6.5 * s),
          s * 0.56,
          timeSeconds,
          count: 4,
        );

      case CharacterPose.tidyingToys:
        final reach = math.sin(timeSeconds * 4.5) * 1.8 * s;
        drawArmTo(-0.42 + reach * 0.05, len: 12.2);
        // Colorful wooden toy block Mom is tidying up!
        _drawBlock(
          canvas,
          Offset(11.6 * s, bodyTopY + 16.5 * s + reach * 0.5),
          5.8 * s,
          CozyPalette.goldStar,
          outline,
        );
        _drawBlock(
          canvas,
          Offset(16.6 * s, bodyTopY + 19.2 * s),
          5.0 * s,
          CozyPalette.skyBlue,
          outline,
        );

      case CharacterPose.sippingKape:
        // Raise mug gently toward lips every ~6s with curling steam wisps
        final cycle = timeSeconds % 6.0;
        final lift = cycle < 1.3
            ? (cycle / 1.3)
            : cycle < 2.6
                ? 1.0
                : cycle < 3.9
                    ? 1.0 - ((cycle - 2.6) / 1.3)
                    : 0.0;
        final smoothLift = lift * lift * (3.0 - 2.0 * lift);
        drawArmTo(-0.18 - smoothLift * 1.08, len: 11.4);
        final mugPos = Offset(
          10.6 * s - smoothLift * 5.4 * s,
          bodyTopY + 10.6 * s - smoothLift * 13.8 * s,
        );
        _drawCoffeeMug(canvas, mugPos, s, outline);
        ParticleSystem.paintSteam(
          canvas,
          Offset(mugPos.dx, mugPos.dy - 4.2 * s),
          s * 0.44,
          timeSeconds,
          count: 2,
        );

      case CharacterPose.wateringPlants:
        final tilt = math.sin(timeSeconds * 4.2) * 0.08;
        drawArmTo(-0.88 + tilt, len: 11.5);
        final canPos = Offset(15.0 * s, bodyTopY + 8.2 * s);
        canvas.save();
        canvas.translate(canPos.dx, canPos.dy);
        canvas.rotate(0.42 + tilt);
        canvas.drawLine(
          Offset(3.5 * s, -0.5 * s),
          Offset(11.0 * s, -5.2 * s),
          Paint()
            ..color = CozyPalette.sage
            ..strokeWidth = 2.5 * s
            ..strokeCap = StrokeCap.round,
        );
        final body = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 9.2 * s, height: 8.2 * s),
          Radius.circular(2.6 * s),
        );
        canvas.drawRRect(body, Paint()..color = CozyPalette.mint);
        canvas.drawRRect(body, outline);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(-1.5 * s, -3.5 * s), width: 7.5 * s, height: 6.5 * s),
          math.pi,
          math.pi,
          false,
          outline,
        );
        canvas.restore();
        for (var i = 0; i < 5; i++) {
          final p = ((timeSeconds * 2.2) + i * 0.2) % 1.0;
          final dx = 23.0 * s + p * 11.5 * s;
          final dy = bodyTopY + 9.0 * s + (p * p * 22.0 - p * 3.0) * s;
          canvas.drawCircle(
            Offset(dx, dy),
            (1.9 - p * 0.6) * s,
            Paint()..color = CozyPalette.skyBlue.withValues(alpha: (1.0 - p * 0.65).clamp(0.2, 0.95)),
          );
        }

      case CharacterPose.sweeping:
        drawArmTo(-0.35 + math.sin(timeSeconds * 6.0) * 0.28, len: 11.8);
        final sweep = math.sin(timeSeconds * 6.0);
        canvas.save();
        canvas.translate(10.5 * s + sweep * 2.5 * s, bodyTopY + 8.5 * s);
        canvas.rotate(-0.32 + sweep * 0.22);
        canvas.drawLine(
          Offset(0, -10.5 * s),
          Offset(0, 14.5 * s),
          Paint()
            ..color = CozyPalette.honeyWood
            ..strokeWidth = 2.4 * s
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, 13.5 * s), width: 6.2 * s, height: 3.4 * s),
            Radius.circular(1.0 * s),
          ),
          Paint()..color = CozyPalette.terracotta,
        );
        final fan = Path()
          ..moveTo(-2.8 * s, 15.0 * s)
          ..lineTo(-9.0 * s, 25.0 * s)
          ..quadraticBezierTo(0, 27.0 * s, 9.0 * s, 25.0 * s)
          ..lineTo(2.8 * s, 15.0 * s)
          ..close();
        canvas.drawPath(fan, Paint()..color = CozyPalette.warmAmber);
        canvas.drawPath(fan, outline);
        canvas.restore();
        final puff = (timeSeconds * 2.4) % 1.0;
        canvas.drawCircle(
          Offset(19.0 * s + sweep * 3.0 * s, -2.5 * s - puff * 4.0 * s),
          (2.2 + puff * 2.0) * s,
          Paint()..color = CozyPalette.creamWarm.withValues(alpha: (1.0 - puff) * 0.65),
        );

      case CharacterPose.laundry:
        final fold = math.sin(timeSeconds * 4.8) * 1.4 * s;
        drawArmTo(-0.56, len: 11.4);
        _drawLaundryBasket(canvas, Offset(4.5 * s, bodyTopY + 13.2 * s), fold, s, outline);

      case CharacterPose.foldingLaundry:
        final fold = math.sin(timeSeconds * 4.2) * 1.5 * s;
        drawArmTo(-0.68, len: 11.2);
        // Two-handed pastel towel stack held out front!
        final stackC = Offset(2.8 * s, bodyTopY + 10.5 * s + fold * 0.35);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: stackC + Offset(0, 3.6 * s), width: 14.5 * s, height: 4.8 * s),
            Radius.circular(2.0 * s),
          ),
          Paint()..color = CozyPalette.skyBlue,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: stackC + Offset(0, 3.6 * s), width: 14.5 * s, height: 4.8 * s),
            Radius.circular(2.0 * s),
          ),
          outline,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: stackC + Offset(0.5 * s, -0.8 * s), width: 13.4 * s, height: 4.6 * s),
            Radius.circular(2.0 * s),
          ),
          Paint()..color = CozyPalette.peach,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: stackC + Offset(0.5 * s, -0.8 * s), width: 13.4 * s, height: 4.6 * s),
            Radius.circular(2.0 * s),
          ),
          outline,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: stackC + Offset(-0.4 * s, -5.0 * s + fold * 0.25), width: 12.2 * s, height: 4.2 * s),
            Radius.circular(1.8 * s),
          ),
          Paint()..color = CozyPalette.cream,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: stackC + Offset(-0.4 * s, -5.0 * s + fold * 0.25), width: 12.2 * s, height: 4.2 * s),
            Radius.circular(1.8 * s),
          ),
          outline,
        );

      case CharacterPose.carryingMilo:
      case CharacterPose.huggingMilo:
        final cuddle = math.sin(timeSeconds * 3.0) * 0.9 * s;
        // Tiny smiling chibi Milo cradled warmly in Mom's arms!
        final miloC = Offset(5.4 * s, bodyTopY + 7.2 * s + cuddle);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(miloC.dx, miloC.dy + 6.5 * s), width: 9.8 * s, height: 8.6 * s),
            Radius.circular(3.5 * s),
          ),
          Paint()..color = CozyPalette.skyBlue,
        );
        _drawWatercolorHeadShade(canvas, miloC, 6.2 * s, _skinToddler);
        canvas.drawCircle(miloC, 6.2 * s, outline);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(miloC.dx, miloC.dy - 1.2 * s), width: 12.2 * s, height: 10.2 * s),
          math.pi * 0.92,
          math.pi * 1.16,
          true,
          Paint()..color = _hairSoft,
        );
        canvas.drawCircle(Offset(miloC.dx - 1.8 * s, miloC.dy + 0.8 * s), 0.9 * s, Paint()..color = _eyeCocoa);
        canvas.drawCircle(Offset(miloC.dx + 1.8 * s, miloC.dy + 0.8 * s), 0.9 * s, Paint()..color = _eyeCocoa);
        drawArmTo(-0.82, len: 11.4);

      case CharacterPose.readingBook:
        drawArmTo(-0.62, len: 11.2);
        _drawOpenBook(canvas, Offset(6.5 * s, bodyTopY + 10.2 * s), s, outline, timeSeconds);

      case CharacterPose.carryingBayong:
        final swing = math.sin(walkPhase) * 0.25;
        drawArmTo(-0.34 + swing, len: 10.6);
        _drawBayong(canvas, Offset(12.2 * s, bodyTopY + 13.0 * s + swing * 2.5 * s), s, outline);

      case CharacterPose.idle:
        drawArmTo(-0.08);
        if (holdingMug) {
          _drawCoffeeMug(canvas, Offset(12.2 * s, bodyTopY + 13.4 * s), s, outline);
          ParticleSystem.paintSteam(
            canvas,
            Offset(12.2 * s, bodyTopY + 9.2 * s),
            s * 0.36,
            timeSeconds,
            count: 2,
          );
        }
    }
  }

  static void _drawLaundryBasket(
    Canvas canvas,
    Offset center,
    double fold,
    double s,
    Paint outline,
  ) {
    final bx = center.dx;
    final by = center.dy;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(bx - 1.5 * s, by - 5.2 * s + fold * 0.3), width: 10.8 * s, height: 4.5 * s),
        Radius.circular(2.0 * s),
      ),
      Paint()..color = CozyPalette.skyBlue,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(bx + 1.2 * s, by - 8.2 * s + fold * 0.5), width: 9.4 * s, height: 4.0 * s),
        Radius.circular(2.0 * s),
      ),
      Paint()..color = CozyPalette.peach,
    );
    final basket = Path()
      ..moveTo(bx - 8.2 * s, by - 4.0 * s)
      ..lineTo(bx + 8.2 * s, by - 4.0 * s)
      ..lineTo(bx + 6.4 * s, by + 5.8 * s)
      ..lineTo(bx - 6.4 * s, by + 5.8 * s)
      ..close();
    canvas.drawPath(basket, Paint()..color = const Color(0xFFE7D0B5));
    canvas.drawPath(basket, outline);
    final weaveP = _sepiaOutline(0.75 * s, alpha: 0.38);
    canvas.drawLine(Offset(bx - 7.4 * s, by - 0.5 * s), Offset(bx + 7.4 * s, by - 0.5 * s), weaveP);
    canvas.drawLine(Offset(bx - 6.8 * s, by + 2.6 * s), Offset(bx + 6.8 * s, by + 2.6 * s), weaveP);
  }

  static void _drawCoffeeMug(Canvas canvas, Offset center, double s, Paint outline) {
    final mugRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: 6.2 * s, height: 6.5 * s),
      Radius.circular(1.6 * s),
    );
    canvas.drawRRect(mugRect, Paint()..color = CozyPalette.cream);
    canvas.drawRRect(mugRect, outline);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(center.dx + 3.2 * s, center.dy), width: 3.2 * s, height: 3.6 * s),
      -math.pi * 0.5,
      math.pi,
      false,
      outline,
    );
  }

  static void _drawOpenBook(
    Canvas canvas,
    Offset center,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final flutter = math.sin(timeSeconds * 1.4) * 0.6 * s;
    final leftPage = Path()
      ..moveTo(center.dx, center.dy + 3.2 * s)
      ..lineTo(center.dx - 7.6 * s, center.dy + 1.8 * s)
      ..lineTo(center.dx - 7.6 * s, center.dy - 5.8 * s)
      ..lineTo(center.dx, center.dy - 4.4 * s + flutter)
      ..close();
    final rightPage = Path()
      ..moveTo(center.dx, center.dy + 3.2 * s)
      ..lineTo(center.dx + 7.6 * s, center.dy + 1.8 * s)
      ..lineTo(center.dx + 7.6 * s, center.dy - 5.8 * s)
      ..lineTo(center.dx, center.dy - 4.4 * s + flutter)
      ..close();
    canvas.drawPath(leftPage, Paint()..color = CozyPalette.cream);
    canvas.drawPath(rightPage, Paint()..color = CozyPalette.creamWarm);
    canvas.drawPath(leftPage, outline);
    canvas.drawPath(rightPage, outline);
    canvas.drawLine(
      Offset(center.dx - 5.8 * s, center.dy - 2.6 * s),
      Offset(center.dx - 1.6 * s, center.dy - 2.0 * s),
      _sepiaOutline(0.7 * s, alpha: 0.42),
    );
    canvas.drawLine(
      Offset(center.dx + 1.6 * s, center.dy - 2.0 * s),
      Offset(center.dx + 5.8 * s, center.dy - 2.6 * s),
      _sepiaOutline(0.7 * s, alpha: 0.42),
    );
  }

  static void _drawBayong(Canvas canvas, Offset center, double s, Paint outline) {
    canvas.drawArc(
      Rect.fromCenter(center: Offset(center.dx, center.dy - 6.5 * s), width: 7.5 * s, height: 8.5 * s),
      math.pi,
      math.pi,
      false,
      _sepiaOutline(1.5 * s, alpha: 0.68),
    );
    canvas.drawCircle(
      Offset(center.dx - 3.2 * s, center.dy - 5.2 * s),
      2.9 * s,
      Paint()..color = CozyPalette.leafGreen,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx + 2.8 * s, center.dy - 4.8 * s), width: 5.0 * s, height: 3.6 * s),
      Paint()..color = CozyPalette.goldStar,
    );
    final bag = Path()
      ..moveTo(center.dx - 6.2 * s, center.dy - 3.8 * s)
      ..lineTo(center.dx + 6.2 * s, center.dy - 3.8 * s)
      ..lineTo(center.dx + 4.8 * s, center.dy + 6.2 * s)
      ..lineTo(center.dx - 4.8 * s, center.dy + 6.2 * s)
      ..close();
    canvas.drawPath(bag, Paint()..color = const Color(0xFFE7C79B));
    canvas.drawPath(bag, outline);
    final stripeP = Paint()..color = CozyPalette.terracotta.withValues(alpha: 0.65);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(center.dx, center.dy + 1.0 * s), width: 9.8 * s, height: 2.2 * s),
      stripeP,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - 3.6 * s),
      Offset(center.dx, center.dy + 6.0 * s),
      _sepiaOutline(0.75 * s, alpha: 0.36),
    );
  }

  static void _drawSlipper(Canvas canvas, Offset center, double s, Color accent) {
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 6.8 * s, height: 3.8 * s),
      Paint()..color = CozyPalette.creamWarm,
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(center.dx, center.dy - 0.5 * s), width: 5.2 * s, height: 2.6 * s),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = CozyPalette.darken(accent, 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * s,
    );
  }

  /// Paints adorable Toddler (Milo) with big glossy chibi eyes, watercolor
  /// warmth shading, breathing Zzz notes when napping, soap bubbles when bathing,
  /// expressive poses, and optional un-mirrored mood bubble.
  static void paintToddler(
    Canvas canvas,
    Offset footCenter,
    double tileW,
    double timeSeconds, {
    required bool isNapping,
    required String moodBubble,
    bool showBubble = true,
    ToddlerPose pose = ToddlerPose.playingBlocks,
    bool facingLeft = false,
    bool isBathing = false,
    Offset shadowOffset = Offset.zero,
  }) {
    final s = tileW / 54.0;
    final effectivePose = isNapping ? ToddlerPose.napping : pose;
    final outline = _sepiaOutline(1.15 * s, alpha: 0.68);

    canvas.save();
    canvas.translate(footCenter.dx, footCenter.dy);

    // Soft grounded shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(shadowOffset.dx, 1.2 * s + shadowOffset.dy),
        width: (effectivePose == ToddlerPose.napping ? 26 : 18) * s,
        height: 8.2 * s,
      ),
      Paint()..color = CozyPalette.shadowSoft.withValues(alpha: 0.22),
    );

    if (effectivePose == ToddlerPose.napping) {
      final breath = math.sin(timeSeconds * 1.9) * 0.95 * s;
      final pillow = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-8.0 * s, -7.2 * s), width: 10 * s, height: 6.5 * s),
        Radius.circular(3.0 * s),
      );
      canvas.drawRRect(pillow, Paint()..color = CozyPalette.cream);
      canvas.drawRRect(pillow, outline);
      final mat = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(2.0 * s, -4.6 * s - breath * 0.4),
          width: 22 * s,
          height: 10.5 * s + breath,
        ),
        Radius.circular(5.2 * s),
      );
      canvas.drawRRect(mat, Paint()..color = CozyPalette.sageLight);
      canvas.drawRRect(mat, outline);
      canvas.drawCircle(Offset(4.0 * s, -5.2 * s - breath * 0.5), 1.3 * s, Paint()..color = CozyPalette.butterYellow);
      canvas.drawCircle(Offset(8.5 * s, -3.5 * s - breath * 0.4), 1.1 * s, Paint()..color = CozyPalette.blush);

      final hc = Offset(-6.5 * s, -10.2 * s - breath * 0.35);
      _drawWatercolorHeadShade(canvas, hc, 8.2 * s, _skinToddler);
      canvas.drawCircle(hc, 8.2 * s, outline);
      canvas.drawArc(
        Rect.fromCenter(center: Offset(hc.dx, hc.dy - 1.5 * s), width: 16.4 * s, height: 14.0 * s),
        math.pi * 0.92,
        math.pi * 1.16,
        true,
        Paint()..color = _hairSoft,
      );
      canvas.drawCircle(Offset(-9.5 * s, -17.2 * s - breath * 0.3), 3.0 * s, Paint()..color = _hairSoft);
      final zs = _sepiaOutline(1.15 * s, alpha: 0.85);
      canvas.drawArc(
        Rect.fromCenter(center: Offset(hc.dx - 2.6 * s, hc.dy + 0.5 * s), width: 3.1 * s, height: 2.0 * s),
        0.1,
        math.pi - 0.2,
        false,
        zs,
      );
      canvas.drawArc(
        Rect.fromCenter(center: Offset(hc.dx + 2.6 * s, hc.dy + 0.5 * s), width: 3.1 * s, height: 2.0 * s),
        0.1,
        math.pi - 0.2,
        false,
        zs,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(hc.dx - 4.5 * s, hc.dy + 2.5 * s), width: 2.8 * s, height: 1.6 * s),
        Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.34),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(hc.dx + 4.5 * s, hc.dy + 2.5 * s), width: 2.8 * s, height: 1.6 * s),
        Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.34),
      );

      // Gentle staggered breathing Zzz notes drifting softly upward
      for (var i = 0; i < 3; i++) {
        final zPhase = ((timeSeconds * 0.48) + i * 0.33) % 1.0;
        final alpha = math.sin(zPhase * math.pi).clamp(0.0, 1.0) * 0.88;
        final letter = i == 0 ? 'Z' : 'z';
        _drawFloatingText(
          canvas,
          letter,
          Offset(
            2.0 * s + i * 4.2 * s + math.sin(timeSeconds * 2.0 + i) * 2.0 * s,
            -18.0 * s - zPhase * 18.0 * s,
          ),
          (10.8 - i * 1.4) * s,
          CozyPalette.lavenderNight.withValues(alpha: alpha),
        );
      }
      canvas.restore();
      return;
    }

    final isToddling = effectivePose == ToddlerPose.toddling;
    final isSeated = effectivePose == ToddlerPose.playingBlocks;
    final waddle = isToddling ? math.sin(timeSeconds * 8.5) * 0.11 : 0.0;
    final bounce = isToddling
        ? (math.sin(timeSeconds * 8.5).abs() * 2.2 * s)
        : (math.sin(timeSeconds * 4.0).abs() * 1.4 * s);
    final sitDrop = isSeated ? 3.2 * s : 0.0;

    canvas.save();
    if (facingLeft) {
      canvas.scale(-1, 1);
    }
    canvas.translate(0, sitDrop);
    canvas.rotate(waddle);

    final step = isToddling ? math.sin(timeSeconds * 8.5) * 3.0 * s : 0.0;
    if (isSeated) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-6.5 * s, -3.5 * s), width: 5.5 * s, height: 3.6 * s),
        Paint()..color = const Color(0xFFFFE0B5),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(6.5 * s, -3.5 * s), width: 5.5 * s, height: 3.6 * s),
        Paint()..color = const Color(0xFFFFE0B5),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(-3.5 * s + step, -1.7 * s), width: 5.0 * s, height: 3.5 * s),
        Paint()..color = const Color(0xFFFFE0B5),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(3.5 * s - step, -1.7 * s), width: 5.0 * s, height: 3.5 * s),
        Paint()..color = const Color(0xFFFFE0B5),
      );
    }

    final shorts = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -6.4 * s - bounce * 0.4), width: 13.8 * s, height: 7.5 * s),
      Radius.circular(3.2 * s),
    );
    canvas.drawRRect(shorts, Paint()..color = CozyPalette.skyBlue);
    canvas.drawRRect(shorts, outline);

    final tee = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -12.6 * s - bounce * 0.6), width: 15.2 * s, height: 10.6 * s),
      Radius.circular(4.5 * s),
    );
    canvas.drawRRect(
      tee,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(CozyPalette.peach, CozyPalette.cream, 0.25)!,
            CozyPalette.peach,
          ],
        ).createShader(tee.outerRect),
    );
    canvas.drawRRect(tee, outline);
    canvas.drawCircle(
      Offset(0, -13.0 * s - bounce * 0.6),
      2.0 * s,
      Paint()..color = CozyPalette.butterYellow,
    );

    switch (effectivePose) {
      case ToddlerPose.playingBlocks:
        final lift = (math.sin(timeSeconds * 4.5) + 1.0) * 0.5;
        final bx = 11.2 * s;
        final by = -3.8 * s;
        _drawBlock(canvas, Offset(bx, by), 5.6 * s, CozyPalette.terracotta, outline);
        _drawBlock(canvas, Offset(bx + 0.5 * s, by - 5.4 * s), 5.2 * s, CozyPalette.skyBlue, outline);
        _drawBlock(
          canvas,
          Offset(bx - 0.6 * s, by - 10.8 * s - lift * 3.8 * s),
          5.0 * s,
          CozyPalette.goldStar,
          outline,
        );
        canvas.drawCircle(
          Offset(8.2 * s, -11.5 * s - lift * 3.0 * s),
          2.6 * s,
          Paint()..color = CozyPalette.peach,
        );
      case ToddlerPose.huggingPlushie:
        final sway = math.sin(timeSeconds * 3.0) * 1.1 * s;
        final bearC = Offset(6.5 * s + sway, -11.5 * s);
        canvas.drawCircle(Offset(bearC.dx - 3.6 * s, bearC.dy - 4.2 * s), 2.1 * s, Paint()..color = const Color(0xFFA97B55));
        canvas.drawCircle(Offset(bearC.dx + 3.6 * s, bearC.dy - 4.2 * s), 2.1 * s, Paint()..color = const Color(0xFFA97B55));
        canvas.drawOval(Rect.fromCenter(center: Offset(bearC.dx, bearC.dy + 3.0 * s), width: 8.6 * s, height: 7.5 * s), Paint()..color = const Color(0xFFB88862));
        canvas.drawCircle(Offset(bearC.dx, bearC.dy - 1.4 * s), 4.6 * s, Paint()..color = const Color(0xFFB88862));
        canvas.drawCircle(Offset(bearC.dx, bearC.dy - 1.4 * s), 4.6 * s, outline);
        canvas.drawOval(Rect.fromCenter(center: Offset(bearC.dx, bearC.dy - 0.4 * s), width: 3.4 * s, height: 2.3 * s), Paint()..color = CozyPalette.creamWarm);
        canvas.drawCircle(Offset(bearC.dx, bearC.dy - 0.9 * s), 0.75 * s, Paint()..color = _eyeCocoa);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(4.5 * s, -10.8 * s), width: 7.5 * s, height: 3.6 * s),
            Radius.circular(1.8 * s),
          ),
          Paint()..color = CozyPalette.peach,
        );
      case ToddlerPose.waving:
        final wave = math.sin(timeSeconds * 11.5) * 0.35;
        canvas.save();
        canvas.translate(7.5 * s, -14.5 * s - bounce * 0.6);
        canvas.rotate(-2.2 + wave);
        final arm = RRect.fromRectAndRadius(
          Rect.fromLTWH(-2.1 * s, -1.0 * s, 4.2 * s, 8.8 * s),
          Radius.circular(2.1 * s),
        );
        canvas.drawRRect(arm, Paint()..color = CozyPalette.peach);
        canvas.drawRRect(arm, outline);
        canvas.restore();
      case ToddlerPose.toddling:
        canvas.drawOval(
          Rect.fromCenter(center: Offset(-9.2 * s, -13.5 * s - bounce), width: 5.0 * s, height: 3.8 * s),
          Paint()..color = CozyPalette.peach,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(9.2 * s, -13.5 * s - bounce), width: 5.0 * s, height: 3.8 * s),
          Paint()..color = CozyPalette.peach,
        );
      case ToddlerPose.napping:
        break;
    }

    final headCenter = Offset(0, -24.8 * s - bounce);
    _drawWatercolorHeadShade(canvas, headCenter, 9.8 * s, _skinToddler);
    canvas.drawCircle(headCenter, 9.8 * s, outline);

    final hair = Path()
      ..moveTo(-9.6 * s, headCenter.dy + 0.2 * s)
      ..quadraticBezierTo(-10.4 * s, headCenter.dy - 10.2 * s, 0, headCenter.dy - 10.0 * s)
      ..quadraticBezierTo(10.4 * s, headCenter.dy - 10.2 * s, 9.6 * s, headCenter.dy + 0.2 * s)
      ..quadraticBezierTo(6.2 * s, headCenter.dy - 4.6 * s, 2.5 * s, headCenter.dy - 3.6 * s)
      ..quadraticBezierTo(0.2 * s, headCenter.dy - 2.0 * s, -2.5 * s, headCenter.dy - 4.2 * s)
      ..quadraticBezierTo(-6.2 * s, headCenter.dy - 3.6 * s, -9.6 * s, headCenter.dy + 0.2 * s)
      ..close();
    canvas.drawPath(hair, Paint()..color = _hairSoft);
    canvas.drawPath(hair, outline);

    canvas.drawArc(
      Rect.fromCenter(center: Offset(0, headCenter.dy - 5.2 * s), width: 13.5 * s, height: 5.5 * s),
      math.pi * 1.15,
      math.pi * 0.72,
      false,
      Paint()
        ..color = _hairSheen.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..strokeCap = StrokeCap.round,
    );

    final tuft = Path()
      ..moveTo(-1.4 * s, headCenter.dy - 9.0 * s)
      ..quadraticBezierTo(-5.0 * s, headCenter.dy - 14.8 * s, 1.8 * s, headCenter.dy - 13.6 * s)
      ..quadraticBezierTo(5.6 * s, headCenter.dy - 12.2 * s, 1.8 * s, headCenter.dy - 8.9 * s)
      ..close();
    canvas.drawPath(tuft, Paint()..color = _hairSoft);
    canvas.drawPath(tuft, outline);

    final blink = _isBlinking(timeSeconds, 1.4);
    _drawExpressiveFace(
      canvas,
      headCenter: headCenter,
      s: s,
      eyeSpacing: 3.5,
      eyeY: 1.4,
      eyeRadiusX: 1.8,
      eyeRadiusY: 2.25,
      hasLashes: false,
      blink: blink,
      happySquint: effectivePose == ToddlerPose.huggingPlushie,
      sparkleEyes: effectivePose == ToddlerPose.waving || isBathing,
      smileWidth: 4.0,
      openSmile: effectivePose == ToddlerPose.waving,
    );

    canvas.restore(); // undo facing/seat/waddle

    if (isBathing) {
      ParticleSystem.paintSoapBubbles(
        canvas,
        Offset(0, -18.0 * s - bounce),
        s * 0.72,
        timeSeconds,
        count: 5,
      );
    }

    if (showBubble && moodBubble.isNotEmpty) {
      final bob = math.sin(timeSeconds * 2.5) * 1.6 * s;
      final label = truncateGraphemes(moodBubble, 16);
      drawSpeechBubble(
        canvas,
        label,
        Offset(0, -47.0 * s - bounce + sitDrop + bob),
        s,
      );
    }

    canvas.restore();
  }

  static void _drawBlock(Canvas canvas, Offset center, double size, Color color, Paint outline) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size, height: size),
      Radius.circular(size * 0.2),
    );
    canvas.drawRRect(rect, Paint()..color = color);
    canvas.drawRRect(rect, outline);
  }

  /// Paints Husband (Paolo) with neat '90s hair, collared work polo (morning or
  /// while walking home before arrival) or relaxed home tee (evening), expressive
  /// chibi face, room-specific props, and optional speech bubble.
  static void paintHusband(
    Canvas canvas,
    Offset footCenter,
    double tileW,
    double timeSeconds, {
    required int minuteOfDay,
    CharacterPose pose = CharacterPose.idle,
    bool facingLeft = false,
    String? speechBubble,
    bool showBubble = true,
    bool carryingBag = false,
    bool? wearingWorkOutfit,
    bool sparkleEyes = false,
    Offset shadowOffset = Offset.zero,
  }) {
    final s = tileW / 54.0;
    final isWalking = pose == CharacterPose.walking || pose == CharacterPose.carryingBayong;
    final isKneeling = pose == CharacterPose.tidyingToys;
    final walkPhase = timeSeconds * 7.8;
    final bob = isWalking
        ? (math.sin(walkPhase).abs() * 2.4 * s)
        : (math.sin(timeSeconds * 2.1 + 1.0) * 1.05 * s);
    final outline = _sepiaOutline(1.2 * s, alpha: 0.68);
    final isWorkWear = wearingWorkOutfit ?? (minuteOfDay < 1015);
    final isEvening = minuteOfDay >= 1015;
    final shirtColor = isWorkWear ? CozyPalette.sage : const Color(0xFFE6C8A5);
    final showBag = carryingBag;
    final dropY = isKneeling ? 5.2 * s : 0.0;

    canvas.save();
    canvas.translate(footCenter.dx, footCenter.dy);

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(shadowOffset.dx, 1.2 * s + shadowOffset.dy),
        width: 23 * s,
        height: 9.2 * s,
      ),
      Paint()..color = CozyPalette.shadowSoft.withValues(alpha: 0.22),
    );

    canvas.save();
    if (facingLeft) {
      canvas.scale(-1, 1);
    }
    canvas.translate(0, dropY);

    final step = isWalking ? math.sin(walkPhase) * 4.2 * s : 0.0;
    for (final (dx, swing) in [(-3.7 * s, step), (3.7 * s, -step)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(dx + swing * 0.55, (isKneeling ? -6.5 : -8.5) * s),
            width: 6.4 * s,
            height: (isKneeling ? 9.5 : 13.5) * s,
          ),
          Radius.circular(2.6 * s),
        ),
        Paint()..color = const Color(0xFF707C92),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(dx + swing * 0.55, (isKneeling ? -6.5 : -8.5) * s),
            width: 6.4 * s,
            height: (isKneeling ? 9.5 : 13.5) * s,
          ),
          Radius.circular(2.6 * s),
        ),
        outline,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(dx + swing, -1.6 * s), width: 6.8 * s, height: 3.8 * s),
        Paint()..color = isWorkWear ? const Color(0xFF6B4C3B) : CozyPalette.creamWarm,
      );
    }

    final shirt = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -24.2 * s - bob), width: 18.8 * s, height: 18.2 * s),
      Radius.circular(5.2 * s),
    );
    canvas.drawRRect(
      shirt,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(shirtColor, CozyPalette.cream, 0.20)!,
            shirtColor,
            CozyPalette.darken(shirtColor, 0.08),
          ],
        ).createShader(shirt.outerRect),
    );
    canvas.drawRRect(shirt, outline);

    final collar = Path()
      ..moveTo(-4.5 * s, -32.6 * s - bob)
      ..lineTo(0, -27.2 * s - bob)
      ..lineTo(4.5 * s, -32.6 * s - bob)
      ..close();
    canvas.drawPath(collar, Paint()..color = CozyPalette.cream);
    canvas.drawCircle(Offset(0, -25.2 * s - bob), 0.9 * s, Paint()..color = CozyPalette.honeyWood);

    // Back arm
    final backAngle = switch (pose) {
      CharacterPose.readingBook || CharacterPose.foldingLaundry => -0.62,
      CharacterPose.tidyingToys => -0.45,
      CharacterPose.walking || CharacterPose.carryingBayong => -math.sin(walkPhase) * 0.42,
      _ => 0.08,
    };
    canvas.save();
    canvas.translate(-10.0 * s + (backAngle < -0.3 ? 3.5 * s : 0.0), -29.8 * s - bob);
    canvas.rotate(backAngle);
    final backArm = RRect.fromRectAndRadius(
      Rect.fromLTWH(-2.4 * s, -0.5 * s, 4.8 * s, 12.2 * s),
      Radius.circular(2.4 * s),
    );
    canvas.drawRRect(backArm, Paint()..color = CozyPalette.darken(shirtColor, 0.04));
    canvas.drawRRect(backArm, outline);
    canvas.drawCircle(Offset(0, 11.4 * s), 2.2 * s, Paint()..color = _skinDad);
    canvas.restore();

    // Front arm
    final kapeLift = pose == CharacterPose.sippingKape
        ? (() {
            final c = (timeSeconds + 2.4) % 6.0;
            final l = c < 1.2
                ? c / 1.2
                : c < 2.4
                    ? 1.0
                    : c < 3.6
                        ? 1.0 - (c - 2.4) / 1.2
                        : 0.0;
            return l * l * (3.0 - 2.0 * l);
          })()
        : 0.0;
    canvas.save();
    canvas.translate(10.0 * s, -29.8 * s - bob);
    final frontAngle = pose == CharacterPose.waving
        ? -2.3 + math.sin(timeSeconds * 11.0) * 0.34
        : pose == CharacterPose.sippingKape
            ? -0.22 - kapeLift * 0.96
            : pose == CharacterPose.readingBook || pose == CharacterPose.foldingLaundry
                ? -0.62
                : pose == CharacterPose.tidyingToys
                    ? -0.42 + math.sin(timeSeconds * 4.2) * 0.14
                    : isWalking
                        ? math.sin(walkPhase) * 0.45
                        : -0.06;
    canvas.rotate(frontAngle);
    final frontArm = RRect.fromRectAndRadius(
      Rect.fromLTWH(-2.4 * s, -0.5 * s, 4.8 * s, 12.2 * s),
      Radius.circular(2.4 * s),
    );
    canvas.drawRRect(frontArm, Paint()..color = shirtColor);
    canvas.drawRRect(frontArm, outline);
    canvas.drawCircle(Offset(0, 11.4 * s), 2.2 * s, Paint()..color = _skinDad);
    canvas.restore();

    // Pose-specific props
    if (showBag) {
      final bag = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(13.2 * s, -15.5 * s - bob), width: 9.2 * s, height: 11.2 * s),
        Radius.circular(1.8 * s),
      );
      canvas.drawRRect(bag, Paint()..color = CozyPalette.honeyWood);
      canvas.drawRRect(bag, outline);
      if (isEvening) {
        canvas.drawCircle(
          Offset(12.0 * s, -22.2 * s - bob),
          3.1 * s,
          Paint()..color = CozyPalette.leafGreen,
        );
        canvas.drawCircle(
          Offset(14.8 * s, -21.8 * s - bob),
          2.2 * s,
          Paint()..color = CozyPalette.sage,
        );
      } else {
        canvas.drawRect(
          Rect.fromCenter(center: Offset(13.2 * s, -18.2 * s - bob), width: 9.0 * s, height: 2.0 * s),
          Paint()..color = CozyPalette.windowFrame,
        );
      }
    } else if (pose == CharacterPose.sippingKape) {
      final mugPos = Offset(
        11.2 * s - kapeLift * 4.8 * s,
        -19.2 * s - bob - kapeLift * 13.5 * s,
      );
      _drawCoffeeMug(canvas, mugPos, s, outline);
      ParticleSystem.paintSteam(
        canvas,
        Offset(mugPos.dx, mugPos.dy - 4.2 * s),
        s * 0.42,
        timeSeconds + 1.2,
        count: 2,
      );
    } else if (pose == CharacterPose.readingBook) {
      _drawOpenBook(canvas, Offset(3.5 * s, -20.5 * s - bob), s, outline, timeSeconds);
    } else if (pose == CharacterPose.tidyingToys) {
      _drawBlock(canvas, Offset(11.4 * s, -13.0 * s - bob), 5.2 * s, CozyPalette.terracotta, outline);
      _drawBlock(canvas, Offset(16.2 * s, -10.8 * s - bob), 4.6 * s, CozyPalette.goldStar, outline);
    } else if (pose == CharacterPose.foldingLaundry) {
      final fold = math.sin(timeSeconds * 4.2) * 1.2 * s;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(2.0 * s, -18.5 * s - bob + fold * 0.3), width: 13.2 * s, height: 4.4 * s),
          Radius.circular(1.8 * s),
        ),
        Paint()..color = CozyPalette.sageLight,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(2.4 * s, -22.5 * s - bob + fold * 0.3), width: 12.0 * s, height: 4.2 * s),
          Radius.circular(1.8 * s),
        ),
        Paint()..color = CozyPalette.cream,
      );
    } else if (!isEvening && pose != CharacterPose.waving) {
      final mugPos = Offset(-12.2 * s, -19.2 * s - bob);
      _drawCoffeeMug(canvas, mugPos, s, outline);
      ParticleSystem.paintSteam(canvas, Offset(mugPos.dx, mugPos.dy - 4.2 * s), s * 0.35, timeSeconds, count: 2);
    }

    final headCenter = Offset(0, -41.5 * s - bob);
    _drawWatercolorHeadShade(canvas, headCenter, 11.0 * s, _skinDad);
    canvas.drawCircle(headCenter, 11.0 * s, outline);

    final hair = Path()
      ..moveTo(-10.8 * s, headCenter.dy + 0.5 * s)
      ..quadraticBezierTo(-11.8 * s, headCenter.dy - 12.2 * s, 0, headCenter.dy - 11.8 * s)
      ..quadraticBezierTo(11.8 * s, headCenter.dy - 12.2 * s, 10.8 * s, headCenter.dy + 0.5 * s)
      ..quadraticBezierTo(6.8 * s, headCenter.dy - 5.8 * s, 0.8 * s, headCenter.dy - 4.4 * s)
      ..quadraticBezierTo(-1.2 * s, headCenter.dy - 6.8 * s, -4.5 * s, headCenter.dy - 4.8 * s)
      ..quadraticBezierTo(-8.2 * s, headCenter.dy - 4.2 * s, -10.8 * s, headCenter.dy + 0.5 * s)
      ..close();
    canvas.drawPath(hair, Paint()..color = _hairDark);
    canvas.drawPath(hair, outline);

    canvas.drawArc(
      Rect.fromCenter(center: Offset(0.5 * s, headCenter.dy - 6.2 * s), width: 15.0 * s, height: 6.8 * s),
      math.pi * 1.15,
      math.pi * 0.72,
      false,
      Paint()
        ..color = _hairSheen.withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s
        ..strokeCap = StrokeCap.round,
    );

    final blink = _isBlinking(timeSeconds, 2.1);
    _drawExpressiveFace(
      canvas,
      headCenter: headCenter,
      s: s,
      eyeSpacing: 3.9,
      eyeY: 1.0,
      eyeRadiusX: 1.7,
      eyeRadiusY: 2.05,
      hasLashes: false,
      blink: blink,
      happySquint: pose == CharacterPose.waving,
      sparkleEyes: sparkleEyes || pose == CharacterPose.waving,
      smileWidth: 4.8,
      openSmile: pose == CharacterPose.waving,
    );

    canvas.restore(); // undo mirror/kneel

    if (showBubble && speechBubble != null && speechBubble.trim().isNotEmpty) {
      drawSpeechBubble(
        canvas,
        speechBubble.trim(),
        Offset(0, -64.5 * s - bob + dropY),
        s,
      );
    }

    canvas.restore();
  }

  /// Draws glossy dark-cocoa anime/chibi eyes with mood-driven droop/sparkles,
  /// soft arched brows, radial rosy cheeks, and warm smile.
  static void _drawExpressiveFace(
    Canvas canvas, {
    required Offset headCenter,
    required double s,
    required double eyeSpacing,
    required double eyeY,
    required double eyeRadiusX,
    required double eyeRadiusY,
    required bool hasLashes,
    required bool blink,
    required bool happySquint,
    required double smileWidth,
    bool openSmile = false,
    bool sleepy = false,
    bool sparkleEyes = false,
    bool showBrows = true,
  }) {
    final leftEye = Offset(headCenter.dx - eyeSpacing * s, headCenter.dy + eyeY * s);
    final rightEye = Offset(headCenter.dx + eyeSpacing * s, headCenter.dy + eyeY * s);

    // Subtle expressive eyebrows
    if (showBrows) {
      final browP = _sepiaOutline(0.95 * s, alpha: 0.62);
      for (final ec in [leftEye, rightEye]) {
        final isLeft = ec.dx < headCenter.dx;
        final slope = sleepy ? (isLeft ? 0.5 : -0.5) : (sparkleEyes ? -0.35 : 0.0);
        canvas.drawLine(
          Offset(ec.dx - 1.8 * s, ec.dy - (eyeRadiusY + 1.55) * s + slope * s),
          Offset(ec.dx + 1.8 * s, ec.dy - (eyeRadiusY + 1.55) * s - slope * s),
          browP,
        );
      }
    }

    if (blink || happySquint) {
      final stroke = _sepiaOutline(1.4 * s, alpha: 0.88);
      for (final ec in [leftEye, rightEye]) {
        if (happySquint) {
          canvas.drawArc(
            Rect.fromCenter(center: Offset(ec.dx, ec.dy + 0.6 * s), width: 3.8 * s, height: 2.8 * s),
            math.pi + 0.25,
            math.pi - 0.5,
            false,
            stroke,
          );
        } else {
          canvas.drawLine(
            Offset(ec.dx - 1.9 * s, ec.dy),
            Offset(ec.dx + 1.9 * s, ec.dy),
            stroke,
          );
        }
      }
    } else {
      for (final ec in [leftEye, rightEye]) {
        final rx = eyeRadiusX * s;
        final ry = (sleepy ? eyeRadiusY * 0.62 : eyeRadiusY) * s;
        final eyeCenter = Offset(ec.dx, ec.dy + (sleepy ? 0.5 * s : 0.0));
        canvas.drawOval(
          Rect.fromCenter(center: eyeCenter, width: rx * 2, height: ry * 2),
          Paint()..color = _eyeCocoa,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(eyeCenter.dx, eyeCenter.dy + ry * 0.16), width: rx * 1.45, height: ry * 1.25),
          0.25,
          math.pi - 0.5,
          false,
          Paint()
            ..color = _eyeWarm
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85 * s,
        );
        if (sparkleEyes) {
          ParticleSystem.paintSparkle(
            canvas,
            Offset(eyeCenter.dx - rx * 0.24, eyeCenter.dy - ry * 0.24),
            1.15 * s,
            const Color(0xFFFFFCE3),
          );
        } else {
          canvas.drawCircle(
            Offset(eyeCenter.dx - rx * 0.34, eyeCenter.dy - ry * 0.34),
            0.72 * s,
            Paint()..color = Colors.white,
          );
        }
        canvas.drawCircle(
          Offset(eyeCenter.dx + rx * 0.32, eyeCenter.dy + ry * 0.34),
          0.38 * s,
          Paint()..color = Colors.white.withValues(alpha: 0.90),
        );
        final lashP = Paint()
          ..color = _eyeCocoa
          ..style = PaintingStyle.stroke
          ..strokeWidth = (hasLashes ? 1.15 : 0.9) * s
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCenter(center: Offset(eyeCenter.dx, eyeCenter.dy - ry * 0.18), width: rx * 2.15, height: ry * 1.65),
          math.pi + 0.3,
          math.pi - 0.6,
          false,
          lashP,
        );
        if (hasLashes) {
          final dir = ec.dx < headCenter.dx ? -1.0 : 1.0;
          canvas.drawLine(
            Offset(eyeCenter.dx + dir * rx * 0.92, eyeCenter.dy - ry * 0.42),
            Offset(eyeCenter.dx + dir * rx * 1.38, eyeCenter.dy - ry * 0.86),
            lashP,
          );
        }
      }
    }

    // Gentle radial blush cheeks matching pastel watercolor sprites
    final cheekOffsets = [
      Offset(headCenter.dx - (eyeSpacing + 2.4) * s, headCenter.dy + (eyeY + 2.8) * s),
      Offset(headCenter.dx + (eyeSpacing + 2.4) * s, headCenter.dy + (eyeY + 2.8) * s),
    ];
    for (final cc in cheekOffsets) {
      canvas.drawOval(
        Rect.fromCenter(center: cc, width: 4.8 * s, height: 3.0 * s),
        Paint()
          ..shader = RadialGradient(
            colors: [
              CozyPalette.roseHeart.withValues(alpha: sparkleEyes ? 0.50 : 0.36),
              CozyPalette.roseHeart.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCenter(center: cc, width: 4.8 * s, height: 3.0 * s)),
      );
      canvas.drawCircle(
        Offset(cc.dx - 0.7 * s, cc.dy - 0.3 * s),
        0.46 * s,
        Paint()..color = Colors.white.withValues(alpha: 0.68),
      );
    }

    final mouthCenter = Offset(headCenter.dx, headCenter.dy + (eyeY + 2.9) * s);
    if (openSmile) {
      final mouthPath = Path()
        ..moveTo(mouthCenter.dx - smileWidth * 0.5 * s, mouthCenter.dy - 0.4 * s)
        ..quadraticBezierTo(
          mouthCenter.dx,
          mouthCenter.dy + 3.4 * s,
          mouthCenter.dx + smileWidth * 0.5 * s,
          mouthCenter.dy - 0.4 * s,
        )
        ..close();
      canvas.drawPath(mouthPath, Paint()..color = const Color(0xFFD96D73));
      canvas.drawPath(mouthPath, _sepiaOutline(0.9 * s, alpha: 0.68));
    } else if (sleepy) {
      canvas.drawArc(
        Rect.fromCenter(center: mouthCenter, width: smileWidth * s, height: 1.8 * s),
        0.2,
        math.pi - 0.4,
        false,
        _sepiaOutline(1.05 * s, alpha: 0.75),
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(center: mouthCenter, width: smileWidth * s, height: 2.9 * s),
        0.18,
        math.pi - 0.36,
        false,
        _sepiaOutline(1.15 * s, alpha: 0.80),
      );
    }
  }

  /// Measures a grapheme-safe pill speech bubble for collision-free overlay layout.
  static ({TextPainter tp, double width, double height}) layoutSpeechBubble(
    String text,
    double s, {
    int maxGraphemes = 26,
  }) {
    final clean = truncateGraphemes(text, maxGraphemes);
    final tp = TextPainter(
      text: TextSpan(
        text: clean,
        style: TextStyle(
          fontSize: (8.3 * s).clamp(7.8, 11.2),
          fontWeight: FontWeight.w700,
          color: CozyPalette.cocoaInk,
          height: 1.15,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: (118 * s).clamp(96.0, 168.0));
    return (tp: tp, width: tp.width + 12 * s, height: tp.height + 6.5 * s);
  }

  /// Draws a crisp soft speech bubble pill with optional opacity & tail offset.
  static void drawSpeechBubble(
    Canvas canvas,
    String text,
    Offset center,
    double s, {
    int maxGraphemes = 26,
    double alpha = 1.0,
    double? tailTipX,
  }) {
    if (alpha <= 0.02 || text.trim().isEmpty) return;
    final layout = layoutSpeechBubble(text, s, maxGraphemes: maxGraphemes);
    final pillW = layout.width;
    final pillH = layout.height;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: pillW, height: pillH),
      Radius.circular(pillH * 0.5),
    );
    final safeAlpha = alpha.clamp(0.0, 1.0);
    final tp = layout.tp;

    if (safeAlpha < 0.99) {
      final layerRect = rect.outerRect.inflate(8.0 * s);
      canvas.saveLayer(
        layerRect,
        Paint()..color = Colors.white.withValues(alpha: safeAlpha),
      );
    }

    canvas.drawRRect(
      rect.shift(Offset(0, 1.5 * s)),
      Paint()..color = _outlineSepia.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = CozyPalette.cardSurface.withValues(alpha: 0.96),
    );
    canvas.drawRRect(
      rect,
      _sepiaOutline(1.0 * s, alpha: 0.44),
    );
    final tipX = (tailTipX ?? center.dx).clamp(
      center.dx - pillW * 0.34,
      center.dx + pillW * 0.34,
    );
    final tail = Path()
      ..moveTo(tipX - 3.2 * s, center.dy + pillH * 0.5 - 0.5 * s)
      ..lineTo(tipX, center.dy + pillH * 0.5 + 3.6 * s)
      ..lineTo(tipX + 3.2 * s, center.dy + pillH * 0.5 - 0.5 * s)
      ..close();
    canvas.drawPath(
      tail,
      Paint()..color = CozyPalette.cardSurface.withValues(alpha: 0.96),
    );
    tp.paint(
      canvas,
      Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5),
    );

    if (safeAlpha < 0.99) {
      canvas.restore();
    }
  }

  static void _drawFloatingText(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize.clamp(8.0, 14.0),
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5),
    );
  }
}
