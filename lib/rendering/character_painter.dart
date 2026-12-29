import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';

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
}

/// Animated pose states for Toddler (Milo).
enum ToddlerPose {
  toddling,
  playingBlocks,
  huggingPlushie,
  napping,
  waving,
}

/// Expressive '90s Filipino chibi-pastel character painters for Mom (Maya),
/// Toddler (Milo), and Husband (Paolo).
abstract final class CharacterPainter {
  static const Color _skinMom = Color(0xFFF4CEB2);
  static const Color _skinToddler = Color(0xFFF8DAC3);
  static const Color _skinDad = Color(0xFFECC1A0);
  static const Color _hairDark = Color(0xFF473028);
  static const Color _hairSoft = Color(0xFF5D4135);
  static const Color _hairSheen = Color(0xFF835E4C);
  static const Color _eyeCocoa = Color(0xFF3E2720);
  static const Color _eyeWarm = Color(0xFF6B4232);

  /// True during morning (up to 8:04 AM) and evening (from 4:55 PM onward).
  /// Matches Paolo's 8:00 AM – 5:00 PM workday commute.
  static bool isHusbandHome(int minuteOfDay) {
    return minuteOfDay <= 484 || minuteOfDay >= 1015;
  }

  /// Paints Mom in her customized pastel '90s daster/cardigan with expressive
  /// chibi features, animated limbs, props, and optional speech bubble.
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
  }) {
    final s = tileW / 54.0;
    final isWalking =
        pose == CharacterPose.walking || pose == CharacterPose.carryingBayong;
    final isSeated = pose == CharacterPose.sittingCouchPhone ||
        pose == CharacterPose.sittingDeskBudget;
    final walkPhase = timeSeconds * 8.2;
    final bob = isWalking
        ? (math.sin(walkPhase).abs() * 2.6 * s)
        : (math.sin(timeSeconds * 2.4) * 1.15 * s);
    final sway = pose == CharacterPose.sweeping
        ? math.sin(timeSeconds * 5.2) * 0.06
        : pose == CharacterPose.wateringPlants
            ? 0.09
            : isWalking
                ? math.sin(walkPhase) * 0.035
                : math.sin(timeSeconds * 1.2) * 0.02;
    final outfit = CozyPalette.colorFromHex(
      outfitColorHex,
      fallback: CozyPalette.blush,
    );
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.18 * s, alpha: 0.62);
    final seatDrop = isSeated ? 5.8 * s : 0.0;

    canvas.save();
    canvas.translate(footCenter.dx, footCenter.dy);

    // Soft drop shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, 1.2 * s),
        width: (isSeated ? 25 : 22) * s,
        height: 9 * s,
      ),
      Paint()..color = CozyPalette.shadowSoft,
    );

    canvas.save();
    if (facingLeft) {
      canvas.scale(-1, 1);
    }
    canvas.translate(0, seatDrop);
    canvas.rotate(sway);

    // Legs / feet with cozy '90s house tsinelas
    final legSwing = isWalking ? math.sin(walkPhase) * 4.5 * s : 0.0;
    if (isSeated) {
      // Tucked knees forward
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
      // Left & right walking/standing feet
      _drawSlipper(
        canvas,
        Offset(-4.5 * s + legSwing, -2.0 * s - (isWalking ? math.max(0, math.cos(walkPhase)) * 1.8 * s : 0)),
        s,
        outfit,
      );
      _drawSlipper(
        canvas,
        Offset(4.5 * s - legSwing, -2.0 * s - (isWalking ? math.max(0, -math.cos(walkPhase)) * 1.8 * s : 0)),
        s,
        outfit,
      );
    }

    // Back arm (behind body when facing slightly right)
    final armPaint = Paint()..color = CozyPalette.lighten(outfit, 0.05);
    final backArmAngle = isWalking
        ? -math.sin(walkPhase) * 0.48
        : pose == CharacterPose.waving
            ? -0.25
            : 0.08;
    canvas.save();
    canvas.translate(-8.2 * s, -24.0 * s - bob);
    canvas.rotate(backArmAngle);
    final backArm = RRect.fromRectAndRadius(
      Rect.fromLTWH(-2.6 * s, -1.0 * s, 5.2 * s, 12.0 * s),
      Radius.circular(2.6 * s),
    );
    canvas.drawRRect(backArm, armPaint);
    canvas.drawRRect(backArm, outline);
    canvas.drawCircle(
      Offset(0, 11.2 * s),
      2.3 * s,
      Paint()..color = _skinMom,
    );
    canvas.restore();

    // Cozy '90s homewear daster / pastel dress + cardigan silhouette
    final hemY = isSeated ? -7.2 * s : -3.8 * s;
    final bodyTopY = -28.2 * s - bob;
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
    canvas.drawPath(dress, Paint()..color = outfit);
    canvas.drawPath(dress, outline);

    // Subtle scalloped hem lace trim & dainty floral dots
    final lacePaint = Paint()..color = CozyPalette.cream.withValues(alpha: 0.85);
    for (var i = -2; i <= 2; i++) {
      canvas.drawCircle(
        Offset(i * 3.8 * s, hemY - 0.8 * s),
        1.7 * s,
        lacePaint,
      );
    }
    if (pose == CharacterPose.cooking) {
      // Crisp scalloped cream kitchen apron
      final apron = Path()
        ..moveTo(-5.8 * s, bodyTopY + 1.5 * s)
        ..lineTo(-7.8 * s, hemY - 1.5 * s)
        ..quadraticBezierTo(0, hemY + 1.2 * s, 7.8 * s, hemY - 1.5 * s)
        ..lineTo(5.8 * s, bodyTopY + 1.5 * s)
        ..close();
      canvas.drawPath(apron, Paint()..color = CozyPalette.cream);
      canvas.drawPath(apron, outline);
      // Apron pocket heart
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(0, hemY - 8 * s), width: 6.2 * s, height: 4.5 * s),
          Radius.circular(1.5 * s),
        ),
        Paint()..color = CozyPalette.butterYellow,
      );
    } else {
      // Cream inner shirt stripe + cardigan buttons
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
      CozyPalette.outlinePaint(strokeWidth: 1.2 * s, alpha: 0.5),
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

    // Hair bun + terracotta ribbon bow behind head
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
    // Satin highlight on bun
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

    // Chibi head
    canvas.drawCircle(headCenter, 11.2 * s, Paint()..color = _skinMom);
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

    // Expressive glossy anime-chibi eyes, cheeks, and smile
    final happyClose = pose == CharacterPose.waving || pose == CharacterPose.cooking;
    final blink = ((timeSeconds + 0.7) % 4.1) < 0.13;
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
      smileWidth: pose == CharacterPose.waving ? 5.2 : 4.2,
      openSmile: pose == CharacterPose.waving,
    );

    canvas.restore(); // undo facing/seat/sway

    // Un-mirrored crisp speech bubble above Mom
    if (speechBubble != null && speechBubble.trim().isNotEmpty) {
      _drawSpeechBubble(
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
        // Cute wave motion lines
        final lp = CozyPalette.outlinePaint(strokeWidth: 1.0 * s, alpha: 0.55);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(15.5 * s, bodyTopY - 6.5 * s), width: 10 * s, height: 10 * s),
          -1.1,
          0.9,
          false,
          lp,
        );

      case CharacterPose.sittingCouchPhone:
        drawArmTo(-0.72, len: 11.0);
        // Glowing pastel smartphone + thumb tap animation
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
        // Diagonal glossy screen glint
        canvas.drawLine(
          Offset(-1.5 * s, -2.5 * s),
          Offset(1.4 * s, 1.5 * s),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.9)
            ..strokeWidth = 1.1 * s,
        );
        // Tiny screen glow halo
        canvas.drawCircle(
          Offset.zero,
          7.0 * s,
          Paint()..color = const Color(0xFFFFF3C6).withValues(alpha: 0.28),
        );
        // Animated tapping thumb
        canvas.drawCircle(
          Offset(-1.2 * s, 1.2 * s + tap),
          1.7 * s,
          Paint()..color = _skinMom,
        );
        canvas.restore();

      case CharacterPose.sittingDeskBudget:
        final scribble = math.sin(timeSeconds * 9.0) * 1.4 * s;
        drawArmTo(-0.55 + scribble * 0.04, len: 11.2);
        // Pastel ledger notepad + moving wooden pencil
        final pad = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(11.8 * s, bodyTopY + 12.2 * s), width: 10.5 * s, height: 7.4 * s),
          Radius.circular(1.4 * s),
        );
        canvas.drawRRect(pad, Paint()..color = CozyPalette.cream);
        canvas.drawRRect(pad, outline);
        // Tiny ledger ink lines
        final lineP = Paint()
          ..color = CozyPalette.sage
          ..strokeWidth = 0.9 * s;
        canvas.drawLine(Offset(8.5 * s, bodyTopY + 10.5 * s), Offset(14.5 * s, bodyTopY + 10.5 * s), lineP);
        canvas.drawLine(Offset(8.5 * s, bodyTopY + 12.6 * s), Offset(13.2 * s, bodyTopY + 12.6 * s), lineP);
        // Pencil writing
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
        // Wooden Filipino sandok stirring gracefully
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

      case CharacterPose.wateringPlants:
        final tilt = math.sin(timeSeconds * 4.2) * 0.08;
        drawArmTo(-0.88 + tilt, len: 11.5);
        // Cute mint watering can tilted downward
        final canPos = Offset(15.0 * s, bodyTopY + 8.2 * s);
        canvas.save();
        canvas.translate(canPos.dx, canPos.dy);
        canvas.rotate(0.42 + tilt);
        // Spout
        canvas.drawLine(
          Offset(3.5 * s, -0.5 * s),
          Offset(11.0 * s, -5.2 * s),
          Paint()
            ..color = CozyPalette.sage
            ..strokeWidth = 2.5 * s
            ..strokeCap = StrokeCap.round,
        );
        // Body
        final body = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 9.2 * s, height: 8.2 * s),
          Radius.circular(2.6 * s),
        );
        canvas.drawRRect(body, Paint()..color = CozyPalette.mint);
        canvas.drawRRect(body, outline);
        // Top handle
        canvas.drawArc(
          Rect.fromCenter(center: Offset(-1.5 * s, -3.5 * s), width: 7.5 * s, height: 6.5 * s),
          math.pi,
          math.pi,
          false,
          outline,
        );
        canvas.restore();
        // Animated arcing sky-blue water droplets!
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
        final sweep = math.sin(timeSeconds * 6.0);
        drawArmTo(-0.35 + sweep * 0.28, len: 11.8);
        // Nostalgic Filipino walis tambo (bamboo stick + fanned golden grass bristles!)
        canvas.save();
        canvas.translate(10.5 * s + sweep * 2.5 * s, bodyTopY + 8.5 * s);
        canvas.rotate(-0.32 + sweep * 0.22);
        // Handle
        canvas.drawLine(
          Offset(0, -10.5 * s),
          Offset(0, 14.5 * s),
          Paint()
            ..color = CozyPalette.honeyWood
            ..strokeWidth = 2.4 * s
            ..strokeCap = StrokeCap.round,
        );
        // Classic woven red-amber binding collar
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(0, 13.5 * s), width: 6.2 * s, height: 3.4 * s),
            Radius.circular(1.0 * s),
          ),
          Paint()..color = CozyPalette.terracotta,
        );
        // Fanned walis tambo bristles
        final fan = Path()
          ..moveTo(-2.8 * s, 15.0 * s)
          ..lineTo(-9.0 * s, 25.0 * s)
          ..quadraticBezierTo(0, 27.0 * s, 9.0 * s, 25.0 * s)
          ..lineTo(2.8 * s, 15.0 * s)
          ..close();
        canvas.drawPath(fan, Paint()..color = CozyPalette.warmAmber);
        canvas.drawPath(fan, outline);
        canvas.restore();
        // Cute dust puff
        final puff = (timeSeconds * 2.4) % 1.0;
        canvas.drawCircle(
          Offset(19.0 * s + sweep * 3.0 * s, -2.5 * s - puff * 4.0 * s),
          (2.2 + puff * 2.0) * s,
          Paint()..color = CozyPalette.creamWarm.withValues(alpha: (1.0 - puff) * 0.65),
        );

      case CharacterPose.laundry:
        final fold = math.sin(timeSeconds * 4.8) * 1.6 * s;
        drawArmTo(-0.48, len: 11.4);
        // Pastel woven laundry basket overflowing with soft folded towels
        final bx = 7.8 * s;
        final by = bodyTopY + 13.5 * s;
        // Folded towel stack peeking out
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(bx - 1.5 * s, by - 5.2 * s + fold * 0.3), width: 10.5 * s, height: 4.5 * s),
            Radius.circular(2.0 * s),
          ),
          Paint()..color = CozyPalette.skyBlue,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(bx + 1.2 * s, by - 8.2 * s + fold * 0.5), width: 9.2 * s, height: 4.0 * s),
            Radius.circular(2.0 * s),
          ),
          Paint()..color = CozyPalette.peach,
        );
        final basket = Path()
          ..moveTo(bx - 7.8 * s, by - 4.0 * s)
          ..lineTo(bx + 7.8 * s, by - 4.0 * s)
          ..lineTo(bx + 6.0 * s, by + 5.8 * s)
          ..lineTo(bx - 6.0 * s, by + 5.8 * s)
          ..close();
        canvas.drawPath(basket, Paint()..color = const Color(0xFFE7D0B5));
        canvas.drawPath(basket, outline);
        // Basket weave stripes
        final weaveP = CozyPalette.outlinePaint(strokeWidth: 0.75 * s, alpha: 0.38);
        canvas.drawLine(Offset(bx - 7.0 * s, by - 0.5 * s), Offset(bx + 7.0 * s, by - 0.5 * s), weaveP);
        canvas.drawLine(Offset(bx - 6.4 * s, by + 2.6 * s), Offset(bx + 6.4 * s, by + 2.6 * s), weaveP);

      case CharacterPose.carryingBayong:
        final swing = math.sin(walkPhase) * 0.25;
        drawArmTo(-0.34 + swing, len: 10.6);
        // Classic woven Filipino bayong basket looped on forearm!
        _drawBayong(canvas, Offset(12.2 * s, bodyTopY + 13.0 * s + swing * 2.5 * s), s, outline);

      case CharacterPose.idle:
        drawArmTo(-0.08);
        if (holdingMug) {
          final mugRect = RRect.fromRectAndRadius(
            Rect.fromLTWH(9.2 * s, bodyTopY + 10.2 * s, 6.2 * s, 6.5 * s),
            Radius.circular(1.6 * s),
          );
          canvas.drawRRect(mugRect, Paint()..color = CozyPalette.cream);
          canvas.drawRRect(mugRect, outline);
          // Warm mug coffee rim & tiny handle
          canvas.drawArc(
            Rect.fromCenter(center: Offset(15.6 * s, bodyTopY + 13.4 * s), width: 3.2 * s, height: 3.6 * s),
            -math.pi * 0.5,
            math.pi,
            false,
            outline,
          );
        }
    }
  }

  static void _drawBayong(Canvas canvas, Offset center, double s, Paint outline) {
    // Braided rattan handles
    canvas.drawArc(
      Rect.fromCenter(center: Offset(center.dx, center.dy - 6.5 * s), width: 7.5 * s, height: 8.5 * s),
      math.pi,
      math.pi,
      false,
      CozyPalette.outlinePaint(strokeWidth: 1.5 * s, alpha: 0.72),
    );
    // Fresh malunggay & golden mango peeking out top!
    canvas.drawCircle(
      Offset(center.dx - 3.2 * s, center.dy - 5.2 * s),
      2.9 * s,
      Paint()..color = CozyPalette.leafGreen,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(center.dx + 2.8 * s, center.dy - 4.8 * s), width: 5.0 * s, height: 3.6 * s),
      Paint()..color = CozyPalette.goldStar,
    );
    // Woven basket trapezoid
    final bag = Path()
      ..moveTo(center.dx - 6.2 * s, center.dy - 3.8 * s)
      ..lineTo(center.dx + 6.2 * s, center.dy - 3.8 * s)
      ..lineTo(center.dx + 4.8 * s, center.dy + 6.2 * s)
      ..lineTo(center.dx - 4.8 * s, center.dy + 6.2 * s)
      ..close();
    canvas.drawPath(bag, Paint()..color = const Color(0xFFE7C79B));
    canvas.drawPath(bag, outline);
    // Checkerboard weave accent band
    final stripeP = Paint()..color = CozyPalette.terracotta.withValues(alpha: 0.65);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(center.dx, center.dy + 1.0 * s), width: 9.8 * s, height: 2.2 * s),
      stripeP,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - 3.6 * s),
      Offset(center.dx, center.dy + 6.0 * s),
      CozyPalette.outlinePaint(strokeWidth: 0.75 * s, alpha: 0.36),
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

  /// Paints adorable Toddler (Milo) with big glossy chibi eyes, fluffy baby
  /// bangs, bouncy hair tuft, expressive poses, and un-mirrored mood bubble.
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
  }) {
    final s = tileW / 54.0;
    final effectivePose = isNapping ? ToddlerPose.napping : pose;
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.15 * s, alpha: 0.6);

    canvas.save();
    canvas.translate(footCenter.dx, footCenter.dy);

    // Soft drop shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, 1.2 * s),
        width: (effectivePose == ToddlerPose.napping ? 26 : 18) * s,
        height: 8.0 * s,
      ),
      Paint()..color = CozyPalette.shadowSoft,
    );

    if (effectivePose == ToddlerPose.napping) {
      // Cozy quilted sage blanket & sleeping baby Milo
      final pillow = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-8.0 * s, -7.2 * s), width: 10 * s, height: 6.5 * s),
        Radius.circular(3.0 * s),
      );
      canvas.drawRRect(pillow, Paint()..color = CozyPalette.cream);
      canvas.drawRRect(pillow, outline);
      final mat = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(2.0 * s, -4.6 * s), width: 22 * s, height: 10.5 * s),
        Radius.circular(5.2 * s),
      );
      canvas.drawRRect(mat, Paint()..color = CozyPalette.sageLight);
      canvas.drawRRect(mat, outline);
      // Tiny quilted star dots on blanket
      canvas.drawCircle(Offset(4.0 * s, -5.2 * s), 1.3 * s, Paint()..color = CozyPalette.butterYellow);
      canvas.drawCircle(Offset(8.5 * s, -3.5 * s), 1.1 * s, Paint()..color = CozyPalette.blush);

      // Sleeping chibi head peeking out
      final hc = Offset(-6.5 * s, -10.2 * s);
      canvas.drawCircle(hc, 8.2 * s, Paint()..color = _skinToddler);
      canvas.drawCircle(hc, 8.2 * s, outline);
      // Hair cap & cute tuft
      canvas.drawArc(
        Rect.fromCenter(center: Offset(hc.dx, hc.dy - 1.5 * s), width: 16.4 * s, height: 14.0 * s),
        math.pi * 0.92,
        math.pi * 1.16,
        true,
        Paint()..color = _hairSoft,
      );
      canvas.drawCircle(Offset(-9.5 * s, -17.2 * s), 3.0 * s, Paint()..color = _hairSoft);
      // Peaceful closed eyes + blush
      final zs = CozyPalette.outlinePaint(strokeWidth: 1.15 * s, alpha: 0.85);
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
        Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.36),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(hc.dx + 4.5 * s, hc.dy + 2.5 * s), width: 2.8 * s, height: 1.6 * s),
        Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.36),
      );

      // Floating dreamy Zzz
      final zPhase = (timeSeconds * 0.62) % 1.0;
      _drawFloatingText(
        canvas,
        'Zzz',
        Offset(5.0 * s + math.sin(timeSeconds * 2.0) * 2.2 * s, -19.5 * s - zPhase * 12.0 * s),
        10.5 * s,
        CozyPalette.lavenderNight.withValues(alpha: (1.0 - zPhase * 0.55).clamp(0.32, 0.95)),
      );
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

    // Chubby feet / kicking steps
    final step = isToddling ? math.sin(timeSeconds * 8.5) * 3.0 * s : 0.0;
    if (isSeated) {
      // Adorable seated splayed feet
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

    // Pastel sky-blue shorts
    final shorts = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -6.4 * s - bounce * 0.4), width: 13.8 * s, height: 7.5 * s),
      Radius.circular(3.2 * s),
    );
    canvas.drawRRect(shorts, Paint()..color = CozyPalette.skyBlue);
    canvas.drawRRect(shorts, outline);

    // Peach romper tee with cute star button
    final tee = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -12.6 * s - bounce * 0.6), width: 15.2 * s, height: 10.6 * s),
      Radius.circular(4.5 * s),
    );
    canvas.drawRRect(tee, Paint()..color = CozyPalette.peach);
    canvas.drawRRect(tee, outline);
    canvas.drawCircle(
      Offset(0, -13.0 * s - bounce * 0.6),
      2.0 * s,
      Paint()..color = CozyPalette.butterYellow,
    );

    // Toddler pose arms & props
    switch (effectivePose) {
      case ToddlerPose.playingBlocks:
        final lift = (math.sin(timeSeconds * 4.5) + 1.0) * 0.5;
        // Stack of 3 colorful wooden blocks right in front of Milo!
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
        // Reaching hand
        canvas.drawCircle(
          Offset(8.2 * s, -11.5 * s - lift * 3.0 * s),
          2.6 * s,
          Paint()..color = CozyPalette.peach,
        );
      case ToddlerPose.huggingPlushie:
        final sway = math.sin(timeSeconds * 3.0) * 1.1 * s;
        // Adorable cuddly brown teddy bear!
        final bearC = Offset(6.5 * s + sway, -11.5 * s);
        // Ears
        canvas.drawCircle(Offset(bearC.dx - 3.6 * s, bearC.dy - 4.2 * s), 2.1 * s, Paint()..color = const Color(0xFFA97B55));
        canvas.drawCircle(Offset(bearC.dx + 3.6 * s, bearC.dy - 4.2 * s), 2.1 * s, Paint()..color = const Color(0xFFA97B55));
        // Head & body
        canvas.drawOval(Rect.fromCenter(center: Offset(bearC.dx, bearC.dy + 3.0 * s), width: 8.6 * s, height: 7.5 * s), Paint()..color = const Color(0xFFB88862));
        canvas.drawCircle(Offset(bearC.dx, bearC.dy - 1.4 * s), 4.6 * s, Paint()..color = const Color(0xFFB88862));
        canvas.drawCircle(Offset(bearC.dx, bearC.dy - 1.4 * s), 4.6 * s, outline);
        // Cream muzzle
        canvas.drawOval(Rect.fromCenter(center: Offset(bearC.dx, bearC.dy - 0.4 * s), width: 3.4 * s, height: 2.3 * s), Paint()..color = CozyPalette.creamWarm);
        canvas.drawCircle(Offset(bearC.dx, bearC.dy - 0.9 * s), 0.75 * s, Paint()..color = _eyeCocoa);
        // Little hugging arm wrapped across teddy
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
        // Cute balance arms raised gently while waddling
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

    // Big adorable chibi head
    final headCenter = Offset(0, -24.8 * s - bounce);
    canvas.drawCircle(headCenter, 9.8 * s, Paint()..color = _skinToddler);
    canvas.drawCircle(headCenter, 9.8 * s, outline);

    // Fluffy baby bangs + hair cap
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

    // Glossy baby hair highlight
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

    // Signature round curly baby hair tuft on top!
    final tuft = Path()
      ..moveTo(-1.4 * s, headCenter.dy - 9.0 * s)
      ..quadraticBezierTo(-5.0 * s, headCenter.dy - 14.8 * s, 1.8 * s, headCenter.dy - 13.6 * s)
      ..quadraticBezierTo(5.6 * s, headCenter.dy - 12.2 * s, 1.8 * s, headCenter.dy - 8.9 * s)
      ..close();
    canvas.drawPath(tuft, Paint()..color = _hairSoft);
    canvas.drawPath(tuft, outline);

    // Big sparkling baby chibi eyes + chubby rosy cheeks
    final blink = ((timeSeconds + 1.4) % 3.8) < 0.13;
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
      smileWidth: 4.0,
      openSmile: effectivePose == ToddlerPose.waving,
    );

    canvas.restore(); // undo facing/seat/waddle

    // Un-mirrored cute compact mood bubble floating gently above Milo
    if (showBubble && moodBubble.isNotEmpty) {
      final bob = math.sin(timeSeconds * 2.5) * 1.6 * s;
      final label = moodBubble.length > 16 ? '${moodBubble.substring(0, 14)}…' : moodBubble;
      _drawSpeechBubble(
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

  /// Paints Husband (Paolo) with neat '90s hair, collared polo (morning) or
  /// home tee (evening), expressive chibi face, walking/waving poses, and bag.
  static void paintHusband(
    Canvas canvas,
    Offset footCenter,
    double tileW,
    double timeSeconds, {
    required int minuteOfDay,
    CharacterPose pose = CharacterPose.idle,
    bool facingLeft = false,
    String? speechBubble,
    bool carryingBag = false,
  }) {
    final s = tileW / 54.0;
    final isWalking = pose == CharacterPose.walking || pose == CharacterPose.carryingBayong;
    final walkPhase = timeSeconds * 7.8;
    final bob = isWalking
        ? (math.sin(walkPhase).abs() * 2.4 * s)
        : (math.sin(timeSeconds * 2.1 + 1.0) * 1.05 * s);
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.2 * s, alpha: 0.6);
    final isEvening = minuteOfDay >= 1015;
    final shirtColor = isEvening ? const Color(0xFFE6C8A5) : CozyPalette.sage;
    final showBag = carryingBag || (isEvening && minuteOfDay <= 1045);

    canvas.save();
    canvas.translate(footCenter.dx, footCenter.dy);

    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, 1.2 * s), width: 23 * s, height: 9 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );

    canvas.save();
    if (facingLeft) {
      canvas.scale(-1, 1);
    }

    // Swinging trousers / shoes
    final step = isWalking ? math.sin(walkPhase) * 4.2 * s : 0.0;
    for (final (dx, swing) in [(-3.7 * s, step), (3.7 * s, -step)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(dx + swing * 0.55, -8.5 * s), width: 6.4 * s, height: 13.5 * s),
          Radius.circular(2.6 * s),
        ),
        Paint()..color = const Color(0xFF707C92),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(dx + swing * 0.55, -8.5 * s), width: 6.4 * s, height: 13.5 * s),
          Radius.circular(2.6 * s),
        ),
        outline,
      );
      // Warm brown shoes / home slippers
      canvas.drawOval(
        Rect.fromCenter(center: Offset(dx + swing, -1.6 * s), width: 6.8 * s, height: 3.8 * s),
        Paint()..color = isEvening ? CozyPalette.creamWarm : const Color(0xFF6B4C3B),
      );
    }

    // Warm collared polo/shirt
    final shirt = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -24.2 * s - bob), width: 18.8 * s, height: 18.2 * s),
      Radius.circular(5.2 * s),
    );
    canvas.drawRRect(shirt, Paint()..color = shirtColor);
    canvas.drawRRect(shirt, outline);

    // Classic '90s collar triangle & placket
    final collar = Path()
      ..moveTo(-4.5 * s, -32.6 * s - bob)
      ..lineTo(0, -27.2 * s - bob)
      ..lineTo(4.5 * s, -32.6 * s - bob)
      ..close();
    canvas.drawPath(collar, Paint()..color = CozyPalette.cream);
    canvas.drawCircle(Offset(0, -25.2 * s - bob), 0.9 * s, Paint()..color = CozyPalette.honeyWood);

    // Back arm
    canvas.save();
    canvas.translate(-10.0 * s, -29.8 * s - bob);
    canvas.rotate(isWalking ? -math.sin(walkPhase) * 0.42 : 0.08);
    final backArm = RRect.fromRectAndRadius(
      Rect.fromLTWH(-2.4 * s, -0.5 * s, 4.8 * s, 12.2 * s),
      Radius.circular(2.4 * s),
    );
    canvas.drawRRect(backArm, Paint()..color = CozyPalette.darken(shirtColor, 0.04));
    canvas.drawRRect(backArm, outline);
    canvas.drawCircle(Offset(0, 11.4 * s), 2.2 * s, Paint()..color = _skinDad);
    canvas.restore();

    // Front arm (waving, walking, or holding coffee/bag)
    canvas.save();
    canvas.translate(10.0 * s, -29.8 * s - bob);
    final frontAngle = pose == CharacterPose.waving
        ? -2.3 + math.sin(timeSeconds * 11.0) * 0.34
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

    // Commute satchel / evening palengke paper bag!
    if (showBag) {
      final bag = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(13.2 * s, -15.5 * s - bob), width: 9.2 * s, height: 11.2 * s),
        Radius.circular(1.8 * s),
      );
      canvas.drawRRect(bag, Paint()..color = CozyPalette.honeyWood);
      canvas.drawRRect(bag, outline);
      // Leafy malunggay peeking out if evening!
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
        // Work bag buckle strap
        canvas.drawRect(
          Rect.fromCenter(center: Offset(13.2 * s, -18.2 * s - bob), width: 9.0 * s, height: 2.0 * s),
          Paint()..color = CozyPalette.windowFrame,
        );
      }
    } else if (!isEvening && pose != CharacterPose.waving) {
      // Morning coffee mug
      final mug = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(-12.2 * s, -19.2 * s - bob), width: 6.0 * s, height: 6.4 * s),
        Radius.circular(1.5 * s),
      );
      canvas.drawRRect(mug, Paint()..color = CozyPalette.cream);
      canvas.drawRRect(mug, outline);
    }

    // Neck & expressive chibi head
    final headCenter = Offset(0, -41.5 * s - bob);
    canvas.drawCircle(headCenter, 11.0 * s, Paint()..color = _skinDad);
    canvas.drawCircle(headCenter, 11.0 * s, outline);

    // Neat '90s parted short dark hair with glossy sheen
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

    final blink = ((timeSeconds + 2.1) % 4.6) < 0.13;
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
      smileWidth: 4.8,
      openSmile: pose == CharacterPose.waving,
    );

    canvas.restore(); // undo mirror

    if (speechBubble != null && speechBubble.trim().isNotEmpty) {
      _drawSpeechBubble(
        canvas,
        speechBubble.trim(),
        Offset(0, -64.5 * s - bob),
        s,
      );
    }

    canvas.restore();
  }

  /// Draws glossy dark-cocoa anime/chibi eyes with dual sparkle highlights,
  /// delicate lashes, soft rosy cheeks with tiny specular dots, and warm smile.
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
  }) {
    final leftEye = Offset(headCenter.dx - eyeSpacing * s, headCenter.dy + eyeY * s);
    final rightEye = Offset(headCenter.dx + eyeSpacing * s, headCenter.dy + eyeY * s);

    if (blink || happySquint) {
      final stroke = CozyPalette.outlinePaint(strokeWidth: 1.4 * s, alpha: 0.92);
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
        final ry = eyeRadiusY * s;
        // Dark cocoa oval iris
        canvas.drawOval(
          Rect.fromCenter(center: ec, width: rx * 2, height: ry * 2),
          Paint()..color = _eyeCocoa,
        );
        // Warm lower chestnut reflection crescent
        canvas.drawArc(
          Rect.fromCenter(center: Offset(ec.dx, ec.dy + ry * 0.16), width: rx * 1.45, height: ry * 1.25),
          0.25,
          math.pi - 0.5,
          false,
          Paint()
            ..color = _eyeWarm
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85 * s,
        );
        // Dual crisp white sparkle highlights!
        canvas.drawCircle(
          Offset(ec.dx - rx * 0.34, ec.dy - ry * 0.34),
          0.72 * s,
          Paint()..color = Colors.white,
        );
        canvas.drawCircle(
          Offset(ec.dx + rx * 0.32, ec.dy + ry * 0.34),
          0.38 * s,
          Paint()..color = Colors.white.withValues(alpha: 0.92),
        );
        // Delicate lash curve
        final lashP = Paint()
          ..color = _eyeCocoa
          ..style = PaintingStyle.stroke
          ..strokeWidth = (hasLashes ? 1.15 : 0.9) * s
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(
          Rect.fromCenter(center: Offset(ec.dx, ec.dy - ry * 0.18), width: rx * 2.15, height: ry * 1.65),
          math.pi + 0.3,
          math.pi - 0.6,
          false,
          lashP,
        );
        if (hasLashes) {
          final dir = ec.dx < headCenter.dx ? -1.0 : 1.0;
          canvas.drawLine(
            Offset(ec.dx + dir * rx * 0.92, ec.dy - ry * 0.42),
            Offset(ec.dx + dir * rx * 1.38, ec.dy - ry * 0.86),
            lashP,
          );
        }
      }
    }

    // Soft rosy cheeks + tiny specular highlight dots
    final blushPaint = Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.38);
    final cheekOffsets = [
      Offset(headCenter.dx - (eyeSpacing + 2.4) * s, headCenter.dy + (eyeY + 2.8) * s),
      Offset(headCenter.dx + (eyeSpacing + 2.4) * s, headCenter.dy + (eyeY + 2.8) * s),
    ];
    for (final cc in cheekOffsets) {
      canvas.drawOval(
        Rect.fromCenter(center: cc, width: 3.9 * s, height: 2.3 * s),
        blushPaint,
      );
      canvas.drawCircle(
        Offset(cc.dx - 0.8 * s, cc.dy - 0.35 * s),
        0.48 * s,
        Paint()..color = Colors.white.withValues(alpha: 0.72),
      );
    }

    // Expressive cute smile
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
      canvas.drawPath(
        mouthPath,
        CozyPalette.outlinePaint(strokeWidth: 0.9 * s, alpha: 0.75),
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(center: mouthCenter, width: smileWidth * s, height: 2.9 * s),
        0.18,
        math.pi - 0.36,
        false,
        CozyPalette.outlinePaint(strokeWidth: 1.15 * s, alpha: 0.88),
      );
    }
  }

  static void _drawSpeechBubble(
    Canvas canvas,
    String text,
    Offset center,
    double s,
  ) {
    final clean = text.length > 28 ? '${text.substring(0, 26)}…' : text;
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

    final pillW = tp.width + 12 * s;
    final pillH = tp.height + 6.5 * s;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: pillW, height: pillH),
      Radius.circular(pillH * 0.5),
    );
    canvas.drawRRect(
      rect.shift(Offset(0, 1.5 * s)),
      Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = CozyPalette.cardSurface.withValues(alpha: 0.96),
    );
    canvas.drawRRect(
      rect,
      CozyPalette.outlinePaint(strokeWidth: 1.0 * s, alpha: 0.42),
    );
    // Tiny bubble tail
    final tail = Path()
      ..moveTo(center.dx - 3.2 * s, center.dy + pillH * 0.5 - 0.5 * s)
      ..lineTo(center.dx, center.dy + pillH * 0.5 + 3.6 * s)
      ..lineTo(center.dx + 3.2 * s, center.dy + pillH * 0.5 - 0.5 * s)
      ..close();
    canvas.drawPath(tail, Paint()..color = CozyPalette.cardSurface.withValues(alpha: 0.96));
    tp.paint(
      canvas,
      Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5),
    );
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
