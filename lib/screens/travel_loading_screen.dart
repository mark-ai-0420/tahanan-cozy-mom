import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/outing_world_painter.dart';

/// Full-screen pastel animated '90s Filipino neighborhood travel transition.
class TravelLoadingScreen extends StatefulWidget {
  const TravelLoadingScreen({
    super.key,
    required this.destination,
    required this.momOutfitColorHex,
    this.toddlerName = 'Milo',
    this.returningHome = false,
    this.onComplete,
    this.enableAutoTimer = true,
  });

  final OutingDestination destination;
  final String momOutfitColorHex;
  final String toddlerName;
  final bool returningHome;
  final VoidCallback? onComplete;
  final bool enableAutoTimer;

  @override
  State<TravelLoadingScreen> createState() => _TravelLoadingScreenState();
}

class _TravelLoadingScreenState extends State<TravelLoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progressController;
  bool _finished = false;

  static const List<String> _palengkeTips = [
    'Look for Suki -25% deals at the stalls!',
    'Pinned recipe items wear a green On List badge.',
    'Tap any stall or floor tile to walk Mom over!',
  ];

  static const List<String> _applianceTips = [
    'Appliances slash energy cost & boost meal quality!',
    'Tap Preview at Home to see furniture in your room.',
    'Lamps glow extra cozy after sunset!',
  ];

  static const List<String> _homeTips = [
    'Tap potted malunggay at home to water & harvest!',
    'Tap lamps anytime to switch evening glow ON or OFF.',
    'Tap the front door for a quick trip back outside!',
  ];

  String get _title {
    if (widget.returningHome || widget.destination == OutingDestination.none) {
      return 'Heading back home to Tahanan...';
    }
    return switch (widget.destination) {
      OutingDestination.palengkeMarket => 'Heading to the Palengke & Market...',
      OutingDestination.applianceStore => 'Heading to Home & Appliances...',
      OutingDestination.none => 'Heading back home to Tahanan...',
    };
  }

  String get _tip {
    final tips = (widget.returningHome ||
            widget.destination == OutingDestination.none)
        ? _homeTips
        : (widget.destination == OutingDestination.palengkeMarket
            ? _palengkeTips
            : _applianceTips);
    final idx = DateTime.now().second % tips.length;
    return tips[idx];
  }

  late final String _selectedTip = _tip;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
      value: widget.enableAutoTimer ? 0.0 : 0.45,
    );

    if (widget.enableAutoTimer) {
      _progressController.addStatusListener(_onStatusChanged);
      _progressController.forward();
    }
  }

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _finish();
    }
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    final callback = widget.onComplete;
    if (callback != null) {
      callback();
    } else {
      final nav = Navigator.of(context);
      if (nav.canPop()) {
        nav.pop();
      }
    }
  }

  @override
  void dispose() {
    _progressController.removeStatusListener(_onStatusChanged);
    _progressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CozyPalette.cream,
      body: Semantics(
        button: true,
        label: 'Skip travel animation',
        hint: 'Tap anywhere to continue immediately',
        onTap: _finish,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _finish,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Full-bleed animated neighborhood travel scene
              AnimatedBuilder(
                animation: _progressController,
                builder: (context, _) {
                  final progress = _progressController.value;
                  return CustomPaint(
                    painter: TravelScenePainter(
                      destination: widget.destination,
                      progress: progress,
                      timeSeconds: progress * 4.8,
                      momOutfitColorHex: widget.momOutfitColorHex,
                      toddlerName: widget.toddlerName,
                      returningHome: widget.returningHome,
                    ),
                  );
                },
              ),

              // Top title badge & bottom progress card
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: CozyPalette.cardSurface.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: CozyPalette.softBorder,
                            width: 1.4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: CozyPalette.cocoaInk.withValues(alpha: 0.1),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.returningHome
                                  ? Icons.home_rounded
                                  : (widget.destination ==
                                          OutingDestination.palengkeMarket
                                      ? Icons.shopping_basket_rounded
                                      : Icons.storefront_rounded),
                              color: CozyPalette.terracotta,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _title,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Bottom progress card + cozy tip pill
                      Container(
                        constraints: const BoxConstraints(maxWidth: 380),
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        decoration: BoxDecoration(
                          color: CozyPalette.cardSurface.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: CozyPalette.softBorder,
                            width: 1.4,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: CozyPalette.cocoaInk.withValues(alpha: 0.12),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: CozyPalette.butterYellow
                                    .withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: CozyPalette.warmAmber
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.lightbulb_rounded,
                                    size: 14,
                                    color: CozyPalette.terracotta,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      _selectedTip,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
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
                            ),
                            const SizedBox(height: 12),

                            AnimatedBuilder(
                              animation: _progressController,
                              builder: (context, _) {
                                final val =
                                    _progressController.value.clamp(0.0, 1.0);
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    height: 10,
                                    width: double.infinity,
                                    color: CozyPalette.softBorder
                                        .withValues(alpha: 0.7),
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: val,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              CozyPalette.warmAmber,
                                              CozyPalette.terracotta,
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tap anywhere to skip',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: CozyPalette.cocoaInk
                                    .withValues(alpha: 0.62),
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
          ),
        ),
      ),
    );
  }
}
