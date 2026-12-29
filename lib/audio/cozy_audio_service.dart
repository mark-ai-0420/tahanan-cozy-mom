import 'package:audioplayers/audioplayers.dart';
import 'package:tahanan_cozy_mom/models/game_state.dart';

/// Gentle, resilient audio service wrapping `audioplayers`.
///
/// Every platform audio operation is wrapped in `try/catch` so widget tests,
/// headless web sessions, and emulators without audio sinks never crash or
/// leak unhandled async exceptions.
class CozyAudioService {
  CozyAudioService({this.enablePlatformAudio = true});

  final bool enablePlatformAudio;

  GameSettings _settings = const GameSettings();
  AudioPlayer? _bgmPlayer;
  AudioPlayer? _sfxPlayer;
  bool _wantsBgm = false;
  bool _isBgmPlaying = false;
  bool _disposed = false;

  GameSettings get settings => _settings;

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
    } catch (_) {
      // Safe no-op in environments without audio support.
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
      await player.play(AssetSource('audio/bgm_lofi.wav'));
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
        await _bgmPlayer!.stop();
      }
    } catch (_) {
      // Safe no-op.
    } finally {
      _isBgmPlaying = false;
    }
  }

  Future<void> _playSfx(String assetRelativePath, {double gain = 1.0}) async {
    if (!enablePlatformAudio || _disposed || !_settings.sfxEnabled) return;
    final volume = (_settings.sfxVolume * gain).clamp(0.0, 1.0);
    if (volume <= 0.001) return;

    try {
      final player = _sfxPlayer ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(volume);
      await player.stop();
      await player.play(AssetSource(assetRelativePath));
    } catch (_) {
      // Safe no-op on headless/unsupported backends.
    }
  }

  Future<void> playTap() => _playSfx('audio/tap.wav', gain: 0.72);
  Future<void> playSimmer() => _playSfx('audio/cook_simmer.wav', gain: 0.85);
  Future<void> playSuccess() => _playSfx('audio/success_chime.wav', gain: 0.90);
  Future<void> playCoin() => _playSfx('audio/coin.wav', gain: 0.85);
  Future<void> playPhoneRing() => _playSfx('audio/phone_ring.wav', gain: 0.88);
  Future<void> playHeart() => _playSfx('audio/heart.wav', gain: 0.82);
  Future<void> playLevelUp() => _playSfx('audio/level_up.wav', gain: 0.95);

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _wantsBgm = false;
    _isBgmPlaying = false;
    if (!enablePlatformAudio) return;

    try {
      await _bgmPlayer?.dispose();
    } catch (_) {}
    try {
      await _sfxPlayer?.dispose();
    } catch (_) {}
    _bgmPlayer = null;
    _sfxPlayer = null;
  }
}
