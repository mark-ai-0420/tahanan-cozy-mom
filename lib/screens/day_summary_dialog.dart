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
/// family love, savings progress, and Mom XP before starting the next morning.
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

  int _estimatedXpEarned(DaySummaryData summary) {
    return summary.mealsCooked * 20 +
        summary.veggiesFed * 12 +
        summary.choresDone * 18 +
        (summary.baonPacked ? 22 : 0) +
        (summary.billPaidOnTime ? 24 : 0) +
        summary.milestonesUnlockedToday.length * 35;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.state;
        final summary = state.lastDaySummary ??
            DaySummaryData(
              day: (state.day - 1).clamp(1, 99999),
            );
        final mom = state.momStats;
        final stars = _nutritionStars(summary);
        final xpEarned = _estimatedXpEarned(summary);

        final highlights = <String>[
          summary.highlightNote,
          if (summary.baonPacked) 'Packed a warm baon for ${state.phone.husbandName}.',
          if (summary.billPaidOnTime) 'Paid a household bill on time (+1 Streak!).',
          if (summary.deliveryReceivedCount > 0)
            'Received ${summary.deliveryReceivedCount} groceries at 6:30 PM.',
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
                    'Thank you for filling Tahanan with warmth today.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.75),
                    ),
                  ),
                  const SizedBox(height: 14),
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
                  const SizedBox(height: 12),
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
                  const SizedBox(height: 12),
                  // XP progress bar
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
                            Text(
                              xpEarned > 0
                                  ? '+$xpEarned XP today'
                                  : '${mom.xp}/${mom.xpToNextLevel} XP',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.terracotta,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: mom.xpProgress,
                            minHeight: 10,
                            backgroundColor: CozyPalette.cream,
                            color: CozyPalette.terracotta,
                          ),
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
                  const SizedBox(height: 12),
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
                                const Text('• ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: CozyPalette.terracotta,
                                    )),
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
                  const SizedBox(height: 16),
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
