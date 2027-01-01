import 'dart:async';
import 'dart:math' as math;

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

enum _BannerTone { ideal, gentleNudge, neutral }

/// TikTok-style ASMR Freezer, Fridge & Pantry organizer screen.
class FridgeRestockScreen extends StatefulWidget {
  const FridgeRestockScreen({
    super.key,
    required this.controller,
    required this.audio,
    this.onClose,
    this.onVisitPalengke,
    this.isDocked = false,
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onClose;
  final VoidCallback? onVisitPalengke;
  final bool isDocked;

  @override
  State<FridgeRestockScreen> createState() => _FridgeRestockScreenState();
}

class _FridgeRestockScreenState extends State<FridgeRestockScreen> {
  StorageZone _activeZone = StorageZone.refrigerator;
  String? _selectedItemId;
  String? _selectedFromContainerId;

  String? _popBanner;
  _BannerTone _popTone = _BannerTone.neutral;
  int _popNonce = 0;
  Timer? _bannerTimer;

  // Finite ASMR micro-animation counters (safe for pumpAndSettle).
  final Map<String, int> _containerPulseNonce = {};
  final Map<String, int> _turntableSpinNonce = {};
  final List<Timer> _cascadeTimers = [];
  int _eggRollNonce = 0;
  int _lastEggCount = -1;

  // Right-edge scroll cue on the Unpacked Bayong tray.
  final ScrollController _bayongScroll = ScrollController();
  bool _showBayongRightFade = false;

  @override
  void initState() {
    super.initState();
    _bayongScroll.addListener(_updateBayongFade);
    _lastEggCount = _currentEggCount(widget.controller.state.storage);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateBayongFade());
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    for (final timer in _cascadeTimers) {
      timer.cancel();
    }
    _cascadeTimers.clear();
    _bayongScroll.removeListener(_updateBayongFade);
    _bayongScroll.dispose();
    super.dispose();
  }

  int _currentEggCount(HomeStorageState storage) {
    for (final c in storage.containers) {
      if (c.kind == ContainerKind.eggDispenser) {
        return c.storedItems['eggs'] ?? 0;
      }
    }
    return 0;
  }

  void _updateBayongFade() {
    if (!mounted || !_bayongScroll.hasClients) return;
    final pos = _bayongScroll.position;
    final hasMore = pos.maxScrollExtent > 4 && pos.pixels < pos.maxScrollExtent - 4;
    if (hasMore != _showBayongRightFade) {
      setState(() => _showBayongRightFade = hasMore);
    }
  }

  void _showPopBanner(String text, {_BannerTone tone = _BannerTone.neutral}) {
    _bannerTimer?.cancel();
    setState(() {
      _popBanner = text;
      _popTone = tone;
      _popNonce++;
    });
    _bannerTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      setState(() => _popBanner = null);
    });
  }

  void _pulseContainer(String containerId, {bool spinTurntable = false}) {
    setState(() {
      _containerPulseNonce[containerId] =
          (_containerPulseNonce[containerId] ?? 0) + 1;
      if (spinTurntable) {
        _turntableSpinNonce[containerId] =
            (_turntableSpinNonce[containerId] ?? 0) + 1;
      }
    });
  }

  void _triggerCascadePulses(List<String> containerIds) {
    for (final timer in _cascadeTimers) {
      timer.cancel();
    }
    _cascadeTimers.clear();
    for (var i = 0; i < containerIds.length; i++) {
      final id = containerIds[i];
      if (i == 0) {
        final slot = widget.controller.state.storage.containerById(id);
        _pulseContainer(
          id,
          spinTurntable: slot?.kind == ContainerKind.acrylicTurntable,
        );
      } else {
        final timer = Timer(Duration(milliseconds: i * 70), () {
          if (!mounted) return;
          final slot = widget.controller.state.storage.containerById(id);
          _pulseContainer(
            id,
            spinTurntable: slot?.kind == ContainerKind.acrylicTurntable,
          );
        });
        _cascadeTimers.add(timer);
      }
    }
  }

  void _playContainerPlacementSfx(StorageContainerSlot target, String itemId) {
    if (target.kind == ContainerKind.eggDispenser || itemId == 'eggs') {
      widget.audio.playEggRoll();
    } else if (target.zone == StorageZone.pantry ||
        target.kind == ContainerKind.grainGlassJar ||
        target.kind == ContainerKind.dryGoodsJar ||
        target.kind == ContainerKind.acrylicTurntable) {
      widget.audio.playWoodThud();
    } else {
      widget.audio.playFridgePop();
    }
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

  String _gentleNudgeFor(String itemId, StorageContainerSlot target) {
    if (itemId == 'eggs' && target.zone == StorageZone.freezer) {
      return 'Eggs chill best in the Fridge tray! Kept in Freezer for now.';
    }
    final name = GroceryCatalog.byId(itemId)?.name ?? itemId;
    return '$name chills best in its ideal bin! Kept in ${target.title} for now.';
  }

  void _handlePlaceIntoContainer(StorageContainerSlot target) {
    final itemId = _selectedItemId;
    if (itemId == null) return;
    if (!target.unlocked || target.remainingCapacity <= 0) return;
    if (target.id == _selectedFromContainerId) return;

    final fromContainerId = _selectedFromContainerId;
    final fromBag = fromContainerId == null;
    final isIdeal = target.isIdealFor(itemId);
    final storageBefore = widget.controller.state.storage;
    final hadBagItemsBefore = storageBefore.unpackedCount > 0;
    final rewardEligibleBefore = storageBefore.restockRewardEligible;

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

    _pulseContainer(
      target.id,
      spinTurntable: target.kind == ContainerKind.acrylicTurntable,
    );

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
      if (rewardEligibleBefore) {
        _showPopBanner(
          '✨ All unpacked! +₱80 & +25 XP',
          tone: _BannerTone.ideal,
        );
      } else {
        _showPopBanner(
          '✨ Bayong unpacked & tidy!',
          tone: _BannerTone.ideal,
        );
      }
      return;
    }

    _playContainerPlacementSfx(target, itemId);
    if (isIdeal) {
      _showPopBanner('✨ Perfect Chill!', tone: _BannerTone.ideal);
    } else {
      _showPopBanner(
        _gentleNudgeFor(itemId, target),
        tone: _BannerTone.gentleNudge,
      );
    }
  }

  void _handlePlaceAllFromBag(String itemId, int qty) {
    if (qty <= 0) return;
    final storageBefore = widget.controller.state.storage;
    final rewardEligibleBefore = storageBefore.restockRewardEligible;

    bool isMealLock(StorageContainerSlot c) =>
        c.kind == ContainerKind.cookedMealLock || c.id == 'ref_meal_locks';

    // Prefer ideal unlocked non-meal-lock bins first (active zone, then cheapest).
    final candidates = storageBefore.containers
        .where(
          (c) => c.unlocked && !isMealLock(c) && c.remainingCapacity > 0,
        )
        .toList()
      ..sort((a, b) {
        final idealA = a.isIdealFor(itemId) ? 0 : 1;
        final idealB = b.isIdealFor(itemId) ? 0 : 1;
        if (idealA != idealB) return idealA.compareTo(idealB);
        final zoneA = a.zone == _activeZone ? 0 : 1;
        final zoneB = b.zone == _activeZone ? 0 : 1;
        if (zoneA != zoneB) return zoneA.compareTo(zoneB);
        final priceCmp = a.unlockPrice.compareTo(b.unlockPrice);
        if (priceCmp != 0) return priceCmp;
        return a.idealItemIds.length.compareTo(b.idealItemIds.length);
      });

    if (candidates.isEmpty) {
      widget.audio.playWoodThud();
      _showPopBanner(
        'All bins are full — unlock a bin to place more!',
        tone: _BannerTone.gentleNudge,
      );
      return;
    }

    var remaining = qty;
    var placedTotal = 0;
    var placedIdeal = 0;
    final touchedIds = <String>[];
    StorageContainerSlot? firstTarget;

    for (final slot in candidates) {
      if (remaining <= 0) break;
      final liveSlot = widget.controller.state.storage.containerById(slot.id);
      if (liveSlot == null || liveSlot.remainingCapacity <= 0) continue;
      final toPlace = remaining.clamp(0, liveSlot.remainingCapacity);
      final ok = widget.controller.stockItemIntoContainer(
        itemId: itemId,
        containerId: liveSlot.id,
        qty: toPlace,
        fromUnpackedBag: true,
      );
      if (ok) {
        remaining -= toPlace;
        placedTotal += toPlace;
        if (liveSlot.isIdealFor(itemId)) placedIdeal += toPlace;
        touchedIds.add(liveSlot.id);
        firstTarget ??= liveSlot;
      }
    }

    if (placedTotal == 0) {
      widget.audio.playWoodThud();
      _showPopBanner(
        'No space left — unlock or free a bin slot!',
        tone: _BannerTone.gentleNudge,
      );
      return;
    }

    final updatedStorage = widget.controller.state.storage;
    setState(() {
      if ((updatedStorage.unpackedBag[itemId] ?? 0) <= 0 &&
          _selectedItemId == itemId &&
          _selectedFromContainerId == null) {
        _selectedItemId = null;
      }
      if (firstTarget != null) {
        _activeZone = firstTarget.zone;
      }
    });
    _triggerCascadePulses(touchedIds);

    final itemName = GroceryCatalog.byId(itemId)?.name ?? itemId;
    if (updatedStorage.unpackedCount == 0 && rewardEligibleBefore) {
      widget.audio.playSuccess();
      _showPopBanner(
        '✨ Placed $placedTotal× $itemName • +₱80 & +25 XP!',
        tone: _BannerTone.ideal,
      );
      return;
    }

    if (firstTarget != null) {
      _playContainerPlacementSfx(firstTarget, itemId);
    }
    if (remaining > 0) {
      _showPopBanner(
        'Placed $placedTotal× $itemName ($remaining left — bins full)',
        tone: _BannerTone.gentleNudge,
      );
    } else if (placedIdeal == placedTotal) {
      _showPopBanner(
        '✨ Placed all $placedTotal× $itemName!',
        tone: _BannerTone.ideal,
      );
    } else if (firstTarget != null) {
      _showPopBanner(
        _gentleNudgeFor(itemId, firstTarget),
        tone: _BannerTone.gentleNudge,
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
    widget.audio.playWoodThud();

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
    _showPopBanner('🧺 Returned $name to bayong', tone: _BannerTone.neutral);
  }

  void _handleUnlockContainer(StorageContainerSlot container) {
    final ok = widget.controller.buyStorageContainer(container.id);
    if (ok) {
      widget.audio.playCoin();
      _pulseContainer(
        container.id,
        spinTurntable: container.kind == ContainerKind.acrylicTurntable,
      );
      _showPopBanner('🧊 Unlocked ${container.title}!', tone: _BannerTone.ideal);
    } else {
      widget.audio.playTap();
      final msg = widget.controller.lastFeedbackMessage;
      if (msg != null) {
        _showPopBanner(msg, tone: _BannerTone.gentleNudge);
      }
    }
  }

  void _handleAutoSort() {
    final before = widget.controller.state.storage;
    final wasBagMode = before.unpackedCount > 0;
    final rewardEligibleBefore = before.restockRewardEligible;
    final beforeCounts = {
      for (final c in before.containers) c.id: Map<String, int>.from(c.storedItems),
    };

    final sorted = widget.controller.autoOrganizeStorage();
    final after = widget.controller.state.storage;

    if (sorted > 0) {
      widget.audio.playSuccess();
      _clearSelection();
      final changedIds = <String>[];
      for (final c in after.containers) {
        final prev = beforeCounts[c.id] ?? const {};
        if (c.storedItems.length != prev.length ||
            c.storedItems.entries.any((e) => prev[e.key] != e.value)) {
          changedIds.add(c.id);
        }
      }
      _triggerCascadePulses(
        changedIds.isNotEmpty
            ? changedIds
            : after.containers
                .where((c) => c.zone == _activeZone && c.unlocked)
                .map((c) => c.id)
                .toList(),
      );
      if (wasBagMode && after.unpackedCount == 0 && rewardEligibleBefore) {
        _showPopBanner(
          '✨ Sorted $sorted item${sorted == 1 ? '' : 's'}! +₱80 & +25 XP',
          tone: _BannerTone.ideal,
        );
      } else if (wasBagMode) {
        _showPopBanner(
          '✨ Auto-sorted $sorted item${sorted == 1 ? '' : 's'}!',
          tone: _BannerTone.ideal,
        );
      } else {
        _showPopBanner(
          '✨ Tidied $sorted misplaced item${sorted == 1 ? '' : 's'}!',
          tone: _BannerTone.ideal,
        );
      }
      return;
    }

    // Show clear feedback even when 0 moved / full bins!
    widget.audio.playTap();
    if (wasBagMode) {
      _showPopBanner(
        'All bins are full — unlock or free a slot first!',
        tone: _BannerTone.gentleNudge,
      );
    } else {
      final hasMisplaced = before.containers.any(
        (c) =>
            c.unlocked &&
            c.kind != ContainerKind.cookedMealLock &&
            c.storedItems.entries.any((e) => e.value > 0 && !c.isIdealFor(e.key)),
      );
      if (hasMisplaced) {
        _showPopBanner(
          'Ideal bins are full — unlock or swap a slot to tidy!',
          tone: _BannerTone.gentleNudge,
        );
      } else {
        _showPopBanner(
          '✨ Already spotless & neatly sorted!',
          tone: _BannerTone.ideal,
        );
      }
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

  void _handleCookedAction(String message, {bool ideal = true}) {
    _showPopBanner(
      message,
      tone: ideal ? _BannerTone.ideal : _BannerTone.gentleNudge,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final storage = state.storage;
        final showCloseButton =
            !widget.isDocked && (widget.onClose != null || Navigator.of(context).canPop());
        final zonePalette = _paletteForZone(_activeZone);
        final zoneContainers = storage.containers
            .where((c) => c.zone == _activeZone)
            .toList();

        // Trigger staggered egg roll-forward animation whenever egg count changes.
        final eggCount = _currentEggCount(storage);
        if (eggCount != _lastEggCount) {
          _lastEggCount = eggCount;
          _eggRollNonce++;
        }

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

        WidgetsBinding.instance.addPostFrameCallback((_) => _updateBayongFade());

        return Material(
          color: CozyPalette.cream,
          borderRadius: widget.isDocked || !showCloseButton
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(26)),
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

                // Header + Neatness + Auto-Sort / Tidy Misplaced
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
                            cookedCount: state.cookedDishes.length,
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
                              padding: const EdgeInsets.fromLTRB(10, 10, 10, 48),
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
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: switch (_popTone) {
                                            _BannerTone.ideal =>
                                              const Color(0xFF2F7D57),
                                            _BannerTone.gentleNudge =>
                                              const Color(0xFF8C5B2D),
                                            _BannerTone.neutral =>
                                              CozyPalette.cocoaInk
                                                  .withValues(alpha: 0.90),
                                          },
                                          borderRadius:
                                              BorderRadius.circular(18),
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
                                          maxLines: 2,
                                          textAlign: TextAlign.center,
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
    final hasBag = storage.unpackedCount > 0;

    return Container(
      color: CozyPalette.cream,
      padding: EdgeInsets.fromLTRB(12, widget.isDocked ? 8 : 6, 10, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.isDocked) ...[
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
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    onPressed: _close,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: CozyPalette.cocoaInk,
                      size: 22,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
          ],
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
              ElevatedButton(
                onPressed: _handleAutoSort,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      hasBag ? CozyPalette.sage : CozyPalette.honeyWood,
                  foregroundColor: CozyPalette.cardSurface,
                  elevation: 1.5,
                  shadowColor: CozyPalette.cocoaInk.withValues(alpha: 0.2),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  minimumSize: const Size(0, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Text(
                  hasBag ? 'Auto-Sort ✨' : 'Tidy Misplaced ✨',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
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
    required int cookedCount,
  }) {
    final active = _activeZone == zone;
    final palette = _paletteForZone(zone);
    final zoneItems = storage.containers
        .where((c) => c.zone == zone && c.unlocked)
        .fold<int>(
          0,
          (sum, c) =>
              sum +
              c.totalCount +
              (c.kind == ContainerKind.cookedMealLock ? cookedCount : 0),
        );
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasIdealMatch
                  ? CozyPalette.warmAmber
                  : (active ? palette.accent : CozyPalette.softBorder),
              width: hasIdealMatch ? 2.0 : (active ? 1.8 : 1.1),
            ),
            boxShadow: hasIdealMatch
                ? [
                    BoxShadow(
                      color: CozyPalette.goldStar.withValues(alpha: 0.45),
                      blurRadius: 8,
                      spreadRadius: 0.5,
                    ),
                  ]
                : null,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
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
                    hasIdealMatch ? 'Ideal bin here!' : palette.shortHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: hasIdealMatch ? FontWeight.w800 : FontWeight.w600,
                      color: hasIdealMatch
                          ? const Color(0xFF9E621C)
                          : CozyPalette.cocoaInk.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
              if (hasIdealMatch)
                Positioned(
                  top: -10,
                  right: -6,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: CozyPalette.warmAmber,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: CozyPalette.cardSurface,
                        width: 1.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: CozyPalette.goldStar.withValues(alpha: 0.8),
                          blurRadius: 6,
                        ),
                      ],
                    ),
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
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
    final isMealLock = container.kind == ContainerKind.cookedMealLock;
    final displayCount = isMealLock
        ? container.totalCount + state.cookedDishes.length
        : container.totalCount;
    final isFull = container.unlocked && container.remainingCapacity == 0;
    final canAfford = state.finance.cash >= container.unlockPrice;
    final pulseNonce = _containerPulseNonce[container.id] ?? 0;
    final spinNonce = _turntableSpinNonce[container.id] ?? 0;
    final isTurntable = container.kind == ContainerKind.acrylicTurntable;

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

    final artwork = ItemArtwork(
      itemId: container.assetKey,
      size: 42,
      fallbackIcon: _iconForContainerKind(container.kind),
      fallbackEmoji: _emojiForContainerKind(container.kind),
      fallbackColor: zonePalette.accent,
      backgroundColor: zonePalette.chipTint,
      borderRadius: isTurntable ? 999 : 12,
      padding: 4,
    );

    final cardChild = AnimatedContainer(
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
              : (isTurntable && container.unlocked
                  ? () {
                      widget.audio.playWoodThud();
                      _pulseContainer(container.id, spinTurntable: true);
                    }
                  : null),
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
                      child: isTurntable
                          ? TweenAnimationBuilder<double>(
                              key: ValueKey('spin_${container.id}_$spinNonce'),
                              tween: Tween<double>(
                                begin: spinNonce == 0 ? 1.0 : 0.0,
                                end: 1.0,
                              ),
                              duration: const Duration(milliseconds: 620),
                              curve: Curves.easeOutCubic,
                              builder: (context, t, child) {
                                return Transform.rotate(
                                  angle: spinNonce == 0 ? 0.0 : t * math.pi * 2,
                                  child: child,
                                );
                              },
                              child: artwork,
                            )
                          : artwork,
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
                        label: '$displayCount/${container.capacity}',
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

                // Locked container unlock CTA (>= 40px height)
                if (!container.unlocked) ...[
                  const SizedBox(height: 9),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: canAfford
                          ? () => _handleUnlockContainer(container)
                          : null,
                      icon: const Icon(Icons.lock_open_rounded, size: 16),
                      label: Text(
                        'Unlock ${formatPeso(container.unlockPrice)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: zonePalette.accent,
                        foregroundColor: CozyPalette.cardSurface,
                        disabledBackgroundColor: CozyPalette.softBorder,
                        disabledForegroundColor:
                            CozyPalette.cocoaInk.withValues(alpha: 0.5),
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                    ),
                  ),
                ] else ...[
                  // Special egg dispenser tray visual (responsive 5-col)
                  if (container.kind == ContainerKind.eggDispenser) ...[
                    const SizedBox(height: 8),
                    _buildEggTrayVisual(
                      eggCount: container.storedItems['eggs'] ?? 0,
                      slotCount: 10,
                    ),
                  ],

                  // Special cooked meal lock dishes visual + quick actions
                  if (isMealLock) ...[
                    const SizedBox(height: 8),
                    _buildCookedMealsList(state),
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
                      (!isMealLock || state.cookedDishes.isEmpty)) ...[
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

    // Elastic bounce-settle (1.0 -> 1.04 -> 1.0) + zone burst particles.
    return TweenAnimationBuilder<double>(
      key: ValueKey('pulse_${container.id}_$pulseNonce'),
      tween: Tween<double>(
        begin: pulseNonce == 0 ? 1.0 : 0.0,
        end: 1.0,
      ),
      duration: const Duration(milliseconds: 420),
      builder: (context, t, child) {
        final double scale;
        if (pulseNonce == 0 || t >= 1.0) {
          scale = 1.0;
        } else if (t < 0.35) {
          scale = 1.0 + (t / 0.35) * 0.04;
        } else {
          final settle = (t - 0.35) / 0.65;
          scale = 1.04 - Curves.elasticOut.transform(settle) * 0.04;
        }
        return Transform.scale(
          scale: scale,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              child!,
              if (pulseNonce > 0 && t < 1.0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _ContainerBurstPainter(
                        progress: t,
                        zone: container.zone,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: cardChild,
    );
  }

  Widget _buildEggTrayVisual({
    required int eggCount,
    required int slotCount,
  }) {
    final filled = eggCount.clamp(0, slotCount);
    final perRow = (slotCount / 2).ceil();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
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
              children: [
                for (var col = 0; col < perRow; col++) ...[
                  if (col > 0) const SizedBox(width: 4),
                  Expanded(
                    child: () {
                      final idx = row * perRow + col;
                      final hasEgg = idx < filled;
                      return AspectRatio(
                        aspectRatio: 0.85,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 34),
                          child: Container(
                            decoration: BoxDecoration(
                              color: hasEgg
                                  ? const Color(0xFFFFF5E4)
                                  : const Color(0xFFDDECF0),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hasEgg
                                    ? const Color(0xFFE2BE8A)
                                    : const Color(0xFFBBD2DA),
                                width: 1.15,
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
                                ? TweenAnimationBuilder<double>(
                                    key: ValueKey('egg_${idx}_$_eggRollNonce'),
                                    tween: Tween<double>(
                                      begin: _eggRollNonce == 0 ? 1.0 : 0.0,
                                      end: 1.0,
                                    ),
                                    duration: Duration(
                                      milliseconds: 220 + idx * 35,
                                    ),
                                    curve: Curves.easeOutBack,
                                    builder: (context, t, child) {
                                      return Transform.translate(
                                        offset: Offset(
                                          _eggRollNonce == 0 ? 0 : (1 - t) * -10,
                                          0,
                                        ),
                                        child: Transform.rotate(
                                          angle: _eggRollNonce == 0
                                              ? 0
                                              : (1 - t) * -0.45,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: const Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '🥚',
                                          style: TextStyle(
                                            fontSize: 15,
                                            height: 1.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      );
                    }(),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCookedMealsList(GameState state) {
    final dishes = state.cookedDishes;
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

    final isDinnerWindow = state.minuteOfDay >= 1020 && state.minuteOfDay <= 1320;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < dishes.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          () {
            final dish = dishes[i];
            final ageDays = (state.day - dish.cookedOnDay).clamp(0, 999);
            final isFreshToday = ageDays == 0;
            final freshLabel =
                isFreshToday ? 'Fresh today' : 'Day ${dish.cookedOnDay}';

            return Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F9F5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFA7D3B9)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      RecipeArtwork(
                        recipeId: dish.recipeId,
                        size: 28,
                        fallbackColor: CozyPalette.sage,
                        backgroundColor: Colors.white.withValues(alpha: 0.7),
                        borderRadius: 8,
                        padding: 2,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              dish.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                            Text(
                              '${dish.quality.label} · ${dish.servingsRemaining} left',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: CozyPalette.cocoaInk
                                    .withValues(alpha: 0.68),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      CozyPillBadge(
                        label: freshLabel,
                        backgroundColor: isFreshToday
                            ? CozyPalette.mint.withValues(alpha: 0.65)
                            : CozyPalette.butterYellow,
                        borderColor: isFreshToday
                            ? CozyPalette.sage
                            : CozyPalette.warmAmber,
                        fontSize: 9.5,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      _DishActionChip(
                        label: 'Feed',
                        icon: Icons.child_care_rounded,
                        color: CozyPalette.sage,
                        onTap: () {
                          final ok = widget.controller
                              .serveDishToToddler(dish.dishId);
                          if (ok) {
                            widget.audio.playHeart();
                            _handleCookedAction(
                              widget.controller.lastFeedbackMessage ??
                                  'Fed ${dish.name} to ${state.toddler.name}!',
                            );
                          }
                        },
                      ),
                      _DishActionChip(
                        label: 'Baon',
                        icon: Icons.lunch_dining_rounded,
                        color: CozyPalette.terracotta,
                        onTap: () {
                          final ok = widget.controller
                              .packBaonForHusband(dish.dishId);
                          if (ok) {
                            widget.audio.playHeart();
                            _handleCookedAction(
                              widget.controller.lastFeedbackMessage ??
                                  'Packed ${dish.name} baon!',
                            );
                          }
                        },
                      ),
                      Tooltip(
                        message: isDinnerWindow
                            ? 'Serve warm family dinner'
                            : 'Available 5–10 PM',
                        child: _DishActionChip(
                          label: isDinnerWindow ? 'Dinner' : 'Dinner 5–10P',
                          icon: Icons.dinner_dining_rounded,
                          color: const Color(0xFFB27B3B),
                          onTap: isDinnerWindow
                              ? () {
                                  final ok = widget.controller
                                      .serveFamilyDinner(dish.dishId);
                                  if (ok) {
                                    widget.audio.playHeart();
                                    _handleCookedAction(
                                      widget.controller.lastFeedbackMessage ??
                                          'Warm family dinner served!',
                                    );
                                  }
                                }
                              : null,
                        ),
                      ),
                      _DishActionChip(
                        label: 'Eat',
                        icon: Icons.bolt_rounded,
                        color: const Color(0xFF4A8BB0),
                        onTap: () {
                          final ok =
                              widget.controller.eatDishAsMom(dish.dishId);
                          if (ok) {
                            widget.audio.playSuccess();
                            _handleCookedAction(
                              widget.controller.lastFeedbackMessage ??
                                  'Yum! +25 Mom ⚡',
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );
          }(),
        ],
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
                    radius: 18,
                    onTap: () => _handleReturnToBag(containerId, itemId),
                    child: Container(
                      padding: const EdgeInsets.all(3),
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
                  if (storage.unpackedCount > 0 && storage.restockRewardEligible)
                    const CozyPillBadge(
                      label: 'Unpack all → +₱80 & +25 XP',
                      backgroundColor: CozyPalette.butterYellow,
                      borderColor: CozyPalette.warmAmber,
                      fontSize: 10,
                      padding: EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    )
                  else if (storage.unpackedCount > 0)
                    const CozyPillBadge(
                      label: 'Tap item → tap any bin',
                      backgroundColor: CozyPalette.cream,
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
                  height: 76,
                  child: Stack(
                    children: [
                      ListView.separated(
                        controller: _bayongScroll,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(right: 26),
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
                                      size: 36,
                                      fallbackEmoji: item?.emoji,
                                      fallbackColor: tint,
                                      backgroundColor:
                                          tint.withValues(alpha: 0.25),
                                      borderRadius: 10,
                                      padding: 3,
                                    ),
                                    const SizedBox(width: 7),
                                    ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 118),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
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
                                          const SizedBox(height: 2),
                                          if (entry.value > 1)
                                            InkWell(
                                              onTap: () =>
                                                  _handlePlaceAllFromBag(
                                                entry.key,
                                                entry.value,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: CozyPalette.sage,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                                child: Text(
                                                  'Place all ×${entry.value}',
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: CozyPalette.cream,
                                                  ),
                                                ),
                                              ),
                                            )
                                          else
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
                      if (_showBayongRightFade)
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: 34,
                          child: IgnorePointer(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    CozyPalette.cardSurface
                                        .withValues(alpha: 0.0),
                                    CozyPalette.cardSurface,
                                  ],
                                ),
                              ),
                              alignment: Alignment.centerRight,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: CozyPalette.cream,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: CozyPalette.softBorder,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 15,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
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
  }
}

class _DishActionChip extends StatelessWidget {
  const _DishActionChip({
    required this.label,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: enabled ? color : CozyPalette.softBorder.withValues(alpha: 0.65),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13,
                color: enabled
                    ? CozyPalette.cream
                    : CozyPalette.cocoaInk.withValues(alpha: 0.45),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: enabled
                      ? CozyPalette.cream
                      : CozyPalette.cocoaInk.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Short finite particle burst tailored to each zone (frost puff, leaf shimmer, bamboo glint).
class _ContainerBurstPainter extends CustomPainter {
  const _ContainerBurstPainter({
    required this.progress,
    required this.zone,
  });

  final double progress;
  final StorageZone zone;

  @override
  void paint(Canvas canvas, Size size) {
    final color = switch (zone) {
      StorageZone.freezer => const Color(0xFF7EC8E8),
      StorageZone.refrigerator => const Color(0xFF6BB582),
      StorageZone.pantry => CozyPalette.goldStar,
    };
    final cx = size.width * 0.5;
    final cy = size.height * 0.35;
    final alpha = (1.0 - progress).clamp(0.0, 1.0);

    for (var i = 0; i < 6; i++) {
      final angle = i * (math.pi / 3) - 0.3 + progress * 0.35;
      final dist = 16.0 + progress * (size.width * 0.34);
      final pt = Offset(cx + math.cos(angle) * dist, cy + math.sin(angle) * dist * 0.55);

      switch (zone) {
        case StorageZone.freezer:
          // Soft icy frost puffs
          canvas.drawCircle(
            pt,
            4.5 + (1 - progress) * 2.5,
            Paint()..color = color.withValues(alpha: 0.55 * alpha),
          );
          canvas.drawCircle(
            pt,
            2.2,
            Paint()..color = Colors.white.withValues(alpha: 0.85 * alpha),
          );
        case StorageZone.refrigerator:
          // Tiny leaf shimmer ovals
          canvas.save();
          canvas.translate(pt.dx, pt.dy);
          canvas.rotate(angle + progress);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 7.5, height: 4.0),
            Paint()..color = color.withValues(alpha: 0.8 * alpha),
          );
          canvas.restore();
        case StorageZone.pantry:
          // Crisp golden bamboo glint diamonds
          final r = 5.5 * (1 - progress * 0.35);
          final p = Path()
            ..moveTo(pt.dx, pt.dy - r)
            ..lineTo(pt.dx + r * 0.55, pt.dy)
            ..lineTo(pt.dx, pt.dy + r)
            ..lineTo(pt.dx - r * 0.55, pt.dy)
            ..close();
          canvas.drawPath(p, Paint()..color = color.withValues(alpha: 0.9 * alpha));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ContainerBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.zone != zone;
}
