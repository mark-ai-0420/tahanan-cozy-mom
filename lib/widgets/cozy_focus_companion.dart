import 'dart:math' as math;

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
  int get elapsedSeconds => (totalSeconds - _remainingSeconds).clamp(0, totalSeconds);
  bool get isRunning => _isRunning;
  bool get isFinished => _remainingSeconds <= 0;
  bool get canClaim =>
      elapsedSeconds >= (totalSeconds * 0.5).round() || isFinished;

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

/// Animated coffee mug with curling steam wisps strictly while the focus timer runs,
/// and a soft warm amber aura when the session finishes.
class _CozySteamMug extends StatefulWidget {
  const _CozySteamMug({
    required this.isRunning,
    required this.isFinished,
    required this.size,
  });

  final bool isRunning;
  final bool isFinished;
  final double size;

  @override
  State<_CozySteamMug> createState() => _CozySteamMugState();
}

class _CozySteamMugState extends State<_CozySteamMug>
    with SingleTickerProviderStateMixin {
  late final AnimationController _steamController;

  @override
  void initState() {
    super.initState();
    _steamController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    if (widget.isRunning) {
      _steamController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _CozySteamMug oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRunning && !_steamController.isAnimating) {
      _steamController.repeat();
    } else if (!widget.isRunning && _steamController.isAnimating) {
      _steamController.stop();
      _steamController.value = 0.0;
    }
  }

  @override
  void dispose() {
    _steamController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: widget.isFinished
            ? [
                BoxShadow(
                  color: CozyPalette.warmAmber.withValues(alpha: 0.45),
                  blurRadius: 12,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (widget.isRunning)
            Positioned(
              top: 2,
              child: AnimatedBuilder(
                animation: _steamController,
                builder: (context, _) {
                  return CustomPaint(
                    size: const Size(24, 16),
                    painter: _SteamWispsPainter(_steamController.value),
                  );
                },
              ),
            ),
          AnimatedScale(
            scale: widget.isFinished ? 1.08 : 1.0,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            child: const Text('☕', style: TextStyle(fontSize: 19)),
          ),
        ],
      ),
    );
  }
}

class _SteamWispsPainter extends CustomPainter {
  _SteamWispsPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 3; i++) {
      final phase = (t + i * 0.33) % 1.0;
      final alpha = math.sin(phase * math.pi).clamp(0.0, 1.0) * 0.55;
      if (alpha <= 0.02) continue;
      paint.color = CozyPalette.honeyWood.withValues(alpha: alpha);

      final baseX = size.width * (0.28 + i * 0.22);
      final startY = size.height * (0.95 - phase * 0.25);
      final endY = startY - 9.0;
      final sway = math.sin((phase + i * 0.4) * math.pi * 2) * 2.5;

      final path = Path()
        ..moveTo(baseX, startY)
        ..quadraticBezierTo(
          baseX + sway,
          (startY + endY) * 0.5,
          baseX - sway * 0.6,
          endY,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SteamWispsPainter oldDelegate) =>
      oldDelegate.t != t;
}

/// Finite staggered pop-in wrapper for dialog elements (safe with `pumpAndSettle`).
class _StaggeredPopIn extends StatelessWidget {
  const _StaggeredPopIn({
    required this.delayMs,
    required this.child,
  });

  final int delayMs;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final totalMs = delayMs + 320;
    final startFrac = (delayMs / totalMs).clamp(0.0, 0.75);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(startFrac, 1.0, curve: Curves.easeOutBack),
      builder: (context, value, child) {
        final opacity = value.clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: 0.86 + 0.14 * value,
            child: Transform.translate(
              offset: Offset(0, (1.0 - opacity) * 8.0),
              child: child,
            ),
          ),
        );
      },
      child: child,
    );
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
    this.onOpenQuests,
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
  final VoidCallback? onOpenQuests;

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
              // Pinned compact companion header
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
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
                              fontSize: 14.5,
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
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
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
                          fontSize: 10.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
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
                        if (isCheckIn && state.checkInClockOffsetMinutes != 0)
                          CozyPillBadge(
                            label: 'Sync Now',
                            icon: Icons.sync_rounded,
                            backgroundColor:
                                CozyPalette.skyBlue.withValues(alpha: 0.42),
                            borderColor: CozyPalette.dustyBlue,
                            fontSize: 10.5,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            onTap: () {
                              audio.playTap();
                              controller.syncCheckInClockNow();
                            },
                          )
                        else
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

              // Tight scrollable companion cards so Quick Shortcuts sit above the fold at 1280x800
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildFocusTimerCard(),
                      const SizedBox(height: 8),
                      _buildFamilyCard(state),
                      const SizedBox(height: 8),
                      _buildQuestsCard(state),
                      const SizedBox(height: 8),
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
    final remainingClaims = controller.remainingFocusClaimsToday;
    final canClaimNow = focusTimer.canClaim && controller.canClaimFocusToday;
    final isEndEarly = focusTimer.elapsedSeconds > 0 && !focusTimer.isFinished;

    return CozyCard(
      padding: const EdgeInsets.all(10),
      borderRadius: 18,
      borderColor: focusTimer.isFinished
          ? CozyPalette.warmAmber
          : CozyPalette.honeyWood.withValues(alpha: 0.55),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.coffee_rounded,
                size: 15,
                color: CozyPalette.terracotta,
              ),
              const SizedBox(width: 5),
              const Expanded(
                child: Text(
                  'Cozy Focus Timer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              CozyPillBadge(
                label: '$remainingClaims/${GameState.maxFocusClaimsPerDay} left',
                backgroundColor: remainingClaims > 0
                    ? CozyPalette.butterYellow
                    : CozyPalette.softBorder.withValues(alpha: 0.5),
                borderColor: remainingClaims > 0
                    ? CozyPalette.warmAmber
                    : CozyPalette.softBorder,
                fontSize: 9.5,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: focusTimer.progress, end: focusTimer.progress),
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      builder: (context, animatedProgress, _) {
                        return SizedBox(
                          width: 52,
                          height: 52,
                          child: CircularProgressIndicator(
                            value: animatedProgress,
                            strokeWidth: 5,
                            strokeCap: StrokeCap.round,
                            backgroundColor:
                                CozyPalette.softBorder.withValues(alpha: 0.7),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              focusTimer.isFinished
                                  ? CozyPalette.warmAmber
                                  : (focusTimer.isRunning
                                      ? CozyPalette.terracotta
                                      : CozyPalette.sage),
                            ),
                          ),
                        );
                      },
                    ),
                    _CozySteamMug(
                      isRunning: focusTimer.isRunning,
                      isFinished: focusTimer.isFinished,
                      size: 46,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Text(
                            focusTimer.formattedTime,
                            style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              height: 1.0,
                              color: CozyPalette.cocoaInk,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Wrap(
                            spacing: 3,
                            children: [
                              for (final preset in CozyFocusTimerController.presets)
                                CozyPillBadge(
                                  label: '${preset}m',
                                  backgroundColor:
                                      focusTimer.selectedMinutes == preset
                                          ? CozyPalette.terracotta
                                          : CozyPalette.cream,
                                  foregroundColor:
                                      focusTimer.selectedMinutes == preset
                                          ? CozyPalette.cardSurface
                                          : CozyPalette.cocoaInk,
                                  borderColor:
                                      focusTimer.selectedMinutes == preset
                                          ? CozyPalette.terracotta
                                          : CozyPalette.softBorder,
                                  fontSize: 10,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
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
                    ),
                    const SizedBox(height: 3),
                    Text(
                      !controller.canClaimFocusToday
                          ? 'Daily rewards reached — focus gently!'
                          : (focusTimer.isFinished
                              ? 'Session done! Claim your cozy break.'
                              : (focusTimer.canClaim
                                  ? 'Halfway reached! Ready to claim.'
                                  : 'Claim unlocks at 50% time.')),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: CozyPalette.slateText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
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
                icon: Icon(
                  isEndEarly ? Icons.stop_rounded : Icons.refresh_rounded,
                  size: 15,
                ),
                label: Text(
                  isEndEarly ? 'End Early' : 'Reset',
                  style: const TextStyle(
                    fontSize: 11.5,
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
              CozyPrimaryButton(
                label: 'Finish & Claim ☕',
                compact: true,
                backgroundColor: CozyPalette.terracotta,
                onPressed: canClaimNow ? onCompleteFocus : null,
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
      padding: const EdgeInsets.all(10),
      borderRadius: 18,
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
                    fontSize: 13,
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
                fontSize: 10,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('👩', style: TextStyle(fontSize: 13.5)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _momActivityLabel(state),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Material(
            color: CozyPalette.cream,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onOpenToddler,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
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
                          style: const TextStyle(fontSize: 13),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            toddler.isNapping
                                ? '${toddler.name} (napping)'
                                : toddler.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 15,
                          color: CozyPalette.slateText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: CozyProgressBar(
                            value: toddler.tummy / 100.0,
                            label: 'Tummy',
                            trailingText: '${toddler.tummy.round()}%',
                            color: CozyPalette.warmAmber,
                            height: 6,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: CozyProgressBar(
                            value: toddler.joy / 100.0,
                            label: 'Joy',
                            trailingText: '${toddler.joy.round()}%',
                            color: CozyPalette.roseHeart,
                            height: 6,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('👨', style: TextStyle(fontSize: 13.5)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _husbandStatusLabel(state),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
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
      padding: const EdgeInsets.all(10),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daily Quests',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              Text(
                'Day ${state.day}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: CozyPalette.slateText,
                ),
              ),
              if (onOpenQuests != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    audio.playTap();
                    onOpenQuests!();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      'View all',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.terracotta,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < quests.length; i++) ...[
            if (i > 0) const SizedBox(height: 5),
            () {
              final q = quests[i];
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: CozyPalette.cream,
                  borderRadius: BorderRadius.circular(11),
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
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '+${formatPeso(q.rewardCash)}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.terracotta,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: CozyProgressBar(
                            value: q.progress,
                            color: q.isCompleted
                                ? CozyPalette.goldStar
                                : CozyPalette.sage,
                            height: 6,
                            trailingText: '${q.currentCount}/${q.targetCount}',
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (q.isClaimed)
                          const CozyPillBadge(
                            label: 'Done',
                            icon: Icons.check_rounded,
                            backgroundColor: CozyPalette.sageLight,
                            fontSize: 9.5,
                            padding: EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2.5,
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
      padding: const EdgeInsets.all(10),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Quick Shortcuts',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const SizedBox(height: 6),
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
                      fontSize: 11,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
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
                fontSize: 11,
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                onTap: onWaterPlants,
              ),
              CozyPillBadge(
                label: 'Palengke 🧺',
                backgroundColor: CozyPalette.butterYellow,
                borderColor: CozyPalette.warmAmber,
                fontSize: 11,
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                onTap: onOpenPalengke,
              ),
              CozyPillBadge(
                label: 'Appliances 🏬',
                backgroundColor: CozyPalette.peach.withValues(alpha: 0.45),
                borderColor: CozyPalette.honeyWood,
                fontSize: 11,
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                onTap: onOpenAppliances,
              ),
              if (isCheckIn)
                CozyPillBadge(
                  label: 'Next Period ⏭️',
                  backgroundColor: CozyPalette.skyBlue.withValues(alpha: 0.4),
                  borderColor: CozyPalette.dustyBlue,
                  fontSize: 11,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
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
    this.audio,
    this.canClaimToday = true,
  });

  final CozyFocusTimerController focusTimer;
  final VoidCallback onClaim;
  final VoidCallback onExitZen;
  final VoidCallback? onToggleRun;
  final CozyAudioService? audio;
  final bool canClaimToday;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 18.0),
            child: child,
          ),
        );
      },
      child: ListenableBuilder(
        listenable: focusTimer,
        builder: (context, _) {
          final canClaimNow = focusTimer.canClaim && canClaimToday;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: CozyPalette.cream.withValues(alpha: 0.92),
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
              spacing: 5,
              runSpacing: 6,
              children: [
                Text(
                  '☕ ${focusTimer.formattedTime}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                for (final preset in CozyFocusTimerController.presets)
                  CozyPillBadge(
                    label: '${preset}m',
                    backgroundColor: focusTimer.selectedMinutes == preset
                        ? CozyPalette.terracotta
                        : CozyPalette.cardSurface,
                    foregroundColor: focusTimer.selectedMinutes == preset
                        ? CozyPalette.cardSurface
                        : CozyPalette.cocoaInk,
                    borderColor: focusTimer.selectedMinutes == preset
                        ? CozyPalette.terracotta
                        : CozyPalette.softBorder,
                    fontSize: 10.5,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    onTap: () {
                      audio?.playTap();
                      focusTimer.selectPreset(preset);
                    },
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
                  fontSize: 11,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  onTap: onToggleRun ?? focusTimer.toggleRunning,
                ),
                CozyPillBadge(
                  label: 'Reset',
                  icon: Icons.refresh_rounded,
                  backgroundColor: CozyPalette.cardSurface,
                  borderColor: CozyPalette.softBorder,
                  fontSize: 11,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  onTap: () {
                    audio?.playTap();
                    focusTimer.reset();
                  },
                ),
                CozyPillBadge(
                  label: 'Claim',
                  icon: Icons.check_circle_outline_rounded,
                  backgroundColor: canClaimNow
                      ? CozyPalette.terracotta
                      : CozyPalette.softBorder.withValues(alpha: 0.65),
                  foregroundColor: canClaimNow
                      ? CozyPalette.cardSurface
                      : CozyPalette.cocoaInk.withValues(alpha: 0.48),
                  borderColor: canClaimNow
                      ? CozyPalette.terracotta
                      : CozyPalette.softBorder,
                  fontSize: 11,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  onTap: canClaimNow ? onClaim : null,
                ),
                CozyPillBadge(
                  label: 'Exit Zen',
                  icon: Icons.close_fullscreen_rounded,
                  backgroundColor: CozyPalette.cardSurface,
                  borderColor: CozyPalette.softBorder,
                  fontSize: 11,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  onTap: onExitZen,
                ),
              ],
            ),
          );
        },
      ),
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

        final statPills = <Widget>[
          if (summary.energyRestored > 0)
            CozyPillBadge(
              label: 'Energy +${summary.energyRestored}',
              icon: Icons.bolt_rounded,
              backgroundColor: CozyPalette.butterYellow,
              borderColor: CozyPalette.warmAmber,
              fontSize: 11.5,
            ),
          if (summary.choresAutoCleaned > 0)
            CozyPillBadge(
              label: 'Chores Tidied: ${summary.choresAutoCleaned}',
              icon: Icons.cleaning_services_rounded,
              backgroundColor: CozyPalette.sageLight,
              borderColor: CozyPalette.sage,
              fontSize: 11.5,
            ),
          if (summary.herbsHarvested > 0)
            CozyPillBadge(
              label: 'Fresh Herbs +${summary.herbsHarvested}',
              icon: Icons.eco_rounded,
              backgroundColor: CozyPalette.mint.withValues(alpha: 0.55),
              borderColor: CozyPalette.leafGreen,
              fontSize: 11.5,
            ),
        ];

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: _StaggeredPopIn(
                delayMs: 0,
                child: CozyCard(
                  padding: const EdgeInsets.all(20),
                  borderRadius: 24,
                  color: CozyPalette.cream,
                  borderColor: CozyPalette.warmAmber,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _StaggeredPopIn(
                        delayMs: 40,
                        child: Text(
                          '🏡',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 38),
                        ),
                      ),
                      const SizedBox(height: 6),
                      const _StaggeredPopIn(
                        delayMs: 90,
                        child: Text(
                          'Welcome Back to Tahanan! 🏡',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      _StaggeredPopIn(
                        delayMs: 130,
                        child: Text(
                          _subtitleFor(summary),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: CozyPalette.slateText,
                          ),
                        ),
                      ),
                      if (statPills.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < statPills.length; i++)
                              _StaggeredPopIn(
                                delayMs: 170 + i * 65,
                                child: statPills[i],
                              ),
                          ],
                        ),
                      ],
                      if (summary.highlights.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _StaggeredPopIn(
                          delayMs: 260,
                          child: Container(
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
                        ),
                      ],
                      const SizedBox(height: 16),
                      _StaggeredPopIn(
                        delayMs: 320,
                        child: CozyPrimaryButton(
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
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
