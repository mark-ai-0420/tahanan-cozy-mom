import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';

/// Formats an integer peso amount with thousands separators (e.g., `₱1,500`).
String formatPeso(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buffer.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  return negative ? '-₱$buffer' : '₱$buffer';
}

/// Subtle plush spring press-scale wrapper (`1.0 -> 0.96`, `110ms` `easeOutBack`)
/// that listens to raw pointer events so it never competes with `InkWell` gestures.
class _CozyPressScale extends StatefulWidget {
  const _CozyPressScale({
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  State<_CozyPressScale> createState() => _CozyPressScaleState();
}

class _CozyPressScaleState extends State<_CozyPressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant _CozyPressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _pressed) {
      _pressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Soft rounded card matching Tahanan's warm pastel aesthetic.
class CozyCard extends StatelessWidget {
  const CozyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.borderRadius = 18,
    this.onTap,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final decoration = BoxDecoration(
      color: color ?? CozyPalette.cardSurface,
      borderRadius: radius,
      border: Border.all(
        color: borderColor ?? CozyPalette.softBorder,
        width: 1.2,
      ),
      boxShadow: elevated
          ? [
              BoxShadow(
                color: CozyPalette.cocoaInk.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ]
          : null,
    );

    final content = Padding(padding: padding, child: child);
    final card = Container(
      margin: margin,
      decoration: decoration,
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: content,
              ),
            ),
    );
    return _CozyPressScale(enabled: onTap != null, child: card);
  }
}

/// Compact pill-shaped badge for HUD stats, tags, and status indicators.
class CozyPillBadge extends StatelessWidget {
  const CozyPillBadge({
    super.key,
    required this.label,
    this.icon,
    this.leading,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    this.fontSize = 12,
    this.fontWeight = FontWeight.w700,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final Widget? leading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final FontWeight fontWeight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = foregroundColor ?? CozyPalette.cocoaInk;
    final bg = backgroundColor ?? CozyPalette.cardSurface;
    final bd = borderColor ?? CozyPalette.softBorder;
    final radius = BorderRadius.circular(999);

    final row = Padding(
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: 4),
          ] else if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: fontSize,
                fontWeight: fontWeight,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );

    final pill = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: bd, width: 1.1),
      ),
      child: onTap == null
          ? row
          : Material(
              color: Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: row,
              ),
            ),
    );
    return _CozyPressScale(enabled: onTap != null, child: pill);
  }
}

/// Primary warm rounded action button used across modals and screens.
class CozyPrimaryButton extends StatelessWidget {
  const CozyPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.compact = false,
    this.expanded = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool compact;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? CozyPalette.terracotta;
    final fg = foregroundColor ?? CozyPalette.cardSurface;
    final enabled = onPressed != null;

    final button = ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: enabled ? bg : CozyPalette.softBorder,
        foregroundColor: enabled ? fg : CozyPalette.cocoaInk.withValues(alpha: 0.5),
        disabledBackgroundColor: CozyPalette.softBorder,
        disabledForegroundColor: CozyPalette.cocoaInk.withValues(alpha: 0.5),
        elevation: enabled ? 1.5 : 0,
        shadowColor: CozyPalette.cocoaInk.withValues(alpha: 0.2),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 18,
          vertical: compact ? 9 : 12,
        ),
        minimumSize: Size(compact ? 0 : 64, compact ? 40 : 44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 12 : 16),
        ),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 16 : 18),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 12 : 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    final scaled = _CozyPressScale(enabled: enabled, child: button);
    return expanded ? SizedBox(width: double.infinity, child: scaled) : scaled;
  }
}

/// Pinggang Pinoy-inspired Go / Grow / Glow nutrition badge chip.
class NutritionTagChip extends StatelessWidget {
  const NutritionTagChip({
    super.key,
    required this.tag,
    this.compact = false,
  });

  final NutritionTag tag;
  final bool compact;

  IconData get _icon {
    switch (tag) {
      case NutritionTag.goCarbs:
        return Icons.bolt_rounded;
      case NutritionTag.growProtein:
        return Icons.fitness_center_rounded;
      case NutritionTag.glowVeggies:
        return Icons.eco_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tint = CozyPalette.colorFromHex(tag.colorHex);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: tint.withValues(alpha: 0.85),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _icon,
            size: compact ? 11 : 13,
            color: CozyPalette.cocoaInk.withValues(alpha: 0.85),
          ),
          const SizedBox(width: 3),
          Text(
            tag.label,
            style: TextStyle(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w700,
              color: CozyPalette.cocoaInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Smooth pastel rounded progress bar with optional label and percentage.
class CozyProgressBar extends StatelessWidget {
  const CozyProgressBar({
    super.key,
    required this.value,
    this.color,
    this.trackColor,
    this.height = 10,
    this.label,
    this.trailingText,
  });

  final double value;
  final Color? color;
  final Color? trackColor;
  final double height;
  final String? label;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    final barColor = color ?? CozyPalette.sage;
    final bg = trackColor ?? CozyPalette.softBorder.withValues(alpha: 0.55);

    final track = ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: height,
        width: double.infinity,
        color: bg,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: clamped, end: clamped),
          duration: const Duration(milliseconds: 360),
          curve: Curves.easeOutCubic,
          builder: (context, animatedVal, _) {
            final isFull = animatedVal >= 0.999;
            return FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: animatedVal,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(999),
                      gradient: isFull
                          ? LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Color.lerp(barColor, Colors.white, 0.24) ??
                                    barColor,
                                barColor,
                              ],
                            )
                          : null,
                    ),
                  ),
                  if (isFull)
                    TweenAnimationBuilder<double>(
                      key: const ValueKey('cozy_bar_full_shimmer'),
                      tween: Tween(begin: -1.3, end: 1.9),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeInOutCubic,
                      builder: (context, shift, _) {
                        return DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(shift - 0.55, -0.3),
                              end: Alignment(shift + 0.55, 0.3),
                              colors: [
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.38),
                                Colors.white.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );

    if (label == null && trailingText == null) return track;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (label != null)
              Expanded(
                child: Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
            if (trailingText != null)
              Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        track,
      ],
    );
  }
}

/// Shared cozy icon mapping for household chores.
IconData iconForChore(ChoreType type) {
  switch (type) {
    case ChoreType.laundry:
      return Icons.local_laundry_service_rounded;
    case ChoreType.sweepFloor:
      return Icons.cleaning_services_rounded;
    case ChoreType.tidyToys:
      return Icons.toys_rounded;
    case ChoreType.washDishes:
      return Icons.countertops_rounded;
    case ChoreType.harvestHerbs:
      return Icons.eco_rounded;
    case ChoreType.waterPlants:
      return Icons.water_drop_rounded;
  }
}

/// Shared cozy emoji mapping for household chores.
String emojiForChore(ChoreType type) {
  switch (type) {
    case ChoreType.laundry:
      return '🧺';
    case ChoreType.sweepFloor:
      return '🧹';
    case ChoreType.tidyToys:
      return '🧸';
    case ChoreType.washDishes:
      return '🫧';
    case ChoreType.harvestHerbs:
      return '🌿';
    case ChoreType.waterPlants:
      return '💧';
  }
}

/// Shared cozy icon mapping for furniture categories.
IconData iconForFurnitureCategory(FurnitureCategory category) {
  switch (category) {
    case FurnitureCategory.seating:
      return Icons.chair_rounded;
    case FurnitureCategory.table:
      return Icons.table_restaurant_rounded;
    case FurnitureCategory.storage:
      return Icons.inventory_2_rounded;
    case FurnitureCategory.decor:
      return Icons.palette_rounded;
    case FurnitureCategory.plant:
      return Icons.local_florist_rounded;
    case FurnitureCategory.toddler:
      return Icons.child_friendly_rounded;
    case FurnitureCategory.lighting:
      return Icons.light_rounded;
    case FurnitureCategory.appliance:
      return Icons.kitchen_rounded;
  }
}
