import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

String _formatPesoSummary(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final fromRight = digits.length - i;
    buffer.write(digits[i]);
    if (fromRight > 1 && fromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  return '₱$buffer';
}

/// Warm end-of-day cozy journal card celebrating meals cooked, chores done,
/// family love, XP earned, house tier progress, and Payday envelopes while
/// Day N rests behind the modal before rolling to Day N+1 morning.
class DaySummaryDialog extends StatelessWidget {
  const DaySummaryDialog({
    super.key,
    required this.controller,
    this.audio,
  });

  final GameController controller;
  final CozyAudioService? audio;

  int _nutritionStars(DaySummaryData summary) {
    var score = 1;
    if (summary.mealsCooked >= 1) score++;
    if (summary.veggiesFed >= 1) score++;
    if (summary.mealsCooked >= 2 || summary.baonPacked) score++;
    if (summary.toddlerHappinessAvg >= 85 || summary.veggiesFed >= 2) score++;
    return score.clamp(1, 5);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final summary = state.lastDaySummary ??
            DaySummaryData(
              day: state.day,
            );
        final mom = state.momStats;
        final finance = state.finance;
        final stars = _nutritionStars(summary);
        final xpEarned = summary.xpEarnedToday;
        final isPaydayToday = summary.day % finance.paydayIntervalDays == 0;
        final isPaydayTomorrow = !isPaydayToday &&
            summary.day + 1 == finance.nextPaydayDay;
        final streakCount =
            finance.onTimeBillStreak.clamp(0, FinanceState.maxOnTimeBillStreak);
        final streakBonus = streakCount * 100;
        final totalPayday = finance.baseAllowance + streakBonus;
        final nextTier = state.houseTier.nextTier;

        final deliveryCount = summary.deliveryReceivedCount;
        final highlights = <String>[
          summary.highlightNote,
          if (summary.baonPacked)
            'Packed a warm baon for ${state.phone.husbandName}.',
          if (summary.billPaidOnTime)
            'Paid a household bill on time (+1 Streak!).',
          if (deliveryCount > 0)
            'Received $deliveryCount grocer${deliveryCount == 1 ? 'y' : 'ies'} at 5:00 PM.',
          for (final milestone in summary.milestonesUnlockedToday)
            'Milestone unlocked: $milestone',
        ];

        return Dialog(
          backgroundColor: CozyPalette.cream,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: BorderSide(
              color: CozyPalette.honeyWood.withValues(alpha: 0.55),
              width: 2,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Center(
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: CozyPalette.lavenderNight.withValues(alpha: 0.25),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: CozyPalette.warmAmber.withValues(alpha: 0.7),
                          width: 1.8,
                        ),
                      ),
                      child: const Icon(
                        Icons.nights_stay_rounded,
                        color: CozyPalette.cocoaInk,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Day ${summary.day} Journal',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 22,
                          color: CozyPalette.cocoaInk,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Night settles on Day ${summary.day}. Ready to wake gently into Day ${summary.day + 1}?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.2,
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.75),
                    ),
                  ),
                  if (isPaydayToday || isPaydayTomorrow) ...[
                    const SizedBox(height: 12),
                    _PaydayEnvelopeBanner(
                      isToday: isPaydayToday,
                      paydayDay: isPaydayToday
                          ? summary.day
                          : finance.nextPaydayDay,
                      baseAllowance: finance.baseAllowance,
                      streakCount: streakCount,
                      streakBonus: streakBonus,
                      totalPayday: totalPayday,
                    ),
                  ],
                  const SizedBox(height: 12),
                  // Nutrition Stars
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: CozyPalette.cardSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: CozyPalette.softBorder),
                    ),
                    child: Column(
                      children: [
                        const Text(
                          'Nutrition Stars',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(5, (index) {
                            final filled = index < stars;
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: Icon(
                                filled
                                    ? Icons.star_rounded
                                    : Icons.star_outline_rounded,
                                size: 28,
                                color: filled
                                    ? CozyPalette.goldStar
                                    : CozyPalette.softBorder,
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$stars / 5 • ${summary.veggiesFed} Glow veggie meal${summary.veggiesFed == 1 ? '' : 's'}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Stats Grid (2x2 safe wrap)
                  Row(
                    children: [
                      Expanded(
                        child: _StatBox(
                          emoji: '🍲',
                          label: 'Meals Cooked',
                          value: '${summary.mealsCooked}',
                          bg: CozyPalette.peach.withValues(alpha: 0.34),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatBox(
                          emoji: '✨',
                          label: 'Chores Done',
                          value: '${summary.choresDone}',
                          bg: CozyPalette.sageLight.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _StatBox(
                          emoji: '💰',
                          label: 'Earned',
                          value: _formatPesoSummary(summary.cashEarned),
                          bg: CozyPalette.mint.withValues(alpha: 0.55),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatBox(
                          emoji: '🧺',
                          label: 'Spent',
                          value: _formatPesoSummary(summary.cashSpent),
                          bg: CozyPalette.blush.withValues(alpha: 0.38),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Smoothly animated XP progress bar
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CozyPalette.cardSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: CozyPalette.softBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Mom Level ${mom.level}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: xpEarned > 0
                                    ? CozyPalette.peach.withValues(alpha: 0.45)
                                    : CozyPalette.cream,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                xpEarned > 0
                                    ? '+$xpEarned XP today'
                                    : '${mom.xp}/${mom.xpToNextLevel} XP',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: CozyPalette.terracotta,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: mom.xpProgress),
                          duration: const Duration(milliseconds: 620),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, _) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: value.clamp(0.0, 1.0),
                                minHeight: 10,
                                backgroundColor: CozyPalette.cream,
                                color: CozyPalette.terracotta,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${mom.xp} / ${mom.xpToNextLevel} XP toward Level ${mom.level + 1}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.68),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Next House Tier progress strip
                  _NextHouseTierStrip(
                    currentTier: state.houseTier,
                    nextTier: nextTier,
                    currentCash: finance.cash,
                    momLevel: mom.level,
                  ),
                  const SizedBox(height: 10),
                  // Highlights
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CozyPalette.cardSurface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: CozyPalette.softBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Today’s Highlights',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ...highlights.map(
                          (h) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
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
                                    h,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: CozyPalette.cocoaInk,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () {
                      audio?.playSuccess();
                      controller.dismissDaySummary();
                      if (ModalRoute.of(context) is PopupRoute) {
                        Navigator.of(context).pop();
                      }
                    },
                    icon: const Icon(Icons.wb_sunny_rounded),
                    label: const Text(
                      'Goodnight & Start Next Day',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PaydayEnvelopeBanner extends StatelessWidget {
  const _PaydayEnvelopeBanner({
    required this.isToday,
    required this.paydayDay,
    required this.baseAllowance,
    required this.streakCount,
    required this.streakBonus,
    required this.totalPayday,
  });

  final bool isToday;
  final int paydayDay;
  final int baseAllowance;
  final int streakCount;
  final int streakBonus;
  final int totalPayday;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.88, end: 1.0),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) {
        return Transform.scale(scale: scale, child: child);
      },
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isToday
                ? [
                    CozyPalette.warmAmber.withValues(alpha: 0.42),
                    CozyPalette.peach.withValues(alpha: 0.36),
                  ]
                : [
                    CozyPalette.mint.withValues(alpha: 0.5),
                    CozyPalette.sageLight.withValues(alpha: 0.65),
                  ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isToday
                ? CozyPalette.warmAmber.withValues(alpha: 0.85)
                : CozyPalette.sage.withValues(alpha: 0.65),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: CozyPalette.warmAmber.withValues(alpha: 0.6),
                ),
              ),
              child: const Center(
                child: Text('✉️', style: TextStyle(fontSize: 20)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isToday
                        ? 'Payday Envelope • Day $paydayDay'
                        : 'Payday Tomorrow (Day $paydayDay)',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                  Text(
                    'Base ${_formatPesoSummary(baseAllowance)} + Streak +${_formatPesoSummary(streakBonus)} ($streakCount/${FinanceState.maxOnTimeBillStreak}) = ${_formatPesoSummary(totalPayday)}',
                    style: TextStyle(
                      fontSize: 10.8,
                      fontWeight: FontWeight.w600,
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.82),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextHouseTierStrip extends StatelessWidget {
  const _NextHouseTierStrip({
    required this.currentTier,
    required this.nextTier,
    required this.currentCash,
    required this.momLevel,
  });

  final HouseTier currentTier;
  final HouseTier? nextTier;
  final int currentCash;
  final int momLevel;

  @override
  Widget build(BuildContext context) {
    final targetTier = nextTier;
    if (targetTier == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: CozyPalette.mint.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: CozyPalette.sage.withValues(alpha: 0.65)),
        ),
        child: Row(
          children: [
            const Icon(Icons.cottage_rounded,
                size: 19, color: Color(0xFF4F7A52)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${currentTier.label} • Dream Home Unlocked!',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final progress = targetTier.upgradeCost <= 0
        ? 1.0
        : (currentCash / targetTier.upgradeCost).clamp(0.0, 1.0);
    final levelReady = momLevel >= targetTier.requiredLevel;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CozyPalette.softBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cottage_rounded,
                  size: 18, color: CozyPalette.sage),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Next House Tier: ${targetTier.label}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: levelReady
                      ? CozyPalette.mint.withValues(alpha: 0.7)
                      : CozyPalette.peach.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Lv ${targetTier.requiredLevel}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: progress),
            duration: const Duration(milliseconds: 620),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: value.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: CozyPalette.cream,
                  color: CozyPalette.sage,
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            '${_formatPesoSummary(currentCash)} / ${_formatPesoSummary(targetTier.upgradeCost)} (${(progress * 100).round()}%) • ${targetTier.subtitle}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.emoji,
    required this.label,
    required this.value,
    required this.bg,
  });

  final String emoji;
  final String label;
  final String value;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CozyPalette.softBorder),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 2),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: CozyPalette.cocoaInk,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: CozyPalette.cocoaInk.withValues(alpha: 0.78),
            ),
          ),
        ],
      ),
    );
  }
}
