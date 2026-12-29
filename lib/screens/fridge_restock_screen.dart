import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

class _ZonePalette {
  const _ZonePalette({
    required this.backdrop,
    required this.border,
    required this.accent,
    required this.chipTint,
    required this.shortHint,
  });

  final Color backdrop;
  final Color border;
  final Color accent;
  final Color chipTint;
  final String shortHint;
}

_ZonePalette _paletteForZone(StorageZone zone) {
  return switch (zone) {
    StorageZone.freezer => const _ZonePalette(
        backdrop: Color(0xFFEAF5FC),
        border: Color(0xFFB5DAF0),
        accent: Color(0xFF4A8BB0),
        chipTint: Color(0xFFD6ECFA),
        shortHint: 'Meats & ice',
      ),
    StorageZone.refrigerator => const _ZonePalette(
        backdrop: Color(0xFFEEF7F1),
        border: Color(0xFFB7DBC5),
        accent: Color(0xFF4F936D),
        chipTint: Color(0xFFD9F0E2),
        shortHint: 'Eggs & greens',
      ),
    StorageZone.pantry => const _ZonePalette(
        backdrop: Color(0xFFFBF3E4),
        border: Color(0xFFE6CEA1),
        accent: Color(0xFFB27B3B),
        chipTint: Color(0xFFF3E2C2),
        shortHint: 'Jars & dry',
      ),
  };
}

IconData _iconForContainerKind(ContainerKind kind) {
  return switch (kind) {
    ContainerKind.freezerMeatTub ||
    ContainerKind.freezerSeafoodTub ||
    ContainerKind.freezerFlexBin =>
      Icons.ac_unit_rounded,
    ContainerKind.eggDispenser => Icons.egg_rounded,
    ContainerKind.veggieCrisper || ContainerKind.fruitCrisper => Icons.eco_rounded,
    ContainerKind.milkDoorCaddy => Icons.local_drink_rounded,
    ContainerKind.cookedMealLock => Icons.takeout_dining_rounded,
    ContainerKind.grainGlassJar ||
    ContainerKind.dryGoodsJar ||
    ContainerKind.acrylicTurntable =>
      Icons.inventory_rounded,
    ContainerKind.homeSuppliesCaddy => Icons.cleaning_services_rounded,
  };
}

String _emojiForContainerKind(ContainerKind kind) {
  return switch (kind) {
    ContainerKind.freezerMeatTub => '🥩',
    ContainerKind.freezerSeafoodTub => '🐟',
    ContainerKind.freezerFlexBin => '❄️',
    ContainerKind.eggDispenser => '🥚',
    ContainerKind.veggieCrisper => '🥬',
    ContainerKind.fruitCrisper => '🥭',
    ContainerKind.milkDoorCaddy => '🥛',
    ContainerKind.cookedMealLock => '🍱',
    ContainerKind.grainGlassJar => '🫙',
    ContainerKind.dryGoodsJar => '🍝',
    ContainerKind.homeSuppliesCaddy => '🫧',
    ContainerKind.acrylicTurntable => '🔄',
  };
}

/// TikTok-style ASMR Freezer, Fridge & Pantry organizer screen.
class FridgeRestockScreen extends StatefulWidget {
  const FridgeRestockScreen({
    super.key,
    required this.controller,
    required this.audio,
    this.onClose,
    this.onVisitPalengke,
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onClose;
  final VoidCallback? onVisitPalengke;

  @override
  State<FridgeRestockScreen> createState() => _FridgeRestockScreenState();
}

class _FridgeRestockScreenState extends State<FridgeRestockScreen> {
  StorageZone _activeZone = StorageZone.refrigerator;
  String? _selectedItemId;
  String? _selectedFromContainerId;
  String? _popBanner;
  bool _popIsIdeal = false;
  int _popNonce = 0;
  Timer? _bannerTimer;

  @override
  void dispose() {
    _bannerTimer?.cancel();
    super.dispose();
  }

  void _showPopBanner(String text, {bool isIdeal = false}) {
    _bannerTimer?.cancel();
    setState(() {
      _popBanner = text;
      _popIsIdeal = isIdeal;
      _popNonce++;
    });
    _bannerTimer = Timer(const Duration(milliseconds: 1900), () {
      if (!mounted) return;
      setState(() => _popBanner = null);
    });
  }

  void _clearSelection() {
    if (_selectedItemId == null && _selectedFromContainerId == null) return;
    setState(() {
      _selectedItemId = null;
      _selectedFromContainerId = null;
    });
  }

  void _toggleBagItem(String itemId) {
    widget.audio.playTap();
    setState(() {
      if (_selectedItemId == itemId && _selectedFromContainerId == null) {
        _selectedItemId = null;
      } else {
        _selectedItemId = itemId;
        _selectedFromContainerId = null;
      }
    });
  }

  void _toggleStoredItem(String containerId, String itemId) {
    widget.audio.playTap();
    setState(() {
      if (_selectedItemId == itemId && _selectedFromContainerId == containerId) {
        _selectedItemId = null;
        _selectedFromContainerId = null;
      } else {
        _selectedItemId = itemId;
        _selectedFromContainerId = containerId;
      }
    });
  }

  void _handlePlaceIntoContainer(StorageContainerSlot target) {
    final itemId = _selectedItemId;
    if (itemId == null) return;
    if (!target.unlocked || target.remainingCapacity <= 0) return;
    if (target.id == _selectedFromContainerId) return;

    final fromContainerId = _selectedFromContainerId;
    final fromBag = fromContainerId == null;
    final isIdeal = target.isIdealFor(itemId);
    final hadBagItemsBefore = widget.controller.state.storage.unpackedCount > 0;

    final ok = fromBag
        ? widget.controller.stockItemIntoContainer(
            itemId: itemId,
            containerId: target.id,
            qty: 1,
            fromUnpackedBag: true,
          )
        : widget.controller.moveStorageItem(
            itemId: itemId,
            fromContainerId: fromContainerId,
            toContainerId: target.id,
            qty: 1,
          );

    if (!ok) {
      widget.audio.playTap();
      return;
    }

    final updatedStorage = widget.controller.state.storage;
    final remainingSourceQty = fromBag
        ? (updatedStorage.unpackedBag[itemId] ?? 0)
        : (updatedStorage.containerById(fromContainerId)?.storedItems[itemId] ??
            0);

    if (remainingSourceQty <= 0) {
      setState(() {
        _selectedItemId = null;
        _selectedFromContainerId = null;
      });
    }

    if (fromBag && hadBagItemsBefore && updatedStorage.unpackedCount == 0) {
      widget.audio.playSuccess();
      _showPopBanner(
        '✨ All unpacked! +₱80 & +25 XP',
        isIdeal: true,
      );
      return;
    }

    if (isIdeal) {
      widget.audio.playSuccess();
      _showPopBanner('✨ Perfect Chill!', isIdeal: true);
    } else {
      widget.audio.playTap();
      _showPopBanner(
        '${target.zone.emoji} Stocked in ${target.zone.label}!',
        isIdeal: false,
      );
    }
  }

  void _handleReturnToBag(String containerId, String itemId) {
    final ok = widget.controller.removeStorageItem(
      itemId: itemId,
      containerId: containerId,
      qty: 1,
    );
    if (!ok) return;
    widget.audio.playTap();

    final remaining = widget.controller.state.storage
            .containerById(containerId)
            ?.storedItems[itemId] ??
        0;
    if (_selectedItemId == itemId &&
        _selectedFromContainerId == containerId &&
        remaining <= 0) {
      setState(() {
        _selectedItemId = null;
        _selectedFromContainerId = null;
      });
    }
    final name = GroceryCatalog.byId(itemId)?.name ?? itemId;
    _showPopBanner('🧺 Returned $name to bayong', isIdeal: false);
  }

  void _handleUnlockContainer(StorageContainerSlot container) {
    final ok = widget.controller.buyStorageContainer(container.id);
    if (ok) {
      widget.audio.playCoin();
      _showPopBanner('🧊 Unlocked ${container.title}!', isIdeal: true);
    } else {
      widget.audio.playTap();
    }
  }

  void _handleAutoSort() {
    final sorted = widget.controller.autoOrganizeStorage();
    if (sorted > 0) {
      widget.audio.playSuccess();
      _clearSelection();
      _showPopBanner(
        '✨ Auto-sorted $sorted item${sorted == 1 ? '' : 's'}!',
        isIdeal: true,
      );
    } else {
      widget.audio.playTap();
    }
  }

  void _close() {
    widget.audio.playTap();
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final storage = state.storage;
        final showCloseButton =
            widget.onClose != null || Navigator.of(context).canPop();
        final zonePalette = _paletteForZone(_activeZone);
        final zoneContainers = storage.containers
            .where((c) => c.zone == _activeZone)
            .toList();

        // Keep selection valid if external mutations emptied the source.
        final selectedItemId = _selectedItemId;
        final selectedFromId = _selectedFromContainerId;
        if (selectedItemId != null) {
          final qtyLeft = selectedFromId == null
              ? (storage.unpackedBag[selectedItemId] ?? 0)
              : (storage
                      .containerById(selectedFromId)
                      ?.storedItems[selectedItemId] ??
                  0);
          if (qtyLeft <= 0) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _clearSelection();
            });
          }
        }

        return Material(
          color: CozyPalette.cream,
          borderRadius: showCloseButton
              ? const BorderRadius.vertical(top: Radius.circular(26))
              : BorderRadius.zero,
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                if (showCloseButton)
                  Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 2),
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: CozyPalette.softBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),

                // Top Header + Neatness + Auto-Sort
                _buildHeader(storage, showCloseButton),

                // 3 Zone Tabs
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  child: Row(
                    children: [
                      for (var i = 0; i < StorageZone.values.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _buildZoneTab(
                            zone: StorageZone.values[i],
                            storage: storage,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Active Zone Body
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: zonePalette.backdrop,
                      border: Border(
                        top: BorderSide(color: zonePalette.border, width: 1.2),
                      ),
                    ),
                    child: Stack(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final useTwoCols = constraints.maxWidth >= 440;
                            return SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(10, 10, 10, 18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildZoneIntroStrip(
                                    zone: _activeZone,
                                    palette: zonePalette,
                                    containers: zoneContainers,
                                  ),
                                  const SizedBox(height: 8),
                                  _buildContainerGrid(
                                    state: state,
                                    containers: zoneContainers,
                                    zonePalette: zonePalette,
                                    useTwoCols: useTwoCols,
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        // Brief floating ASMR feedback pop
                        Positioned(
                          bottom: 10,
                          left: 12,
                          right: 12,
                          child: IgnorePointer(
                            child: Center(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                transitionBuilder: (child, anim) {
                                  return FadeTransition(
                                    opacity: anim,
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.88,
                                        end: 1.0,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  );
                                },
                                child: _popBanner == null
                                    ? const SizedBox.shrink()
                                    : Container(
                                        key: ValueKey('pop_$_popNonce'),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _popIsIdeal
                                              ? const Color(0xFF2F7D57)
                                              : CozyPalette.cocoaInk
                                                  .withValues(alpha: 0.90),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          boxShadow: [
                                            BoxShadow(
                                              color: CozyPalette.cocoaInk
                                                  .withValues(alpha: 0.16),
                                              blurRadius: 10,
                                              offset: const Offset(0, 3),
                                            ),
                                          ],
                                        ),
                                        child: Text(
                                          _popBanner!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: CozyPalette.cream,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Sticky Bottom Unpacked Bayong Tray
                _buildUnpackedBayongTray(storage),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(HomeStorageState storage, bool showCloseButton) {
    final score = storage.neatnessScore.clamp(0, 100);
    final scoreColor = score >= 80
        ? const Color(0xFF4F9B6E)
        : (score >= 55 ? CozyPalette.warmAmber : CozyPalette.terracotta);

    return Container(
      color: CozyPalette.cream,
      padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Fridge & Pantry Restock',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              if (showCloseButton)
                IconButton(
                  tooltip: 'Close',
                  visualDensity: VisualDensity.compact,
                  onPressed: _close,
                  icon: const Icon(
                    Icons.close_rounded,
                    color: CozyPalette.cocoaInk,
                    size: 21,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: CozyPalette.cardSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: CozyPalette.softBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 13,
                            color: scoreColor,
                          ),
                          const SizedBox(width: 4),
                          const Expanded(
                            child: Text(
                              'Neatness',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                          Text(
                            '$score%',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: scoreColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      CozyProgressBar(
                        value: score / 100.0,
                        color: scoreColor,
                        height: 6.5,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CozyPrimaryButton(
                label: 'Auto-Sort ✨',
                compact: true,
                backgroundColor: storage.unpackedCount > 0
                    ? CozyPalette.sage
                    : CozyPalette.softBorder,
                onPressed: storage.unpackedCount > 0 ? _handleAutoSort : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildZoneTab({
    required StorageZone zone,
    required HomeStorageState storage,
  }) {
    final active = _activeZone == zone;
    final palette = _paletteForZone(zone);
    final zoneItems = storage.containers
        .where((c) => c.zone == zone && c.unlocked)
        .fold<int>(0, (sum, c) => sum + c.totalCount);
    final selectedId = _selectedItemId;
    final hasIdealMatch = selectedId != null &&
        storage.containers.any(
          (c) =>
              c.zone == zone &&
              c.unlocked &&
              c.id != _selectedFromContainerId &&
              c.remainingCapacity > 0 &&
              c.isIdealFor(selectedId),
        );

    return Material(
      color: active ? palette.chipTint : CozyPalette.cardSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          widget.audio.playTap();
          setState(() => _activeZone = zone);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? palette.accent : CozyPalette.softBorder,
              width: active ? 1.8 : 1.1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${zone.emoji} ${zone.label}',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: active
                              ? CozyPalette.cocoaInk
                              : CozyPalette.cocoaInk.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: hasIdealMatch
                          ? CozyPalette.goldStar
                          : (active
                              ? palette.accent.withValues(alpha: 0.2)
                              : CozyPalette.cream),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$zoneItems',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                palette.shortHint,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: CozyPalette.cocoaInk.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildZoneIntroStrip({
    required StorageZone zone,
    required _ZonePalette palette,
    required List<StorageContainerSlot> containers,
  }) {
    final selectedId = _selectedItemId;
    if (selectedId != null) {
      final itemName = GroceryCatalog.byId(selectedId)?.name ?? selectedId;
      final isMoving = _selectedFromContainerId != null;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: CozyPalette.butterYellow.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: CozyPalette.warmAmber.withValues(alpha: 0.8),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.touch_app_rounded,
              size: 16,
              color: CozyPalette.cocoaInk,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                isMoving
                    ? 'Move $itemName to any open bin'
                    : 'Tap any bin to stock $itemName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
            ),
            InkWell(
              onTap: () {
                widget.audio.playTap();
                _clearSelection();
              },
              borderRadius: BorderRadius.circular(999),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.terracotta,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final unlockedCount = containers.where((c) => c.unlocked).length;
    return Row(
      children: [
        Expanded(
          child: Text(
            zone.subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: palette.accent.withValues(alpha: 0.95),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$unlockedCount/${containers.length} bins',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: CozyPalette.cocoaInk.withValues(alpha: 0.62),
          ),
        ),
      ],
    );
  }

  Widget _buildContainerGrid({
    required GameState state,
    required List<StorageContainerSlot> containers,
    required _ZonePalette zonePalette,
    required bool useTwoCols,
  }) {
    if (!useTwoCols) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < containers.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildContainerCard(
              state: state,
              container: containers[i],
              zonePalette: zonePalette,
            ),
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < containers.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      final first = containers[i];
      final second = i + 1 < containers.length ? containers[i + 1] : null;
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildContainerCard(
                state: state,
                container: first,
                zonePalette: zonePalette,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: second == null
                  ? const SizedBox.shrink()
                  : _buildContainerCard(
                      state: state,
                      container: second,
                      zonePalette: zonePalette,
                    ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }

  Widget _buildContainerCard({
    required GameState state,
    required StorageContainerSlot container,
    required _ZonePalette zonePalette,
  }) {
    final selectedItemId = _selectedItemId;
    final canAcceptSelection = container.unlocked &&
        selectedItemId != null &&
        container.remainingCapacity > 0 &&
        container.id != _selectedFromContainerId;
    final isIdealTarget =
        canAcceptSelection && container.isIdealFor(selectedItemId);
    final isFull = container.unlocked && container.remainingCapacity == 0;
    final canAfford = state.finance.cash >= container.unlockPrice;

    final borderColor = !container.unlocked
        ? CozyPalette.softBorder
        : (isIdealTarget
            ? const Color(0xFF3E9B6E)
            : (canAcceptSelection
                ? const Color(0xFF5D9BC1)
                : zonePalette.border));

    final cardBg = !container.unlocked
        ? Colors.white.withValues(alpha: 0.70)
        : (isIdealTarget
            ? const Color(0xFFF3FBF6)
            : CozyPalette.cardSurface.withValues(alpha: 0.96));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor,
          width: canAcceptSelection ? 2.2 : 1.25,
        ),
        boxShadow: [
          BoxShadow(
            color: isIdealTarget
                ? const Color(0xFF3E9B6E).withValues(alpha: 0.22)
                : CozyPalette.cocoaInk.withValues(alpha: 0.05),
            blurRadius: isIdealTarget ? 12 : 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: canAcceptSelection
              ? () => _handlePlaceIntoContainer(container)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Opacity(
                      opacity: container.unlocked ? 1.0 : 0.55,
                      child: ItemArtwork(
                        itemId: container.assetKey,
                        size: 42,
                        fallbackIcon: _iconForContainerKind(container.kind),
                        fallbackEmoji: _emojiForContainerKind(container.kind),
                        fallbackColor: zonePalette.accent,
                        backgroundColor: zonePalette.chipTint,
                        borderRadius: 12,
                        padding: 4,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            container.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: container.unlocked
                                  ? CozyPalette.cocoaInk
                                  : CozyPalette.cocoaInk
                                      .withValues(alpha: 0.65),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            container.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color:
                                  CozyPalette.cocoaInk.withValues(alpha: 0.62),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!container.unlocked)
                      const CozyPillBadge(
                        label: 'Locked',
                        icon: Icons.lock_rounded,
                        backgroundColor: CozyPalette.cream,
                        fontSize: 9.5,
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                      )
                    else
                      CozyPillBadge(
                        label: '${container.totalCount}/${container.capacity}',
                        backgroundColor: isFull
                            ? CozyPalette.peach.withValues(alpha: 0.55)
                            : zonePalette.chipTint,
                        borderColor: isFull
                            ? CozyPalette.warmAmber
                            : zonePalette.border,
                        fontSize: 10,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2.5,
                        ),
                      ),
                  ],
                ),

                // Placement hint pill when an item is selected
                if (canAcceptSelection) ...[
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isIdealTarget
                            ? const Color(0xFFD5F2E0)
                            : const Color(0xFFDDEEF8),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isIdealTarget
                              ? const Color(0xFF3E9B6E)
                              : const Color(0xFF6DA6CA),
                        ),
                      ),
                      child: Text(
                        isIdealTarget ? '✨ Perfect Chill' : 'Place here',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: isIdealTarget
                              ? const Color(0xFF216643)
                              : const Color(0xFF2C6487),
                        ),
                      ),
                    ),
                  ),
                ],

                // Locked container unlock CTA
                if (!container.unlocked) ...[
                  const SizedBox(height: 9),
                  CozyPrimaryButton(
                    label: 'Unlock ${formatPeso(container.unlockPrice)}',
                    icon: Icons.lock_open_rounded,
                    compact: true,
                    expanded: true,
                    backgroundColor: zonePalette.accent,
                    onPressed: canAfford
                        ? () => _handleUnlockContainer(container)
                        : null,
                  ),
                ] else ...[
                  // Special egg dispenser tray visual
                  if (container.kind == ContainerKind.eggDispenser) ...[
                    const SizedBox(height: 8),
                    _buildEggTrayVisual(
                      eggCount: container.storedItems['eggs'] ?? 0,
                      slotCount: 10,
                    ),
                  ],

                  // Special cooked meal lock dishes visual
                  if (container.kind == ContainerKind.cookedMealLock) ...[
                    const SizedBox(height: 8),
                    _buildCookedMealsList(state.cookedDishes),
                  ],

                  // Stored grocery items chips
                  if (container.storedItems.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in container.storedItems.entries)
                          if (entry.value > 0)
                            _buildStoredItemChip(
                              containerId: container.id,
                              itemId: entry.key,
                              qty: entry.value,
                            ),
                      ],
                    ),
                  ] else if (container.kind != ContainerKind.eggDispenser &&
                      (container.kind != ContainerKind.cookedMealLock ||
                          state.cookedDishes.isEmpty)) ...[
                    const SizedBox(height: 8),
                    Text(
                      canAcceptSelection
                          ? 'Tap card to place item inside'
                          : 'Empty bin — tap a bayong item to stock',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontStyle: FontStyle.italic,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEggTrayVisual({
    required int eggCount,
    required int slotCount,
  }) {
    final filled = eggCount.clamp(0, slotCount);
    final perRow = (slotCount / 2).ceil();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6F8),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFC5DDE5)),
      ),
      child: Column(
        children: [
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var col = 0; col < perRow; col++)
                  () {
                    final idx = row * perRow + col;
                    final hasEgg = idx < filled;
                    return Container(
                      width: 24,
                      height: 30,
                      decoration: BoxDecoration(
                        color: hasEgg
                            ? const Color(0xFFFFF5E4)
                            : const Color(0xFFDDECF0),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasEgg
                              ? const Color(0xFFE2BE8A)
                              : const Color(0xFFBBD2DA),
                          width: 1.2,
                        ),
                        boxShadow: hasEgg
                            ? [
                                BoxShadow(
                                  color: const Color(0xFFD5A568)
                                      .withValues(alpha: 0.25),
                                  blurRadius: 3,
                                  offset: const Offset(0, 1.5),
                                ),
                              ]
                            : null,
                      ),
                      child: hasEgg
                          ? const Center(
                              child: Text(
                                '🥚',
                                style: TextStyle(fontSize: 15, height: 1.0),
                              ),
                            )
                          : null,
                    );
                  }(),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCookedMealsList(List<CookedDish> dishes) {
    if (dishes.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F8F5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFCDE3D5)),
        ),
        child: Row(
          children: [
            const Text('🍱', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Cooked meals appear here in glass locks',
                style: TextStyle(
                  fontSize: 10.5,
                  color: CozyPalette.cocoaInk.withValues(alpha: 0.62),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final dish in dishes)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F9F5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA7D3B9)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ItemArtwork(
                  itemId: dish.recipeId,
                  size: 24,
                  fallbackEmoji: '🍱',
                  fallbackColor: CozyPalette.sage,
                  borderRadius: 6,
                  padding: 2,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dish.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                      Text(
                        '${dish.quality.label} · ${dish.servingsRemaining} left',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: CozyPalette.cocoaInk.withValues(alpha: 0.68),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildStoredItemChip({
    required String containerId,
    required String itemId,
    required int qty,
  }) {
    final item = GroceryCatalog.byId(itemId);
    final selected = _selectedItemId == itemId &&
        _selectedFromContainerId == containerId;
    final tint = item != null
        ? CozyPalette.colorFromHex(item.colorHex)
        : CozyPalette.warmAmber;
    final name = item?.name ?? itemId;

    return Material(
      color: selected
          ? CozyPalette.peach.withValues(alpha: 0.48)
          : CozyPalette.cream,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _toggleStoredItem(containerId, itemId),
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 4, 7, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? CozyPalette.terracotta
                  : CozyPalette.softBorder,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ItemArtwork(
                itemId: itemId,
                size: 28,
                fallbackEmoji: item?.emoji,
                fallbackColor: tint,
                backgroundColor: tint.withValues(alpha: 0.25),
                borderRadius: 8,
                padding: 2,
              ),
              const SizedBox(width: 5),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 118),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '×$qty',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.terracotta,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 3),
                Tooltip(
                  message: 'Return to Bag',
                  child: InkResponse(
                    radius: 16,
                    onTap: () => _handleReturnToBag(containerId, itemId),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: CozyPalette.cardSurface,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.undo_rounded,
                        size: 14,
                        color: CozyPalette.terracotta,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnpackedBayongTray(HomeStorageState storage) {
    final entries = storage.unpackedBag.entries
        .where((e) => e.value > 0)
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        border: const Border(
          top: BorderSide(color: CozyPalette.softBorder, width: 1.4),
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
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Unpacked Bayong (${storage.unpackedCount})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                  if (storage.unpackedCount > 0)
                    const CozyPillBadge(
                      label: 'Unpack all → +₱80 & +25 XP',
                      backgroundColor: CozyPalette.butterYellow,
                      borderColor: CozyPalette.warmAmber,
                      fontSize: 10,
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'All stocked & tidy! Tap any bin item to rearrange, or shop at Palengke.',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                      ),
                    ),
                    if (widget.onVisitPalengke != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: CozyPrimaryButton(
                          label: 'Go to Palengke',
                          icon: Icons.shopping_basket_rounded,
                          compact: true,
                          backgroundColor: CozyPalette.sage,
                          onPressed: () {
                            widget.audio.playTap();
                            widget.onVisitPalengke?.call();
                          },
                        ),
                      ),
                    ],
                  ],
                )
              else
                SizedBox(
                  height: 62,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final item = GroceryCatalog.byId(entry.key);
                      final selected = _selectedItemId == entry.key &&
                          _selectedFromContainerId == null;
                      final tint = item != null
                          ? CozyPalette.colorFromHex(item.colorHex)
                          : CozyPalette.warmAmber;
                      final label = item?.name ?? entry.key;

                      return Material(
                        color: selected
                            ? CozyPalette.peach.withValues(alpha: 0.48)
                            : CozyPalette.cream,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => _toggleBagItem(entry.key),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? CozyPalette.terracotta
                                    : CozyPalette.softBorder,
                                width: selected ? 2.0 : 1.1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ItemArtwork(
                                  itemId: entry.key,
                                  size: 34,
                                  fallbackEmoji: item?.emoji,
                                  fallbackColor: tint,
                                  backgroundColor: tint.withValues(alpha: 0.25),
                                  borderRadius: 10,
                                  padding: 3,
                                ),
                                const SizedBox(width: 7),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 112),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: CozyPalette.cocoaInk,
                                        ),
                                      ),
                                      Text(
                                        '×${entry.value}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: CozyPalette.terracotta,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
