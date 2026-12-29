import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';

/// Displays an illustrated watercolor item sprite from `assets/images/items/`
/// with a graceful emoji or icon fallback when unavailable in headless tests.
class ItemArtwork extends StatelessWidget {
  const ItemArtwork({
    super.key,
    required this.itemId,
    this.size = 52,
    this.fallbackIcon = Icons.inventory_2_rounded,
    this.fallbackEmoji,
    this.fallbackColor = CozyPalette.warmAmber,
    this.backgroundColor,
    this.borderRadius = 14,
    this.padding = 4,
  });

  final String itemId;
  final double size;
  final IconData fallbackIcon;
  final String? fallbackEmoji;
  final Color fallbackColor;
  final Color? backgroundColor;
  final double borderRadius;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final inner = (size - (backgroundColor != null ? padding * 2 : 0))
        .clamp(8.0, size);

    final image = Image.asset(
      'assets/images/items/$itemId.png',
      width: inner,
      height: inner,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) {
        if (fallbackEmoji != null && fallbackEmoji!.isNotEmpty) {
          return SizedBox(
            width: inner,
            height: inner,
            child: Center(
              child: Text(
                fallbackEmoji!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: inner * 0.62, height: 1.0),
              ),
            ),
          );
        }
        return SizedBox(
          width: inner,
          height: inner,
          child: Center(
            child: Icon(
              fallbackIcon,
              size: inner * 0.62,
              color: fallbackColor,
            ),
          ),
        );
      },
    );

    if (backgroundColor == null) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: image),
      );
    }

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Center(child: image),
    );
  }
}
