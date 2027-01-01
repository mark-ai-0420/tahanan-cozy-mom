import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/data/recipes_catalog.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/item_sprite_registry.dart';

/// Displays an illustrated watercolor item sprite from `assets/images/items/`
/// with a graceful pastel shimmer placeholder and emoji/icon fallback when
/// unavailable in headless tests.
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

  Widget _buildPlaceholder(double inner, double radius) {
    return Container(
      width: inner,
      height: inner,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            CozyPalette.peach.withValues(alpha: 0.28),
            CozyPalette.butterYellow.withValues(alpha: 0.34),
            CozyPalette.cream.withValues(alpha: 0.45),
          ],
        ),
      ),
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.25, end: 0.52),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOut,
          builder: (context, alpha, _) {
            return Icon(
              fallbackIcon,
              size: (inner * 0.42).clamp(12.0, 28.0),
              color: CozyPalette.honeyWood.withValues(alpha: alpha),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ItemSpriteRegistry.instance.ensurePreloaded();

    final inner = (size - (backgroundColor != null ? padding * 2 : 0))
        .clamp(8.0, size);
    final cachePx = (size * 3).round().clamp(48, 384);
    final placeholderRadius = (borderRadius - padding).clamp(4.0, borderRadius);

    final image = Image.asset(
      'assets/images/items/$itemId.png',
      width: inner,
      height: inner,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      cacheWidth: cachePx,
      cacheHeight: cachePx,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        final loaded = frame != null;
        return Stack(
          alignment: Alignment.center,
          children: [
            AnimatedOpacity(
              opacity: loaded ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: _buildPlaceholder(inner, placeholderRadius),
            ),
            AnimatedOpacity(
              opacity: loaded ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: child,
            ),
          ],
        );
      },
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

/// Maps each recipe ID to its cozy dish emoji badge.
String emojiForRecipe(String recipeId) {
  return switch (recipeId) {
    'champorado' => '🍫',
    'malunggay_omelette' => '🍳',
    'arroz_caldo' => '🥣',
    'oatmeal_saba' => '🍌',
    'chicken_tinola' => '🍲',
    'ginisang_monggo' => '🥬',
    'tuna_veggie_pasta' => '🍝',
    'mango_yogurt' => '🥭',
    'sinigang' => '🍲',
    'kalabasa_soup' => '🎃',
    'nilagang_baka' => '🥩',
    'salmon_broccoli' => '🐟',
    'pancit_bihon' => '🍜',
    'garlic_shrimp_pasta' => '🍤',
    _ => '🍲',
  };
}

/// Resolves a guaranteed-valid sprite ID from [ItemSpriteRegistry.allItemIds]
/// for a recipe or cooked dish so [ItemArtwork] never triggers HTTP 404s.
String recipeHeroItemId(String recipeId) {
  final recipe = RecipesCatalog.byId(recipeId);
  if (recipe == null) return 'container_tupperware';
  return recipe.ingredients.keys.firstWhere(
    (k) => ItemSpriteRegistry.allItemIds.contains(k),
    orElse: () => 'container_tupperware',
  );
}

/// Displays a recipe or cooked dish using its hero ingredient sprite plus a
/// crisp dish emoji corner badge.
class RecipeArtwork extends StatelessWidget {
  const RecipeArtwork({
    super.key,
    required this.recipeId,
    this.size = 46,
    this.fallbackColor = CozyPalette.cocoaInk,
    this.backgroundColor,
    this.borderRadius = 13,
    this.padding = 4,
  });

  final String recipeId;
  final double size;
  final Color fallbackColor;
  final Color? backgroundColor;
  final double borderRadius;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final badgeSize = (size * 0.42).clamp(14.0, 20.0);
    final emoji = emojiForRecipe(recipeId);
    final heroId = recipeHeroItemId(recipeId);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ItemArtwork(
          itemId: heroId,
          size: size,
          fallbackEmoji: emoji,
          fallbackColor: fallbackColor,
          backgroundColor: backgroundColor,
          borderRadius: borderRadius,
          padding: padding,
        ),
        Positioned(
          right: -2,
          bottom: -2,
          child: Container(
            width: badgeSize,
            height: badgeSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: CozyPalette.cream,
              shape: BoxShape.circle,
              border: Border.all(color: CozyPalette.softBorder, width: 1),
              boxShadow: [
                BoxShadow(
                  color: CozyPalette.cocoaInk.withValues(alpha: 0.12),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Text(
              emoji,
              style: TextStyle(
                fontSize: badgeSize * 0.56,
                height: 1.0,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
