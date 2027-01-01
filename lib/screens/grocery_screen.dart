import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

enum _GroceryFilter { all, onList, deals, produce, protein, pantry, household }

extension on _GroceryFilter {
  String get label {
    switch (this) {
      case _GroceryFilter.all:
        return 'All';
      case _GroceryFilter.onList:
        return 'On List';
      case _GroceryFilter.deals:
        return 'Deals';
      case _GroceryFilter.produce:
        return 'Produce';
      case _GroceryFilter.protein:
        return 'Protein';
      case _GroceryFilter.pantry:
        return 'Pantry';
      case _GroceryFilter.household:
        return 'Home';
    }
  }
}

/// Palengke & Supermarket shopping screen with Suki Fresh Deals and recipe list fill.
class GroceryScreen extends StatefulWidget {
  const GroceryScreen({
    super.key,
    required this.controller,
    required this.audio,
    this.onOpenFridgeRestock,
    this.initialCart,
    this.onCartChanged,
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onOpenFridgeRestock;
  final Map<String, int>? initialCart;
  final ValueChanged<Map<String, int>>? onCartChanged;

  @override
  State<GroceryScreen> createState() => _GroceryScreenState();
}

class _GroceryScreenState extends State<GroceryScreen> {
  _GroceryFilter _filter = _GroceryFilter.all;
  late final Map<String, int> _cart;
  final ScrollController _chipScroll = ScrollController();
  bool _showChipRightFade = false;

  @override
  void initState() {
    super.initState();
    _cart = Map<String, int>.from(widget.initialCart ?? const {});
    _chipScroll.addListener(_updateChipFade);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateChipFade());
  }

  @override
  void dispose() {
    _chipScroll.removeListener(_updateChipFade);
    _chipScroll.dispose();
    super.dispose();
  }

  void _updateChipFade() {
    if (!mounted || !_chipScroll.hasClients) return;
    final pos = _chipScroll.position;
    final hasMore = pos.maxScrollExtent > 4 && pos.pixels < pos.maxScrollExtent - 4;
    if (hasMore != _showChipRightFade) {
      setState(() => _showChipRightFade = hasMore);
    }
  }

  void _notifyCart() {
    widget.onCartChanged?.call(Map<String, int>.from(_cart));
  }

  int get _cartItemCount =>
      _cart.values.fold(0, (sum, qty) => sum + (qty > 0 ? qty : 0));

  int _cartTotal(List<String> deals) {
    var total = 0;
    _cart.forEach((itemId, qty) {
      if (qty > 0) {
        total += GroceryCatalog.effectivePrice(itemId, deals) * qty;
      }
    });
    return total;
  }

  Map<String, int> _neededFromList() {
    final needed =
        Map<String, int>.from(widget.controller.state.finance.groceryList);
    widget.controller.missingIngredientsForPinnedRecipes.forEach((id, qty) {
      final current = needed[id] ?? 0;
      if (qty > current) {
        needed[id] = qty;
      }
    });
    return needed;
  }

  List<GroceryItem> _filteredItems(
    List<String> deals,
    Map<String, int> needed,
  ) {
    return GroceryCatalog.all.where((item) {
      switch (_filter) {
        case _GroceryFilter.all:
          return true;
        case _GroceryFilter.onList:
          return (needed[item.id] ?? 0) > 0;
        case _GroceryFilter.deals:
          return deals.contains(item.id);
        case _GroceryFilter.produce:
          return item.category == GroceryCategory.produce;
        case _GroceryFilter.protein:
          return item.category == GroceryCategory.protein;
        case _GroceryFilter.pantry:
          return item.category == GroceryCategory.pantry;
        case _GroceryFilter.household:
          return item.category == GroceryCategory.household;
      }
    }).toList();
  }

  void _updateQty(String itemId, int delta) {
    widget.audio.playTap();
    setState(() {
      final next = (_cart[itemId] ?? 0) + delta;
      if (next <= 0) {
        _cart.remove(itemId);
      } else {
        _cart[itemId] = next.clamp(0, 20);
      }
    });
    _notifyCart();
  }

  void _addMissingFromList() {
    final missing = _neededFromList();
    if (missing.isEmpty) return;
    widget.audio.playTap();
    setState(() {
      missing.forEach((itemId, qty) {
        if (GroceryCatalog.byId(itemId) != null && qty > 0) {
          final existing = _cart[itemId] ?? 0;
          _cart[itemId] = existing < qty ? qty : existing;
        }
      });
    });
    _notifyCart();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Added ${missing.length} list item${missing.length == 1 ? '' : 's'} to your basket!',
          ),
          backgroundColor: CozyPalette.sage,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _checkout() {
    final deals = widget.controller.state.dailyDealItemIds;
    final total = _cartTotal(deals);
    final ok = widget.controller.buyGroceryCart(Map<String, int>.from(_cart));
    if (ok) {
      widget.audio.playCoin();
      setState(_cart.clear);
      _notifyCart();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Palengke haul ready in Ref (${formatPeso(total)})!'),
            backgroundColor: CozyPalette.terracotta,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 82),
            duration: const Duration(seconds: 3),
            action: widget.onOpenFridgeRestock == null
                ? null
                : SnackBarAction(
                    label: 'Restock Ref',
                    textColor: CozyPalette.butterYellow,
                    onPressed: widget.onOpenFridgeRestock!,
                  ),
          ),
        );
    } else {
      widget.audio.playTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final deals = state.dailyDealItemIds;
        final cash = state.finance.cash;
        final neededFromList = _neededFromList();
        final items = _filteredItems(deals, neededFromList);
        final total = _cartTotal(deals);
        final canAfford = total > 0 && cash >= total;

        WidgetsBinding.instance.addPostFrameCallback((_) => _updateChipFade());

        return Scaffold(
          backgroundColor: CozyPalette.cream,
          appBar: AppBar(
            backgroundColor: CozyPalette.cream,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 4,
            title: const Text(
              'Palengke & Market',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: CozyPalette.cocoaInk,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: CozyPillBadge(
                    label: formatPeso(cash),
                    icon: Icons.account_balance_wallet_rounded,
                    backgroundColor: CozyPalette.peach.withValues(alpha: 0.45),
                    borderColor: CozyPalette.honeyWood.withValues(alpha: 0.5),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              // Category filter chips including On List + right-edge fade
              SizedBox(
                height: 44,
                child: Stack(
                  children: [
                    ListView.separated(
                      controller: _chipScroll,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 4, 28, 4),
                      itemCount: _GroceryFilter.values.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final f = _GroceryFilter.values[index];
                        final selected = _filter == f;
                        final chipText = f == _GroceryFilter.deals
                            ? 'Deals (${deals.length})'
                            : (f == _GroceryFilter.onList &&
                                    neededFromList.isNotEmpty
                                ? 'On List (${neededFromList.length})'
                                : f.label);
                        return ChoiceChip(
                          label: Text(
                            chipText,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? CozyPalette.cardSurface
                                  : CozyPalette.cocoaInk,
                            ),
                          ),
                          selected: selected,
                          selectedColor: f == _GroceryFilter.deals
                              ? CozyPalette.terracotta
                              : CozyPalette.sage,
                          backgroundColor: CozyPalette.cardSurface,
                          side: BorderSide(
                            color: selected
                                ? Colors.transparent
                                : CozyPalette.softBorder,
                          ),
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                          onSelected: (_) {
                            widget.audio.playTap();
                            setState(() => _filter = f);
                          },
                        );
                      },
                    ),
                    if (_showChipRightFade)
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        width: 28,
                        child: IgnorePointer(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  CozyPalette.cream.withValues(alpha: 0.0),
                                  CozyPalette.cream,
                                ],
                              ),
                            ),
                            alignment: Alignment.centerRight,
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Suki Fresh Deal strip + 1-tap "Add Missing from List"
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                child: CozyCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  color: CozyPalette.peach.withValues(alpha: 0.30),
                  borderColor: CozyPalette.warmAmber.withValues(alpha: 0.45),
                  elevated: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.local_offer_rounded,
                            size: 16,
                            color: CozyPalette.terracotta,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Suki Fresh Deal: 25% off ${deals.length} picks today!',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (neededFromList.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${neededFromList.length} item${neededFromList.length == 1 ? '' : 's'} on your recipe list',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: CozyPalette.cocoaInk
                                    .withValues(alpha: 0.78),
                              ),
                            ),
                            CozyPrimaryButton(
                              label: 'Add Missing from List',
                              icon: Icons.playlist_add_check_rounded,
                              compact: true,
                              backgroundColor: CozyPalette.sage,
                              onPressed: _addMissingFromList,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Grocery catalog list
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          _filter == _GroceryFilter.onList
                              ? 'Nothing missing on your recipe list right now!'
                              : 'No items in this category.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.65),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final isDeal = deals.contains(item.id);
                          final price =
                              GroceryCatalog.effectivePrice(item.id, deals);
                          final pantryQty = state.pantry[item.id] ?? 0;
                          final listQty = neededFromList[item.id] ?? 0;
                          final cartQty = _cart[item.id] ?? 0;
                          final tint = CozyPalette.colorFromHex(item.colorHex);

                          return CozyCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            borderColor: cartQty > 0
                                ? CozyPalette.terracotta.withValues(alpha: 0.65)
                                : (isDeal
                                    ? CozyPalette.warmAmber
                                        .withValues(alpha: 0.65)
                                    : CozyPalette.softBorder),
                            child: Row(
                              children: [
                                ItemArtwork(
                                  itemId: item.id,
                                  size: 42,
                                  fallbackEmoji: item.emoji,
                                  fallbackColor: tint,
                                  backgroundColor: tint.withValues(alpha: 0.28),
                                  borderRadius: 12,
                                  padding: 3,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 5,
                                        runSpacing: 3,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: CozyPalette.cocoaInk,
                                            ),
                                          ),
                                          if (isDeal)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: CozyPalette.terracotta,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: const Text(
                                                '-25%',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      CozyPalette.cardSurface,
                                                ),
                                              ),
                                            ),
                                          if (listQty > 0)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: CozyPalette.mint
                                                    .withValues(alpha: 0.55),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: CozyPalette.sage,
                                                  width: 0.9,
                                                ),
                                              ),
                                              child: Text(
                                                'On List ($listQty)',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                  color: CozyPalette.cocoaInk,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 2,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Wrap(
                                            spacing: 4,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                formatPeso(price),
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w800,
                                                  color: isDeal
                                                      ? CozyPalette.terracotta
                                                      : CozyPalette.cocoaInk,
                                                ),
                                              ),
                                              if (isDeal)
                                                Text(
                                                  formatPeso(item.basePrice),
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    decoration: TextDecoration
                                                        .lineThrough,
                                                    color: CozyPalette.cocoaInk
                                                        .withValues(alpha: 0.45),
                                                  ),
                                                ),
                                              Text(
                                                '/ ${item.unitLabel}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: CozyPalette.cocoaInk
                                                      .withValues(alpha: 0.65),
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            'Pantry: $pantryQty',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: CozyPalette.sage,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 2),
                                // >= 40px touch-target -/+ stepper
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _QtyButton(
                                      icon: Icons.remove_rounded,
                                      tooltip: 'Remove ${item.name}',
                                      enabled: cartQty > 0,
                                      onTap: () => _updateQty(item.id, -1),
                                    ),
                                    SizedBox(
                                      width: 20,
                                      child: Text(
                                        '$cartQty',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: CozyPalette.cocoaInk,
                                        ),
                                      ),
                                    ),
                                    _QtyButton(
                                      icon: Icons.add_rounded,
                                      tooltip: 'Add ${item.name}',
                                      enabled: true,
                                      filled: true,
                                      onTap: () => _updateQty(item.id, 1),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),

              // Sticky Checkout Bar
              Container(
                decoration: BoxDecoration(
                  color: CozyPalette.cardSurface,
                  border: const Border(
                    top: BorderSide(color: CozyPalette.softBorder, width: 1.3),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _cartItemCount == 0
                                    ? 'Basket empty'
                                    : 'Basket: $_cartItemCount item${_cartItemCount == 1 ? '' : 's'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 1),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${formatPeso(total)}  ·  Bal ${formatPeso(cash)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: total > cash
                                        ? CozyPalette.terracotta
                                        : CozyPalette.cocoaInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        CozyPrimaryButton(
                          label: total > cash ? 'Low Funds' : 'Checkout',
                          icon: Icons.shopping_bag_rounded,
                          backgroundColor: total > cash
                              ? CozyPalette.errorSoft
                              : CozyPalette.terracotta,
                          onPressed: canAfford ? _checkout : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = !enabled
        ? CozyPalette.softBorder.withValues(alpha: 0.45)
        : (filled ? CozyPalette.sage : CozyPalette.cream);
    final fg = !enabled
        ? CozyPalette.cocoaInk.withValues(alpha: 0.3)
        : (filled ? CozyPalette.cardSurface : CozyPalette.cocoaInk);

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: tooltip,
        child: InkResponse(
          radius: 22,
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 17, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
