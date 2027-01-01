import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

/// Decor Shop, Appliances, Walls & Floors Live Preview, House Tier Expansion,
/// and Inventory Place-in-Room sheet.
class DecorShopSheet extends StatefulWidget {
  const DecorShopSheet({
    super.key,
    required this.controller,
    required this.audio,
    this.initialTab = 0,
    this.isDocked = false,
    this.onEnterBuildMode,
    this.onPreviewStarted,
    this.onVisitApplianceStore,
    this.onPlaceAndArrange,
  });

  final GameController controller;
  final CozyAudioService audio;
  final int initialTab;
  final bool isDocked;
  final VoidCallback? onEnterBuildMode;
  final VoidCallback? onPreviewStarted;
  final VoidCallback? onVisitApplianceStore;
  final void Function(String instanceId, RoomId room)? onPlaceAndArrange;

  @override
  State<DecorShopSheet> createState() => _DecorShopSheetState();
}

class _DecorShopSheetState extends State<DecorShopSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _onlyThisRoom = false;
  bool _unplacedOnly = false;
  DecorTheme? _selectedTheme;
  FurnitureCategory? _selectedCategory;
  SurfaceKind? _surfaceFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 5,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 4),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _closeSheetIfPushed() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    }
  }

  void _previewFurniture(FurnitureCatalogItem item) {
    widget.audio.playTap();
    final controller = widget.controller;
    final unlocked = controller.unlockedRooms;
    if (!unlocked.contains(item.room) &&
        !item.fitsInRoom(controller.state.activeRoom)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Expand to ${item.room.requiredTier.label} to preview ${item.room.label} decor!',
          ),
          backgroundColor: CozyPalette.honeyWood,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _tabController.animateTo(3);
      return;
    }

    if (controller.state.activeRoom != item.room &&
        !item.fitsInRoom(controller.state.activeRoom) &&
        unlocked.contains(item.room)) {
      controller.setActiveRoom(item.room);
    }
    controller.setPreviewFurniture(item);
    widget.onPreviewStarted?.call();
    _closeSheetIfPushed();
  }

  void _previewSurface(SurfaceStyle style) {
    widget.audio.playTap();
    widget.controller.setPreviewSurface(style);
    widget.onPreviewStarted?.call();
    _closeSheetIfPushed();
  }

  void _enterBuildMode() {
    widget.audio.playTap();
    _closeSheetIfPushed();
    widget.onEnterBuildMode?.call();
  }

  void _placeOrArrangeOwned(String itemId, {required bool isAppliance}) {
    final existing = widget.controller.state.placedFurniture
        .where((p) => p.itemId == itemId)
        .firstOrNull;
    if (existing != null) {
      widget.audio.playTap();
      _closeSheetIfPushed();
      widget.onPlaceAndArrange?.call(existing.instanceId, existing.room);
      return;
    }

    final placed = widget.controller.placeOwnedFurniture(
      itemId,
      isAppliance: isAppliance,
    );
    if (placed != null) {
      widget.audio.playWoodThud();
      _closeSheetIfPushed();
      widget.onPlaceAndArrange?.call(placed.instanceId, placed.room);
    } else {
      widget.audio.playTap();
    }
  }

  Widget _levelBadge(int requiredLevel, int momLevel) {
    final locked = momLevel < requiredLevel;
    return CozyPillBadge(
      label: 'Lv.$requiredLevel',
      icon: locked ? Icons.lock_rounded : null,
      backgroundColor: locked
          ? CozyPalette.errorSoft.withValues(alpha: 0.22)
          : CozyPalette.skyBlue.withValues(alpha: 0.35),
      borderColor: locked
          ? CozyPalette.errorSoft.withValues(alpha: 0.65)
          : CozyPalette.dustyBlue.withValues(alpha: 0.55),
      fontSize: 10,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;

        return Material(
          color: CozyPalette.cream,
          borderRadius: widget.isDocked
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            bottom: !widget.isDocked,
            child: Column(
              children: [
                if (!widget.isDocked)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 4),
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: CozyPalette.softBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),

                // Header
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    widget.isDocked ? 8 : 4,
                    12,
                    6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!widget.isDocked) ...[
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Decor & Upgrades',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            CozyPillBadge(
                              label: formatPeso(state.finance.cash),
                              backgroundColor:
                                  CozyPalette.peach.withValues(alpha: 0.4),
                              borderColor:
                                  CozyPalette.honeyWood.withValues(alpha: 0.45),
                              fontSize: 11.5,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (widget.isDocked)
                                CozyPillBadge(
                                  label: formatPeso(state.finance.cash),
                                  backgroundColor:
                                      CozyPalette.peach.withValues(alpha: 0.4),
                                  borderColor: CozyPalette.honeyWood
                                      .withValues(alpha: 0.45),
                                  fontSize: 10.5,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 4,
                                  ),
                                ),
                              CozyPillBadge(
                                label:
                                    'Warmth ${widget.controller.homeWarmthScore}',
                                icon: Icons.favorite_rounded,
                                backgroundColor: CozyPalette.cream,
                                fontSize: 10.5,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (widget.onVisitApplianceStore != null)
                                CozyPrimaryButton(
                                  label: 'Visit Store',
                                  icon: Icons.storefront_rounded,
                                  compact: true,
                                  backgroundColor: CozyPalette.honeyWood,
                                  onPressed: () {
                                    widget.audio.playTap();
                                    _closeSheetIfPushed();
                                    widget.onVisitApplianceStore?.call();
                                  },
                                ),
                              CozyPrimaryButton(
                                label: 'Arrange Room',
                                icon: Icons.grid_view_rounded,
                                compact: true,
                                backgroundColor: CozyPalette.sage,
                                onPressed: _enterBuildMode,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Tabs (compact labels so all 5 fit cleanly on 360px with right-edge scroll fade)
                _RightEdgeFade(
                  child: TabBar(
                    controller: _tabController,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: CozyPalette.terracotta,
                    unselectedLabelColor:
                        CozyPalette.cocoaInk.withValues(alpha: 0.62),
                    indicatorColor: CozyPalette.terracotta,
                    indicatorWeight: 2.8,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 10),
                    labelStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                    tabs: const [
                      Tab(text: 'Furniture'),
                      Tab(text: 'Appliances'),
                      Tab(text: 'Walls'),
                      Tab(text: 'House Tier'),
                      Tab(text: 'Inventory'),
                    ],
                  ),
                ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildFurnitureTab(state),
                      _buildAppliancesTab(state),
                      _buildSurfacesTab(state),
                      _buildHouseTierTab(state),
                      _buildInventoryTab(state),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFurnitureTab(GameState state) {
    final activeRoom = state.activeRoom;
    final momLevel = state.momStats.level;
    final categories = FurnitureCategory.values
        .where((c) => c != FurnitureCategory.appliance)
        .toList();

    final items = FurnitureCatalog.all.where((item) {
      if (_onlyThisRoom &&
          item.room != activeRoom &&
          !item.fitsInRoom(activeRoom)) {
        return false;
      }
      if (_selectedTheme != null && item.theme != _selectedTheme) {
        return false;
      }
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        _RightEdgeFade(
          child: SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 5, 16, 4),
              children: [
                FilterChip(
                  label: Text(
                    activeRoom.shortLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _onlyThisRoom
                          ? CozyPalette.cardSurface
                          : CozyPalette.cocoaInk,
                    ),
                  ),
                  selected: _onlyThisRoom,
                  selectedColor: CozyPalette.sage,
                  backgroundColor: CozyPalette.cardSurface,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (val) {
                    widget.audio.playTap();
                    setState(() => _onlyThisRoom = val);
                  },
                ),
                const SizedBox(width: 6),
                for (final theme in DecorTheme.values) ...[
                  ChoiceChip(
                    label: Text(
                      theme.label.split(' ').last,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: _selectedTheme == theme
                            ? CozyPalette.cardSurface
                            : CozyPalette.cocoaInk,
                      ),
                    ),
                    selected: _selectedTheme == theme,
                    selectedColor: CozyPalette.terracotta,
                    backgroundColor: CozyPalette.cardSurface,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (val) {
                      widget.audio.playTap();
                      setState(() => _selectedTheme = val ? theme : null);
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
        _RightEdgeFade(
          child: SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 2, 16, 5),
              children: [
                ChoiceChip(
                  label: Text(
                    'All Types',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _selectedCategory == null
                          ? CozyPalette.cardSurface
                          : CozyPalette.cocoaInk,
                    ),
                  ),
                  selected: _selectedCategory == null,
                  selectedColor: CozyPalette.honeyWood,
                  backgroundColor: CozyPalette.cardSurface,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) {
                    widget.audio.playTap();
                    setState(() => _selectedCategory = null);
                  },
                ),
                const SizedBox(width: 6),
                for (final category in categories) ...[
                  ChoiceChip(
                    avatar: Icon(
                      iconForFurnitureCategory(category),
                      size: 13,
                      color: _selectedCategory == category
                          ? CozyPalette.cardSurface
                          : CozyPalette.cocoaInk.withValues(alpha: 0.72),
                    ),
                    label: Text(
                      category.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _selectedCategory == category
                            ? CozyPalette.cardSurface
                            : CozyPalette.cocoaInk,
                      ),
                    ),
                    selected: _selectedCategory == category,
                    selectedColor: CozyPalette.honeyWood,
                    backgroundColor: CozyPalette.cardSurface,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (val) {
                      widget.audio.playTap();
                      setState(() => _selectedCategory = val ? category : null);
                    },
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'No decor matches these filters yet.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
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
                    final owned = state.ownedFurnitureIds.contains(item.id);
                    final placedCount =
                        widget.controller.placedCountForItem(item.id);
                    final levelUnlocked = momLevel >= item.unlockLevel;
                    final roomUnlocked =
                        widget.controller.unlockedRooms.contains(item.room) ||
                            item.fitsInRoom(activeRoom);
                    final canAfford = state.finance.cash >= item.price;
                    final primary =
                        CozyPalette.colorFromHex(item.primaryColorHex);
                    final accent =
                        CozyPalette.colorFromHex(item.accentColorHex);

                    final buyLabel = !levelUnlocked
                        ? 'Lv.${item.unlockLevel}'
                        : (owned
                            ? (placedCount > 0
                                ? 'Buy Extra (×$placedCount)'
                                : 'Buy Extra')
                            : 'Buy ${formatPeso(item.price)}');

                    return CozyCard(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.65),
                                  ),
                                ),
                                child: ItemArtwork(
                                  itemId: item.id,
                                  size: 52,
                                  fallbackIcon:
                                      iconForFurnitureCategory(item.category),
                                  fallbackColor: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.8),
                                  backgroundColor:
                                      primary.withValues(alpha: 0.82),
                                  borderRadius: 13,
                                  padding: 4,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: CozyPalette.cocoaInk,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        if (owned)
                                          CozyPillBadge(
                                            label: 'Owned',
                                            backgroundColor: CozyPalette.mint
                                                .withValues(alpha: 0.5),
                                            borderColor: CozyPalette.sage,
                                            fontSize: 10,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                          )
                                        else
                                          _levelBadge(
                                            item.unlockLevel,
                                            momLevel,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: CozyPalette.cocoaInk
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 5,
                                      runSpacing: 3,
                                      children: [
                                        CozyPillBadge(
                                          label: item.room.shortLabel,
                                          fontSize: 10,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                        ),
                                        CozyPillBadge(
                                          label: '+${item.warmthPoints} Warmth',
                                          icon: item.emitsWarmLight
                                              ? Icons.wb_incandescent_rounded
                                              : Icons.favorite_rounded,
                                          backgroundColor: item.emitsWarmLight
                                              ? CozyPalette.warmAmber
                                                  .withValues(alpha: 0.28)
                                              : CozyPalette.peach
                                                  .withValues(alpha: 0.3),
                                          fontSize: 10,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                        ),
                                        if (owned)
                                          CozyPillBadge(
                                            label: formatPeso(item.price),
                                            backgroundColor: CozyPalette.peach
                                                .withValues(alpha: 0.25),
                                            fontSize: 10,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                          ),
                                        if (owned && item.unlockLevel > 1)
                                          _levelBadge(
                                            item.unlockLevel,
                                            momLevel,
                                          ),
                                        if (!roomUnlocked)
                                          CozyPillBadge(
                                            label:
                                                item.room.requiredTier.label,
                                            icon: Icons.lock_rounded,
                                            backgroundColor: CozyPalette
                                                .errorSoft
                                                .withValues(alpha: 0.22),
                                            fontSize: 10,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (owned)
                                CozyPrimaryButton(
                                  label: 'Place / Arrange',
                                  icon: Icons.open_with_rounded,
                                  compact: true,
                                  backgroundColor: CozyPalette.sage,
                                  onPressed: () => _placeOrArrangeOwned(
                                    item.id,
                                    isAppliance: false,
                                  ),
                                ),
                              OutlinedButton.icon(
                                onPressed: () => _previewFurniture(item),
                                icon: const Icon(
                                  Icons.visibility_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Preview',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: CozyPalette.cocoaInk,
                                  side: const BorderSide(
                                    color: CozyPalette.softBorder,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(0, 40),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              CozyPrimaryButton(
                                label: buyLabel,
                                icon: levelUnlocked ? null : Icons.lock_rounded,
                                compact: true,
                                onPressed: (levelUnlocked && canAfford)
                                    ? () {
                                        final ok = widget.controller
                                            .buyFurniture(item.id);
                                        if (ok) {
                                          widget.audio.playCoin();
                                          widget.audio.playWoodThud();
                                        }
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAppliancesTab(GameState state) {
    final momLevel = state.momStats.level;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      itemCount: AppliancesCatalog.all.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final app = AppliancesCatalog.all[index];
        final owned = state.ownedApplianceIds.contains(app.id);
        final levelUnlocked = momLevel >= app.unlockLevel;
        final tradeIn =
            AppliancesCatalog.tradeInCredit(app.id, state.ownedApplianceIds);
        final effPrice =
            AppliancesCatalog.effectivePrice(app.id, state.ownedApplianceIds);
        final canAfford = state.finance.cash >= effPrice;
        final accent = CozyPalette.colorFromHex(app.accentColorHex);
        final primary = CozyPalette.colorFromHex(app.primaryColorHex);

        final perks = <String>[];
        if (app.energyDiscount > 0) {
          final pct = (app.energyDiscount * 100).round();
          perks.add(
            app.affectsCooking
                ? '-$pct% Cook Energy'
                : '-$pct% Chore Energy',
          );
        }
        if (app.qualityBonus > 0) {
          perks.add('+${(app.qualityBonus * 100).round()}% Quality');
        }
        if (app.autoCleanEnabled) perks.add('Auto-Sweeps!');
        if (app.unlocksLaptop) perks.add('Unlocks Laptop Hub');

        return CozyCard(
          padding: const EdgeInsets.all(10),
          borderColor: owned
              ? CozyPalette.sage.withValues(alpha: 0.7)
              : CozyPalette.softBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: accent, width: 1.4),
                    ),
                    child: ItemArtwork(
                      itemId: app.id,
                      size: 52,
                      fallbackIcon: app.unlocksLaptop
                          ? Icons.laptop_mac_rounded
                          : (app.autoCleanEnabled
                              ? Icons.smart_toy_rounded
                              : Icons.kitchen_rounded),
                      fallbackColor:
                          CozyPalette.cocoaInk.withValues(alpha: 0.8),
                      backgroundColor: primary,
                      borderRadius: 13,
                      padding: 4,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                app.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            _levelBadge(app.unlockLevel, momLevel),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          app.description,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.76),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            for (final perk in perks)
                              CozyPillBadge(
                                label: perk,
                                backgroundColor:
                                    CozyPalette.mint.withValues(alpha: 0.45),
                                borderColor: CozyPalette.sage,
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                            if (!owned && tradeIn > 0)
                              CozyPillBadge(
                                label: '50% Trade-In (-${formatPeso(tradeIn)})',
                                icon: Icons.swap_horiz_rounded,
                                backgroundColor: CozyPalette.butterYellow,
                                borderColor: CozyPalette.warmAmber,
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                            CozyPillBadge(
                              label: app.room.shortLabel,
                              fontSize: 10,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (owned) ...[
                    const CozyPillBadge(
                      label: 'Owned & Active',
                      icon: Icons.check_circle_rounded,
                      backgroundColor: CozyPalette.sageLight,
                      foregroundColor: CozyPalette.cocoaInk,
                      borderColor: CozyPalette.sage,
                    ),
                    CozyPrimaryButton(
                      label: 'Place / Arrange',
                      icon: Icons.open_with_rounded,
                      compact: true,
                      backgroundColor: CozyPalette.sage,
                      onPressed: () => _placeOrArrangeOwned(
                        app.id,
                        isAppliance: true,
                      ),
                    ),
                  ] else
                    CozyPrimaryButton(
                      label: levelUnlocked
                          ? 'Buy ${formatPeso(effPrice)}'
                          : 'Unlocks Lv.${app.unlockLevel}',
                      icon: levelUnlocked ? null : Icons.lock_rounded,
                      compact: true,
                      onPressed: (levelUnlocked && canAfford)
                          ? () {
                              final ok =
                                  widget.controller.buyAppliance(app.id);
                              if (ok) {
                                widget.audio.playSuccess();
                              }
                            }
                          : null,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSurfacesTab(GameState state) {
    final activeRoom = state.activeRoom;
    final momLevel = state.momStats.level;
    final currentWall = state.roomWallpapers[activeRoom];
    final currentFloor = state.roomFloorings[activeRoom];
    final surfaces = FurnitureCatalog.allSurfaces.where((s) {
      if (_surfaceFilter != null && s.kind != _surfaceFilter) return false;
      return true;
    }).toList();

    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: _RightEdgeFade(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 4),
              child: Row(
                children: [
                  for (final entry in [
                    (null, 'All'),
                    (SurfaceKind.wallpaper, 'Wallpapers'),
                    (SurfaceKind.flooring, 'Floorings'),
                  ]) ...[
                    ChoiceChip(
                      label: Text(
                        entry.$2,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _surfaceFilter == entry.$1
                              ? CozyPalette.cardSurface
                              : CozyPalette.cocoaInk,
                        ),
                      ),
                      selected: _surfaceFilter == entry.$1,
                      selectedColor: CozyPalette.sage,
                      backgroundColor: CozyPalette.cardSurface,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        widget.audio.playTap();
                        setState(() => _surfaceFilter = entry.$1);
                      },
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            itemCount: surfaces.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final style = surfaces[index];
              final owned = state.ownedSurfaceIds.contains(style.id);
              final applied =
                  currentWall == style.id || currentFloor == style.id;
              final levelUnlocked = momLevel >= style.unlockLevel;
              final canAfford = state.finance.cash >= style.price;
              final c1 = CozyPalette.colorFromHex(style.primaryColorHex);
              final c2 = CozyPalette.colorFromHex(style.secondaryColorHex);

              return CozyCard(
                padding: const EdgeInsets.all(10),
                borderColor: applied
                    ? CozyPalette.sage
                    : CozyPalette.softBorder,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: applied
                                  ? CozyPalette.sage
                                  : CozyPalette.softBorder,
                              width: applied ? 1.8 : 1.4,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CustomPaint(
                            painter: _SurfaceSwatchPainter(
                              patternKey: style.patternKey,
                              primary: c1,
                              secondary: c2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      style.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                        color: CozyPalette.cocoaInk,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  _levelBadge(style.unlockLevel, momLevel),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 5,
                                runSpacing: 3,
                                children: [
                                  CozyPillBadge(
                                    label: style.kind.label,
                                    fontSize: 10,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                  ),
                                  CozyPillBadge(
                                    label: '+${style.warmthPoints} Warmth',
                                    backgroundColor:
                                        CozyPalette.peach.withValues(alpha: 0.3),
                                    fontSize: 10,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                  ),
                                  if (applied)
                                    CozyPillBadge(
                                      label: 'In ${activeRoom.shortLabel}',
                                      backgroundColor: CozyPalette.mint
                                          .withValues(alpha: 0.5),
                                      borderColor: CozyPalette.sage,
                                      fontSize: 10,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed:
                              applied ? null : () => _previewSurface(style),
                          icon: const Icon(Icons.visibility_rounded, size: 15),
                          label: const Text(
                            'Preview',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: CozyPalette.cocoaInk,
                            side: const BorderSide(color: CozyPalette.softBorder),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: const Size(0, 40),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (owned)
                          CozyPrimaryButton(
                            label: applied ? 'Applied' : 'Apply',
                            compact: true,
                            backgroundColor: CozyPalette.sage,
                            onPressed: applied
                                ? null
                                : () {
                                    widget.audio.playTap();
                                    widget.controller
                                        .applySurface(activeRoom, style.id);
                                  },
                          )
                        else
                          CozyPrimaryButton(
                            label: levelUnlocked
                                ? 'Buy ${formatPeso(style.price)}'
                                : 'Lv.${style.unlockLevel}',
                            icon: levelUnlocked ? null : Icons.lock_rounded,
                            compact: true,
                            onPressed: (levelUnlocked && canAfford)
                                ? () {
                                    final ok = widget.controller
                                        .buySurface(style.id);
                                    if (ok) {
                                      widget.audio.playCoin();
                                    }
                                  }
                                : null,
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHouseTierTab(GameState state) {
    final currentTier = state.houseTier;
    final nextTier = currentTier.nextTier;
    final momLevel = state.momStats.level;

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
      children: [
        CozyCard(
          color: CozyPalette.peach.withValues(alpha: 0.28),
          borderColor: CozyPalette.honeyWood.withValues(alpha: 0.45),
          elevated: false,
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Icon(
                Icons.home_rounded,
                color: CozyPalette.terracotta,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current Home: ${currentTier.label}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    Text(
                      'Warmth Score: ${widget.controller.homeWarmthScore}  ·  ${widget.controller.unlockedRooms.length}/6 Rooms',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final tier in HouseTier.values) ...[
          () {
            final unlocked = currentTier.index >= tier.index;
            final isNext = nextTier == tier;
            final levelUnlocked = momLevel >= tier.requiredLevel;
            final canAfford = state.finance.cash >= tier.upgradeCost;

            return CozyCard(
              margin: const EdgeInsets.only(bottom: 10),
              borderColor: isNext
                  ? CozyPalette.terracotta
                  : (unlocked ? CozyPalette.sage : CozyPalette.softBorder),
              color: unlocked
                  ? CozyPalette.cardSurface
                  : CozyPalette.cream.withValues(alpha: 0.9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tier.label,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _levelBadge(tier.requiredLevel, momLevel),
                      const SizedBox(width: 4),
                      if (currentTier == tier)
                        const CozyPillBadge(
                          label: 'Current',
                          backgroundColor: CozyPalette.sageLight,
                          borderColor: CozyPalette.sage,
                          fontSize: 10.5,
                        )
                      else if (unlocked)
                        const CozyPillBadge(
                          label: 'Unlocked',
                          icon: Icons.check_rounded,
                          backgroundColor: CozyPalette.mint,
                          fontSize: 10.5,
                        )
                      else
                        CozyPillBadge(
                          label: formatPeso(tier.upgradeCost),
                          icon: Icons.lock_rounded,
                          backgroundColor:
                              CozyPalette.peach.withValues(alpha: 0.4),
                          fontSize: 10.5,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tier.subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final room in tier.unlockedRooms)
                        CozyPillBadge(
                          label: '${room.emoji} ${room.shortLabel}',
                          fontSize: 10.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                        ),
                    ],
                  ),
                  if (isNext) ...[
                    const SizedBox(height: 10),
                    CozyPrimaryButton(
                      label: levelUnlocked
                          ? 'Upgrade to ${tier.label} (${formatPeso(tier.upgradeCost)})'
                          : 'Unlocks at Mom Lv.${tier.requiredLevel}',
                      icon: levelUnlocked
                          ? Icons.celebration_rounded
                          : Icons.lock_rounded,
                      expanded: true,
                      onPressed: (levelUnlocked && canAfford)
                          ? () {
                              final ok = widget.controller.upgradeHouseTier();
                              if (ok) {
                                widget.audio.playLevelUp();
                              }
                            }
                          : null,
                    ),
                  ],
                ],
              ),
            );
          }(),
        ],
      ],
    );
  }

  Widget _buildInventoryTab(GameState state) {
    final c = widget.controller;
    final entries = <({String id, bool isAppliance})>[];
    final seen = <String>{};

    for (final id in state.ownedFurnitureIds) {
      if (seen.add(id) && FurnitureCatalog.byId(id) != null) {
        entries.add((id: id, isAppliance: false));
      }
    }
    for (final id in state.ownedApplianceIds) {
      if (seen.add(id) && AppliancesCatalog.byId(id) != null) {
        entries.add((id: id, isAppliance: true));
      }
    }

    final placedOwnedCount =
        entries.where((e) => c.placedCountForItem(e.id) > 0).length;
    final unplacedOwnedCount = c.unplacedOwnedFurnitureIds.length +
        c.unplacedOwnedApplianceIds.length;

    final filtered = _unplacedOnly
        ? entries.where((e) => c.placedCountForItem(e.id) == 0).toList()
        : entries;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: CozyCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            color: CozyPalette.peach.withValues(alpha: 0.24),
            borderColor: CozyPalette.honeyWood.withValues(alpha: 0.45),
            elevated: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.inventory_2_rounded,
                      size: 16,
                      color: CozyPalette.terracotta,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '$placedOwnedCount placed in home · $unplacedOwnedCount in storage',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: Text(
                        'All Owned',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: !_unplacedOnly
                              ? CozyPalette.cardSurface
                              : CozyPalette.cocoaInk,
                        ),
                      ),
                      selected: !_unplacedOnly,
                      selectedColor: CozyPalette.sage,
                      backgroundColor: CozyPalette.cardSurface,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        widget.audio.playTap();
                        setState(() => _unplacedOnly = false);
                      },
                    ),
                    ChoiceChip(
                      label: Text(
                        'Unplaced Only',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _unplacedOnly
                              ? CozyPalette.cardSurface
                              : CozyPalette.cocoaInk,
                        ),
                      ),
                      selected: _unplacedOnly,
                      selectedColor: CozyPalette.terracotta,
                      backgroundColor: CozyPalette.cardSurface,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        widget.audio.playTap();
                        setState(() => _unplacedOnly = true);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      _unplacedOnly
                          ? 'Every owned piece is placed in your home!\nStore an item from a room to keep it here.'
                          : 'No owned items yet — browse Furniture & Appliances!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final entry = filtered[index];
                    return _buildInventoryItemCard(
                      state,
                      itemId: entry.id,
                      isAppliance: entry.isAppliance,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildInventoryItemCard(
    GameState state, {
    required String itemId,
    required bool isAppliance,
  }) {
    final placedInstances = state.placedFurniture
        .where((p) => p.itemId == itemId)
        .toList();
    final isPlaced = placedInstances.isNotEmpty;
    final firstInstance = isPlaced ? placedInstances.first : null;

    final String name;
    final String subtitle;
    final String primaryHex;
    final String accentHex;
    final IconData fallbackIcon;
    final RoomId defaultRoom;

    if (isAppliance) {
      final app = AppliancesCatalog.byId(itemId)!;
      name = app.name;
      subtitle = app.subtitle;
      primaryHex = app.primaryColorHex;
      accentHex = app.accentColorHex;
      fallbackIcon = app.unlocksLaptop
          ? Icons.laptop_mac_rounded
          : (app.autoCleanEnabled
              ? Icons.smart_toy_rounded
              : Icons.kitchen_rounded);
      defaultRoom = app.room;
    } else {
      final item = FurnitureCatalog.byId(itemId)!;
      name = item.name;
      subtitle = item.subtitle;
      primaryHex = item.primaryColorHex;
      accentHex = item.accentColorHex;
      fallbackIcon = iconForFurnitureCategory(item.category);
      defaultRoom = item.room;
    }

    final primary = CozyPalette.colorFromHex(primaryHex);
    final accent = CozyPalette.colorFromHex(accentHex);

    return CozyCard(
      padding: const EdgeInsets.all(10),
      borderColor: isPlaced
          ? CozyPalette.sage.withValues(alpha: 0.65)
          : CozyPalette.warmAmber.withValues(alpha: 0.65),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.65)),
                ),
                child: ItemArtwork(
                  itemId: itemId,
                  size: 52,
                  fallbackIcon: fallbackIcon,
                  fallbackColor: CozyPalette.cocoaInk.withValues(alpha: 0.8),
                  backgroundColor: primary.withValues(alpha: 0.82),
                  borderRadius: 13,
                  padding: 4,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 3,
                      children: [
                        if (isPlaced && firstInstance != null)
                          CozyPillBadge(
                            label: 'In ${firstInstance.room.label}',
                            icon: Icons.check_circle_rounded,
                            backgroundColor:
                                CozyPalette.mint.withValues(alpha: 0.5),
                            borderColor: CozyPalette.sage,
                            fontSize: 10,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                          )
                        else
                          CozyPillBadge(
                            label: 'In Storage · ${defaultRoom.shortLabel}',
                            icon: Icons.inventory_2_rounded,
                            backgroundColor: CozyPalette.butterYellow,
                            borderColor: CozyPalette.warmAmber,
                            fontSize: 10,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                          ),
                        if (placedInstances.length > 1)
                          CozyPillBadge(
                            label: '×${placedInstances.length} placed',
                            fontSize: 10,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!isPlaced)
                CozyPrimaryButton(
                  label: 'Place in Room',
                  icon: Icons.add_home_rounded,
                  compact: true,
                  backgroundColor: CozyPalette.sage,
                  onPressed: () {
                    final placed = widget.controller.placeOwnedFurniture(
                      itemId,
                      isAppliance: isAppliance,
                    );
                    if (placed != null) {
                      widget.audio.playWoodThud();
                      _closeSheetIfPushed();
                      widget.onPlaceAndArrange?.call(
                        placed.instanceId,
                        placed.room,
                      );
                    } else {
                      widget.audio.playTap();
                    }
                  },
                )
              else ...[
                OutlinedButton.icon(
                  onPressed: () {
                    widget.audio.playWoodThud();
                    widget.controller.storeFurniture(firstInstance!.instanceId);
                  },
                  icon: const Icon(Icons.inventory_2_outlined, size: 15),
                  label: const Text(
                    'Store',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CozyPalette.cocoaInk,
                    side: const BorderSide(color: CozyPalette.softBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                CozyPrimaryButton(
                  label: 'Move',
                  icon: Icons.open_with_rounded,
                  compact: true,
                  backgroundColor: CozyPalette.honeyWood,
                  onPressed: () {
                    widget.audio.playTap();
                    _closeSheetIfPushed();
                    widget.onPlaceAndArrange?.call(
                      firstInstance!.instanceId,
                      firstInstance.room,
                    );
                  },
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Subtle right-edge scroll fade hint for horizontal tab/filter strips.
class _RightEdgeFade extends StatelessWidget {
  const _RightEdgeFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0.0, 0.90, 1.0],
      ).createShader(bounds),
      child: child,
    );
  }
}

/// Real miniature tiled texture swatch painter for wallpapers and floorings.
class _SurfaceSwatchPainter extends CustomPainter {
  const _SurfaceSwatchPainter({
    required this.patternKey,
    required this.primary,
    required this.secondary,
  });

  final String patternKey;
  final Color primary;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = primary;
    final fg = Paint()..color = secondary;
    canvas.drawRect(Offset.zero & size, bg);

    switch (patternKey) {
      case 'stripes':
        for (double x = 0; x < size.width; x += 10) {
          canvas.drawRect(Rect.fromLTWH(x, 0, 4.5, size.height), fg);
        }
      case 'wood_planks':
        final seam = Paint()
          ..color = CozyPalette.cocoaInk.withValues(alpha: 0.22)
          ..strokeWidth = 1.0;
        for (var row = 0; row < 4; row++) {
          final y = row * (size.height / 4);
          if (row.isOdd) {
            canvas.drawRect(
              Rect.fromLTWH(0, y, size.width, size.height / 4),
              Paint()..color = secondary.withValues(alpha: 0.45),
            );
          }
          canvas.drawLine(Offset(0, y), Offset(size.width, y), seam);
          final jointX = row.isEven ? size.width * 0.55 : size.width * 0.28;
          canvas.drawLine(
            Offset(jointX, y),
            Offset(jointX, y + size.height / 4),
            seam,
          );
        }
      case 'terracotta':
      case 'tiles':
        final tile = size.width / 3;
        final grout = Paint()
          ..color = secondary.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        for (var r = 0; r < 3; r++) {
          for (var c = 0; c < 3; c++) {
            final rect = Rect.fromLTWH(c * tile, r * tile, tile, tile);
            if ((r + c).isOdd && patternKey == 'terracotta') {
              canvas.drawRect(
                rect,
                Paint()..color = secondary.withValues(alpha: 0.35),
              );
            }
            canvas.drawRect(rect, grout);
          }
        }
      case 'checker':
        const count = 4;
        final cell = size.width / count;
        for (var r = 0; r < count; r++) {
          for (var c = 0; c < count; c++) {
            if ((r + c).isOdd) {
              canvas.drawRect(
                Rect.fromLTWH(c * cell, r * cell, cell, cell),
                fg,
              );
            }
          }
        }
      case 'woven':
        final stripe = Paint()..color = secondary.withValues(alpha: 0.55);
        for (double i = 0; i < size.width; i += 8) {
          canvas.drawRect(Rect.fromLTWH(i, 0, 2.5, size.height), stripe);
          canvas.drawRect(Rect.fromLTWH(0, i, size.width, 2.5), stripe);
        }
      case 'floral':
        final center = Paint()..color = CozyPalette.butterYellow;
        final pts = [
          Offset(size.width * 0.26, size.height * 0.28),
          Offset(size.width * 0.72, size.height * 0.26),
          Offset(size.width * 0.50, size.height * 0.58),
          Offset(size.width * 0.24, size.height * 0.78),
          Offset(size.width * 0.78, size.height * 0.76),
        ];
        for (final p in pts) {
          for (var a = 0; a < 4; a++) {
            final dx = a == 0 ? 3.5 : (a == 1 ? -3.5 : 0.0);
            final dy = a == 2 ? 3.5 : (a == 3 ? -3.5 : 0.0);
            canvas.drawCircle(p.translate(dx, dy), 2.8, fg);
          }
          canvas.drawCircle(p, 2.0, center);
        }
      default: // 'solid' / soft plaster dapple
        final dapple = Paint()..color = secondary.withValues(alpha: 0.35);
        canvas.drawCircle(
          Offset(size.width * 0.25, size.height * 0.3),
          size.width * 0.22,
          dapple,
        );
        canvas.drawCircle(
          Offset(size.width * 0.72, size.height * 0.68),
          size.width * 0.26,
          dapple,
        );
        canvas.drawCircle(
          Offset(size.width * 0.65, size.height * 0.22),
          size.width * 0.14,
          dapple,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _SurfaceSwatchPainter oldDelegate) =>
      oldDelegate.patternKey != patternKey ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary;
}
