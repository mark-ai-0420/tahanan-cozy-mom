import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/screens/home_screen.dart';
import 'package:tahanan_cozy_mom/screens/title_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

/// Root application widget for Tahanan: Cozy Mom Life.
///
/// Accepts optional [controller] and [audio] instances so widget tests can
/// inject deterministic fakes without platform audio or persistent storage.
class TahananApp extends StatefulWidget {
  const TahananApp({
    super.key,
    this.controller,
    this.audio,
  });

  final GameController? controller;
  final CozyAudioService? audio;

  @override
  State<TahananApp> createState() => _TahananAppState();
}

class _TahananAppState extends State<TahananApp> with WidgetsBindingObserver {
  late final GameController _controller;
  late final CozyAudioService _audio;
  late final bool _ownsController;
  late final bool _ownsAudio;

  bool _showTitleScreen = true;
  bool _audioSyncedOnce = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ownsController = widget.controller == null;
    _ownsAudio = widget.audio == null;
    _controller = widget.controller ?? GameController();
    _audio = widget.audio ?? CozyAudioService();
    _controller.addListener(_onControllerChanged);

    if (_controller.isLoaded) {
      _syncAudioAndStartBgm();
    } else {
      unawaited(_bootstrap());
    }
  }

  Future<void> _bootstrap() async {
    await _controller.loadGame();
    if (!mounted) return;
    _syncAudioAndStartBgm();
  }

  void _syncAudioAndStartBgm() {
    if (_audioSyncedOnce) return;
    _audioSyncedOnce = true;
    _audio.syncSettings(_controller.state.settings);
    if (_controller.state.settings.bgmEnabled) {
      unawaited(_audio.startBgm());
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    _audio.syncSettings(_controller.state.settings);
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(_controller.saveNow());
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.detached) {
        unawaited(_audio.stopBgm());
      }
    } else if (state == AppLifecycleState.resumed) {
      _audio.syncSettings(_controller.state.settings);
      if (_controller.state.settings.bgmEnabled) {
        unawaited(_audio.startBgm());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    if (_ownsAudio) {
      unawaited(_audio.dispose());
    }
    super.dispose();
  }

  void _enterHome() {
    _syncAudioAndStartBgm();
    setState(() {
      _showTitleScreen = false;
    });
  }

  void _resetToTitle() {
    setState(() {
      _showTitleScreen = true;
    });
  }

  ThemeData _buildCozyTheme() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: CozyPalette.terracotta,
      onPrimary: Colors.white,
      secondary: CozyPalette.sage,
      onSecondary: CozyPalette.cocoaInk,
      error: CozyPalette.errorSoft,
      onError: Colors.white,
      surface: CozyPalette.cardSurface,
      onSurface: CozyPalette.cocoaInk,
    );

    final baseText = ThemeData.light(useMaterial3: true).textTheme.apply(
          bodyColor: CozyPalette.cocoaInk,
          displayColor: CozyPalette.cocoaInk,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: CozyPalette.cream,
      textTheme: baseText.copyWith(
        headlineMedium: baseText.headlineMedium?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: CozyPalette.cocoaInk,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
          color: CozyPalette.cocoaInk,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
          color: CozyPalette.cocoaInk,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          color: CozyPalette.cocoaInk,
          height: 1.35,
        ),
      ),
      cardTheme: CardThemeData(
        color: CozyPalette.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: CozyPalette.softBorder, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: CozyPalette.terracotta,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: CozyPalette.cocoaInk,
          side: const BorderSide(color: CozyPalette.softBorder, width: 1.4),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: CozyPalette.cream,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: CozyPalette.softBorder, width: 1.5),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: CozyPalette.cardSurface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: CozyPalette.softBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: CozyPalette.softBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide:
              const BorderSide(color: CozyPalette.terracotta, width: 1.8),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: CozyPalette.terracotta,
        inactiveTrackColor: CozyPalette.peach.withValues(alpha: 0.45),
        thumbColor: CozyPalette.terracotta,
        overlayColor: CozyPalette.peach.withValues(alpha: 0.25),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return CozyPalette.cocoaInk.withValues(alpha: 0.6);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return CozyPalette.sage;
          return CozyPalette.softBorder;
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: CozyPalette.cocoaInk,
        contentTextStyle: const TextStyle(
          color: CozyPalette.cream,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (!_controller.isLoaded) {
      body = const _CozySplashView(key: ValueKey('splash'));
    } else if (_showTitleScreen) {
      body = TitleScreen(
        key: const ValueKey('title'),
        controller: _controller,
        audio: _audio,
        onEnterHome: _enterHome,
      );
    } else {
      body = HomeScreen(
        key: const ValueKey('home'),
        controller: _controller,
        audio: _audio,
        onResetToTitle: _resetToTitle,
      );
    }

    return MaterialApp(
      title: 'Tahanan: Cozy Mom Life',
      debugShowCheckedModeBanner: false,
      theme: _buildCozyTheme(),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        child: body,
      ),
    );
  }
}

class _CozySplashView extends StatelessWidget {
  const _CozySplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CozyPalette.cream,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: CozyPalette.peach.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: CozyPalette.honeyWood.withValues(alpha: 0.4),
                    width: 2,
                  ),
                ),
                child: const Icon(
                  Icons.cottage_rounded,
                  size: 46,
                  color: CozyPalette.terracotta,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Tahanan',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Warming up your little home…',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                    ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 120,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(
                    minHeight: 6,
                    color: CozyPalette.terracotta,
                    backgroundColor: CozyPalette.softBorder,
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
