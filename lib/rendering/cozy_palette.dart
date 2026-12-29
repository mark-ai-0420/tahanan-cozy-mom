import 'package:material_ui/material_ui.dart';

/// Warm pastel Filipino-home inspired palette and color helpers shared across
/// rendering, screens, and widgets.
abstract final class CozyPalette {
  // Core shared palette
  static const Color cream = Color(0xFFFFF8EE);
  static const Color peach = Color(0xFFF6C6AD);
  static const Color terracotta = Color(0xFFD98A6C);
  static const Color sage = Color(0xFF8DB39B);
  static const Color sageLight = Color(0xFFDCECE1);
  static const Color honeyWood = Color(0xFFD4A373);
  static const Color cocoaInk = Color(0xFF5A4035);
  static const Color warmAmber = Color(0xFFF7C66E);
  static const Color blush = Color(0xFFF2C1C8);
  static const Color skyBlue = Color(0xFFAAD2E6);
  static const Color lavenderNight = Color(0xFF4A4369);
  static const Color cardSurface = Color(0xFFFFFCF7);
  static const Color softBorder = Color(0xFFEBDCCB);
  static const Color mint = Color(0xFFA8D5BA);
  static const Color goldStar = Color(0xFFF2BE42);
  static const Color errorSoft = Color(0xFFE38E8E);

  // Additional cozy storybook tones for illustration depth
  static const Color creamWarm = Color(0xFFFBF0DF);
  static const Color shadowSoft = Color(0x285A4035);
  static const Color wallTrim = Color(0xFFECD6BB);
  static const Color windowFrame = Color(0xFF9E6E47);
  static const Color capizGlow = Color(0xFFFFF2D1);
  static const Color leafGreen = Color(0xFF77AC7A);
  static const Color leafDark = Color(0xFF52805A);
  static const Color butterYellow = Color(0xFFFCE9B8);
  static const Color roseHeart = Color(0xFFEB8A95);
  static const Color dustyBlue = Color(0xFF8EB4C8);
  static const Color slateText = Color(0xFF7B6357);

  // Radii constants
  static const double radiusSmall = 10.0;
  static const double radiusMedium = 16.0;
  static const double radiusLarge = 22.0;
  static const double radiusPill = 999.0;

  /// Parses `#RRGGBB`, `RRGGBB`, or `#AARRGGBB` safely without throwing.
  static Color colorFromHex(String hex, {Color fallback = peach}) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }

  /// Darkens [color] slightly for isometric shadow faces.
  static Color darken(Color color, [double amount = 0.12]) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// Lightens [color] slightly for sunlit isometric top faces.
  static Color lighten(Color color, [double amount = 0.10]) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// Consistent soft storybook outline pen.
  static Paint outlinePaint({double strokeWidth = 1.15, double alpha = 0.45}) {
    return Paint()
      ..color = cocoaInk.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
  }
}
