import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

/// Interactive household chores list with Labahan 3-stage laundry & tap/swipe mini-games.
class ChoresSheet extends StatefulWidget {
  const ChoresSheet({
    super.key,
    required this.controller,
    required this.audio,
    this.initialChore,
    this.isDocked = false,
  });

  final GameController controller;
  final CozyAudioService audio;
  final ActiveChore? initialChore;
  final bool isDocked;

  @override
  State<ChoresSheet> createState() => _ChoresSheetState();
}

class _ChoresSheetState extends State<ChoresSheet>
    with TickerProviderStateMixin {
  ActiveChore? _activeChore;
  String? _completedSummary;

  // Tap/swipe-to-sparkle state (tidy, sweep, dishes, harvest, waterPlants)
  final Set<int> _sparkledSpots = {};
  int? _lastSparkleIndex;

  // Laundry 3-stage state
  int _laundryStage = 0; // 0: sort, 1: wash spin/scrub, 2: fold
  final Set<int> _sortedItems = {};
  int _washTaps = 0;
  final Set<int> _foldedItems = {};

  // Swipe gesture accumulator for sweeping & batya scrubbing.
  double _swipeAccum = 0.0;
  double _dragDeltaX = 0.0;

  // Finite burst animation controller (safe for pumpAndSettle on Chore List).
  late final AnimationController _actionAnim;
  // Ambient motion controller ONLY runs while actively inside a mini-game!
  late final AnimationController _ambientAnim;
  int _actionSeed = 0;

  @override
  void initState() {
    super.initState();
    _actionAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
      value: 1.0,
    );
    _ambientAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    final initial = widget.initialChore;
    if (initial != null && !initial.isCompleted) {
      _activeChore = initial;
      _ambientAnim.repeat();
    }
  }

  @override
  void dispose() {
    _actionAnim.dispose();
    _ambientAnim.dispose();
    super.dispose();
  }

  void _syncAmbientMotion() {
    final shouldAnimate = _activeChore != null && _completedSummary == null;
    if (shouldAnimate && !_ambientAnim.isAnimating) {
      _ambientAnim.repeat();
    } else if (!shouldAnimate && _ambientAnim.isAnimating) {
      _ambientAnim.stop();
    }
  }

  void _triggerActionAnim() {
    _actionSeed++;
    _actionAnim.forward(from: 0.0);
  }

  int _spotCountFor(ActiveChore chore, List<String> owned) {
    if (chore.type == ChoreType.washDishes && owned.contains('dishwasher')) {
      return 2;
    }
    return 4;
  }

  int _laundrySpinTarget(List<String> owned) {
    final discount =
        AppliancesCatalog.bestChoreDiscount(ChoreType.laundry, owned);
    return discount >= 0.65 ? 1 : (discount >= 0.35 ? 2 : 3);
  }

  void _openChoreGame(ActiveChore chore) {
    if (chore.isCompleted) return;
    widget.audio.playTap();
    setState(() {
      _activeChore = chore;
      _completedSummary = null;
      _sparkledSpots.clear();
      _lastSparkleIndex = null;
      _laundryStage = 0;
      _sortedItems.clear();
      _washTaps = 0;
      _foldedItems.clear();
      _swipeAccum = 0.0;
      _dragDeltaX = 0.0;
    });
    _syncAmbientMotion();
    _triggerActionAnim();
  }

  void _finishChore(ActiveChore chore) {
    final discount = AppliancesCatalog.bestChoreDiscount(
      chore.type,
      widget.controller.state.ownedApplianceIds,
    );
    final ok = widget.controller.completeChore(chore.id);
    if (ok) {
      widget.audio.playSuccess();
      final savedPct = (discount * 100).round();
      final extra = chore.type == ChoreType.harvestHerbs
          ? '\n+2 Malunggay & +1 Kangkong added to Pantry!'
          : (savedPct > 0 ? '\nAppliance saved $savedPct% energy!' : '');
      setState(() {
        _completedSummary =
            '+${chore.xpReward} XP  ·  +${formatPeso(chore.cashBonus)} bonus$extra';
      });
      _syncAmbientMotion();
    }
  }

  void _backToList() {
    widget.audio.playTap();
    setState(() {
      _activeChore = null;
      _completedSummary = null;
      _swipeAccum = 0.0;
      _dragDeltaX = 0.0;
    });
    _syncAmbientMotion();
  }

  void _sparkleSpot(ActiveChore chore, int idx, int totalSpots) {
    if (_sparkledSpots.contains(idx)) return;
    widget.audio.playTap();
    setState(() {
      _sparkledSpots.add(idx);
      _lastSparkleIndex = idx;
    });
    _triggerActionAnim();
    if (_sparkledSpots.length >= totalSpots) {
      _finishChore(chore);
    }
  }

  void _advanceWash(List<String> owned) {
    final spinTarget = _laundrySpinTarget(owned);
    widget.audio.playSimmer();
    setState(() {
      _washTaps++;
      if (_washTaps >= spinTarget) {
        _laundryStage = 2;
      }
    });
    _triggerActionAnim();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final active = _activeChore;
        final hideTitle = widget.isDocked && active == null;

        return Material(
          color: CozyPalette.cream,
          borderRadius: widget.isDocked
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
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
                if (hideTitle)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    child: Row(
                      children: [
                        Text(
                          '${state.chores.where((c) => !c.isCompleted).length} left today',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
                          ),
                        ),
                        const Spacer(),
                        CozyPillBadge(
                          label:
                              '${state.momStats.energy.round()}/${state.momStats.maxEnergy.round()}⚡',
                          backgroundColor:
                              CozyPalette.warmAmber.withValues(alpha: 0.25),
                          fontSize: 11,
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                    child: Row(
                      children: [
                        if (active != null)
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: CozyPalette.cocoaInk,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            onPressed: _backToList,
                          ),
                        Expanded(
                          child: Text(
                            active == null ? 'Household Chores' : active.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        CozyPillBadge(
                          label:
                              '${state.momStats.energy.round()}/${state.momStats.maxEnergy.round()}⚡',
                          backgroundColor:
                              CozyPalette.warmAmber.withValues(alpha: 0.25),
                          fontSize: 11,
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: active == null
                        ? _buildChoreList(state)
                        : (_completedSummary != null
                            ? _buildChoreCompleted(active)
                            : (active.type == ChoreType.laundry
                                ? _buildLaundryGame(active, state)
                                : _buildSparkleGame(active, state))),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChoreList(GameState state) {
    final owned = state.ownedApplianceIds;
    final hasRobo = AppliancesCatalog.hasAutoClean(owned);
    final roboSpots = state.chores
        .where(
          (c) =>
              !c.isCompleted &&
              (c.type == ChoreType.sweepFloor || c.type == ChoreType.tidyToys),
        )
        .length;
    final washerDiscount =
        AppliancesCatalog.bestChoreDiscount(ChoreType.laundry, owned);
    final sweepDiscount =
        AppliancesCatalog.bestChoreDiscount(ChoreType.sweepFloor, owned);
    final dishDiscount =
        AppliancesCatalog.bestChoreDiscount(ChoreType.washDishes, owned);

    final perkLabels = <String>[];
    if (hasRobo) perkLabels.add('Robo-Walis Active!');
    if (washerDiscount > 0) {
      perkLabels.add(
        owned.contains('smart_washer_dryer')
            ? 'Smart Washer-Dryer: -${(washerDiscount * 100).round()}% energy'
            : 'Twin-Tub Washer: -${(washerDiscount * 100).round()}% energy',
      );
    }
    if (sweepDiscount > 0 && !hasRobo) {
      perkLabels.add(
        'Stick Vacuum: -${(sweepDiscount * 100).round()}% energy',
      );
    }
    if (dishDiscount > 0) {
      perkLabels.add(
        'Dishwasher: -${(dishDiscount * 100).round()}% energy · 2 quick loads',
      );
    }

    return ListView(
      key: const ValueKey('chore_list'),
      padding: const EdgeInsets.fromLTRB(12, 2, 12, 20),
      children: [
        if (perkLabels.isNotEmpty)
          CozyCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            color: CozyPalette.mint.withValues(alpha: 0.32),
            borderColor: CozyPalette.sage,
            elevated: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final label in perkLabels)
                      CozyPillBadge(
                        label: label,
                        icon: Icons.auto_awesome_rounded,
                        backgroundColor: CozyPalette.cardSurface,
                        borderColor: CozyPalette.sage,
                        fontSize: 10.5,
                      ),
                  ],
                ),
                if (hasRobo) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        onPressed: roboSpots > 0
                            ? () {
                                final cleaned =
                                    widget.controller.triggerRoboWalisPass();
                                if (cleaned > 0) {
                                  widget.audio.playSuccess();
                                } else {
                                  widget.audio.playTap();
                                }
                              }
                            : null,
                        icon: Icon(
                          roboSpots > 0
                              ? Icons.smart_toy_rounded
                              : Icons.check_circle_rounded,
                          size: 16,
                        ),
                        label: Text(
                          roboSpots > 0 ? 'Run Robo-Walis Now' : 'All spotless!',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: CozyPalette.sage,
                          foregroundColor: CozyPalette.cardSurface,
                          disabledBackgroundColor: CozyPalette.softBorder,
                          disabledForegroundColor:
                              CozyPalette.cocoaInk.withValues(alpha: 0.55),
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      CozyPillBadge(
                        label: roboSpots > 0
                            ? 'Clean $roboSpots spot${roboSpots == 1 ? '' : 's'}'
                            : 'All spotless!',
                        backgroundColor: roboSpots > 0
                            ? CozyPalette.butterYellow
                            : CozyPalette.cardSurface,
                        borderColor: roboSpots > 0
                            ? CozyPalette.warmAmber
                            : CozyPalette.sage,
                        fontSize: 10.5,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

        for (final chore in state.chores) ...[
          () {
            final discount =
                AppliancesCatalog.bestChoreDiscount(chore.type, owned);
            final effectiveEnergy =
                (chore.energyCost * (1.0 - discount)).round();

            return CozyCard(
              margin: const EdgeInsets.only(bottom: 8),
              borderColor: chore.isCompleted
                  ? CozyPalette.sage.withValues(alpha: 0.5)
                  : CozyPalette.softBorder,
              color: chore.isCompleted
                  ? CozyPalette.mint.withValues(alpha: 0.22)
                  : CozyPalette.cardSurface,
              onTap: chore.isCompleted ? null : () => _openChoreGame(chore),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: chore.isCompleted
                          ? CozyPalette.sageLight
                          : CozyPalette.peach.withValues(alpha: 0.42),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Center(
                      child: Text(
                        chore.isCompleted ? '✨' : emojiForChore(chore.type),
                        style: const TextStyle(fontSize: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chore.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            decoration: chore.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 5,
                          runSpacing: 3,
                          children: [
                            CozyPillBadge(
                              label: chore.room.shortLabel,
                              fontSize: 10,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                            ),
                            CozyPillBadge(
                              label: '-$effectiveEnergy⚡',
                              backgroundColor: CozyPalette.peach
                                  .withValues(alpha: 0.35),
                              fontSize: 10,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                            ),
                            CozyPillBadge(
                              label: '+${formatPeso(chore.cashBonus)}',
                              backgroundColor:
                                  CozyPalette.goldStar.withValues(alpha: 0.3),
                              fontSize: 10,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                            ),
                            if (discount > 0 && !chore.isCompleted)
                              CozyPillBadge(
                                label: '-${(discount * 100).round()}% saved',
                                backgroundColor:
                                    CozyPalette.mint.withValues(alpha: 0.5),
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
                  const SizedBox(width: 6),
                  if (chore.isCompleted)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: CozyPalette.sage,
                      size: 26,
                    )
                  else
                    ElevatedButton(
                      onPressed: () => _openChoreGame(chore),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CozyPalette.terracotta,
                        foregroundColor: CozyPalette.cardSurface,
                        elevation: 1.5,
                        minimumSize: const Size(64, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: const Text(
                        'Start',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }(),
        ],
      ],
    );
  }

  Widget _buildLaundryGame(ActiveChore chore, GameState state) {
    final owned = state.ownedApplianceIds;
    final hasSmartWasher = owned.contains('smart_washer_dryer');
    final hasTwinTub = owned.contains('twin_tub_washer');
    final washerLabel = hasSmartWasher
        ? 'Smart Washer-Dryer (-70%)'
        : (hasTwinTub ? 'Twin-Tub Washer (-40%)' : 'Batya & Washboard');
    final spinTarget = _laundrySpinTarget(owned);
    final isBatyaStage = _laundryStage == 1 && !hasSmartWasher && !hasTwinTub;

    return SingleChildScrollView(
      key: ValueKey('laundry_$_laundryStage'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: CozyCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Stage chips
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: i <= _laundryStage
                            ? CozyPalette.skyBlue
                            : CozyPalette.cream,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: CozyPalette.softBorder),
                      ),
                      child: Text(
                        const ['1. Sort', '2. Wash', '3. Fold'][i],
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            CozyPillBadge(
              label: washerLabel,
              icon: Icons.local_laundry_service_rounded,
              backgroundColor: CozyPalette.skyBlue.withValues(alpha: 0.3),
              fontSize: 11,
            ),
            const SizedBox(height: 12),
            GestureDetector(
              onHorizontalDragUpdate: _laundryStage == 1
                  ? (details) {
                      setState(() {
                        _dragDeltaX =
                            (_dragDeltaX + details.delta.dx).clamp(-26.0, 26.0);
                      });
                      _swipeAccum += details.delta.dx.abs();
                      if (_swipeAccum >= 52.0) {
                        _swipeAccum = 0.0;
                        _advanceWash(owned);
                      }
                    }
                  : null,
              onHorizontalDragEnd: _laundryStage == 1
                  ? (_) {
                      setState(() => _dragDeltaX = 0.0);
                    }
                  : null,
              child: AnimatedBuilder(
                animation: Listenable.merge([_actionAnim, _ambientAnim]),
                builder: (context, _) => _ChoreVisualStage(
                  choreType: ChoreType.laundry,
                  laundryStage: _laundryStage,
                  progress: _actionAnim.value,
                  ambientPhase: _ambientAnim.value,
                  completedSpots: _laundryStage == 0
                      ? _sortedItems.length
                      : (_laundryStage == 1 ? _washTaps : _foldedItems.length),
                  totalSpots: _laundryStage == 1 ? spinTarget : 3,
                  actionSeed: _actionSeed,
                  momOutfitColorHex: state.momStats.outfitColorHex,
                  hasTwinTub: hasTwinTub,
                  hasSmartWasher: hasSmartWasher,
                  dragDeltaX: _dragDeltaX,
                  lastSparkleIndex: _lastSparkleIndex,
                ),
              ),
            ),
            const SizedBox(height: 12),

            if (_laundryStage == 0) ...[
              const Text(
                'Sort whites & colors into baskets!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final entry in [
                    (0, 'White Tee', '🤍'),
                    (1, 'Peach Dress', '👗'),
                    (2, 'Blue Towel', '🧺'),
                  ])
                    ActionChip(
                      avatar:
                          Text(_sortedItems.contains(entry.$1) ? '✓' : entry.$3),
                      label: Text(
                        entry.$2,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      backgroundColor: _sortedItems.contains(entry.$1)
                          ? CozyPalette.mint.withValues(alpha: 0.5)
                          : CozyPalette.cream,
                      onPressed: _sortedItems.contains(entry.$1)
                          ? null
                          : () {
                              widget.audio.playTap();
                              setState(() {
                                _sortedItems.add(entry.$1);
                                if (_sortedItems.length >= 3) {
                                  _laundryStage = 1;
                                }
                              });
                              _triggerActionAnim();
                            },
                    ),
                ],
              ),
            ] else if (_laundryStage == 1) ...[
              Text(
                isBatyaStage
                    ? 'Scrub batya or tap Spin! ($_washTaps/$spinTarget)'
                    : 'Tap Spin or swipe drum! ($_washTaps/$spinTarget)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 12),
              CozyPrimaryButton(
                label: 'Spin Clean!',
                icon: Icons.autorenew_rounded,
                backgroundColor: CozyPalette.sage,
                expanded: true,
                onPressed: () => _advanceWash(owned),
              ),
            ] else ...[
              const Text(
                'Tap each crisp towel to fold!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    CozyPrimaryButton(
                      label: _foldedItems.contains(i)
                          ? 'Folded ✓'
                          : 'Fold #${i + 1}',
                      compact: true,
                      backgroundColor: _foldedItems.contains(i)
                          ? CozyPalette.mint
                          : CozyPalette.peach,
                      foregroundColor: CozyPalette.cocoaInk,
                      onPressed: _foldedItems.contains(i)
                          ? null
                          : () {
                              widget.audio.playTap();
                              setState(() {
                                _foldedItems.add(i);
                              });
                              _triggerActionAnim();
                              if (_foldedItems.length >= 3) {
                                _finishChore(chore);
                              }
                            },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSparkleGame(ActiveChore chore, GameState state) {
    final owned = state.ownedApplianceIds;
    final spotCount = _spotCountFor(chore, owned);
    final isWatering = chore.type == ChoreType.waterPlants;
    final isHarvesting = chore.type == ChoreType.harvestHerbs;
    final isSweeping = chore.type == ChoreType.sweepFloor;

    final allLabels = switch (chore.type) {
      ChoreType.sweepFloor => ['Dust Bunny', 'Crumb', 'Leaf', 'Lint'],
      ChoreType.tidyToys => ['Block', 'Rattle', 'Plushie', 'Book'],
      ChoreType.washDishes => ['Kape Mug', 'Bowl', 'Spoon', 'Plate'],
      ChoreType.harvestHerbs => ['Malunggay', 'Kangkong', 'Herb Sprig', 'Leaf'],
      ChoreType.waterPlants => ['Malunggay', 'Monstera', 'Herb Pot', 'Kalamansi'],
      ChoreType.laundry => ['Shirt', 'Towel', 'Blanket', 'Sock'],
    };
    final allEmojis = switch (chore.type) {
      ChoreType.sweepFloor => ['💨', '🍪', '🍂', '🧶'],
      ChoreType.tidyToys => ['🧱', '🪇', '🧸', '📘'],
      ChoreType.washDishes => ['☕', '🥣', '🥄', '🍽️'],
      ChoreType.harvestHerbs => ['🌿', '🥬', '🌱', '🍃'],
      ChoreType.waterPlants => ['🌿', '🪴', '🌱', '🍋'],
      ChoreType.laundry => ['👕', '🧺', '🛏️', '🧦'],
    };

    final prompt = isWatering
        ? 'Tap every potted plant to water it!'
        : (isHarvesting
            ? 'Snip fresh herbs!'
            : (isSweeping
                ? 'Swipe the broom or tap every spot!'
                : 'Tap every spot to make it sparkle!'));
    final progressLabel = isWatering
        ? '${_sparkledSpots.length}/$spotCount watered'
        : (isHarvesting
            ? '${_sparkledSpots.length}/$spotCount snipped'
            : '${_sparkledSpots.length}/$spotCount sparkling');
    final doneText = isWatering
        ? 'Fresh!'
        : (isHarvesting ? 'Snipped!' : 'Clean!');

    return SingleChildScrollView(
      key: ValueKey('sparkle_${chore.id}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: CozyCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(
              prompt,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: CozyPalette.cocoaInk,
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  progressLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.sage,
                  ),
                ),
                if (chore.type == ChoreType.washDishes &&
                    owned.contains('dishwasher'))
                  const CozyPillBadge(
                    label: 'Dishwasher: 2 quick loads!',
                    backgroundColor: CozyPalette.mint,
                    borderColor: CozyPalette.sage,
                    fontSize: 9.5,
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onHorizontalDragUpdate: isSweeping
                  ? (details) {
                      setState(() {
                        _dragDeltaX =
                            (_dragDeltaX + details.delta.dx).clamp(-30.0, 30.0);
                      });
                      _swipeAccum += details.delta.dx.abs();
                      if (_swipeAccum >= 48.0) {
                        _swipeAccum = 0.0;
                        for (var i = 0; i < spotCount; i++) {
                          if (!_sparkledSpots.contains(i)) {
                            _sparkleSpot(chore, i, spotCount);
                            break;
                          }
                        }
                      }
                    }
                  : null,
              onHorizontalDragEnd: isSweeping
                  ? (_) => setState(() => _dragDeltaX = 0.0)
                  : null,
              child: AnimatedBuilder(
                animation: Listenable.merge([_actionAnim, _ambientAnim]),
                builder: (context, _) => _ChoreVisualStage(
                  choreType: chore.type,
                  laundryStage: 0,
                  progress: _actionAnim.value,
                  ambientPhase: _ambientAnim.value,
                  completedSpots: _sparkledSpots.length,
                  totalSpots: spotCount,
                  actionSeed: _actionSeed,
                  momOutfitColorHex: state.momStats.outfitColorHex,
                  hasTwinTub: owned.contains('twin_tub_washer'),
                  hasSmartWasher: owned.contains('smart_washer_dryer'),
                  dragDeltaX: _dragDeltaX,
                  lastSparkleIndex: _lastSparkleIndex,
                ),
              ),
            ),
            const SizedBox(height: 12),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 86,
              ),
              children: [
                for (var i = 0; i < spotCount; i++)
                  () {
                    final done = _sparkledSpots.contains(i);
                    return CozyCard(
                      padding: const EdgeInsets.all(10),
                      color: done
                          ? CozyPalette.mint.withValues(alpha: 0.45)
                          : (isWatering
                              ? CozyPalette.skyBlue.withValues(alpha: 0.25)
                              : (isHarvesting
                                  ? const Color(0xFFEAF6EA)
                                  : CozyPalette.peach.withValues(alpha: 0.35))),
                      borderColor:
                          done ? CozyPalette.sage : CozyPalette.honeyWood,
                      elevated: false,
                      onTap: done
                          ? null
                          : () => _sparkleSpot(chore, i, spotCount),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            done
                                ? (isWatering || isHarvesting ? '🌿' : '✨')
                                : allEmojis[i],
                            style: const TextStyle(fontSize: 26),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            done ? doneText : allLabels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoreCompleted(ActiveChore chore) {
    return Center(
      key: const ValueKey('chore_done'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: CozyCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('✨🏡✨', style: TextStyle(fontSize: 38)),
              const SizedBox(height: 8),
              Text(
                '${chore.title} Done!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _completedSummary ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: CozyPalette.sage,
                ),
              ),
              const SizedBox(height: 16),
              CozyPrimaryButton(
                label: 'Back to Chores',
                expanded: true,
                onPressed: _backToList,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Interactive Toddler Care sheet with 4 gentle meters, Fridge Feeding, 3-tap Play Blocks,
/// Bubble Bath, Lullaby Nap, and Milestones.
class ToddlerCareSheet extends StatefulWidget {
  const ToddlerCareSheet({
    super.key,
    required this.controller,
    required this.audio,
    this.onOpenCooking,
    this.onOpenCook,
    this.isDocked = false,
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onOpenCooking;
  final VoidCallback? onOpenCook;
  final bool isDocked;

  @override
  State<ToddlerCareSheet> createState() => _ToddlerCareSheetState();
}

enum _ToddlerSubView { overview, feedDish, playBlocks }

class _ToddlerCareSheetState extends State<ToddlerCareSheet> {
  _ToddlerSubView _subView = _ToddlerSubView.overview;
  int _blocksStacked = 0;
  String? _toastNote;

  VoidCallback? get _openCookCallback =>
      widget.onOpenCook ?? widget.onOpenCooking;

  void _showNote(String note) {
    setState(() => _toastNote = note);
  }

  void _launchCook() {
    widget.audio.playTap();
    if (!widget.isDocked && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    _openCookCallback?.call();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final t = state.toddler;
        final hideTitle =
            widget.isDocked && _subView == _ToddlerSubView.overview;

        return Material(
          color: CozyPalette.cream,
          borderRadius: widget.isDocked
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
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
                if (hideTitle)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                    child: Row(
                      children: [
                        Text(
                          '${t.name} · ${t.currentRoom.shortLabel}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        const Spacer(),
                        CozyPillBadge(
                          label: t.isNapping ? 'Napping 🌙' : t.moodBubble,
                          backgroundColor: t.isNapping
                              ? const Color(0xFFEEE8FA)
                              : CozyPalette.blush.withValues(alpha: 0.35),
                          borderColor: t.isNapping
                              ? const Color(0xFFC5B4E3)
                              : CozyPalette.softBorder,
                          fontSize: 10.5,
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                    child: Row(
                      children: [
                        if (_subView != _ToddlerSubView.overview)
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: CozyPalette.cocoaInk,
                            ),
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            onPressed: () {
                              widget.audio.playTap();
                              setState(
                                () => _subView = _ToddlerSubView.overview,
                              );
                            },
                          ),
                        Expanded(
                          child: Text(
                            '${t.name} Care',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        CozyPillBadge(
                          label: t.isNapping ? 'Napping 🌙' : t.moodBubble,
                          backgroundColor: t.isNapping
                              ? const Color(0xFFEEE8FA)
                              : CozyPalette.blush.withValues(alpha: 0.35),
                          borderColor: t.isNapping
                              ? const Color(0xFFC5B4E3)
                              : CozyPalette.softBorder,
                          fontSize: 11,
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: switch (_subView) {
                      _ToddlerSubView.overview => _buildOverview(state),
                      _ToddlerSubView.feedDish => _buildFeedPicker(state),
                      _ToddlerSubView.playBlocks => _buildBlocksGame(state),
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOverview(GameState state) {
    final t = state.toddler;
    final unlockedIds = t.unlockedMilestoneIds;
    final dishCount = state.cookedDishes.length;

    return ListView(
      key: const ValueKey('toddler_overview'),
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
      children: [
        if (_toastNote != null)
          CozyCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: CozyPalette.mint.withValues(alpha: 0.42),
            borderColor: CozyPalette.sage,
            elevated: false,
            child: Text(
              _toastNote!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: CozyPalette.cocoaInk,
              ),
            ),
          ),

        // 4 gentle meters
        CozyCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: CozyPalette.blush.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        t.isNapping ? '😴' : '👶',
                        style: const TextStyle(fontSize: 26),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t.name} · ${t.currentRoom.shortLabel}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        Text(
                          'Overall Happiness: ${t.happinessAverage.round()}%',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: CozyPalette.sage,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              CozyProgressBar(
                value: t.tummy / 100.0,
                color: CozyPalette.peach,
                label: 'Tummy',
                trailingText: '${t.tummy.round()}%',
              ),
              const SizedBox(height: 8),
              CozyProgressBar(
                value: t.nutrition / 100.0,
                color: CozyPalette.sage,
                label: 'Nutrition',
                trailingText: '${t.nutrition.round()}%',
              ),
              const SizedBox(height: 8),
              CozyProgressBar(
                value: t.freshness / 100.0,
                color: CozyPalette.skyBlue,
                label: 'Freshness',
                trailingText: '${t.freshness.round()}%',
              ),
              const SizedBox(height: 8),
              CozyProgressBar(
                value: t.joy / 100.0,
                color: CozyPalette.goldStar,
                label: 'Joy',
                trailingText: '${t.joy.round()}%',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4 interactive actions
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 2.0,
          children: [
            _ActionTile(
              icon: Icons.soup_kitchen_rounded,
              label: 'Feed Dish',
              subtitle: dishCount == 0 && _openCookCallback != null
                  ? '0 in fridge → Cook'
                  : '$dishCount in fridge',
              color: CozyPalette.peach.withValues(alpha: 0.45),
              borderColor: CozyPalette.honeyWood.withValues(alpha: 0.6),
              onTap: () {
                if (dishCount == 0 && _openCookCallback != null) {
                  _launchCook();
                  return;
                }
                widget.audio.playTap();
                setState(() => _subView = _ToddlerSubView.feedDish);
              },
            ),
            _ActionTile(
              icon: Icons.extension_rounded,
              label: 'Play Blocks',
              subtitle: '+22 Joy',
              color: CozyPalette.goldStar.withValues(alpha: 0.38),
              borderColor: CozyPalette.warmAmber.withValues(alpha: 0.65),
              onTap: () {
                widget.audio.playTap();
                setState(() {
                  _blocksStacked = 0;
                  _subView = _ToddlerSubView.playBlocks;
                });
              },
            ),
            _ActionTile(
              icon: Icons.bathtub_rounded,
              label: 'Bubble Bath',
              subtitle: '+38 Fresh',
              color: CozyPalette.skyBlue.withValues(alpha: 0.42),
              borderColor: CozyPalette.dustyBlue.withValues(alpha: 0.6),
              onTap: () {
                widget.controller.batheToddler();
                widget.audio.playSuccess();
                _showNote('Squeaky clean! Fresh baby powder hugs 🫧');
              },
            ),
            _ActionTile(
              icon: Icons.bedtime_rounded,
              label: 'Lullaby Nap',
              subtitle: '+12 Mom ⚡',
              color: const Color(0xFFEEE8FA),
              borderColor: const Color(0xFFC5B4E3),
              onTap: () {
                widget.controller.tuckToddlerForNap();
                widget.audio.playHeart();
                _showNote('${t.name} drifted off peacefully! +12 Mom Energy 🌙');
              },
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Milestones
        const Text(
          'Sweet Milestones',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: CozyPalette.cocoaInk,
          ),
        ),
        const SizedBox(height: 6),
        for (final m in DialogueCatalog.toddlerMilestones) ...[
          () {
            final unlocked = unlockedIds.contains(m.id);
            return CozyCard(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              color: unlocked
                  ? CozyPalette.goldStar.withValues(alpha: 0.22)
                  : CozyPalette.cardSurface,
              borderColor:
                  unlocked ? CozyPalette.warmAmber : CozyPalette.softBorder,
              elevated: false,
              child: Row(
                children: [
                  Text(
                    unlocked ? m.emoji : '🔒',
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        Text(
                          m.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (unlocked)
                    const Icon(
                      Icons.star_rounded,
                      color: CozyPalette.warmAmber,
                      size: 20,
                    )
                  else
                    Text(
                      '+${formatPeso(m.rewardCash)}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.6),
                      ),
                    ),
                ],
              ),
            );
          }(),
        ],
      ],
    );
  }

  Widget _buildFeedPicker(GameState state) {
    final dishes = state.cookedDishes;
    if (dishes.isEmpty) {
      return Center(
        key: const ValueKey('feed_empty'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: CozyCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🍲', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 8),
                const Text(
                  'No dishes in the fridge yet!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Cook a warm nutritious meal first so ${state.toddler.name} can eat.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 14),
                CozyPrimaryButton(
                  label: 'Open Cozy Kitchen',
                  icon: Icons.soup_kitchen_rounded,
                  expanded: true,
                  onPressed: _launchCook,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      key: const ValueKey('feed_list'),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
      itemCount: dishes.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final dish = dishes[index];
        return CozyCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              RecipeArtwork(
                recipeId: dish.recipeId,
                size: 40,
                fallbackColor: CozyPalette.sage,
                backgroundColor: CozyPalette.peach.withValues(alpha: 0.35),
                borderRadius: 12,
                padding: 3,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dish.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 4,
                      runSpacing: 3,
                      children: [
                        for (final tag in dish.tags)
                          NutritionTagChip(tag: tag, compact: true),
                        CozyPillBadge(
                          label: dish.quality.label,
                          fontSize: 10,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                        ),
                        CozyPillBadge(
                          label: '${dish.servingsRemaining} left',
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
              const SizedBox(width: 8),
              CozyPrimaryButton(
                label: 'Serve',
                compact: true,
                backgroundColor: CozyPalette.sage,
                onPressed: () {
                  final ok = widget.controller.serveDishToToddler(dish.dishId);
                  if (ok) {
                    widget.audio.playHeart();
                    setState(() {
                      _toastNote =
                          '${state.toddler.name} loved ${dish.name}! 🥰';
                      _subView = _ToddlerSubView.overview;
                    });
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBlocksGame(GameState state) {
    const blockColors = [
      CozyPalette.blush,
      CozyPalette.sage,
      CozyPalette.goldStar,
    ];
    const blockLetters = ['A', 'B', 'C'];

    return Center(
      key: const ValueKey('play_blocks'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: CozyCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Stack 3 Wooden Blocks with ${state.toddler.name}!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 16),
              // Stacked blocks tower
              SizedBox(
                height: 144,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (var i = _blocksStacked - 1; i >= 0; i--)
                      Container(
                        width: 68 - i * 8,
                        height: 38,
                        margin: const EdgeInsets.only(top: 3),
                        decoration: BoxDecoration(
                          color: blockColors[i],
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.45),
                            width: 1.8,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            blockLetters[i],
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                      ),
                    Container(
                      width: 130,
                      height: 10,
                      decoration: BoxDecoration(
                        color: CozyPalette.honeyWood,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CozyPrimaryButton(
                label: 'Stack Block ($_blocksStacked/3)',
                icon: Icons.extension_rounded,
                backgroundColor: CozyPalette.terracotta,
                expanded: true,
                onPressed: () {
                  widget.audio.playTap();
                  setState(() => _blocksStacked++);
                  if (_blocksStacked >= 3) {
                    widget.controller.playWithToddler();
                    widget.audio.playHeart();
                    setState(() {
                      _toastNote =
                          'Yay! Tall tower & big giggles with ${state.toddler.name}! 🧸';
                      _subView = _ToddlerSubView.overview;
                    });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CozyCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      color: color,
      borderColor: borderColor,
      elevated: false,
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, color: CozyPalette.cocoaInk, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact animated storybook stage embedded inside Chore mini-games.
class _ChoreVisualStage extends StatelessWidget {
  const _ChoreVisualStage({
    required this.choreType,
    required this.laundryStage,
    required this.progress,
    required this.ambientPhase,
    required this.completedSpots,
    required this.totalSpots,
    required this.actionSeed,
    required this.momOutfitColorHex,
    this.hasTwinTub = false,
    this.hasSmartWasher = false,
    this.dragDeltaX = 0.0,
    this.lastSparkleIndex,
  });

  final ChoreType choreType;
  final int laundryStage;
  final double progress;
  final double ambientPhase;
  final int completedSpots;
  final int totalSpots;
  final int actionSeed;
  final String momOutfitColorHex;
  final bool hasTwinTub;
  final bool hasSmartWasher;
  final double dragDeltaX;
  final int? lastSparkleIndex;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 122,
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: CozyPalette.softBorder, width: 1.3),
          borderRadius: BorderRadius.circular(16),
        ),
        child: CustomPaint(
          painter: _ChoreStagePainter(
            choreType: choreType,
            laundryStage: laundryStage,
            progress: progress,
            ambientPhase: ambientPhase,
            completedSpots: completedSpots,
            totalSpots: totalSpots,
            actionSeed: actionSeed,
            momOutfitColorHex: momOutfitColorHex,
            hasTwinTub: hasTwinTub,
            hasSmartWasher: hasSmartWasher,
            dragDeltaX: dragDeltaX,
            lastSparkleIndex: lastSparkleIndex,
          ),
        ),
      ),
    );
  }
}

class _ChoreStagePainter extends CustomPainter {
  _ChoreStagePainter({
    required this.choreType,
    required this.laundryStage,
    required this.progress,
    required this.ambientPhase,
    required this.completedSpots,
    required this.totalSpots,
    required this.actionSeed,
    required this.momOutfitColorHex,
    required this.hasTwinTub,
    required this.hasSmartWasher,
    required this.dragDeltaX,
    required this.lastSparkleIndex,
  });

  final ChoreType choreType;
  final int laundryStage;
  final double progress;
  final double ambientPhase;
  final int completedSpots;
  final int totalSpots;
  final int actionSeed;
  final String momOutfitColorHex;
  final bool hasTwinTub;
  final bool hasSmartWasher;
  final double dragDeltaX;
  final int? lastSparkleIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final floorY = h * 0.74;
    final time = actionSeed * 1.1 + progress * 1.6 + ambientPhase * math.pi * 2;

    // Warm pastel room backdrop
    final bgTop = switch (choreType) {
      ChoreType.laundry => const Color(0xFFEBF4F8),
      ChoreType.waterPlants || ChoreType.harvestHerbs => const Color(0xFFEDF6EC),
      _ => const Color(0xFFFFF5E8),
    };
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, floorY),
      Paint()..color = bgTop,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, floorY, w, h - floorY),
      Paint()..color = CozyPalette.honeyWood.withValues(alpha: 0.42),
    );
    canvas.drawLine(
      Offset(0, floorY),
      Offset(w, floorY),
      Paint()
        ..color = CozyPalette.softBorder
        ..strokeWidth = 1.4,
    );

    // Chibi Mom pose per chore (harvestHerbs uses distinct snip pose, not watering!)
    final pose = switch (choreType) {
      ChoreType.laundry => CharacterPose.laundry,
      ChoreType.sweepFloor => CharacterPose.sweeping,
      ChoreType.waterPlants => CharacterPose.wateringPlants,
      ChoreType.harvestHerbs => CharacterPose.waving,
      _ => CharacterPose.idle,
    };

    final momX = w * 0.20 +
        (choreType == ChoreType.sweepFloor ? dragDeltaX * 0.45 : 0.0);
    CharacterPainter.paintMom(
      canvas,
      Offset(momX, floorY + 14),
      68,
      time,
      outfitColorHex: momOutfitColorHex,
      pose: pose,
    );

    // Right-side animated chore props
    switch (choreType) {
      case ChoreType.laundry:
        if (laundryStage == 0) {
          _paintLaundrySort(canvas, w, floorY);
        } else if (laundryStage == 1) {
          _paintLaundryWash(canvas, w, floorY, time);
        } else {
          _paintLaundrySampayan(canvas, w, h, floorY, time);
        }
      case ChoreType.waterPlants:
        _paintWateringPlants(canvas, w, floorY, time);
      case ChoreType.harvestHerbs:
        _paintHarvestHerbs(canvas, w, floorY, time);
      case ChoreType.sweepFloor:
      case ChoreType.tidyToys:
      case ChoreType.washDishes:
        _paintSparkleProps(canvas, w, floorY, time);
    }
  }

  void _paintLaundrySort(Canvas canvas, double w, double floorY) {
    final baskets = [
      (w * 0.56, const Color(0xFFFBF7F0)),
      (w * 0.78, const Color(0xFFF4C5C8)),
    ];
    for (var i = 0; i < baskets.length; i++) {
      final (bx, col) = baskets[i];
      final bob = (1 - progress) * math.sin(progress * math.pi * 2 + i) * 3.0;
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(bx, floorY - 12 + bob),
          width: 48,
          height: 32,
        ),
        const Radius.circular(10),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0xFFD6B08A));
      canvas.drawRRect(
        r,
        CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45),
      );
      if (completedSpots > i) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(bx, floorY - 26 + bob),
            width: 34,
            height: 14,
          ),
          Paint()..color = col,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(bx, floorY - 26 + bob),
            width: 34,
            height: 14,
          ),
          CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.35),
        );
      }
    }
  }

  void _paintLaundryWash(Canvas canvas, double w, double floorY, double time) {
    final center = Offset(w * 0.65, floorY - 26);

    if (hasSmartWasher) {
      // Smart front-load drum washer-dryer with glowing LED ring
      final cab = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center.translate(0, 4), width: 66, height: 68),
        const Radius.circular(12),
      );
      canvas.drawRRect(cab, Paint()..color = const Color(0xFFF7FAF9));
      canvas.drawRRect(
        cab,
        CozyPalette.outlinePaint(strokeWidth: 1.3, alpha: 0.45),
      );
      // Top digital touch strip
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center.translate(0, -23),
            width: 48,
            height: 8,
          ),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFF47575F),
      );
      canvas.drawCircle(
        center.translate(16, -23),
        2.3,
        Paint()..color = const Color(0xFF6BE3B0),
      );
      // Spinning chrome drum porthole
      canvas.drawCircle(
        center.translate(0, 4),
        21,
        Paint()..color = CozyPalette.skyBlue.withValues(alpha: 0.68),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy + 4);
      canvas.rotate(time * 2.4 + actionSeed * math.pi * 0.7);
      for (var i = 0; i < 3; i++) {
        final ang = i * (2 * math.pi / 3);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(math.cos(ang) * 9, math.sin(ang) * 9),
            width: 12,
            height: 7.5,
          ),
          Paint()..color = i == 0 ? Colors.white : CozyPalette.blush,
        );
      }
      canvas.restore();
      canvas.drawCircle(
        center.translate(0, 4),
        21,
        Paint()
          ..color = const Color(0xFF8AA8B8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5,
      );
    } else if (hasTwinTub) {
      // Classic Filipino Twin-Tub washer (wash tub + smaller spin tub)
      final cab = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center.translate(0, 8), width: 88, height: 56),
        const Radius.circular(10),
      );
      canvas.drawRRect(cab, Paint()..color = const Color(0xFFF3F8FA));
      canvas.drawRRect(
        cab,
        CozyPalette.outlinePaint(strokeWidth: 1.3, alpha: 0.45),
      );
      // Left wash tub window + swirling suds
      final washC = center.translate(-18, 6);
      canvas.drawOval(
        Rect.fromCenter(center: washC, width: 34, height: 22),
        Paint()..color = CozyPalette.skyBlue.withValues(alpha: 0.7),
      );
      canvas.save();
      canvas.translate(washC.dx, washC.dy);
      canvas.rotate(time * 2.2 + actionSeed);
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-6, 0), width: 10, height: 7),
        Paint()..color = Colors.white,
      );
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(6, 2), width: 9, height: 6),
        Paint()..color = CozyPalette.blush,
      );
      canvas.restore();
      // Right spin tub lid
      final spinC = center.translate(22, 6);
      canvas.drawOval(
        Rect.fromCenter(center: spinC, width: 26, height: 20),
        Paint()..color = const Color(0xFFD6E9F2),
      );
      canvas.drawOval(
        Rect.fromCenter(center: spinC, width: 26, height: 20),
        CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.4),
      );
      // Knobs strip
      for (var k = -1; k <= 1; k++) {
        canvas.drawCircle(
          center.translate(k * 16.0, -13),
          3.4,
          Paint()..color = k == 0 ? CozyPalette.sage : CozyPalette.warmAmber,
        );
      }
    } else {
      // Authentic Filipino Batya + Wooden Washboard!
      final basinRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(center.dx, floorY - 12),
          width: 84,
          height: 30,
        ),
        const Radius.circular(14),
      );
      canvas.drawRRect(basinRect, Paint()..color = const Color(0xFF9AC9DE));
      canvas.drawRRect(
        basinRect,
        CozyPalette.outlinePaint(strokeWidth: 1.3, alpha: 0.45),
      );
      // Soapy water surface
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, floorY - 26),
          width: 78,
          height: 15,
        ),
        Paint()..color = const Color(0xFFDDF3FA),
      );
      // Tilted washboard
      canvas.save();
      canvas.translate(center.dx + 10, floorY - 36);
      canvas.rotate(0.28);
      final board = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 32, height: 42),
        const Radius.circular(4),
      );
      canvas.drawRRect(board, Paint()..color = const Color(0xFFD9AE7E));
      canvas.drawRRect(
        board,
        CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.45),
      );
      for (var r = -12.0; r <= 12.0; r += 6.0) {
        canvas.drawLine(
          Offset(-11, r),
          Offset(11, r),
          Paint()
            ..color = const Color(0xFFB58657)
            ..strokeWidth = 2.0,
        );
      }
      canvas.restore();
      // Scrubbing shirt cloth following horizontal swipe!
      final scrubX = math.sin(time * 3.0) * 6.0 + dragDeltaX * 0.65;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx - 4 + scrubX, floorY - 32),
            width: 24,
            height: 16,
          ),
          const Radius.circular(6),
        ),
        Paint()..color = CozyPalette.blush,
      );
    }

    // Ambient floating soap bubbles!
    for (var i = 0; i < 6; i++) {
      final bt = (ambientPhase + i * 0.17) % 1.0;
      final bx =
          center.dx - 34 + i * 13.0 + math.sin(time * 1.6 + i) * 4.0;
      final by = floorY - 30 - bt * 48.0;
      final r = 3.2 + (i % 3) * 1.3;
      canvas.drawCircle(
        Offset(bx, by),
        r,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85 * (1 - bt * 0.45)),
      );
      canvas.drawCircle(
        Offset(bx, by),
        r,
        Paint()
          ..color = CozyPalette.skyBlue.withValues(alpha: 0.72 * (1 - bt * 0.4))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
  }

  void _paintLaundrySampayan(
    Canvas canvas,
    double w,
    double h,
    double floorY,
    double time,
  ) {
    final start = Offset(w * 0.40, 20);
    final end = Offset(w - 14, 18);
    final line = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo((start.dx + end.dx) / 2, 34, end.dx, end.dy);
    canvas.drawPath(
      line,
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final shirtColors = [
      CozyPalette.cardSurface,
      CozyPalette.blush,
      CozyPalette.skyBlue,
    ];
    for (var i = 0; i < 3; i++) {
      final sx = w * 0.50 + i * (w * 0.16);
      final sway = math.sin(time * 1.4 + i * 1.1) * 0.14;
      final folded = i < completedSpots;
      canvas.save();
      canvas.translate(sx, 26);
      canvas.rotate(sway);
      final shirt = RRect.fromRectAndRadius(
        Rect.fromLTWH(-13, 2, 26, folded ? 12 : 28),
        const Radius.circular(5),
      );
      canvas.drawRRect(
        shirt,
        Paint()..color = shirtColors[i].withValues(alpha: folded ? 0.45 : 0.96),
      );
      canvas.drawRRect(
        shirt,
        CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.35),
      );
      canvas.restore();

      canvas.drawRect(
        Rect.fromCenter(center: Offset(sx, 26), width: 4, height: 8),
        Paint()..color = CozyPalette.honeyWood,
      );
    }

    for (var i = 0; i < completedSpots.clamp(0, 3); i++) {
      final fy = floorY - 6 - i * 8.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(w * 0.68, fy), width: 44, height: 8),
          const Radius.circular(3),
        ),
        Paint()..color = shirtColors[i],
      );
    }
  }

  void _paintWateringPlants(
    Canvas canvas,
    double w,
    double floorY,
    double time,
  ) {
    // 4 lush terracotta pots including the 4th Kalamansi citrus pot!
    for (var i = 0; i < 4; i++) {
      final px = w * 0.44 + i * (w * 0.145);
      final hydrated = i < completedSpots || completedSpots >= totalSpots;
      final leafRipple =
          hydrated ? math.sin(time * 2.5 + i * 1.3) * 1.6 : 0.0;

      final pot = Path()
        ..moveTo(px - 12, floorY - 21)
        ..lineTo(px + 12, floorY - 21)
        ..lineTo(px + 8.5, floorY + 2)
        ..lineTo(px - 8.5, floorY + 2)
        ..close();
      canvas.drawPath(pot, Paint()..color = const Color(0xFFD68D6A));
      canvas.drawPath(
        pot,
        CozyPalette.outlinePaint(strokeWidth: 1.05, alpha: 0.4),
      );

      final leafCol = hydrated ? CozyPalette.leafGreen : CozyPalette.sage;
      for (var l = -1; l <= 1; l++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(
              px + l * 7.0 + leafRipple * 0.5,
              floorY - 30 - (l == 0 ? 5 : 0) + leafRipple * (l == 0 ? -0.5 : 0.4),
            ),
            width: 12.5,
            height: 10,
          ),
          Paint()..color = leafCol,
        );
      }

      // 4th pot = Kalamansi with tiny golden-green citrus fruits!
      if (i == 3) {
        canvas.drawCircle(
          Offset(px - 4, floorY - 29 + leafRipple * 0.4),
          2.6,
          Paint()..color = CozyPalette.goldStar,
        );
        canvas.drawCircle(
          Offset(px + 4, floorY - 33 + leafRipple * 0.3),
          2.4,
          Paint()..color = const Color(0xFFBBD66A),
        );
      }

      if (hydrated) {
        canvas.drawCircle(
          Offset(px + 3, floorY - 37 + leafRipple),
          2.0,
          Paint()..color = CozyPalette.skyBlue,
        );
        // Subtle water ripple ring on base of pot
        final ringP = (ambientPhase + i * 0.25) % 1.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(px, floorY - 21),
            width: 10 + ringP * 14,
            height: 3 + ringP * 3,
          ),
          Paint()
            ..color = CozyPalette.skyBlue.withValues(alpha: 0.55 * (1 - ringP))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3,
        );
      }
    }

    // Animated mint watering can pouring sparkling droplets
    final canPos = Offset(w * 0.56, floorY - 58);
    canvas.save();
    canvas.translate(canPos.dx, canPos.dy);
    canvas.rotate(-0.28 - (1 - progress) * 0.25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18, -10, 26, 18),
        const Radius.circular(6),
      ),
      Paint()..color = CozyPalette.mint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18, -10, 26, 18),
        const Radius.circular(6),
      ),
      CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.4),
    );
    canvas.drawLine(
      const Offset(8, -2),
      const Offset(22, -10),
      Paint()
        ..color = CozyPalette.sage
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    for (var i = 0; i < 6; i++) {
      final dt = (ambientPhase + progress * 0.6 + i * 0.14) % 1.0;
      final dx = canPos.dx + 18 + dt * 28.0 + (i % 2) * 8.0;
      final dy = canPos.dy - 2 + dt * dt * 40.0;
      canvas.drawCircle(
        Offset(dx, dy),
        2.4,
        Paint()
          ..color = CozyPalette.skyBlue.withValues(alpha: 0.9 * (1 - dt * 0.4)),
      );
    }
  }

  void _paintHarvestHerbs(
    Canvas canvas,
    double w,
    double floorY,
    double time,
  ) {
    // 4 lush herb planter sprigs with animated snipping shears!
    for (var i = 0; i < 4; i++) {
      final px = w * 0.44 + i * (w * 0.14);
      final snipped = i < completedSpots;
      final sway = math.sin(time * 1.8 + i) * 2.0;

      // Wooden planter box segment
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(px, floorY - 8),
            width: 26,
            height: 18,
          ),
          const Radius.circular(5),
        ),
        Paint()..color = const Color(0xFFBC8A60),
      );

      // Herb stem & leaf pairs
      if (!snipped) {
        canvas.drawLine(
          Offset(px, floorY - 17),
          Offset(px + sway, floorY - 40),
          Paint()
            ..color = const Color(0xFF4F8A5B)
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
        for (var l = 0; l < 2; l++) {
          final ly = floorY - 26 - l * 10;
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(px - 6 + sway * 0.6, ly),
              width: 11,
              height: 6,
            ),
            Paint()..color = CozyPalette.leafGreen,
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(px + 6 + sway * 0.6, ly - 3),
              width: 11,
              height: 6,
            ),
            Paint()..color = const Color(0xFF7CB87C),
          );
        }
      } else {
        // Freshly trimmed sprout + floating cut leaf sparkle
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(px, floorY - 21),
            width: 9,
            height: 5,
          ),
          Paint()..color = CozyPalette.sage,
        );
        _drawStar(
          canvas,
          Offset(px, floorY - 34 - math.sin(time + i).abs() * 5),
          6.0,
          CozyPalette.goldStar,
        );
      }
    }

    // Animated garden snipping shears above the active herb
    final snipX = w * 0.44 + (completedSpots.clamp(0, 3)) * (w * 0.14);
    final open = 0.22 + (1 - progress) * 0.35 + math.sin(time * 2.5).abs() * 0.15;
    canvas.save();
    canvas.translate(snipX + 6, floorY - 46);
    for (final sign in [-1.0, 1.0]) {
      canvas.save();
      canvas.rotate(sign * open);
      canvas.drawLine(
        Offset.zero,
        const Offset(-16, 0),
        Paint()
          ..color = const Color(0xFFDFE7EB)
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        const Offset(6, 0),
        4.2,
        Paint()
          ..color = CozyPalette.terracotta
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  void _paintSparkleProps(
    Canvas canvas,
    double w,
    double floorY,
    double time,
  ) {
    final isToys = choreType == ChoreType.tidyToys;
    final isDishes = choreType == ChoreType.washDishes;
    final basketCenter = Offset(w * 0.89, floorY - 12);

    // Woven rattan basket on right when tidying toys!
    if (isToys) {
      final basket = RRect.fromRectAndRadius(
        Rect.fromCenter(center: basketCenter, width: 34, height: 24),
        const Radius.circular(8),
      );
      canvas.drawRRect(basket, Paint()..color = const Color(0xFFD6AD82));
      canvas.drawRRect(
        basket,
        CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45),
      );
    }

    for (var i = 0; i < totalSpots; i++) {
      final px = isToys
          ? (w * 0.40 + i * (w * 0.115))
          : (w * 0.45 + i * (w * (0.44 / math.max(1, totalSpots))));
      final done = i < completedSpots;
      final isArcing = isToys && lastSparkleIndex == i && progress < 1.0;

      if (isArcing) {
        final t = Curves.easeInOut.transform(progress);
        final x = px + (basketCenter.dx - px) * t;
        final y = (floorY - 10) +
            (basketCenter.dy - 8 - (floorY - 10)) * t -
            math.sin(t * math.pi) * 42;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(t * math.pi * 1.6);
        _paintDistinctToy(canvas, Offset.zero, i);
        canvas.restore();
      } else if (done) {
        final py = floorY - 18 + math.sin(time * 2 + i) * 2.5;
        _drawStar(canvas, Offset(px, py), 8.0, CozyPalette.goldStar);
      } else if (isToys) {
        _paintDistinctToy(canvas, Offset(px, floorY - 10), i);
      } else if (isDishes) {
        _paintDistinctDish(canvas, Offset(px, floorY - 10), i, time);
      } else {
        // Distinct dust / crumb / leaf / lint specks for sweepFloor
        final bob = math.sin(time * 1.6 + i) * 1.2;
        final sweepShift = dragDeltaX * 0.25;
        final c = Offset(px + sweepShift, floorY - 8 + bob);
        switch (i % 4) {
          case 0: // Dust bunny puff
            canvas.drawCircle(c, 8.5, Paint()..color = const Color(0xFFD5CFC7));
            canvas.drawCircle(
              c.translate(5, -3),
              5.5,
              Paint()..color = const Color(0xFFE4DDD4),
            );
          case 1: // Crumb
            canvas.drawOval(
              Rect.fromCenter(center: c, width: 14, height: 10),
              Paint()..color = const Color(0xFFD8A66D),
            );
          case 2: // Dry leaf
            canvas.drawOval(
              Rect.fromCenter(center: c, width: 18, height: 8),
              Paint()..color = const Color(0xFFA7B86D),
            );
          default: // Yarn lint
            canvas.drawCircle(c, 6.5, Paint()..color = CozyPalette.blush);
            canvas.drawCircle(
              c.translate(4, 2),
              4.0,
              Paint()..color = CozyPalette.skyBlue,
            );
        }
      }
    }
  }

  void _paintDistinctToy(Canvas canvas, Offset c, int idx) {
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.42);
    switch (idx % 4) {
      case 0: // Wooden ABC Block
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 20, height: 20),
          const Radius.circular(4),
        );
        canvas.drawRRect(r, Paint()..color = CozyPalette.blush);
        canvas.drawRRect(r, outline);
        final tp = TextPainter(
          text: const TextSpan(
            text: 'A',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: CozyPalette.cocoaInk,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2));
      case 1: // Baby Rattle (handle + pastel ring)
        canvas.drawLine(
          c.translate(0, 1),
          c.translate(0, 10),
          Paint()
            ..color = CozyPalette.honeyWood
            ..strokeWidth = 4.0
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawCircle(
          c.translate(0, -4),
          8.0,
          Paint()..color = CozyPalette.goldStar,
        );
        canvas.drawCircle(c.translate(0, -4), 8.0, outline);
        canvas.drawCircle(
          c.translate(0, -4),
          3.2,
          Paint()..color = CozyPalette.cream,
        );
      case 2: // Plushie Bear (head + ears)
        canvas.drawCircle(
          c.translate(-6, -8),
          4.0,
          Paint()..color = const Color(0xFFD5A982),
        );
        canvas.drawCircle(
          c.translate(6, -8),
          4.0,
          Paint()..color = const Color(0xFFD5A982),
        );
        canvas.drawCircle(
          c.translate(0, 1),
          9.0,
          Paint()..color = const Color(0xFFE0B892),
        );
        canvas.drawCircle(c.translate(0, 1), 9.0, outline);
        canvas.drawCircle(
          c.translate(-3, 0),
          1.2,
          Paint()..color = CozyPalette.cocoaInk,
        );
        canvas.drawCircle(
          c.translate(3, 0),
          1.2,
          Paint()..color = CozyPalette.cocoaInk,
        );
      default: // Storybook
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 18, height: 22),
          const Radius.circular(3),
        );
        canvas.drawRRect(r, Paint()..color = CozyPalette.skyBlue);
        canvas.drawRRect(r, outline);
        canvas.drawLine(
          c.translate(-5, -9),
          c.translate(-5, 9),
          Paint()
            ..color = CozyPalette.cardSurface
            ..strokeWidth = 2.0,
        );
    }
  }

  void _paintDistinctDish(Canvas canvas, Offset c, int idx, double time) {
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.42);
    switch (idx % 4) {
      case 0: // Kape mug
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: 16, height: 18),
          const Radius.circular(4),
        );
        canvas.drawRRect(r, Paint()..color = CozyPalette.peach);
        canvas.drawRRect(r, outline);
      case 1: // Bowl
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, -2), width: 24, height: 18),
          0,
          math.pi,
          true,
          Paint()..color = CozyPalette.mint,
        );
        canvas.drawArc(
          Rect.fromCenter(center: c.translate(0, -2), width: 24, height: 18),
          0,
          math.pi,
          true,
          outline,
        );
      case 2: // Spoon
        canvas.drawLine(
          c.translate(-6, 6),
          c.translate(6, -6),
          Paint()
            ..color = const Color(0xFFBFCBD1)
            ..strokeWidth = 3.0
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawOval(
          Rect.fromCenter(center: c.translate(7, -7), width: 7, height: 10),
          Paint()..color = const Color(0xFFD9E3E8),
        );
      default: // Plate
        canvas.drawCircle(c, 11, Paint()..color = CozyPalette.cardSurface);
        canvas.drawCircle(c, 11, outline);
        canvas.drawCircle(
          c,
          6.5,
          Paint()
            ..color = CozyPalette.skyBlue.withValues(alpha: 0.5)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4,
        );
    }
    // Tiny floating soap bubble on unwashed dish
    final bt = (ambientPhase + idx * 0.25) % 1.0;
    canvas.drawCircle(
      Offset(c.dx + math.sin(time + idx) * 4, c.dy - 10 - bt * 14),
      2.6,
      Paint()..color = Colors.white.withValues(alpha: 0.8 * (1 - bt)),
    );
  }

  void _drawStar(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy - r * 0.18, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy + r * 0.18, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy + r * 0.18, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy - r * 0.18, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ChoreStagePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.ambientPhase != ambientPhase ||
      oldDelegate.laundryStage != laundryStage ||
      oldDelegate.completedSpots != completedSpots ||
      oldDelegate.totalSpots != totalSpots ||
      oldDelegate.choreType != choreType ||
      oldDelegate.actionSeed != actionSeed ||
      oldDelegate.momOutfitColorHex != momOutfitColorHex ||
      oldDelegate.hasTwinTub != hasTwinTub ||
      oldDelegate.hasSmartWasher != hasSmartWasher ||
      oldDelegate.dragDeltaX != dragDeltaX ||
      oldDelegate.lastSparkleIndex != lastSparkleIndex;
}
