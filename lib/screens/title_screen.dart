import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

/// Cozy welcome screen showcasing the storybook hero illustration,
/// family continuation summary, and new family customization form.
class TitleScreen extends StatefulWidget {
  const TitleScreen({
    super.key,
    required this.controller,
    this.audio,
    required this.onEnterHome,
  });

  final GameController controller;
  final CozyAudioService? audio;
  final VoidCallback onEnterHome;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  static const List<({String label, String hex})> _outfitSwatches = [
    (label: 'Blush Rose', hex: '#E8A5A5'),
    (label: 'Sage Leaf', hex: '#A8C3A0'),
    (label: 'Peach Glow', hex: '#F2B89B'),
    (label: 'Sky Linen', hex: '#A9C6DC'),
  ];

  late final TextEditingController _momController;
  late final TextEditingController _toddlerController;
  late final TextEditingController _husbandController;

  String _selectedOutfitHex = _outfitSwatches.first.hex;
  GamePacingMode _selectedPacingMode = GamePacingMode.playableDays;
  bool _showNewFamilyForm = false;
  bool _isStarting = false;

  @override
  void initState() {
    super.initState();
    _momController = TextEditingController(text: 'Maya');
    _toddlerController = TextEditingController(text: 'Milo');
    _husbandController = TextEditingController(text: 'Paolo');
  }

  @override
  void dispose() {
    _momController.dispose();
    _toddlerController.dispose();
    _husbandController.dispose();
    super.dispose();
  }

  bool get _canContinue =>
      widget.controller.hasSavedGame &&
      widget.controller.state.hasCompletedOnboarding;

  Future<void> _handleStartNewFamily() async {
    if (_isStarting) return;
    setState(() => _isStarting = true);
    widget.audio?.playSuccess();
    await widget.controller.startNewFamily(
      momName: _momController.text,
      toddlerName: _toddlerController.text,
      husbandName: _husbandController.text,
      outfitColorHex: _selectedOutfitHex,
      pacingMode: _selectedPacingMode,
    );
    if (!mounted) return;
    setState(() => _isStarting = false);
    widget.onEnterHome();
  }

  void _handleContinue() {
    widget.audio?.playTap();
    widget.onEnterHome();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        return Scaffold(
          body: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  CozyPalette.cream,
                  CozyPalette.peach.withValues(alpha: 0.34),
                  CozyPalette.cream,
                ],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 840) {
                    return _buildDesktopLayout(context, state);
                  }
                  return _buildMobileLayout(context, state);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMobileLayout(BuildContext context, GameState state) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeroBanner(),
              const SizedBox(height: 18),
              _buildTitleHeader(context),
              const SizedBox(height: 18),
              _buildActionSection(context, state),
              const SizedBox(height: 18),
              const Center(child: _OfflineBadgePill()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopLayout(BuildContext context, GameState state) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 940),
        child: Row(
          key: const ValueKey('title_desktop_layout'),
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 52,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 24, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroBanner(),
                    const SizedBox(height: 20),
                    _buildTitleHeader(context),
                    const SizedBox(height: 18),
                    const Center(
                      child: _OfflineBadgePill(
                        label: '100% Offline • Zero Ads • Phone & Desktop',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 48,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 24, 28, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildDesktopRightHeader(context),
                    const SizedBox(height: 16),
                    _buildActionSection(context, state),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopRightHeader(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Welcome Home',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: CozyPalette.cocoaInk,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          _canContinue
              ? 'Continue your family’s cozy day or start a fresh story.'
              : 'Name your family and pick a gentle daily rhythm.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: CozyPalette.cocoaInk.withValues(alpha: 0.74),
              ),
        ),
      ],
    );
  }

  Widget _buildActionSection(BuildContext context, GameState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canContinue) ...[
          _buildContinueCard(state),
          const SizedBox(height: 12),
        ],
        _buildStartNewButton(),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          child: _showNewFamilyForm
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _buildCustomizationCard(context),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: CozyPalette.honeyWood.withValues(alpha: 0.45),
          width: 2.2,
        ),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.honeyWood.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.asset(
            'assets/images/hero_banner.png',
            fit: BoxFit.cover,
            semanticLabel: 'Sunlit cozy Filipino home with mom and toddler',
            errorBuilder: (context, _, _) {
              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      CozyPalette.peach.withValues(alpha: 0.7),
                      CozyPalette.sageLight,
                    ],
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.cottage_rounded,
                      size: 62,
                      color: CozyPalette.terracotta.withValues(alpha: 0.9),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Sunlit Filipino Home',
                      style: TextStyle(
                        color: CozyPalette.cocoaInk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTitleHeader(BuildContext context) {
    return Column(
      children: [
        Text(
          'Tahanan',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 38,
                letterSpacing: -0.6,
                color: CozyPalette.cocoaInk,
              ),
        ),
        const SizedBox(height: 2),
        Text(
          'Cozy Mom & Family Life',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: CozyPalette.terracotta,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          'Your little home, nourished with love',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                color: CozyPalette.cocoaInk.withValues(alpha: 0.74),
              ),
        ),
      ],
    );
  }

  Widget _buildContinueCard(dynamic state) {
    final momName = widget.controller.state.momStats.name;
    final toddlerName = widget.controller.state.toddler.name;
    final husbandName = widget.controller.state.phone.husbandName;
    final day = widget.controller.state.day;
    final level = widget.controller.state.momStats.level;
    final outfit = CozyPalette.colorFromHex(
      widget.controller.state.momStats.outfitColorHex,
    );

    return Material(
      color: CozyPalette.terracotta,
      borderRadius: BorderRadius.circular(22),
      elevation: 0,
      child: InkWell(
        onTap: _handleContinue,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: outfit,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: CozyPalette.cocoaInk,
                  size: 28,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Continue Family',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$momName, $toddlerName & $husbandName',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.94),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _MiniChip(text: 'Day $day'),
                        _MiniChip(text: 'Mom Lv $level'),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Colors.white,
                size: 26,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStartNewButton() {
    if (_canContinue) {
      return OutlinedButton.icon(
        onPressed: () {
          widget.audio?.playTap();
          setState(() => _showNewFamilyForm = !_showNewFamilyForm);
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: CozyPalette.cardSurface,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
        icon: Icon(
          _showNewFamilyForm ? Icons.expand_less_rounded : Icons.add_home_rounded,
          color: CozyPalette.terracotta,
        ),
        label: const Text('Start New Family'),
      );
    }

    return ElevatedButton.icon(
      onPressed: () {
        widget.audio?.playTap();
        setState(() => _showNewFamilyForm = !_showNewFamilyForm);
      },
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      ),
      icon: Icon(
        _showNewFamilyForm ? Icons.expand_less_rounded : Icons.favorite_rounded,
      ),
      label: const Text('Start New Family'),
    );
  }

  Widget _buildCustomizationCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: CozyPalette.softBorder, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.honeyWood.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.family_restroom_rounded,
                color: CozyPalette.terracotta,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Meet Your Cozy Family',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _momController,
            textCapitalization: TextCapitalization.words,
            maxLength: 18,
            decoration: const InputDecoration(
              labelText: 'Mom Name',
              counterText: '',
              prefixIcon: Icon(Icons.face_3_rounded, color: CozyPalette.terracotta),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _toddlerController,
            textCapitalization: TextCapitalization.words,
            maxLength: 18,
            decoration: const InputDecoration(
              labelText: 'Toddler Name',
              counterText: '',
              prefixIcon:
                  Icon(Icons.child_care_rounded, color: CozyPalette.warmAmber),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _husbandController,
            textCapitalization: TextCapitalization.words,
            maxLength: 18,
            decoration: const InputDecoration(
              labelText: 'Husband Name',
              counterText: '',
              prefixIcon: Icon(Icons.face_rounded, color: CozyPalette.skyBlue),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Mom’s Cozy Outfit Color',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: _outfitSwatches.map((swatch) {
              final color = CozyPalette.colorFromHex(swatch.hex);
              final isSelected = _selectedOutfitHex == swatch.hex;
              return Semantics(
                button: true,
                selected: isSelected,
                label: 'Outfit color ${swatch.label}',
                child: InkWell(
                  onTap: () {
                    widget.audio?.playTap();
                    setState(() => _selectedOutfitHex = swatch.hex);
                  },
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? color.withValues(alpha: 0.35)
                          : CozyPalette.cream,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isSelected
                            ? CozyPalette.terracotta
                            : CozyPalette.softBorder,
                        width: isSelected ? 2 : 1.2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: CozyPalette.cocoaInk.withValues(alpha: 0.25),
                            ),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: CozyPalette.cocoaInk,
                                )
                              : null,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          swatch.label,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          _buildPacingSelector(context),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _isStarting ? null : _handleStartNewFamily,
            icon: const Icon(Icons.door_front_door_rounded),
            label: Text(_isStarting ? 'Moving In…' : 'Move Into Tahanan'),
          ),
        ],
      ),
    );
  }

  Widget _buildPacingSelector(BuildContext context) {
    final isCheckIn = _selectedPacingMode == GamePacingMode.cozyCheckIn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Daily Pace',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < GamePacingMode.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: _buildPacingPill(GamePacingMode.values[i])),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: isCheckIn
                ? CozyPalette.sageLight.withValues(alpha: 0.45)
                : CozyPalette.peach.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                isCheckIn ? Icons.schedule_rounded : Icons.wb_sunny_rounded,
                size: 14,
                color: CozyPalette.cocoaInk.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _selectedPacingMode.subtitle,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.86),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPacingPill(GamePacingMode mode) {
    final isSelected = _selectedPacingMode == mode;
    final isCheckIn = mode == GamePacingMode.cozyCheckIn;
    final selectedBg = isCheckIn
        ? CozyPalette.sageLight.withValues(alpha: 0.72)
        : CozyPalette.peach.withValues(alpha: 0.55);

    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Daily pace ${mode.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            widget.audio?.playTap();
            setState(() => _selectedPacingMode = mode);
          },
          borderRadius: BorderRadius.circular(18),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            decoration: BoxDecoration(
              color: isSelected ? selectedBg : CozyPalette.cream,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isSelected
                    ? CozyPalette.terracotta
                    : CozyPalette.softBorder,
                width: isSelected ? 2 : 1.2,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isCheckIn ? Icons.schedule_rounded : Icons.wb_sunny_rounded,
                  size: 15,
                  color: isCheckIn
                      ? CozyPalette.sage
                      : CozyPalette.warmAmber,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      mode.label,
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _OfflineBadgePill extends StatelessWidget {
  const _OfflineBadgePill({
    this.label = '100% Offline • Zero Ads • Cozy Forever',
  });

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: CozyPalette.sageLight.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CozyPalette.sage.withValues(alpha: 0.65)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.offline_pin_rounded,
            size: 16,
            color: CozyPalette.cocoaInk,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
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
    );
  }
}
