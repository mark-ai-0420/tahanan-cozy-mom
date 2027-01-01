import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahanan_cozy_mom/models/game_state.dart';

/// Minimal key-value storage abstraction allowing deterministic unit tests
/// alongside [SharedPreferences] in production.
abstract class SaveKeyValueStore {
  String? getString(String key);
  Future<bool> setString(String key, String value);
  Future<bool> remove(String key);
}

/// Default adapter backed by Flutter's [SharedPreferences].
class SharedPreferencesSaveStore implements SaveKeyValueStore {
  SharedPreferencesSaveStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<bool> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<bool> remove(String key) => _prefs.remove(key);
}

/// Result of attempting to load persisted state.
class SaveLoadResult {
  const SaveLoadResult({
    this.state,
    this.recoveredFromBackup = false,
    this.hadSavedData = false,
  });

  final GameState? state;
  final bool recoveredFromBackup;
  final bool hadSavedData;
}

/// Atomic dual-key save repository (`tahanan_save_v1` + `tahanan_save_v1_backup`).
/// Never throws on malformed or corrupted JSON — falls back to backup, then null.
class SaveRepository {
  SaveRepository({
    SaveKeyValueStore? store,
    SharedPreferences? prefs,
    DateTime Function()? clock,
  })  : _store =
            store ?? (prefs != null ? SharedPreferencesSaveStore(prefs) : null),
        _clock = clock ?? DateTime.now;

  static const String primaryKey = 'tahanan_save_v1';
  static const String backupKey = 'tahanan_save_v1_backup';

  SaveKeyValueStore? _store;
  final DateTime Function() _clock;
  DateTime? _lastSaveTimestamp;
  bool _lastLoadRecoveredFromBackup = false;
  Future<void> _saveChain = Future<void>.value();

  DateTime? get lastSaveTimestamp => _lastSaveTimestamp;
  bool get lastLoadRecoveredFromBackup => _lastLoadRecoveredFromBackup;

  Future<SaveKeyValueStore> _ensureStore() async {
    if (_store != null) return _store!;
    final prefs = await SharedPreferences.getInstance();
    _store = SharedPreferencesSaveStore(prefs);
    return _store!;
  }

  /// Checks whether either primary or backup holds a non-empty readable save.
  Future<bool> hasSavedGame() async {
    try {
      final store = await _ensureStore();
      return _tryDecode(store.getString(primaryKey)) != null ||
          _tryDecode(store.getString(backupKey)) != null;
    } catch (_) {
      return false;
    }
  }

  /// Atomically promotes the previous valid primary into backup, then writes
  /// the new JSON payload to primary (and seeds backup if empty).
  /// Serialized via [_saveChain] so concurrent saves never interleave.
  Future<bool> save(GameState state) {
    final completer = _saveChain.then((_) => _writeSave(state));
    _saveChain = completer.then((_) {}, onError: (_) {});
    return completer;
  }

  Future<bool> _writeSave(GameState state) async {
    try {
      final store = await _ensureStore();
      final encoded = jsonEncode(state.toJson());

      final currentPrimary = store.getString(primaryKey);
      if (currentPrimary != null && _tryDecode(currentPrimary) != null) {
        await store.setString(backupKey, currentPrimary);
      }

      final primaryWritten = await store.setString(primaryKey, encoded);
      final currentBackup = store.getString(backupKey);
      if (currentBackup == null || _tryDecode(currentBackup) == null) {
        await store.setString(backupKey, encoded);
      }

      if (primaryWritten) {
        _lastSaveTimestamp = _clock();
      }
      return primaryWritten;
    } catch (_) {
      return false;
    }
  }

  /// Loads state from primary key, transparently recovering from backup when
  /// the primary payload is missing or corrupted. Never throws.
  Future<SaveLoadResult> load() async {
    try {
      await _saveChain;
      final store = await _ensureStore();
      final primaryRaw = store.getString(primaryKey);
      final backupRaw = store.getString(backupKey);
      final hadAny =
          (primaryRaw != null && primaryRaw.isNotEmpty) ||
          (backupRaw != null && backupRaw.isNotEmpty);

      final primaryState = _tryDecode(primaryRaw);
      if (primaryState != null) {
        _lastLoadRecoveredFromBackup = false;
        return SaveLoadResult(
          state: primaryState,
          recoveredFromBackup: false,
          hadSavedData: true,
        );
      }

      final backupState = _tryDecode(backupRaw);
      if (backupState != null) {
        _lastLoadRecoveredFromBackup = true;
        // Self-heal primary using the healthy backup snapshot.
        try {
          await store.setString(primaryKey, jsonEncode(backupState.toJson()));
        } catch (_) {
          // Non-fatal self-heal failure.
        }
        return SaveLoadResult(
          state: backupState,
          recoveredFromBackup: true,
          hadSavedData: true,
        );
      }

      _lastLoadRecoveredFromBackup = false;
      return SaveLoadResult(state: null, hadSavedData: hadAny);
    } catch (_) {
      _lastLoadRecoveredFromBackup = false;
      return const SaveLoadResult(state: null, hadSavedData: false);
    }
  }

  /// Clears both primary and backup slots after pending saves settle.
  Future<void> clear() async {
    final op = _saveChain.then((_) async {
      try {
        final store = await _ensureStore();
        await store.remove(primaryKey);
        await store.remove(backupKey);
        _lastSaveTimestamp = null;
        _lastLoadRecoveredFromBackup = false;
      } catch (_) {
        // Ignore storage clear errors so reset remains safe.
      }
    });
    _saveChain = op;
    await op;
  }

  GameState? _tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = decoded.map((k, v) => MapEntry(k.toString(), v));
      if (!map.containsKey('momStats') ||
          !map.containsKey('finance') ||
          !map.containsKey('day') ||
          !map.containsKey('placedFurniture')) {
        return null;
      }
      return GameState.fromJson(map);
    } catch (_) {
      return null;
    }
  }
}
