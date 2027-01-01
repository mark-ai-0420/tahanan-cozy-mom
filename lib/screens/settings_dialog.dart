import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

/// Cozy settings modal controlling audio ambiance, nature sounds, weather effects,
/// nighttime lamp warmth, manual saving, reset confirmation, and How-to-Play.
class SettingsDialog extends StatefulWidget {
  const SettingsDialog({
    super.key,
    required this.controller,
    this.audio,
    this.onResetToTitle,
  });

  final GameController controller;
  final CozyAudioService? audio;
  final VoidCallback? onResetToTitle;

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  bool _confirmingReset = false;
  bool _showHowToPlay = false;
  bool _justSaved = false;
  Timer? _savedResetTimer;

  @override
  void dispose() {
    _savedResetTimer?.cancel();
    super.dispose();
  }

  void _clearJustSaved() {
    _savedResetTimer?.cancel();
    if (_justSaved && mounted) {
      setState(() => _justSaved = false);
    } else {
      _justSaved = false;
    }
  }

  void _applySettings({
    bool? bgmEnabled,
    bool? sfxEnabled,
    bool? ambientEnabled,
    bool? weatherEnabled,
    double? bgmVolume,
    double? sfxVolume,
    double? nightWarmth,
  }) {
    _clearJustSaved();
    final next = widget.controller.state.settings.copyWith(
      bgmEnabled: bgmEnabled,
      sfxEnabled: sfxEnabled,
      ambientEnabled: ambientEnabled,
      weatherEnabled: weatherEnabled,
      bgmVolume: bgmVolume,
      sfxVolume: sfxVolume,
      nightWarmth: nightWarmth,
    );
    widget.controller.updateSettings(next);
    widget.audio?.syncSettings(next);
    widget.audio?.syncAmbient(
      widget.controller.state.weather,
      widget.controller.daylightFactor,
      next.ambientEnabled,
    );
  }

  void _handleCycleWeather() {
    _clearJustSaved();
    final nextWeather = widget.controller.cycleWeather();
    widget.audio?.playTap();
    widget.audio?.syncAmbient(
      nextWeather,
      widget.controller.daylightFactor,
      widget.controller.state.settings.ambientEnabled,
    );
  }

  Future<void> _handleSaveNow() async {
    _savedResetTimer?.cancel();
    widget.audio?.playSuccess();
    await widget.controller.saveNow();
    if (!mounted) return;
    setState(() => _justSaved = true);
    _savedResetTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) {
        setState(() => _justSaved = false);
      }
    });
  }

  Future<void> _handleConfirmReset() async {
    _savedResetTimer?.cancel();
    widget.audio?.playTap();
    await widget.controller.resetGame();
    if (!mounted) return;
    if (ModalRoute.of(context) is PopupRoute) {
      Navigator.of(context).pop();
    }
    widget.onResetToTitle?.call();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final settings = widget.controller.state.settings;
        final weather = widget.controller.state.weather;

        return Dialog(
          backgroundColor: CozyPalette.cream,
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: CozyPalette.softBorder, width: 1.8),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      const Icon(
                        Icons.settings_rounded,
                        color: CozyPalette.terracotta,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Cozy Settings',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close Settings',
                        onPressed: () {
                          widget.audio?.playTap();
                          if (ModalRoute.of(context) is PopupRoute) {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: const Icon(Icons.close_rounded),
                        color: CozyPalette.cocoaInk,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Audio Section
                  _sectionCard(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.music_note_rounded,
                              size: 19, color: CozyPalette.terracotta),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Background Music',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                          Switch(
                            value: settings.bgmEnabled,
                            onChanged: (val) {
                              _applySettings(bgmEnabled: val);
                              widget.audio?.playTap();
                            },
                          ),
                        ],
                      ),
                      Slider(
                        value: settings.bgmVolume.clamp(0.0, 1.0),
                        onChanged: settings.bgmEnabled
                            ? (val) => _applySettings(bgmVolume: val)
                            : null,
                      ),
                      const Divider(height: 10, color: CozyPalette.softBorder),
                      Row(
                        children: [
                          const Icon(Icons.volume_up_rounded,
                              size: 19, color: CozyPalette.sage),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Sound Effects',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                          Switch(
                            value: settings.sfxEnabled,
                            onChanged: (val) {
                              _applySettings(sfxEnabled: val);
                              if (val) widget.audio?.playTap();
                            },
                          ),
                        ],
                      ),
                      Slider(
                        value: settings.sfxVolume.clamp(0.0, 1.0),
                        onChanged: settings.sfxEnabled
                            ? (val) => _applySettings(sfxVolume: val)
                            : null,
                        onChangeEnd: (_) => widget.audio?.playTap(),
                      ),
                      const Divider(height: 10, color: CozyPalette.softBorder),
                      Row(
                        children: [
                          const Icon(Icons.air_rounded,
                              size: 19, color: CozyPalette.skyBlue),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ambient Nature Sounds',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                                Text(
                                  'Birds, crickets & gentle rain beds',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: settings.ambientEnabled,
                            onChanged: (val) {
                              _applySettings(ambientEnabled: val);
                              widget.audio?.playTap();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Cozy Weather Effects + Night Lighting Warmth
                  _sectionCard(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.cloud_rounded,
                              size: 19, color: CozyPalette.skyBlue),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cozy Weather Effects',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                                Text(
                                  'Sunny rays, breeze leaves & soft rain',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: settings.weatherEnabled,
                            onChanged: (val) {
                              _applySettings(weatherEnabled: val);
                              widget.audio?.playTap();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ActionChip(
                            avatar: Text(
                              weather.emoji,
                              style: const TextStyle(fontSize: 14),
                            ),
                            label: Text(
                              'Cycle Weather (${weather.label})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                            backgroundColor: settings.weatherEnabled
                                ? CozyPalette.skyBlue.withValues(alpha: 0.25)
                                : CozyPalette.cream,
                            side: BorderSide(
                              color: settings.weatherEnabled
                                  ? CozyPalette.skyBlue
                                  : CozyPalette.softBorder,
                            ),
                            onPressed: settings.weatherEnabled
                                ? _handleCycleWeather
                                : null,
                          ),
                          if (!settings.weatherEnabled)
                            Text(
                              'Paused on sunny skies',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: CozyPalette.cocoaInk
                                    .withValues(alpha: 0.65),
                              ),
                            ),
                        ],
                      ),
                      const Divider(height: 16, color: CozyPalette.softBorder),
                      Row(
                        children: [
                          const Icon(Icons.wb_twilight_rounded,
                              size: 19, color: CozyPalette.warmAmber),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Night Lighting Warmth',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                                Text(
                                  'Golden lamp glow at night',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  CozyPalette.warmAmber.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${(settings.nightWarmth * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        min: 0.5,
                        max: 1.0,
                        divisions: 10,
                        value: settings.nightWarmth.clamp(0.5, 1.0),
                        onChanged: (val) => _applySettings(nightWarmth: val),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Daily Pace
                  _sectionCard(
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 19,
                            color: CozyPalette.terracotta,
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Daily Pace',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _buildPacingTile(
                        mode: GamePacingMode.playableDays,
                        selectedMode: settings.pacingMode,
                        icon: Icons.wb_sunny_rounded,
                        iconColor: CozyPalette.warmAmber,
                        subtitle: '~6 min/day at 1× · pause or speed up anytime',
                      ),
                      const SizedBox(height: 8),
                      _buildPacingTile(
                        mode: GamePacingMode.cozyCheckIn,
                        selectedMode: settings.pacingMode,
                        icon: Icons.schedule_rounded,
                        iconColor: CozyPalette.sage,
                        subtitle:
                            'Real local clock · check in 2–3×/day w/ away catch-up',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Save Status
                  _sectionCard(
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: CozyPalette.mint.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_done_rounded,
                                    size: 14, color: CozyPalette.cocoaInk),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    _justSaved
                                        ? 'Saved just now'
                                        : widget.controller.saveStatusText,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: CozyPalette.cocoaInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _handleSaveNow,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                            ),
                            icon: const Icon(Icons.save_rounded, size: 16),
                            label: const Text('Save Now'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // How to Play
                  _sectionCard(
                    children: [
                      InkWell(
                        onTap: () {
                          widget.audio?.playTap();
                          setState(() => _showHowToPlay = !_showHowToPlay);
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Row(
                          children: [
                            const Icon(Icons.menu_book_rounded,
                                size: 19, color: CozyPalette.terracotta),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'How to Play',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                            Icon(
                              _showHowToPlay
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: CozyPalette.cocoaInk,
                            ),
                          ],
                        ),
                      ),
                      if (_showHowToPlay) ...[
                        const SizedBox(height: 8),
                        const Text(
                          '• Cook nourishing Go/Grow/Glow meals in the Kitchen.\n'
                          '• Feed, play with, bathe & nap your toddler for milestones.\n'
                          '• Sip kape anytime to restore Mom’s energy — zero fail states!\n'
                          '• Decorate rooms live & unlock the Cozy Laptop (Lv 2) for Auto-Pay & meal planning.\n'
                          '• Answer your husband’s calls for 5:00 PM grocery pickups & plan cozy dates!',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Reset Family confirmation flow
                  if (!_confirmingReset)
                    OutlinedButton.icon(
                      onPressed: () {
                        widget.audio?.playTap();
                        setState(() => _confirmingReset = true);
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: CozyPalette.errorSoft,
                        side: BorderSide(
                          color: CozyPalette.errorSoft.withValues(alpha: 0.7),
                        ),
                      ),
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('Reset Family'),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CozyPalette.errorSoft.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: CozyPalette.errorSoft.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Reset this family save and return to the title screen?',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    widget.audio?.playTap();
                                    setState(() => _confirmingReset = false);
                                  },
                                  child: const Text('Cancel'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: _handleConfirmReset,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: CozyPalette.errorSoft,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Yes, Reset'),
                                ),
                              ),
                            ],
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
    );
  }

  Widget _buildPacingTile({
    required GamePacingMode mode,
    required GamePacingMode selectedMode,
    required IconData icon,
    required Color iconColor,
    required String subtitle,
  }) {
    final isSelected = mode == selectedMode;
    final tintColor = mode == GamePacingMode.cozyCheckIn
        ? CozyPalette.sageLight.withValues(alpha: 0.45)
        : CozyPalette.peach.withValues(alpha: 0.28);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${mode.label}: $subtitle',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            _clearJustSaved();
            widget.controller.setPacingMode(mode);
            widget.audio?.playTap();
          },
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: isSelected ? tintColor : CozyPalette.cream,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? CozyPalette.terracotta
                    : CozyPalette.softBorder,
                width: isSelected ? 1.8 : 1.2,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 19, color: iconColor),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mode.label,
                        style: const TextStyle(
                          fontSize: 12.8,
                          fontWeight: FontWeight.w800,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.25,
                          color: CozyPalette.cocoaInk.withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  isSelected
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  size: 19,
                  color: isSelected
                      ? CozyPalette.terracotta
                      : CozyPalette.softBorder,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CozyPalette.softBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}
