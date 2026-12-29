import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';

/// Interactive household chores list with Labahan 3-stage laundry & tap-to-sparkle mini-games.
class ChoresSheet extends StatefulWidget {
  const ChoresSheet({
    super.key,
    required this.controller,
    required this.audio,
    this.initialChore,
  });

  final GameController controller;
  final CozyAudioService audio;
  final ActiveChore? initialChore;

  @override
  State<ChoresSheet> createState() => _ChoresSheetState();
}

class _ChoresSheetState extends State<ChoresSheet>
    with SingleTickerProviderStateMixin {
  ActiveChore? _activeChore;
  String? _completedSummary;

  // Tap-to-sparkle state (tidy, sweep, dishes, harvest, waterPlants)
  final Set<int> _sparkledSpots = {};

  // Laundry 3-stage state
  int _laundryStage = 0; // 0: sort, 1: wash spin, 2: fold
  final Set<int> _sortedItems = {};
  int _washTaps = 0;
  final Set<int> _foldedItems = {};

  // Finite burst animation controller keeps Chore List pumpAndSettle-safe while
  // animating watering pours, washer drum spins, clothesline sway, and sweeps.
  late final AnimationController _actionAnim;
  int _actionSeed = 0;

  @override
  void initState() {
    super.initState();
    _actionAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
      value: 1.0,
    );
    final initial = widget.initialChore;
    if (initial != null && !initial.isCompleted) {
      _activeChore = initial;
    }
  }

  @override
  void dispose() {
    _actionAnim.dispose();
    super.dispose();
  }

  void _triggerActionAnim() {
    _actionSeed++;
    _actionAnim.forward(from: 0.0);
  }

  void _openChoreGame(ActiveChore chore) {
    if (chore.isCompleted) return;
    widget.audio.playTap();
    setState(() {
      _activeChore = chore;
      _completedSummary = null;
      _sparkledSpots.clear();
      _laundryStage = 0;
      _sortedItems.clear();
      _washTaps = 0;
      _foldedItems.clear();
    });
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
    }
  }

  void _backToList() {
    widget.audio.playTap();
    setState(() {
      _activeChore = null;
      _completedSummary = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final active = _activeChore;

        return Material(
          color: CozyPalette.cream,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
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
                          visualDensity: VisualDensity.compact,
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
      perkLabels.add('Dishwasher: -${(dishDiscount * 100).round()}% energy');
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
                  CozyPrimaryButton(
                    label: 'Run Robo-Walis Now',
                    icon: Icons.smart_toy_rounded,
                    compact: true,
                    backgroundColor: CozyPalette.sage,
                    onPressed: () {
                      final cleaned = widget.controller.triggerRoboWalisPass();
                      if (cleaned > 0) {
                        widget.audio.playSuccess();
                      } else {
                        widget.audio.playTap();
                      }
                    },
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
                    CozyPrimaryButton(
                      label: 'Start',
                      compact: true,
                      onPressed: () => _openChoreGame(chore),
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
    final discount =
        AppliancesCatalog.bestChoreDiscount(ChoreType.laundry, owned);
    final washerLabel = owned.contains('smart_washer_dryer')
        ? 'Smart Washer-Dryer (-70%)'
        : (owned.contains('twin_tub_washer')
            ? 'Twin-Tub Washer (-40%)'
            : 'Hand Wash Basin');
    final spinTarget = discount >= 0.65 ? 1 : (discount >= 0.35 ? 2 : 3);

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
            AnimatedBuilder(
              animation: _actionAnim,
              builder: (context, _) => _ChoreVisualStage(
                choreType: ChoreType.laundry,
                laundryStage: _laundryStage,
                progress: _actionAnim.value,
                completedSpots: _laundryStage == 0
                    ? _sortedItems.length
                    : (_laundryStage == 1 ? _washTaps : _foldedItems.length),
                totalSpots: _laundryStage == 1 ? spinTarget : 3,
                actionSeed: _actionSeed,
                momOutfitColorHex: state.momStats.outfitColorHex,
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
                      avatar: Text(_sortedItems.contains(entry.$1) ? '✓' : entry.$3),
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
                'Tap Spin! ($_washTaps/$spinTarget)',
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
                onPressed: () {
                  widget.audio.playSimmer();
                  setState(() {
                    _washTaps++;
                    if (_washTaps >= spinTarget) {
                      _laundryStage = 2;
                    }
                  });
                  _triggerActionAnim();
                },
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
                      label: _foldedItems.contains(i) ? 'Folded ✓' : 'Fold #${i + 1}',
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
    final labels = switch (chore.type) {
      ChoreType.sweepFloor => ['Dust Bunny', 'Crumb', 'Leaf', 'Lint'],
      ChoreType.tidyToys => ['Block', 'Rattle', 'Plushie', 'Book'],
      ChoreType.washDishes => ['Kape Mug', 'Bowl', 'Spoon', 'Plate'],
      ChoreType.harvestHerbs => ['Malunggay', 'Kangkong', 'Herb Sprig', 'Leaf'],
      ChoreType.waterPlants => ['Malunggay', 'Monstera', 'Herb Pot', 'Kalamansi'],
      ChoreType.laundry => ['Shirt', 'Towel', 'Blanket', 'Sock'],
    };
    final isWatering = chore.type == ChoreType.waterPlants;

    return SingleChildScrollView(
      key: ValueKey('sparkle_${chore.id}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: CozyCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Text(
              isWatering
                  ? 'Tap every potted plant to water it!'
                  : 'Tap every spot to make it sparkle!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: CozyPalette.cocoaInk,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isWatering
                  ? '${_sparkledSpots.length}/4 watered'
                  : '${_sparkledSpots.length}/4 sparkling',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: CozyPalette.sage,
              ),
            ),
            const SizedBox(height: 10),
            AnimatedBuilder(
              animation: _actionAnim,
              builder: (context, _) => _ChoreVisualStage(
                choreType: chore.type,
                laundryStage: 0,
                progress: _actionAnim.value,
                completedSpots: _sparkledSpots.length,
                totalSpots: 4,
                actionSeed: _actionSeed,
                momOutfitColorHex: state.momStats.outfitColorHex,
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
                for (var i = 0; i < 4; i++)
                  () {
                    final done = _sparkledSpots.contains(i);
                    return CozyCard(
                      padding: const EdgeInsets.all(10),
                      color: done
                          ? CozyPalette.mint.withValues(alpha: 0.45)
                          : (isWatering
                              ? CozyPalette.skyBlue.withValues(alpha: 0.25)
                              : CozyPalette.peach.withValues(alpha: 0.35)),
                      borderColor:
                          done ? CozyPalette.sage : CozyPalette.honeyWood,
                      elevated: false,
                      onTap: done
                          ? null
                          : () {
                              widget.audio.playTap();
                              setState(() {
                                _sparkledSpots.add(i);
                              });
                              _triggerActionAnim();
                              if (_sparkledSpots.length >= 4) {
                                _finishChore(chore);
                              }
                            },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            done
                                ? (isWatering ? '🌿' : '✨')
                                : (isWatering ? '🪴' : emojiForChore(chore.type)),
                            style: const TextStyle(fontSize: 26),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            done
                                ? (isWatering ? 'Fresh!' : 'Clean!')
                                : labels[i],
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
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onOpenCooking;

  @override
  State<ToddlerCareSheet> createState() => _ToddlerCareSheetState();
}

enum _ToddlerSubView { overview, feedDish, playBlocks }

class _ToddlerCareSheetState extends State<ToddlerCareSheet> {
  _ToddlerSubView _subView = _ToddlerSubView.overview;
  int _blocksStacked = 0;
  String? _toastNote;

  void _showNote(String note) {
    setState(() => _toastNote = note);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final t = state.toddler;

        return Material(
          color: CozyPalette.cream,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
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
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            widget.audio.playTap();
                            setState(() => _subView = _ToddlerSubView.overview);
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
                            ? CozyPalette.lavenderNight.withValues(alpha: 0.25)
                            : CozyPalette.blush.withValues(alpha: 0.35),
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
                          style: TextStyle(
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
          childAspectRatio: 2.1,
          children: [
            _ActionTile(
              icon: Icons.soup_kitchen_rounded,
              label: 'Feed Dish',
              subtitle: '${state.cookedDishes.length} in fridge',
              color: CozyPalette.peach.withValues(alpha: 0.45),
              onTap: () {
                widget.audio.playTap();
                setState(() => _subView = _ToddlerSubView.feedDish);
              },
            ),
            _ActionTile(
              icon: Icons.extension_rounded,
              label: 'Play Blocks',
              subtitle: '+22 Joy',
              color: CozyPalette.goldStar.withValues(alpha: 0.38),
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
              onTap: () {
                widget.controller.batheToddler();
                widget.audio.playSuccess();
                _showNote('Squeaky clean! Fresh baby powder hugs 🫧');
              },
            ),
            _ActionTile(
              icon: Icons.bedtime_rounded,
              label: 'Lullaby Nap',
              subtitle: '+12 Mom⚡',
              color: CozyPalette.lavenderNight.withValues(alpha: 0.3),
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
                  Text(unlocked ? m.emoji : '🔒',
                      style: const TextStyle(fontSize: 20)),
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
                  onPressed: () {
                    widget.audio.playTap();
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                    widget.onOpenCooking?.call();
                  },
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
              const Text('🥣', style: TextStyle(fontSize: 28)),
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
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CozyCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      color: color,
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
                  style: TextStyle(
                    fontSize: 10.5,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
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
    required this.completedSpots,
    required this.totalSpots,
    required this.actionSeed,
    required this.momOutfitColorHex,
  });

  final ChoreType choreType;
  final int laundryStage;
  final double progress;
  final int completedSpots;
  final int totalSpots;
  final int actionSeed;
  final String momOutfitColorHex;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 118,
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
            completedSpots: completedSpots,
            totalSpots: totalSpots,
            actionSeed: actionSeed,
            momOutfitColorHex: momOutfitColorHex,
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
    required this.completedSpots,
    required this.totalSpots,
    required this.actionSeed,
    required this.momOutfitColorHex,
  });

  final ChoreType choreType;
  final int laundryStage;
  final double progress;
  final int completedSpots;
  final int totalSpots;
  final int actionSeed;
  final String momOutfitColorHex;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final floorY = h * 0.74;
    final time = actionSeed * 1.3 + progress * 2.4;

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

    // Chibi Mom pose per chore
    final pose = switch (choreType) {
      ChoreType.laundry => CharacterPose.laundry,
      ChoreType.sweepFloor => CharacterPose.sweeping,
      ChoreType.waterPlants => CharacterPose.wateringPlants,
      ChoreType.harvestHerbs => CharacterPose.wateringPlants,
      _ => CharacterPose.idle,
    };

    CharacterPainter.paintMom(
      canvas,
      Offset(w * 0.22, floorY + 14),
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
      case ChoreType.harvestHerbs:
        _paintWateringPlants(canvas, w, floorY, time);
      case ChoreType.sweepFloor:
      case ChoreType.tidyToys:
      case ChoreType.washDishes:
        _paintSparkleProps(canvas, w, floorY, time);
    }
  }

  void _paintLaundrySort(Canvas canvas, double w, double floorY) {
    final baskets = [
      (w * 0.56, const Color(0xFFFBF7F0), 'Whites'),
      (w * 0.78, const Color(0xFFF4C5C8), 'Colors'),
    ];
    for (var i = 0; i < baskets.length; i++) {
      final (bx, col, _) = baskets[i];
      final bob = (1 - progress) * math.sin(progress * math.pi * 2 + i) * 3.0;
      final r = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(bx, floorY - 12 + bob), width: 48, height: 32),
        const Radius.circular(10),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0xFFD6B08A));
      canvas.drawRRect(r, CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45));
      if (completedSpots > i) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(bx, floorY - 26 + bob), width: 34, height: 14),
          Paint()..color = col,
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(bx, floorY - 26 + bob), width: 34, height: 14),
          CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.35),
        );
      }
    }
  }

  void _paintLaundryWash(Canvas canvas, double w, double floorY, double time) {
    final drumCenter = Offset(w * 0.65, floorY - 28);
    // Pastel washer cabinet
    final cab = RRect.fromRectAndRadius(
      Rect.fromCenter(center: drumCenter.translate(0, 6), width: 66, height: 68),
      const Radius.circular(12),
    );
    canvas.drawRRect(cab, Paint()..color = CozyPalette.cardSurface);
    canvas.drawRRect(cab, CozyPalette.outlinePaint(strokeWidth: 1.3, alpha: 0.45));

    // Spinning soapy drum window
    canvas.drawCircle(drumCenter, 22, Paint()..color = CozyPalette.skyBlue.withValues(alpha: 0.65));
    canvas.save();
    canvas.translate(drumCenter.dx, drumCenter.dy);
    canvas.rotate(time * 3.5 + (actionSeed * math.pi * 0.8));
    for (var i = 0; i < 3; i++) {
      final ang = i * (2 * math.pi / 3);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(math.cos(ang) * 9, math.sin(ang) * 9),
          width: 12,
          height: 8,
        ),
        Paint()..color = i == 0 ? Colors.white : CozyPalette.blush,
      );
    }
    canvas.restore();
    canvas.drawCircle(
      drumCenter,
      22,
      Paint()
        ..color = CozyPalette.dustyBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2,
    );

    // Floating soap bubbles
    for (var i = 0; i < 5; i++) {
      final bt = (progress * 0.9 + i * 0.22) % 1.0;
      final bx = drumCenter.dx - 28 + i * 14.0;
      final by = drumCenter.dy - 14 - bt * 26.0;
      canvas.drawCircle(
        Offset(bx, by),
        3.5 + (i % 2) * 1.5,
        Paint()..color = Colors.white.withValues(alpha: 0.85 * (1 - bt * 0.5)),
      );
      canvas.drawCircle(
        Offset(bx, by),
        3.5 + (i % 2) * 1.5,
        Paint()
          ..color = CozyPalette.skyBlue.withValues(alpha: 0.7)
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
    // Swaying sampayan clothesline across upper right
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
      final sway = math.sin(time * 2.8 + i * 1.1) * 0.12 * (1.15 - progress * 0.4);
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
      canvas.drawRRect(shirt, CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.35));
      canvas.restore();

      // Clothespin
      canvas.drawRect(
        Rect.fromCenter(center: Offset(sx, 26), width: 4, height: 8),
        Paint()..color = CozyPalette.honeyWood,
      );
    }

    // Neatly folded pastel stack on bench/floor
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

  void _paintWateringPlants(Canvas canvas, double w, double floorY, double time) {
    // Lush potted malunggay & herbs on right
    for (var i = 0; i < 3; i++) {
      final px = w * 0.49 + i * (w * 0.16);
      final hydrated = i < completedSpots || completedSpots >= 4;
      // Terracotta pot
      final pot = Path()
        ..moveTo(px - 14, floorY - 22)
        ..lineTo(px + 14, floorY - 22)
        ..lineTo(px + 10, floorY + 2)
        ..lineTo(px - 10, floorY + 2)
        ..close();
      canvas.drawPath(pot, Paint()..color = const Color(0xFFD68D6A));
      canvas.drawPath(pot, CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.4));

      // Leaf clusters
      final leafCol = hydrated ? CozyPalette.leafGreen : CozyPalette.sage;
      for (var l = -1; l <= 1; l++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(px + l * 8.0, floorY - 32 - (l == 0 ? 5 : 0)),
            width: 14,
            height: 11,
          ),
          Paint()..color = leafCol,
        );
      }
      if (hydrated) {
        canvas.drawCircle(
          Offset(px + 4, floorY - 37),
          2.2,
          Paint()..color = CozyPalette.skyBlue,
        );
      }
    }

    // Animated mint watering can pouring sparkling droplets on each tap
    final canPos = Offset(w * 0.56, floorY - 56);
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

    // Arcing blue water droplets
    for (var i = 0; i < 6; i++) {
      final dt = (progress + i * 0.14) % 1.0;
      final dx = canPos.dx + 18 + dt * 26.0 + (i % 2) * 8.0;
      final dy = canPos.dy - 2 + dt * dt * 38.0;
      canvas.drawCircle(
        Offset(dx, dy),
        2.5,
        Paint()..color = CozyPalette.skyBlue.withValues(alpha: 0.9 * (1 - dt * 0.4)),
      );
    }
  }

  void _paintSparkleProps(Canvas canvas, double w, double floorY, double time) {
    final propColor = switch (choreType) {
      ChoreType.tidyToys => CozyPalette.blush,
      ChoreType.washDishes => CozyPalette.skyBlue,
      _ => CozyPalette.warmAmber,
    };

    for (var i = 0; i < 4; i++) {
      final px = w * 0.46 + i * (w * 0.125);
      final done = i < completedSpots;
      final py = floorY - 12 - (done ? 12 : 0) + math.sin(time * 2 + i) * 2.5;
      if (done) {
        _drawStar(canvas, Offset(px, py), 8.0, CozyPalette.goldStar);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(px, floorY - 8), width: 20, height: 16),
            const Radius.circular(6),
          ),
          Paint()..color = propColor.withValues(alpha: 0.8),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(px, floorY - 8), width: 20, height: 16),
            const Radius.circular(6),
          ),
          CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.35),
        );
      }
    }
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
      oldDelegate.laundryStage != laundryStage ||
      oldDelegate.completedSpots != completedSpots ||
      oldDelegate.choreType != choreType ||
      oldDelegate.actionSeed != actionSeed;
}
