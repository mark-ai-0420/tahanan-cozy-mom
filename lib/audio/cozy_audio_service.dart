import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:tahanan_cozy_mom/models/game_state.dart';

/// Gentle, resilient audio service wrapping `audioplayers`.
///
/// Every platform audio and haptic operation is wrapped in `try/catch` so
/// widget tests, headless web sessions, and emulators without audio sinks never
/// crash or leak unhandled async exceptions.
class CozyAudioService {
  CozyAudioService({this.enablePlatformAudio = true});

  final bool enablePlatformAudio;

  static const int _sfxVoiceCount = 4;

  GameSettings _settings = const GameSettings();
  AudioPlayer? _bgmPlayer;
  AudioPlayer? _ambientPlayer;
  final List<AudioPlayer?> _sfxPool =
      List<AudioPlayer?>.filled(_sfxVoiceCount, null);
  int _nextSfxVoice = 0;

  bool _wantsBgm = false;
  bool _bgmHasStarted = false;
  bool _isBgmPlaying = false;
  String? _currentAmbientAsset;
  bool _isAmbientPlaying = false;
  bool _disposed = false;

  GameSettings get settings => _settings;
  bool get isBgmPlaying => _isBgmPlaying;

  Future<void> syncSettings(GameSettings settings) async {
    _settings = settings;
    if (!enablePlatformAudio || _disposed) return;

    try {
      final player = _bgmPlayer;
      if (player != null) {
        await player.setVolume(
          settings.bgmEnabled ? settings.bgmVolume.clamp(0.0, 1.0) : 0.0,
        );
      }
      if (!settings.bgmEnabled) {
        await _pauseBgmSafely();
      } else if (_wantsBgm && !_isBgmPlaying) {
        await startBgm();
      }

      if (!settings.ambientEnabled) {
        await _stopAmbientSafely();
      } else if (_ambientPlayer != null && _isAmbientPlaying) {
        await _ambientPlayer!.setVolume(_ambientVolume());
      }
    } catch (_) {
      // Safe no-op in environments without audio support.
    }
  }

  double _ambientVolume() => (_settings.bgmVolume * 0.45).clamp(0.0, 0.35);

  /// Plays a gentle ambient loop matched to weather & time of day.
  Future<void> syncAmbient(
    WeatherKind weather,
    double daylightFactor,
    bool enabled,
  ) async {
    if (!enablePlatformAudio || _disposed) return;
    if (!enabled || !_settings.ambientEnabled) {
      await _stopAmbientSafely();
      return;
    }

    final targetAsset = weather == WeatherKind.rainy
        ? 'audio/ambient_rain.wav'
        : daylightFactor >= 0.35
            ? 'audio/ambient_birds.wav'
            : 'audio/ambient_crickets.wav';

    try {
      final player = _ambientPlayer ??= AudioPlayer();
      final vol = _ambientVolume();
      if (_currentAmbientAsset == targetAsset && _isAmbientPlaying) {
        await player.setVolume(vol);
        return;
      }
      await player.stop();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(vol);
      await player.play(AssetSource(targetAsset));
      _currentAmbientAsset = targetAsset;
      _isAmbientPlaying = true;
    } catch (_) {
      _isAmbientPlaying = false;
      _currentAmbientAsset = null;
    }
  }

  Future<void> _stopAmbientSafely() async {
    try {
      if (_ambientPlayer != null && _isAmbientPlaying) {
        await _ambientPlayer!.stop();
      }
    } catch (_) {
      // Safe no-op.
    } finally {
      _isAmbientPlaying = false;
      _currentAmbientAsset = null;
    }
  }

  Future<void> startBgm() async {
    _wantsBgm = true;
    if (!enablePlatformAudio || _disposed || !_settings.bgmEnabled) return;
    if (_isBgmPlaying) return;

    try {
      final player = _bgmPlayer ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(_settings.bgmVolume.clamp(0.0, 1.0));
      if (_bgmHasStarted) {
        try {
          await player.resume();
          _isBgmPlaying = true;
          return;
        } catch (_) {
          // Fall through to fresh play() if resume is unsupported.
        }
      }
      await player.play(AssetSource('audio/bgm_lofi.wav'));
      _bgmHasStarted = true;
      _isBgmPlaying = true;
    } catch (_) {
      _isBgmPlaying = false;
    }
  }

  Future<void> stopBgm() async {
    _wantsBgm = false;
    if (!enablePlatformAudio || _disposed) return;
    await _pauseBgmSafely();
  }

  Future<void> _pauseBgmSafely() async {
    try {
      if (_bgmPlayer != null) {
        await _bgmPlayer!.pause();
      }
    } catch (_) {
      // Safe no-op.
    } finally {
      _isBgmPlaying = false;
    }
  }

  Future<void> _playHaptic({bool light = false}) async {
    if (!enablePlatformAudio || _disposed) return;
    try {
      if (light) {
        await HapticFeedback.lightImpact();
      } else {
        await HapticFeedback.selectionClick();
      }
    } catch (_) {
      // Safe no-op where haptics aren't supported.
    }
  }

  Future<void> _playSfx(
    String assetRelativePath, {
    double gain = 1.0,
    bool hapticSelection = false,
    bool hapticLight = false,
  }) async {
    if (hapticLight) {
      await _playHaptic(light: true);
    } else if (hapticSelection) {
      await _playHaptic();
    }
    if (!enablePlatformAudio || _disposed || !_settings.sfxEnabled) return;
    final volume = (_settings.sfxVolume * gain).clamp(0.0, 1.0);
    if (volume <= 0.001) return;

    try {
      final voiceIdx = _nextSfxVoice;
      _nextSfxVoice = (_nextSfxVoice + 1) % _sfxVoiceCount;
      final player = _sfxPool[voiceIdx] ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(volume);
      await player.stop();
      await player.play(AssetSource(assetRelativePath));
    } catch (_) {
      // Safe no-op on headless/unsupported backends or missing optional SFX.
    }
  }

  Future<void> playTap() =>
      _playSfx('audio/tap.wav', gain: 0.72, hapticSelection: true);
  Future<void> playSimmer() => _playSfx('audio/cook_simmer.wav', gain: 0.85);
  Future<void> playSuccess() =>
      _playSfx('audio/success_chime.wav', gain: 0.90, hapticLight: true);
  Future<void> playCoin() => _playSfx('audio/coin.wav', gain: 0.85);
  Future<void> playPhoneRing() => _playSfx('audio/phone_ring.wav', gain: 0.88);
  Future<void> playHeart() => _playSfx('audio/heart.wav', gain: 0.82);
  Future<void> playLevelUp() =>
      _playSfx('audio/level_up.wav', gain: 0.95, hapticLight: true);
  Future<void> playFridgePop() =>
      _playSfx('audio/fridge_pop.wav', gain: 0.78, hapticSelection: true);
  Future<void> playEggRoll() =>
      _playSfx('audio/egg_roll.wav', gain: 0.75, hapticSelection: true);
  Future<void> playPaperStamp() =>
      _playSfx('audio/paper_stamp.wav', gain: 0.84, hapticLight: true);
  Future<void> playWoodThud() =>
      _playSfx('audio/wood_thud.wav', gain: 0.80, hapticSelection: true);

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _wantsBgm = false;
    _bgmHasStarted = false;
    _isBgmPlaying = false;
    _isAmbientPlaying = false;
    _currentAmbientAsset = null;
    if (!enablePlatformAudio) return;

    try {
      await _bgmPlayer?.dispose();
    } catch (_) {}
    try {
      await _ambientPlayer?.dispose();
    } catch (_) {}
    for (var i = 0; i < _sfxPool.length; i++) {
      try {
        await _sfxPool[i]?.dispose();
      } catch (_) {}
      _sfxPool[i] = null;
    }
    _bgmPlayer = null;
    _ambientPlayer = null;
  }
}
