import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';

/// Controller for the gentle desktop Cozy Focus / Work-Break countdown timer.
class CozyFocusTimerController extends ChangeNotifier {
  CozyFocusTimerController({int initialMinutes = 25})
      : _selectedMinutes = initialMinutes.clamp(1, 180),
        _remainingSeconds = initialMinutes.clamp(1, 180) * 60;

  static const List<int> presets = [15, 25, 45];

  int _selectedMinutes;
  int _remainingSeconds;
  bool _isRunning = false;

  int get selectedMinutes => _selectedMinutes;
  int get totalSeconds => _selectedMinutes * 60;
  int get remainingSeconds => _remainingSeconds;
  bool get isRunning => _isRunning;
  bool get isFinished => _remainingSeconds <= 0;

  double get progress {
    if (totalSeconds <= 0) return 1.0;
    return ((totalSeconds - _remainingSeconds) / totalSeconds).clamp(0.0, 1.0);
  }

  String get formattedTime {
    final safe = _remainingSeconds.clamp(0, 99 * 60 + 59);
    final mins = safe ~/ 60;
    final secs = safe % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  void selectPreset(int minutes) {
    final safe = minutes.clamp(1, 180);
    _selectedMinutes = safe;
    _remainingSeconds = safe * 60;
    _isRunning = false;
    notifyListeners();
  }

  void toggleRunning() {
    if (_isRunning) {
      _isRunning = false;
    } else {
      if (_remainingSeconds <= 0) {
        _remainingSeconds = totalSeconds;
      }
      _isRunning = true;
    }
    notifyListeners();
  }

  void reset() {
    _isRunning = false;
    _remainingSeconds = totalSeconds;
    notifyListeners();
  }

  void tickOneSecond({VoidCallback? onFinished}) {
    if (!_isRunning || _remainingSeconds <= 0) return;
    _remainingSeconds -= 1;
    if (_remainingSeconds <= 0) {
      _remainingSeconds = 0;
      _isRunning = false;
      notifyListeners();
      onFinished?.call();
      return;
    }
    notifyListeners();
  }

  void completeNow({VoidCallback? onFinished}) {
    _isRunning = false;
    _remainingSeconds = 0;
    notifyListeners();
    onFinished?.call();
  }
}

/// Right-pane companion panel shown on MacBook / wide desktop viewports.
class CozyDeskCompanionPanel extends StatelessWidget {
  const CozyDeskCompanionPanel({
    super.key,
    required this.controller,
    required this.audio,
    required this.focusTimer,
    required this.onEnterZenMode,
    required this.onCompleteFocus,
    required this.onOpenToddler,
    required this.onWaterPlants,
    required this.onOpenPalengke,
    required this.onOpenAppliances,
    this.onAdvancePeriod,
    this.onOpenFridgeRestock,
  });

  final GameController controller;
  final CozyAudioService audio;
  final CozyFocusTimerController focusTimer;
  final VoidCallback onEnterZenMode;
  final VoidCallback onCompleteFocus;
  final VoidCallback onOpenToddler;
  final VoidCallback onWaterPlants;
  final VoidCallback onOpenPalengke;
  final VoidCallback onOpenAppliances;
  final VoidCallback? onAdvancePeriod;
  final VoidCallback? onOpenFridgeRestock;

  String _momActivityLabel(GameState state) {
    final name = state.momStats.name;
    final toddler = state.toddler.name;
    return switch (controller.momActivity) {
      MomActivity.idle => '$name is relaxing at home',
      MomActivity.walking => '$name is strolling around',
      MomActivity.sittingCouchPhone => '$name is browsing her phone',
      MomActivity.sittingDeskBudget => controller.hasLaptop
          ? '$name is budgeting on her laptop'
          : '$name is writing in her notebook',
      MomActivity.cookingAtStove => '$name is cooking something warm',
      MomActivity.wateringPlants => '$name is watering the plants',
      MomActivity.doingLaundry => '$name is doing the laundry',
      MomActivity.sweepingFloor => '$name is sweeping the floor',
      MomActivity.tidyingToys => '$name is tidying $toddler\'s toys',
      MomActivity.washingDishes => '$name is washing dishes',
      MomActivity.playingWithToddler => '$name is playing with $toddler',
      MomActivity.leavingHouse => '$name stepped outside',
    };
  }

  String _husbandStatusLabel(GameState state) {
    final name = state.phone.husbandName;
    return switch (controller.husbandActivity) {
      HusbandActivity.atWork => '$name: At work · home 5:00 PM',
      HusbandActivity.leavingForWork => '$name: Heading to work',
      HusbandActivity.returningHome => '$name: On his way home!',
      HusbandActivity.morningHome ||
      HusbandActivity.eveningHome =>
        '$name: Home with family 🏡',
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusTimer]),
      builder: (context, _) {
        final state = controller.state;
        final isCheckIn = controller.isCozyCheckInMode;

        return Material(
          color: CozyPalette.cream,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pinned companion header
              Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                decoration: const BoxDecoration(
                  color: CozyPalette.cardSurface,
                  border: Border(
                    bottom: BorderSide(color: CozyPalette.softBorder, width: 1.2),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Tahanan Desk Companion',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CozyPrimaryButton(
                          label: 'Zen View',
                          icon: Icons.headphones_rounded,
                          compact: true,
                          backgroundColor: CozyPalette.lavenderNight,
                          onPressed: onEnterZenMode,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CozyPillBadge(
                          label: isCheckIn ? 'Cozy Check-In' : 'Playable Days',
                          icon: isCheckIn
                              ? Icons.schedule_rounded
                              : Icons.wb_sunny_rounded,
                          backgroundColor: isCheckIn
                              ? CozyPalette.sageLight
                              : CozyPalette.butterYellow,
                          borderColor: isCheckIn
                              ? CozyPalette.sage
                              : CozyPalette.warmAmber,
                          fontSize: 11,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          onTap: () {
                            audio.playTap();
                            controller.setPacingMode(
                              isCheckIn
                                  ? GamePacingMode.playableDays
                                  : GamePacingMode.cozyCheckIn,
                            );
                          },
                        ),
                        Text(
                          isCheckIn
                              ? 'Tap to switch pace'
                              : 'Tap for real-clock pace',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: CozyPalette.slateText.withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Scrollable companion cards
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFocusTimerCard(),
                      const SizedBox(height: 12),
                      _buildFamilyCard(state),
                      const SizedBox(height: 12),
                      _buildQuestsCard(state),
                      const SizedBox(height: 12),
                      _buildQuickShortcuts(
                        isCheckIn,
                        controller.unpackedGroceryCount,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFocusTimerCard() {
    return CozyCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      borderColor: CozyPalette.honeyWood.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.coffee_rounded,
                size: 16,
                color: CozyPalette.terracotta,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Cozy Focus Timer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  for (final preset in CozyFocusTimerController.presets)
                    CozyPillBadge(
                      label: '${preset}m',
                      backgroundColor: focusTimer.selectedMinutes == preset
                          ? CozyPalette.terracotta
                          : CozyPalette.cream,
                      foregroundColor: focusTimer.selectedMinutes == preset
                          ? CozyPalette.cardSurface
                          : CozyPalette.cocoaInk,
                      borderColor: focusTimer.selectedMinutes == preset
                          ? CozyPalette.terracotta
                          : CozyPalette.softBorder,
                      fontSize: 10.5,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      onTap: () {
                        audio.playTap();
                        focusTimer.selectPreset(preset);
                      },
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 62,
                height: 62,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 62,
                      height: 62,
                      child: CircularProgressIndicator(
                        value: focusTimer.progress,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        backgroundColor:
                            CozyPalette.softBorder.withValues(alpha: 0.7),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          focusTimer.isRunning
                              ? CozyPalette.terracotta
                              : CozyPalette.sage,
                        ),
                      ),
                    ),
                    const Text('☕', style: TextStyle(fontSize: 22)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      focusTimer.formattedTime,
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        height: 1.05,
                        color: CozyPalette.cocoaInk,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      focusTimer.isRunning
                          ? 'Work gently — Tahanan keeps you company.'
                          : (focusTimer.isFinished
                              ? 'Session done! Claim your cozy break.'
                              : '${focusTimer.selectedMinutes}-min work & kape break'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: CozyPalette.slateText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              CozyPrimaryButton(
                label: focusTimer.isRunning ? 'Pause' : 'Start',
                icon: focusTimer.isRunning
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                compact: true,
                backgroundColor: focusTimer.isRunning
                    ? CozyPalette.honeyWood
                    : CozyPalette.sage,
                onPressed: () {
                  audio.playTap();
                  focusTimer.toggleRunning();
                },
              ),
              OutlinedButton.icon(
                onPressed: () {
                  audio.playTap();
                  focusTimer.reset();
                },
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text(
                  'Reset',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CozyPalette.cocoaInk,
                  side: const BorderSide(color: CozyPalette.softBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              CozyPrimaryButton(
                label: 'Finish & Claim ☕',
                compact: true,
                backgroundColor: CozyPalette.terracotta,
                onPressed: onCompleteFocus,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFamilyCard(GameState state) {
    final toddler = state.toddler;
    return CozyCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Family At-a-Glance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CozyPillBadge(
                label: 'Focus: ${state.focusSessionsCompleted}',
                icon: Icons.emoji_events_rounded,
                backgroundColor: CozyPalette.butterYellow,
                borderColor: CozyPalette.warmAmber,
                fontSize: 10.5,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Maya activity row
          Row(
            children: [
              const Text('👩', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _momActivityLabel(state),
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
          const SizedBox(height: 8),
          // Milo bars (tappable -> toddler care)
          Material(
            color: CozyPalette.cream,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onOpenToddler,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: CozyPalette.blush.withValues(alpha: 0.85),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          toddler.isNapping ? '😴' : '👶',
                          style: const TextStyle(fontSize: 14),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            toddler.isNapping
                                ? '${toddler.name} (napping)'
                                : toddler.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: CozyPalette.slateText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: CozyProgressBar(
                            value: toddler.tummy / 100.0,
                            label: 'Tummy',
                            trailingText: '${toddler.tummy.round()}%',
                            color: CozyPalette.warmAmber,
                            height: 7,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CozyProgressBar(
                            value: toddler.joy / 100.0,
                            label: 'Joy',
                            trailingText: '${toddler.joy.round()}%',
                            color: CozyPalette.roseHeart,
                            height: 7,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Paolo 8-5 status
          Row(
            children: [
              const Text('👨', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _husbandStatusLabel(state),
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
        ],
      ),
    );
  }

  Widget _buildQuestsCard(GameState state) {
    final quests = state.quests.take(3).toList();
    return CozyCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daily Quests',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              Text(
                'Day ${state.day}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: CozyPalette.slateText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < quests.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            () {
              final q = quests[i];
              return Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: CozyPalette.cream,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: q.isClaimed
                        ? CozyPalette.sage.withValues(alpha: 0.5)
                        : (q.isCompleted
                            ? CozyPalette.warmAmber
                            : CozyPalette.softBorder),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            q.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '+${formatPeso(q.rewardCash)}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.terracotta,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: CozyProgressBar(
                            value: q.progress,
                            color: q.isCompleted
                                ? CozyPalette.goldStar
                                : CozyPalette.sage,
                            height: 7,
                            trailingText: '${q.currentCount}/${q.targetCount}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (q.isClaimed)
                          const CozyPillBadge(
                            label: 'Done',
                            icon: Icons.check_rounded,
                            backgroundColor: CozyPalette.sageLight,
                            fontSize: 10,
                            padding: EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                          )
                        else if (q.isCompleted)
                          CozyPrimaryButton(
                            label: 'Claim',
                            compact: true,
                            backgroundColor: CozyPalette.terracotta,
                            onPressed: () {
                              final ok = controller.claimQuest(q.id);
                              if (ok) audio.playCoin();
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
      ),
    );
  }

  Widget _buildQuickShortcuts(bool isCheckIn, int unpackedCount) {
    return CozyCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Quick Shortcuts',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (onOpenFridgeRestock != null)
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CozyPillBadge(
                      label: 'Restock Ref 🧊',
                      backgroundColor: unpackedCount > 0
                          ? const Color(0xFFDDF1FA)
                          : CozyPalette.cardSurface,
                      borderColor: unpackedCount > 0
                          ? const Color(0xFF5D9BC1)
                          : CozyPalette.softBorder,
                      fontSize: 11.5,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      onTap: onOpenFridgeRestock,
                    ),
                    if (unpackedCount > 0)
                      Positioned(
                        right: -5,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: CozyPalette.warmAmber,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: CozyPalette.cardSurface,
                              width: 1.2,
                            ),
                          ),
                          child: Text(
                            '$unpackedCount',
                            style: const TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              CozyPillBadge(
                label: 'Water Plants',
                icon: Icons.water_drop_rounded,
                backgroundColor: CozyPalette.sageLight,
                borderColor: CozyPalette.sage,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onTap: onWaterPlants,
              ),
              CozyPillBadge(
                label: 'Palengke 🧺',
                backgroundColor: CozyPalette.butterYellow,
                borderColor: CozyPalette.warmAmber,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onTap: onOpenPalengke,
              ),
              CozyPillBadge(
                label: 'Appliances 🏬',
                backgroundColor: CozyPalette.peach.withValues(alpha: 0.45),
                borderColor: CozyPalette.honeyWood,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                onTap: onOpenAppliances,
              ),
              if (isCheckIn)
                CozyPillBadge(
                  label: 'Next Period ⏭️',
                  backgroundColor: CozyPalette.skyBlue.withValues(alpha: 0.4),
                  borderColor: CozyPalette.dustyBlue,
                  fontSize: 11.5,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  onTap: () {
                    audio.playTap();
                    if (onAdvancePeriod != null) {
                      onAdvancePeriod!();
                    } else {
                      controller.advanceCheckInPeriod();
                    }
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Minimal translucent floating focus pill shown at the bottom in Zen Desk Mode.
class ZenFocusOverlayBar extends StatelessWidget {
  const ZenFocusOverlayBar({
    super.key,
    required this.focusTimer,
    required this.onClaim,
    required this.onExitZen,
    this.onToggleRun,
  });

  final CozyFocusTimerController focusTimer;
  final VoidCallback onClaim;
  final VoidCallback onExitZen;
  final VoidCallback? onToggleRun;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: focusTimer,
      builder: (context, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: CozyPalette.cream.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: CozyPalette.softBorder.withValues(alpha: 0.95),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: CozyPalette.cocoaInk.withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Text(
                '☕ ${focusTimer.formattedTime}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              CozyPillBadge(
                label: focusTimer.isRunning ? 'Pause' : 'Start',
                icon: focusTimer.isRunning
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
                backgroundColor: focusTimer.isRunning
                    ? CozyPalette.honeyWood.withValues(alpha: 0.35)
                    : CozyPalette.sageLight,
                borderColor: focusTimer.isRunning
                    ? CozyPalette.honeyWood
                    : CozyPalette.sage,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                onTap: onToggleRun ?? focusTimer.toggleRunning,
              ),
              CozyPillBadge(
                label: 'Claim',
                icon: Icons.check_circle_outline_rounded,
                backgroundColor: CozyPalette.terracotta,
                foregroundColor: CozyPalette.cardSurface,
                borderColor: CozyPalette.terracotta,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                onTap: onClaim,
              ),
              CozyPillBadge(
                label: 'Exit Zen',
                icon: Icons.close_fullscreen_rounded,
                backgroundColor: CozyPalette.cardSurface,
                borderColor: CozyPalette.softBorder,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                onTap: onExitZen,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Warm welcome-back modal shown after returning in Cozy Check-In mode.
class WelcomeBackDialog extends StatelessWidget {
  const WelcomeBackDialog({
    super.key,
    required this.controller,
    required this.audio,
  });

  final GameController controller;
  final CozyAudioService audio;

  String _formatElapsed(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }

  String _subtitleFor(AwaySummaryData summary) {
    if (summary.daysPassed >= 2) {
      return '${summary.daysPassed} new days! · Now ${summary.newTimeLabel}';
    }
    if (summary.daysPassed == 1) {
      return 'New day! · Now ${summary.newTimeLabel}';
    }
    return 'While you were away (${_formatElapsed(summary.elapsedMinutes)}) · Now ${summary.newTimeLabel}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final summary = controller.pendingAwaySummary;
        if (summary == null) return const SizedBox.shrink();

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: CozyCard(
                padding: const EdgeInsets.all(20),
                borderRadius: 24,
                color: CozyPalette.cream,
                borderColor: CozyPalette.warmAmber,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      '🏡',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 38),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Welcome Back to Tahanan! 🏡',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _subtitleFor(summary),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: CozyPalette.slateText,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CozyPillBadge(
                          label: 'Energy +${summary.energyRestored}',
                          icon: Icons.bolt_rounded,
                          backgroundColor: CozyPalette.butterYellow,
                          borderColor: CozyPalette.warmAmber,
                          fontSize: 11.5,
                        ),
                        CozyPillBadge(
                          label: 'Chores Tidied: ${summary.choresAutoCleaned}',
                          icon: Icons.cleaning_services_rounded,
                          backgroundColor: CozyPalette.sageLight,
                          borderColor: CozyPalette.sage,
                          fontSize: 11.5,
                        ),
                        CozyPillBadge(
                          label: 'Fresh Herbs +${summary.herbsHarvested}',
                          icon: Icons.eco_rounded,
                          backgroundColor:
                              CozyPalette.mint.withValues(alpha: 0.55),
                          borderColor: CozyPalette.leafGreen,
                          fontSize: 11.5,
                        ),
                      ],
                    ),
                    if (summary.highlights.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: CozyPalette.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: CozyPalette.softBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (var i = 0; i < summary.highlights.length; i++)
                              Padding(
                                padding: EdgeInsets.only(
                                  bottom: i < summary.highlights.length - 1
                                      ? 6
                                      : 0,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '• ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: CozyPalette.terracotta,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        summary.highlights[i],
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: CozyPalette.cocoaInk,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    CozyPrimaryButton(
                      label: 'Back to Home',
                      icon: Icons.home_rounded,
                      expanded: true,
                      backgroundColor: CozyPalette.terracotta,
                      onPressed: () {
                        audio.playHeart();
                        controller.dismissAwaySummary();
                        final route = ModalRoute.of(context);
                        if (route is PopupRoute &&
                            Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
