import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';

/// Core simulation engine and reactive state controller for Tahanan: Cozy Mom Life.
class GameController extends ChangeNotifier {
  GameController({
    SaveRepository? repository,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        _repository = repository ?? SaveRepository(clock: clock ?? DateTime.now),
        _state = GameState.initial();

  final SaveRepository _repository;
  final DateTime Function() _clock;

  GameState _state;
  bool _isLoaded = false;
  bool _hasSavedGame = false;
  FurnitureCatalogItem? _previewFurniture;
  SurfaceStyle? _previewSurface;
  String? _lastFeedbackMessage;
  DateCutsceneScript? _activeDateCutscene;
  AwaySummaryData? _pendingAwaySummary;
  double _minuteFraction = 0.0;
  int _idCounter = 1;
  MomActivity _momActivity = MomActivity.idle;
  String? _momSpeechBubble;
  (double, double)? _momTargetGrid;

  static const Set<String> _herbBonusPlantItemIds = {
    'malunggay_pot',
    'balcony_herb_garden',
    'potted_malunggay',
    'balcony_herb_planter',
  };

  static const int _maxMessages = 80;
  static const int _maxMemories = 60;

  // --- Public Getters ---

  GameState get state => _state;
  bool get isLoaded => _isLoaded;
  bool get hasSavedGame => _hasSavedGame;
  bool get hasLaptop => AppliancesCatalog.hasLaptop(_state.ownedApplianceIds);
  bool get isCozyCheckInMode =>
      _state.settings.pacingMode == GamePacingMode.cozyCheckIn;
  AwaySummaryData? get pendingAwaySummary => _pendingAwaySummary;
  List<RoomId> get unlockedRooms => _state.houseTier.unlockedRooms;
  MomActivity get momActivity => _momActivity;
  String? get momSpeechBubble => _momSpeechBubble;
  (double, double)? get momTargetGrid => _momTargetGrid;

  double get cookingSweetSpotBonus =>
      AppliancesCatalog.cookingSweetSpotBonus(_state.ownedApplianceIds);
  bool get canRequestBudgetToday => _state.phone.canRequestBudgetToday;
  int get remainingPabiliToday => _state.phone.remainingPabiliToday;
  bool get canMissYouToday => _state.phone.canMissYouToday;
  int get remainingFocusClaimsToday => _state.remainingFocusClaimsToday;
  bool get canClaimFocusToday => _state.canClaimFocusToday;
  int get unpaidDueSoonTotal => _state.unpaidDueSoonTotal;
  int get safeToSpendCash => _state.safeToSpendCash;

  void dismissAwaySummary() {
    if (_pendingAwaySummary == null) return;
    _pendingAwaySummary = null;
    notifyListeners();
  }

  /// Husband daily schedule unified with [PhoneState.husbandAtWork] (485..1014).
  HusbandActivity get husbandActivity {
    final m = _state.minuteOfDay.clamp(0, 1439);
    if (m < 470) return HusbandActivity.morningHome;
    if (m < 485) return HusbandActivity.leavingForWork;
    if (m < 1015) return HusbandActivity.atWork;
    if (m < 1030) return HusbandActivity.returningHome;
    return HusbandActivity.eveningHome;
  }

  /// Updates Mom's transient live-activity animation & bubble without persisting.
  void setMomActivity(
    MomActivity activity, {
    String? speechBubble,
    (double, double)? targetGrid,
  }) {
    _momActivity = activity;
    _momSpeechBubble = speechBubble;
    _momTargetGrid = targetGrid;
    notifyListeners();
  }

  /// Sum of warmth points from placed furniture, owned appliances, and applied surfaces.
  int get homeWarmthScore {
    var total = 0;
    for (final placed in _state.placedFurniture) {
      if (placed.isAppliance) {
        total += AppliancesCatalog.byId(placed.itemId)?.warmthPoints ?? 8;
      } else {
        total += FurnitureCatalog.byId(placed.itemId)?.warmthPoints ?? 4;
      }
    }
    for (final appId in _state.ownedApplianceIds) {
      final alreadyPlaced = _state.placedFurniture.any(
        (p) => p.isAppliance && p.itemId == appId,
      );
      if (!alreadyPlaced) {
        total += AppliancesCatalog.byId(appId)?.warmthPoints ?? 8;
      }
    }
    for (final room in unlockedRooms) {
      final wallId = _state.roomWallpapers[room];
      final floorId = _state.roomFloorings[room];
      if (wallId != null) {
        total += FurnitureCatalog.surfaceById(wallId)?.warmthPoints ?? 0;
      }
      if (floorId != null) {
        total += FurnitureCatalog.surfaceById(floorId)?.warmthPoints ?? 0;
      }
    }
    return total;
  }

  int get unreadMessagesCount =>
      _state.phone.messages.where((m) => !m.isFromPlayer && !m.isRead).length;

  bool get hasIncomingCall => _state.phone.activeIncomingCall != null;

  int get pendingBillsCount =>
      _state.finance.bills.where((b) => !b.isPaid).length;

  int get unpackedGroceryCount => _state.storage.unpackedCount;

  /// Aggregated missing grocery quantities required for all pinned recipes.
  Map<String, int> get missingIngredientsForPinnedRecipes {
    final needed = <String, int>{};
    for (final recipeId in _state.finance.pinnedRecipeIds) {
      final recipe = RecipesCatalog.byId(recipeId);
      if (recipe == null) continue;
      recipe.ingredients.forEach((itemId, qty) {
        needed[itemId] = (needed[itemId] ?? 0) + qty;
      });
    }
    final missing = <String, int>{};
    needed.forEach((itemId, qty) {
      final have = _state.pantry[itemId] ?? 0;
      if (qty > have) {
        missing[itemId] = qty - have;
      }
    });
    return missing;
  }

  /// Formatted 12-hour clock label (e.g. "7:00 AM", "5:00 PM").
  String get timeOfDayLabel {
    final total = _state.minuteOfDay.clamp(0, 1439);
    final hour24 = total ~/ 60;
    final minute = total % 60;
    final suffix = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final minuteStr = minute.toString().padLeft(2, '0');
    return '$hour12:$minuteStr $suffix';
  }

  /// Smooth daylight brightness factor: 0.0 (cozy night) .. 1.0 (sunny noon).
  double get daylightFactor {
    final m = _state.minuteOfDay.toDouble().clamp(0.0, 1439.0);
    if (m < 330) return 0.0; // Before 5:30 AM
    if (m < 510) return ((m - 330) / 180.0) * 0.85; // Dawn -> 8:30 AM
    if (m < 720) return 0.85 + ((m - 510) / 210.0) * 0.15; // Morning -> Noon
    if (m < 960) return 1.0 - ((m - 720) / 240.0) * 0.15; // Noon -> 4:00 PM
    if (m < 1110) {
      return 0.85 - ((m - 960) / 150.0) * 0.55; // Golden hour -> 6:30 PM
    }
    if (m < 1230) return 0.30 - ((m - 1110) / 120.0) * 0.30; // Dusk -> 8:30 PM
    return 0.0;
  }

  FurnitureCatalogItem? get previewFurniture => _previewFurniture;
  SurfaceStyle? get previewSurface => _previewSurface;
  DateTime? get lastSaveTimestamp => _repository.lastSaveTimestamp;
  String? get lastFeedbackMessage => _lastFeedbackMessage;
  DateCutsceneScript? get activeDateCutscene => _activeDateCutscene;

  String get saveStatusText {
    if (_repository.lastLoadRecoveredFromBackup &&
        _repository.lastSaveTimestamp == null) {
      return 'Recovered from backup';
    }
    final ts = _repository.lastSaveTimestamp;
    if (ts == null) return 'Auto-save ready';
    final diff = _clock().difference(ts);
    if (diff.inSeconds < 10) return 'Saved just now';
    if (diff.inMinutes < 1) return 'Saved ${diff.inSeconds}s ago';
    if (diff.inHours < 1) return 'Saved ${diff.inMinutes}m ago';
    return 'Saved ${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';
  }

  void clearFeedback() {
    _lastFeedbackMessage = null;
    notifyListeners();
  }

  void clearDateCutscene() {
    _activeDateCutscene = null;
    notifyListeners();
  }

  // --- Lifecycle ---

  Future<void> loadGame() async {
    final result = await _repository.load();
    _pendingAwaySummary = null;
    if (result.state != null) {
      _state = result.state!;
      _hasSavedGame = true;
      if (result.recoveredFromBackup) {
        _lastFeedbackMessage =
            'Restored your cozy home from backup safely.';
      }
      _isLoaded = true;
      if (_state.settings.pacingMode == GamePacingMode.cozyCheckIn &&
          _state.lastActiveEpochMs > 0) {
        applyRealTimeCheckIn();
      }
    } else {
      _state = GameState.initial();
      _hasSavedGame = false;
      _isLoaded = true;
    }
    notifyListeners();
  }

  Future<void> startNewFamily({
    required String momName,
    required String toddlerName,
    required String husbandName,
    required String outfitColorHex,
    GamePacingMode pacingMode = GamePacingMode.playableDays,
  }) async {
    final cleanMom = momName.trim().isEmpty ? 'Maya' : momName.trim();
    final cleanToddler =
        toddlerName.trim().isEmpty ? 'Milo' : toddlerName.trim();
    final cleanHusband =
        husbandName.trim().isEmpty ? 'Paolo' : husbandName.trim();
    final now = _clock();

    final baseState = GameState.initial(
      momName: cleanMom,
      toddlerName: cleanToddler,
      husbandName: cleanHusband,
      outfitColorHex: outfitColorHex,
      hasCompletedOnboarding: true,
    );
    _state = baseState.copyWith(
      settings: baseState.settings.copyWith(pacingMode: pacingMode),
      lastActiveEpochMs: now.millisecondsSinceEpoch,
      checkInClockOffsetMinutes: 0,
    );
    _previewFurniture = null;
    _previewSurface = null;
    _activeDateCutscene = null;
    _pendingAwaySummary = null;
    _minuteFraction = 0.0;
    _momActivity = MomActivity.idle;
    _momSpeechBubble = null;
    _momTargetGrid = null;

    if (pacingMode == GamePacingMode.cozyCheckIn) {
      final nowMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
      _state = _state.copyWith(minuteOfDay: nowMinute);
      _applyTimeOfDayTriggers(nowMinute);
    }

    _lastFeedbackMessage = 'Welcome home to Tahanan, $cleanMom! 🏡';
    _hasSavedGame = true;
    _isLoaded = true;
    notifyListeners();
    await _repository.save(_state);
  }

  Future<void> saveNow() async {
    _state = _state.copyWith(
      lastActiveEpochMs: _clock().millisecondsSinceEpoch,
    );
    await _repository.save(_state);
    notifyListeners();
  }

  Future<void> resetGame() async {
    await _repository.clear();
    _state = GameState.initial();
    _previewFurniture = null;
    _previewSurface = null;
    _activeDateCutscene = null;
    _pendingAwaySummary = null;
    _hasSavedGame = false;
    _minuteFraction = 0.0;
    _momActivity = MomActivity.idle;
    _momSpeechBubble = null;
    _momTargetGrid = null;
    _lastFeedbackMessage = 'Fresh start ready!';
    notifyListeners();
  }

  // --- Cozy Check-In & Companion Mode ---

  void setPacingMode(GamePacingMode mode) {
    final now = _clock();
    _state = _state.copyWith(
      settings: _state.settings.copyWith(pacingMode: mode),
      lastActiveEpochMs: now.millisecondsSinceEpoch,
      checkInClockOffsetMinutes: 0,
    );
    if (mode == GamePacingMode.cozyCheckIn) {
      final nowMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
      _state = _state.copyWith(minuteOfDay: nowMinute, isPaused: false);
      _applyTimeOfDayTriggers(nowMinute);
      _lastFeedbackMessage =
          'Cozy Check-In active — synced to your local clock! 🕰️';
    } else {
      _lastFeedbackMessage = 'Playable Days mode active (~6 min/day)! ☀️';
    }
    _commit();
  }

  /// Resets any Cozy Check-In period skip offset back to the real local clock.
  void syncCheckInClockNow() {
    final now = _clock();
    final nowMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
    _state = _state.copyWith(
      minuteOfDay: nowMinute,
      checkInClockOffsetMinutes: 0,
      lastActiveEpochMs: now.millisecondsSinceEpoch,
    );
    _applyTimeOfDayTriggers(nowMinute);
    _lastFeedbackMessage = 'Synced to your local clock ($timeOfDayLabel) 🕰️';
    _commit(timestampOverride: now);
  }

  /// Cycles ambient weather (`sunny -> breezy -> rainy -> sunny`).
  WeatherKind cycleWeather() {
    final values = WeatherKind.values;
    final next = values[(_state.weather.index + 1) % values.length];
    _state = _state.copyWith(weather: next);
    if (next == WeatherKind.rainy) {
      final watered = _autoWaterBalconyPlantsForRain();
      _lastFeedbackMessage = watered > 0
          ? 'Gentle rain arrived! Balcony plants watered ($watered) 🌧️🌿'
          : 'Cozy rainy weather outside 🌧️';
    } else {
      _lastFeedbackMessage = 'Weather shifted to ${next.label} ${next.emoji}';
    }
    _commit();
    return next;
  }

  /// Syncs the game to the real wall clock in Cozy Check-In mode and prepares
  /// a gentle welcome-back recap when returning after 30+ minutes or a new day.
  AwaySummaryData? applyRealTimeCheckIn({DateTime? nowOverride}) {
    final now = nowOverride ?? _clock();
    final nowMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
    final lastEpoch = _state.lastActiveEpochMs;
    if (lastEpoch <= 0) {
      _state = _state.copyWith(
        minuteOfDay: nowMinute,
        checkInClockOffsetMinutes: 0,
        lastActiveEpochMs: now.millisecondsSinceEpoch,
      );
      _applyTimeOfDayTriggers(nowMinute);
      return null;
    }

    final energyBeforeAway = _state.momStats.energy;
    final lastActive = DateTime.fromMillisecondsSinceEpoch(lastEpoch);
    final isBackwardJump = now.isBefore(lastActive);
    final elapsedMins = isBackwardJump
        ? 0
        : now.difference(lastActive).inMinutes.clamp(0, 100000);
    final daysPassed = isBackwardJump
        ? 0
        : DateTime(now.year, now.month, now.day)
            .difference(
              DateTime(lastActive.year, lastActive.month, lastActive.day),
            )
            .inDays
            .clamp(0, 14);

    if (daysPassed > 0) {
      for (var i = 0; i < daysPassed; i++) {
        _rolloverDay();
      }
      // Keep the Welcome Back modal as center stage instead of Day Summary.
      _state = _state.copyWith(
        showDaySummary: false,
        checkInClockOffsetMinutes: 0,
      );
    }

    final targetMinute = daysPassed > 0 || elapsedMins >= 30 || isBackwardJump
        ? nowMinute
        : (nowMinute + _state.checkInClockOffsetMinutes).clamp(0, 1439);

    _state = _state.copyWith(
      minuteOfDay: targetMinute,
      checkInClockOffsetMinutes:
          daysPassed > 0 || elapsedMins >= 30 || isBackwardJump
              ? 0
              : _state.checkInClockOffsetMinutes,
      isPaused: false,
      lastActiveEpochMs: now.millisecondsSinceEpoch,
    );
    final didTrigger = _applyTimeOfDayTriggers(targetMinute);

    if (elapsedMins < 30 && daysPassed == 0) {
      if (didTrigger || isBackwardJump) {
        _commit(timestampOverride: now);
      }
      return null;
    }

    final highlights = <String>[];

    // Gently restore Mom energy (comparing against pre-rollover energy across midnight).
    final mom = _state.momStats;
    final targetEnergy =
        (mom.energy + (elapsedMins / 3.0).round()).clamp(0.0, mom.maxEnergy);
    final energyRestored =
        (targetEnergy - energyBeforeAway).round().clamp(0, 200);
    if (energyRestored > 0) {
      highlights.add('Rested and recovered +$energyRestored energy');
    }

    // Keep Milo calm & rested (returning from work never feels punishing).
    final t = _state.toddler;
    _state = _state.copyWith(
      momStats: mom.copyWith(energy: targetEnergy),
      toddler: t.copyWith(
        tummy: t.tummy < 45.0 ? 45.0 : t.tummy,
        freshness: t.freshness < 45.0 ? 45.0 : t.freshness,
        joy: t.joy < 45.0 ? 45.0 : t.joy,
      ),
    );

    // Scale auto-cleaned chores cleanly up to remaining sweep/tidy chores.
    var choresAutoCleaned = 0;
    final hasRoboWalis = AppliancesCatalog.hasAutoClean(
      _state.ownedApplianceIds,
    );
    if (elapsedMins >= 60 && (hasRoboWalis || elapsedMins >= 180)) {
      final maxClean = hasRoboWalis
          ? (elapsedMins ~/ 120).clamp(1, 3)
          : (elapsedMins ~/ 180).clamp(1, 2);
      for (var i = 0; i < maxClean; i++) {
        if (_completeOneAutoCleanChore(byRoboWalis: hasRoboWalis)) {
          choresAutoCleaned++;
        } else {
          break;
        }
      }
      if (choresAutoCleaned > 0) {
        highlights.add(
          hasRoboWalis
              ? 'Robo-Walis tidied $choresAutoCleaned spot${choresAutoCleaned == 1 ? '' : 's'} while you were away'
              : 'Home stayed tidy ($choresAutoCleaned chore${choresAutoCleaned == 1 ? '' : 's'} done)',
        );
      }
    }

    // Only harvest +1 fresh malunggay into bayong if an herb plant is placed or owned.
    var herbsHarvested = 0;
    final hasHerbPlant = _state.placedFurniture
            .any((f) => _herbBonusPlantItemIds.contains(f.itemId)) ||
        _state.ownedFurnitureIds.any(_herbBonusPlantItemIds.contains);
    if (elapsedMins >= 120 && hasHerbPlant) {
      final updatedBag = Map<String, int>.from(_state.storage.unpackedBag);
      updatedBag['malunggay'] = (updatedBag['malunggay'] ?? 0) + 1;
      final baseStorage = _state.storage.copyWith(
        unpackedBag: updatedBag,
        restockRewardEligible: true,
      );
      final updatedStorage = baseStorage.copyWith(
        neatnessScore: _computeNeatnessScore(baseStorage),
      );
      _state = _state.copyWith(
        storage: updatedStorage,
        pantry: _recomputePantryFromStorage(updatedStorage),
      );
      herbsHarvested = 1;
      highlights.add('Fresh malunggay leaves sprouted (+1)');
    }

    if (daysPassed > 0) {
      highlights.add(
        daysPassed == 1
            ? 'New day started with fresh Suki deals!'
            : '$daysPassed cozy days passed — fresh Suki deals await!',
      );
    }

    if (highlights.isEmpty) {
      highlights.add('Everything at home stayed warm & peaceful');
    }

    _pendingAwaySummary = AwaySummaryData(
      elapsedMinutes: elapsedMins,
      daysPassed: daysPassed,
      choresAutoCleaned: choresAutoCleaned,
      herbsHarvested: herbsHarvested,
      energyRestored: energyRestored,
      newTimeLabel: timeOfDayLabel,
      highlights: highlights,
    );

    _commit(timestampOverride: now);
    return _pendingAwaySummary;
  }

  /// Jumps forward to the next Cozy Check-In milestone, or opens Day Summary after 8:00 PM.
  void advanceCheckInPeriod() {
    final m = _state.minuteOfDay;
    int nextMinute;
    if (m < 480) {
      nextMinute = 480;
    } else if (m < 750) {
      nextMinute = 750;
    } else if (m < 1020) {
      nextMinute = 1020;
    } else if (m < 1200) {
      nextMinute = 1200;
    } else {
      endDayEarly();
      return;
    }
    final now = _clock();
    final nowMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
    _state = _state.copyWith(
      minuteOfDay: nextMinute,
      checkInClockOffsetMinutes: (nextMinute - nowMinute).clamp(-1439, 1439),
    );
    _applyTimeOfDayTriggers(nextMinute);
    _lastFeedbackMessage = 'Skipped ahead to $timeOfDayLabel ✨';
    _commit(timestampOverride: now);
  }

  /// Grants cozy rewards when completing a MacBook/desktop companion focus timer.
  /// Enforces a 4/day soft cap and >=50% elapsed time when [elapsedSeconds] is supplied.
  bool completeFocusSession({required int minutes, int? elapsedSeconds}) {
    if (!_state.canClaimFocusToday) {
      _lastFeedbackMessage =
          'Daily focus rewards claimed (${GameState.maxFocusClaimsPerDay}/${GameState.maxFocusClaimsPerDay} today)! Rest well ☕';
      notifyListeners();
      return false;
    }
    final safeMins = minutes.clamp(1, 180);
    if (elapsedSeconds != null && elapsedSeconds < safeMins * 30) {
      _lastFeedbackMessage =
          'Keep focusing a little longer — claim unlocks at 50% time! ⏱️';
      notifyListeners();
      return false;
    }

    final xp = (safeMins * 2).clamp(15, 90);
    final cash = (safeMins * 6).clamp(50, 300);
    final mom = _state.momStats;
    _state = _state.copyWith(
      momStats: mom.copyWith(
        energy: (mom.energy + 20.0).clamp(0.0, mom.maxEnergy),
      ),
      focusSessionsCompleted: _state.focusSessionsCompleted + 1,
      focusClaimsToday: _state.focusClaimsToday + 1,
    );
    _earnCash(
      cash,
      title: 'Cozy Focus (${safeMins}m)',
      category: 'Focus',
    );
    _grantXp(xp);
    _lastFeedbackMessage = 'Cozy focus complete! +₱$cash & +$xp XP ☕✨';
    _commit();
    return true;
  }

  // --- Time & Simulation Tick ---

  void tick(double dtSeconds) {
    if (dtSeconds <= 0 || _state.isPaused || _state.showDaySummary) return;

    final scaledDt = dtSeconds * _state.speedMultiplier;
    var changed = false;
    var persist = false;

    // Robo-Walis gentle background auto-cleaning.
    if (AppliancesCatalog.hasAutoClean(_state.ownedApplianceIds)) {
      final hasCleanable = _state.chores.any(
        (c) =>
            !c.isCompleted &&
            (c.type == ChoreType.sweepFloor || c.type == ChoreType.tidyToys),
      );
      if (hasCleanable) {
        final newBuffer = _state.roboWalisAutoCleanBuffer + scaledDt;
        if (newBuffer >= 12.0) {
          _state = _state.copyWith(roboWalisAutoCleanBuffer: 0.0);
          _completeOneRoboWalisChore();
          changed = true;
          persist = true;
        } else {
          _state = _state.copyWith(roboWalisAutoCleanBuffer: newBuffer);
        }
      }
    }

    if (isCozyCheckInMode) {
      final now = _clock();
      final lastEpoch = _state.lastActiveEpochMs;
      if (lastEpoch > 0) {
        final lastActive = DateTime.fromMillisecondsSinceEpoch(lastEpoch);
        final calendarChanged = now.isAfter(lastActive) &&
            (now.day != lastActive.day ||
                now.month != lastActive.month ||
                now.year != lastActive.year);
        if (calendarChanged) {
          _rolloverDay();
          final nowMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
          _state = _state.copyWith(
            showDaySummary: false,
            minuteOfDay: nowMinute,
            checkInClockOffsetMinutes: 0,
            lastActiveEpochMs: now.millisecondsSinceEpoch,
          );
          _applyTimeOfDayTriggers(nowMinute);
          notifyListeners();
          unawaited(_repository.save(_state));
          return;
        }
      }

      final baseMinute = (now.hour * 60 + now.minute).clamp(0, 1439);
      final targetMinute =
          (baseMinute + _state.checkInClockOffsetMinutes).clamp(0, 1439);
      if (targetMinute != _state.minuteOfDay) {
        _state = _state.copyWith(
          minuteOfDay: targetMinute,
          lastActiveEpochMs: now.millisecondsSinceEpoch,
        );
        final didTrigger = _applyTimeOfDayTriggers(targetMinute);
        changed = true;
        persist = didTrigger || true;
      }
      if (changed) {
        notifyListeners();
        if (persist) {
          unawaited(_repository.save(_state));
        }
      }
      return;
    }

    // Playable Days pace: ~6.0 real minutes per 7 AM–11 PM day (960 mins / 2.67 ≈ 360s).
    _minuteFraction += scaledDt * 2.67;

    if (_minuteFraction >= 1.0) {
      final minsToAdd = _minuteFraction.floor();
      _minuteFraction -= minsToAdd;
      final prevMinute = _state.minuteOfDay;
      final nextMinute = prevMinute + minsToAdd;

      // Very gentle drift (zero fail state — always cozy).
      final hoursPassed = minsToAdd / 60.0;
      final t = _state.toddler;
      _state = _state.copyWith(
        toddler: t.copyWith(
          tummy: (t.tummy - hoursPassed * 2.2).clamp(15.0, 100.0),
          nutrition: (t.nutrition - hoursPassed * 0.8).clamp(30.0, 100.0),
          freshness: (t.freshness - hoursPassed * 1.6).clamp(15.0, 100.0),
          joy: t.isNapping
              ? (t.joy + hoursPassed * 1.5).clamp(15.0, 100.0)
              : (t.joy - hoursPassed * 1.2).clamp(15.0, 100.0),
        ),
      );

      if (nextMinute >= 1380) {
        // 11:00 PM bedtime opens Day Summary while staying on Day N night.
        _prepareDaySummary();
        _state = _state.copyWith(
          lastActiveEpochMs: _clock().millisecondsSinceEpoch,
        );
        notifyListeners();
        unawaited(_repository.save(_state));
        return;
      }

      _state = _state.copyWith(minuteOfDay: nextMinute);
      changed = true;
      persist = _applyTimeOfDayTriggers(nextMinute) || persist;
    }

    if (changed) {
      notifyListeners();
      if (persist) {
        unawaited(_repository.save(_state));
      }
    }
  }

  /// Helper that immediately triggers a Robo-Walis auto-clean pass if owned.
  /// Returns the number of chores auto-cleaned.
  int triggerRoboWalisPass() {
    if (!AppliancesCatalog.hasAutoClean(_state.ownedApplianceIds)) return 0;
    var cleaned = 0;
    while (_completeOneRoboWalisChore()) {
      cleaned++;
    }
    if (cleaned > 0) {
      _lastFeedbackMessage =
          'Robo-Walis swept $cleaned spot${cleaned == 1 ? '' : 's'} clean! 🤖✨';
      _commit();
    }
    return cleaned;
  }

  void togglePause() {
    _state = _state.copyWith(isPaused: !_state.isPaused);
    _commit();
  }

  void setSpeed(int mult) {
    _state = _state.copyWith(speedMultiplier: mult.clamp(1, 3));
    _commit();
  }

  /// Opens the Day Summary journal at night (10:00 PM) without jumping the day yet.
  void endDayEarly() {
    _prepareDaySummary();
    _commit();
  }

  /// Closes the Day Summary journal and advances into the fresh next morning.
  void dismissDaySummary() {
    if (!_state.showDaySummary) return;
    _state = _state.copyWith(showDaySummary: false);
    _advanceToNextDay();
    _commit();
  }

  /// Sets the in-game clock minute directly (useful for night lighting checks & tests).
  void debugSetMinuteOfDay(int minute) {
    final clamped = minute.clamp(0, 1439);
    _state = _state.copyWith(minuteOfDay: clamped);
    _applyTimeOfDayTriggers(clamped);
    _commit();
  }

  /// Triggers an incoming husband call immediately if none is active.
  void triggerIncomingCallNow() {
    if (_state.phone.activeIncomingCall != null) return;
    final call = DialogueCatalog.incomingCallForDay(
      husbandName: _state.phone.husbandName,
      toddlerName: _state.toddler.name,
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      nextAnniversaryDay: _state.phone.nextAnniversaryDay,
    );
    _state = _state.copyWith(
      day1CallTriggered: _state.day == 1 ? true : _state.day1CallTriggered,
      phone: _state.phone.copyWith(
        activeIncomingCall: call,
        incomingCallCount: _state.phone.incomingCallCount + 1,
        lastIncomingCallDay: _state.day,
      ),
    );
    _lastFeedbackMessage = '${_state.phone.husbandName} is calling! 📞';
    _commit();
  }

  // --- Rooms & Live Decor Preview ---

  void setActiveRoom(RoomId room) {
    if (!unlockedRooms.contains(room)) {
      _lastFeedbackMessage =
          'Upgrade to ${room.requiredTier.label} to unlock ${room.label}.';
      notifyListeners();
      return;
    }
    if (_state.activeRoom == room) return;
    _state = _state.copyWith(activeRoom: room);
    _previewFurniture = null;
    _commit();
  }

  void setPreviewFurniture(FurnitureCatalogItem? item) {
    _previewFurniture = item;
    notifyListeners();
  }

  void setPreviewSurface(SurfaceStyle? style) {
    _previewSurface = style;
    notifyListeners();
  }

  void clearPreviews() {
    if (_previewFurniture == null && _previewSurface == null) return;
    _previewFurniture = null;
    _previewSurface = null;
    notifyListeners();
  }

  bool buyFurniture(String itemId, {int? preferredGx, int? preferredGy}) {
    final item = FurnitureCatalog.byId(itemId);
    if (item == null) return false;
    if (_state.momStats.level < item.unlockLevel) {
      _lastFeedbackMessage =
          'Unlocks at Mom Lv.${item.unlockLevel} for ${item.name}! ✨';
      notifyListeners();
      return false;
    }
    if (_state.finance.cash < item.price) {
      _lastFeedbackMessage = 'Need ₱${item.price} for ${item.name}.';
      notifyListeners();
      return false;
    }

    final owned = _state.ownedFurnitureIds.contains(item.id)
        ? _state.ownedFurnitureIds
        : [..._state.ownedFurnitureIds, item.id];

    // If the item's home room is still locked and it doesn't fit the active room,
    // purchase straight into Inventory (unplaced).
    if (!item.fitsInRoom(_state.activeRoom) &&
        !unlockedRooms.contains(item.room)) {
      _spendCash(item.price, title: 'Bought ${item.name}', category: 'Decor');
      _state = _state.copyWith(ownedFurnitureIds: owned);
      _grantXp(15);
      _advanceQuest('decor', 1);
      _previewFurniture = null;
      _lastFeedbackMessage =
          'Bought ${item.name} — saved in Inventory for ${item.room.label}! 🧺';
      _commit();
      return true;
    }

    final targetRoom = item.fitsInRoom(_state.activeRoom)
        ? _state.activeRoom
        : item.room;

    (int, int)? spot;
    if (preferredGx != null &&
        preferredGy != null &&
        preferredGx >= 0 &&
        preferredGy >= 0 &&
        preferredGx + item.width <= 6 &&
        preferredGy + item.height <= 6 &&
        !_hasCollision(
          targetRoom,
          preferredGx,
          preferredGy,
          item.width,
          item.height,
          itemId: item.id,
        )) {
      spot = (preferredGx, preferredGy);
    } else {
      spot = _findOpenCell(
        targetRoom,
        width: item.width,
        height: item.height,
        itemId: item.id,
      );
    }

    _spendCash(item.price, title: 'Bought ${item.name}', category: 'Decor');
    if (spot == null) {
      _state = _state.copyWith(ownedFurnitureIds: owned);
      _grantXp(15);
      _advanceQuest('decor', 1);
      _previewFurniture = null;
      _lastFeedbackMessage =
          'Bought ${item.name} — ${targetRoom.label} is full, saved in Inventory! 🧺';
      _commit();
      return true;
    }

    final instance = PlacedFurniture(
      instanceId: _nextId('furn'),
      itemId: item.id,
      room: targetRoom,
      gridX: spot.$1,
      gridY: spot.$2,
    );

    _state = _state.copyWith(
      ownedFurnitureIds: owned,
      placedFurniture: [..._state.placedFurniture, instance],
    );
    _grantXp(15);
    _advanceQuest('decor', 1);
    _previewFurniture = null;
    _lastFeedbackMessage = 'Placed ${item.name} in ${targetRoom.label}! ✨';
    _commit();
    return true;
  }

  bool buyAppliance(String applianceId) {
    final appliance = AppliancesCatalog.byId(applianceId);
    if (appliance == null) return false;
    if (_state.ownedApplianceIds.contains(applianceId)) {
      _lastFeedbackMessage = 'You already own ${appliance.name}.';
      notifyListeners();
      return false;
    }
    if (_state.momStats.level < appliance.unlockLevel) {
      _lastFeedbackMessage =
          'Unlocks at Mom Lv.${appliance.unlockLevel} for ${appliance.name}! ✨';
      notifyListeners();
      return false;
    }
    final credit = AppliancesCatalog.tradeInCredit(
      applianceId,
      _state.ownedApplianceIds,
    );
    final priceToPay = AppliancesCatalog.effectivePrice(
      applianceId,
      _state.ownedApplianceIds,
    );
    if (_state.finance.cash < priceToPay) {
      _lastFeedbackMessage = 'Need ₱$priceToPay for ${appliance.name}.';
      notifyListeners();
      return false;
    }

    final targetRoom = unlockedRooms.contains(appliance.room)
        ? appliance.room
        : RoomId.living;

    // Place cozy laptop right on the living room desk if present.
    (int, int)? spot;
    if (appliance.unlocksLaptop) {
      final desk = _state.placedFurniture.where(
        (f) => f.itemId == 'cozy_desk' && f.room == RoomId.living,
      );
      if (desk.isNotEmpty) {
        spot = (desk.first.gridX, desk.first.gridY);
      } else {
        spot = _findOpenCell(
          targetRoom,
          itemId: appliance.id,
          isAppliance: true,
        );
      }
    } else {
      spot = _findOpenCell(
        targetRoom,
        itemId: appliance.id,
        isAppliance: true,
      );
    }

    _spendCash(
      priceToPay,
      title: credit > 0
          ? 'Bought ${appliance.name} (₱$credit trade-in)'
          : 'Bought ${appliance.name}',
      category: 'Appliances',
    );
    final nextOwned = [..._state.ownedApplianceIds, appliance.id];
    if (spot == null) {
      _state = _state.copyWith(ownedApplianceIds: nextOwned);
      _grantXp(30);
      _advanceQuest('decor', 1);
      _lastFeedbackMessage = appliance.unlocksLaptop
          ? '${appliance.name} unlocked! Laptop hub open (saved in Inventory) 💻'
          : credit > 0
              ? 'Bought ${appliance.name} (saved ₱$credit trade-in)! Stored in Inventory.'
              : 'Bought ${appliance.name}! Stored in Inventory for ${targetRoom.label}.';
      _commit();
      return true;
    }

    final placed = PlacedFurniture(
      instanceId: _nextId('app'),
      itemId: appliance.id,
      room: targetRoom,
      gridX: spot.$1,
      gridY: spot.$2,
      isAppliance: true,
    );

    _state = _state.copyWith(
      ownedApplianceIds: nextOwned,
      placedFurniture: [..._state.placedFurniture, placed],
    );
    _grantXp(30);
    _advanceQuest('decor', 1);
    _lastFeedbackMessage = appliance.unlocksLaptop
        ? '${appliance.name} unlocked! Laptop hub is now open! 💻'
        : credit > 0
            ? '${appliance.name} added! Saved ₱$credit with trade-in! ✨'
            : '${appliance.name} added to ${targetRoom.label}!';
    _commit();
    return true;
  }

  bool buySurface(String styleId) {
    final style = FurnitureCatalog.surfaceById(styleId);
    if (style == null) return false;
    if (_state.ownedSurfaceIds.contains(styleId)) {
      return applySurface(_state.activeRoom, styleId);
    }
    if (_state.momStats.level < style.unlockLevel) {
      _lastFeedbackMessage =
          'Unlocks at Mom Lv.${style.unlockLevel} for ${style.name}! ✨';
      notifyListeners();
      return false;
    }
    if (_state.finance.cash < style.price) {
      _lastFeedbackMessage = 'Need ₱${style.price} for ${style.name}.';
      notifyListeners();
      return false;
    }

    _spendCash(style.price, title: 'Bought ${style.name}', category: 'Decor');
    final owned = [..._state.ownedSurfaceIds, style.id];
    _state = _state.copyWith(ownedSurfaceIds: owned);
    _applySurfaceInternal(_state.activeRoom, style);
    _previewSurface = null;
    _grantXp(12);
    _advanceQuest('decor', 1);
    _lastFeedbackMessage = 'Applied ${style.name}! 🏡';
    _commit();
    return true;
  }

  bool applySurface(RoomId room, String styleId) {
    final style = FurnitureCatalog.surfaceById(styleId);
    if (style == null || !_state.ownedSurfaceIds.contains(styleId)) {
      return false;
    }
    _applySurfaceInternal(room, style);
    _previewSurface = null;
    _lastFeedbackMessage = 'Switched ${room.label} to ${style.name}.';
    _commit();
    return true;
  }

  bool placeOrMoveFurniture(String instanceId, int gx, int gy) {
    final idx = _state.placedFurniture.indexWhere(
      (f) => f.instanceId == instanceId,
    );
    if (idx < 0) return false;
    final target = _state.placedFurniture[idx];
    final clampedX = gx.clamp(0, 5);
    final clampedY = gy.clamp(0, 5);

    final item =
        target.isAppliance ? null : FurnitureCatalog.byId(target.itemId);
    final w = item?.width ?? 1;
    final h = item?.height ?? 1;
    final effW = target.rotationQuarterTurns % 2 == 0 ? w : h;
    final effH = target.rotationQuarterTurns % 2 == 0 ? h : w;

    if (clampedX + effW > 6 || clampedY + effH > 6) {
      _lastFeedbackMessage = 'Keep furniture inside the cozy 6×6 room.';
      notifyListeners();
      return false;
    }

    final overlaps = _hasCollision(
      target.room,
      clampedX,
      clampedY,
      effW,
      effH,
      ignoreInstanceId: instanceId,
      itemId: target.itemId,
      isAppliance: target.isAppliance,
    );
    if (overlaps) {
      _lastFeedbackMessage = 'That tile already has something cozy there.';
      notifyListeners();
      return false;
    }

    final updated = List<PlacedFurniture>.from(_state.placedFurniture);
    updated[idx] = target.copyWith(gridX: clampedX, gridY: clampedY);
    _state = _state.copyWith(placedFurniture: updated);
    _commit();
    return true;
  }

  /// Rotates a placed item 90° if the rotated footprint fits inside the 6×6 grid
  /// without colliding with non-rug obstacles.
  bool rotateFurniture(String instanceId) {
    final idx = _state.placedFurniture.indexWhere(
      (f) => f.instanceId == instanceId,
    );
    if (idx < 0) return false;
    final current = _state.placedFurniture[idx];
    final nextRot = (current.rotationQuarterTurns + 1) % 4;
    final item =
        current.isAppliance ? null : FurnitureCatalog.byId(current.itemId);
    final w = item?.width ?? 1;
    final h = item?.height ?? 1;
    final effW = nextRot % 2 == 0 ? w : h;
    final effH = nextRot % 2 == 0 ? h : w;

    if (current.gridX + effW > 6 || current.gridY + effH > 6) {
      _lastFeedbackMessage =
          'No room to rotate here — nudge it away from the wall!';
      notifyListeners();
      return false;
    }
    if (_hasCollision(
      current.room,
      current.gridX,
      current.gridY,
      effW,
      effH,
      ignoreInstanceId: instanceId,
      itemId: current.itemId,
      isAppliance: current.isAppliance,
    )) {
      _lastFeedbackMessage = 'Cannot rotate — another item is in the way!';
      notifyListeners();
      return false;
    }

    final updated = List<PlacedFurniture>.from(_state.placedFurniture);
    updated[idx] = current.copyWith(rotationQuarterTurns: nextRot);
    _state = _state.copyWith(placedFurniture: updated);
    _commit();
    return true;
  }

  bool storeFurniture(String instanceId) {
    final idx = _state.placedFurniture.indexWhere(
      (f) => f.instanceId == instanceId,
    );
    if (idx < 0) return false;
    final target = _state.placedFurniture[idx];
    final isSupportSurface = _supportSurfaceIds.contains(target.itemId);
    var storedWithLaptop = false;
    var storedWithLamp = false;

    final updated = <PlacedFurniture>[];
    for (final f in _state.placedFurniture) {
      if (f.instanceId == instanceId) continue;
      if (isSupportSurface &&
          f.room == target.room &&
          f.gridX == target.gridX &&
          f.gridY == target.gridY) {
        if (target.itemId == 'cozy_desk' && f.itemId == 'cozy_laptop') {
          storedWithLaptop = true;
          continue;
        }
        if (_tabletopLampIds.contains(f.itemId)) {
          storedWithLamp = true;
          continue;
        }
      }
      updated.add(f);
    }

    _state = _state.copyWith(placedFurniture: updated);
    if (storedWithLaptop && storedWithLamp) {
      _lastFeedbackMessage =
          'Stored desk, Cozy Laptop, and lamp neatly in inventory.';
    } else if (storedWithLaptop) {
      _lastFeedbackMessage = 'Stored desk and Cozy Laptop neatly in inventory.';
    } else if (storedWithLamp) {
      _lastFeedbackMessage =
          'Stored surface and tabletop lamp neatly in inventory.';
    } else {
      _lastFeedbackMessage = 'Stored neatly in inventory.';
    }
    _commit();
    return true;
  }

  /// Moves a placed furniture item or appliance directly into another unlocked room.
  bool moveFurnitureToRoom(String instanceId, RoomId targetRoom) {
    final idx = _state.placedFurniture.indexWhere(
      (f) => f.instanceId == instanceId,
    );
    if (idx < 0) return false;
    if (!unlockedRooms.contains(targetRoom)) {
      _lastFeedbackMessage =
          'Upgrade to ${targetRoom.requiredTier.label} to unlock ${targetRoom.label}.';
      notifyListeners();
      return false;
    }
    final target = _state.placedFurniture[idx];
    if (target.room == targetRoom) return false;

    final item =
        target.isAppliance ? null : FurnitureCatalog.byId(target.itemId);
    if (item != null && !item.fitsInRoom(targetRoom)) {
      _lastFeedbackMessage =
          '${item.name} belongs in another room.';
      notifyListeners();
      return false;
    }

    final w = item?.width ?? 1;
    final h = item?.height ?? 1;
    final effW = target.rotationQuarterTurns % 2 == 0 ? w : h;
    final effH = target.rotationQuarterTurns % 2 == 0 ? h : w;

    (int, int)? spot;
    if (target.itemId == 'cozy_laptop') {
      final desks = _state.placedFurniture.where(
        (f) => f.itemId == 'cozy_desk' && f.room == targetRoom,
      );
      if (desks.isNotEmpty) {
        spot = (desks.first.gridX, desks.first.gridY);
      }
    } else if (_tabletopLampIds.contains(target.itemId)) {
      spot = _findOpenSurfaceCell(
        targetRoom,
        width: effW,
        height: effH,
        itemId: target.itemId,
        ignoreInstanceId: instanceId,
        isAppliance: target.isAppliance,
      );
    }
    spot ??= _findOpenCell(
      targetRoom,
      width: effW,
      height: effH,
      itemId: target.itemId,
      isAppliance: target.isAppliance,
    );
    if (spot == null) {
      _lastFeedbackMessage =
          'Room is full! Store an item or try another room.';
      notifyListeners();
      return false;
    }

    final updated = List<PlacedFurniture>.from(_state.placedFurniture);
    updated[idx] = target.copyWith(
      room: targetRoom,
      gridX: spot.$1,
      gridY: spot.$2,
    );
    if (_supportSurfaceIds.contains(target.itemId)) {
      for (var i = 0; i < updated.length; i++) {
        final f = updated[i];
        final isRider = (target.itemId == 'cozy_desk' && f.itemId == 'cozy_laptop') ||
            _tabletopLampIds.contains(f.itemId);
        if (isRider &&
            f.room == target.room &&
            f.gridX == target.gridX &&
            f.gridY == target.gridY) {
          updated[i] = f.copyWith(
            room: targetRoom,
            gridX: spot.$1,
            gridY: spot.$2,
          );
        }
      }
    }
    _state = _state.copyWith(placedFurniture: updated);
    _lastFeedbackMessage = 'Moved to ${targetRoom.label}! ✨';
    _commit();
    return true;
  }

  /// Counts placed instances of [itemId] across all rooms.
  int placedCountForItem(String itemId) =>
      _state.placedFurniture.where((p) => p.itemId == itemId).length;

  /// Owned furniture IDs currently stored with zero placed instances.
  List<String> get unplacedOwnedFurnitureIds => _state.ownedFurnitureIds
      .where((id) => placedCountForItem(id) == 0)
      .toList();

  /// Owned appliance IDs currently stored with zero placed instances.
  List<String> get unplacedOwnedApplianceIds => _state.ownedApplianceIds
      .where((id) => placedCountForItem(id) == 0)
      .toList();

  /// Places an already-owned furniture item or appliance from inventory into a room.
  PlacedFurniture? placeOwnedFurniture(
    String itemId, {
    RoomId? targetRoom,
    int? gx,
    int? gy,
    bool isAppliance = false,
  }) {
    final appliance = AppliancesCatalog.byId(itemId);
    final furniture = FurnitureCatalog.byId(itemId);
    final resolvedIsAppliance =
        isAppliance || (appliance != null && furniture == null);

    if (resolvedIsAppliance) {
      if (!_state.ownedApplianceIds.contains(itemId) || appliance == null) {
        return null;
      }
    } else {
      if (!_state.ownedFurnitureIds.contains(itemId) || furniture == null) {
        return null;
      }
    }

    final RoomId resolvedRoom;
    if (targetRoom != null && unlockedRooms.contains(targetRoom)) {
      resolvedRoom = targetRoom;
    } else if (resolvedIsAppliance) {
      resolvedRoom = unlockedRooms.contains(appliance!.room)
          ? appliance.room
          : _state.activeRoom;
    } else {
      final item = furniture!;
      if (item.fitsInRoom(_state.activeRoom)) {
        resolvedRoom = _state.activeRoom;
      } else if (unlockedRooms.contains(item.room)) {
        resolvedRoom = item.room;
      } else {
        resolvedRoom = _state.activeRoom;
      }
    }

    final width = resolvedIsAppliance ? 1 : furniture!.width;
    final height = resolvedIsAppliance ? 1 : furniture!.height;

    (int, int)? spot;
    if (gx != null && gy != null) {
      final inBounds = gx >= 0 &&
          gx <= 5 &&
          gy >= 0 &&
          gy <= 5 &&
          gx + width <= 6 &&
          gy + height <= 6;
      if (!inBounds) {
        _lastFeedbackMessage = 'Keep furniture inside the cozy 6×6 room.';
        notifyListeners();
        return null;
      }
      if (_hasCollision(
        resolvedRoom,
        gx,
        gy,
        width,
        height,
        itemId: itemId,
        isAppliance: resolvedIsAppliance,
      )) {
        _lastFeedbackMessage = 'That tile already has something cozy there.';
        notifyListeners();
        return null;
      }
      spot = (gx, gy);
    } else {
      if (itemId == 'cozy_laptop') {
        final desks = _state.placedFurniture.where(
          (f) => f.itemId == 'cozy_desk' && f.room == resolvedRoom,
        );
        if (desks.isNotEmpty) {
          spot = (desks.first.gridX, desks.first.gridY);
        }
      } else if (_tabletopLampIds.contains(itemId)) {
        spot = _findOpenSurfaceCell(
          resolvedRoom,
          width: width,
          height: height,
          itemId: itemId,
          isAppliance: resolvedIsAppliance,
        );
      }
      spot ??= _findOpenCell(
        resolvedRoom,
        width: width,
        height: height,
        itemId: itemId,
        isAppliance: resolvedIsAppliance,
      );
      if (spot == null) {
        _lastFeedbackMessage =
            'Room is full! Store an item or try another room.';
        notifyListeners();
        return null;
      }
    }

    final instance = PlacedFurniture(
      instanceId: _nextId(resolvedIsAppliance ? 'app' : 'furn'),
      itemId: itemId,
      room: resolvedRoom,
      gridX: spot.$1,
      gridY: spot.$2,
      isAppliance: resolvedIsAppliance,
    );

    final name = resolvedIsAppliance ? appliance!.name : furniture!.name;
    _state = _state.copyWith(
      placedFurniture: [..._state.placedFurniture, instance],
    );
    _lastFeedbackMessage = 'Placed $name in ${resolvedRoom.label}! 🏡';
    _commit();
    return instance;
  }

  bool upgradeHouseTier() {
    final nextTier = _state.houseTier.nextTier;
    if (nextTier == null) {
      _lastFeedbackMessage = 'Tahanan is already fully expanded! 🏡';
      notifyListeners();
      return false;
    }
    if (_state.momStats.level < nextTier.requiredLevel) {
      _lastFeedbackMessage =
          'Reach Mom Lv.${nextTier.requiredLevel} to unlock ${nextTier.label}! 🏡';
      notifyListeners();
      return false;
    }
    if (_state.finance.cash < nextTier.upgradeCost) {
      _lastFeedbackMessage =
          'Need ₱${nextTier.upgradeCost} for ${nextTier.label}.';
      notifyListeners();
      return false;
    }

    _spendCash(
      nextTier.upgradeCost,
      title: 'Expanded to ${nextTier.label}',
      category: 'Expansion',
    );

    final addedChores = <ActiveChore>[];
    if (nextTier == HouseTier.tahanangMaaliwalas) {
      addedChores.add(
        ActiveChore(
          id: _nextId('ch_laundry'),
          type: ChoreType.laundry,
          title: 'Fold Soft Towels',
          room: RoomId.laundry,
          gridX: 2,
          gridY: 2,
          energyCost: ChoreType.laundry.baseEnergyCost,
          xpReward: ChoreType.laundry.baseXpReward,
          cashBonus: ChoreType.laundry.baseCashBonus,
        ),
      );
    } else if (nextTier == HouseTier.pangarapNaTahanan) {
      addedChores.add(
        ActiveChore(
          id: _nextId('ch_herbs'),
          type: ChoreType.harvestHerbs,
          title: 'Harvest Fresh Herbs',
          room: RoomId.balcony,
          gridX: 2,
          gridY: 2,
          energyCost: ChoreType.harvestHerbs.baseEnergyCost,
          xpReward: ChoreType.harvestHerbs.baseXpReward,
          cashBonus: ChoreType.harvestHerbs.baseCashBonus,
        ),
      );
    }

    final memory = FamilyMemory(
      id: _nextId('mem_tier'),
      title: 'Welcome to ${nextTier.label}',
      caption: 'Our little nest grew bigger and brighter on Day ${_state.day}!',
      day: _state.day,
      emoji: '🏡',
      category: 'home',
    );

    _state = _state.copyWith(
      houseTier: nextTier,
      chores: [..._state.chores, ...addedChores],
      phone: _state.phone.copyWith(
        memories: _appendMemory(_state.phone.memories, memory),
      ),
    );
    _grantXp(60);
    _lastFeedbackMessage = 'Home upgraded to ${nextTier.label}! 🎉';
    _commit();
    return true;
  }

  // --- Mom & Cooking ---

  void takeKapeBreak() {
    final mom = _state.momStats;
    final isFullCup = mom.kapeBreaksToday < 3;
    final energyGain = isFullCup ? 35.0 : 15.0;
    final joyGain = isFullCup ? 6.0 : 0.0;
    final restored = (mom.energy + energyGain).clamp(0.0, mom.maxEnergy);
    _state = _state.copyWith(
      momStats: mom.copyWith(
        energy: restored,
        kapeBreaksToday: mom.kapeBreaksToday + 1,
      ),
      toddler: joyGain > 0
          ? _state.toddler.copyWith(
              joy: (_state.toddler.joy + joyGain).clamp(0.0, 100.0),
            )
          : _state.toddler,
    );
    _lastFeedbackMessage = isFullCup
        ? 'Warm kape break! +35 Energy ☕'
        : 'Light decaf kape! +15 Energy ☕';
    _commit();
  }

  CookedDish? cookRecipe(String recipeId, MealQuality quality) {
    final recipe = RecipesCatalog.byId(recipeId);
    if (recipe == null) return null;

    if (_state.momStats.level < recipe.unlockLevel) {
      _lastFeedbackMessage =
          'Unlocks at Mom Lv.${recipe.unlockLevel} for ${recipe.name}! 🍲';
      notifyListeners();
      return null;
    }

    if (recipe.requiredApplianceId != null &&
        !_state.ownedApplianceIds.contains(recipe.requiredApplianceId)) {
      final appName = AppliancesCatalog.byId(recipe.requiredApplianceId!)?.name ??
          recipe.requiredApplianceId!;
      _lastFeedbackMessage = 'Needs $appName to prepare ${recipe.name}.';
      notifyListeners();
      return null;
    }

    final energyDiscount = AppliancesCatalog.totalCookingEnergyDiscount(
      _state.ownedApplianceIds,
    );
    final effectiveCost =
        (recipe.energyCost * (1.0 - energyDiscount)).clamp(2.0, 40.0);
    if (_state.momStats.energy < effectiveCost) {
      _lastFeedbackMessage = 'Need a quick kape break before cooking! ☕';
      notifyListeners();
      return null;
    }

    for (final entry in recipe.ingredients.entries) {
      final have = _state.pantry[entry.key] ?? 0;
      if (have < entry.value) {
        final itemName = GroceryCatalog.byId(entry.key)?.name ?? entry.key;
        _lastFeedbackMessage = 'Missing $itemName for ${recipe.name}.';
        notifyListeners();
        return null;
      }
    }

    final updatedStorage = _deductIngredientsFifo(
      _state.storage,
      recipe.ingredients,
    );
    final updatedPantry = _recomputePantryFromStorage(updatedStorage);

    final resolvedQuality = quality;
    final nutrition =
        (recipe.nutritionScore * resolvedQuality.nutritionMultiplier)
            .round()
            .clamp(1, 100);

    final dish = CookedDish(
      dishId: _nextId('dish'),
      recipeId: recipe.id,
      name: recipe.name,
      quality: resolvedQuality,
      nutritionScore: nutrition,
      tags: recipe.tags,
      cookedOnDay: _state.day,
      cookedAtMinute: _state.minuteOfDay,
      servingsRemaining: recipe.isDateSpecial ? 3 : 2,
      toddlerFavorite: recipe.toddlerFavorite,
      husbandFavorite: recipe.husbandFavorite,
      isDateSpecial: recipe.isDateSpecial,
    );

    final nextEnergy = (_state.momStats.energy - effectiveCost)
        .clamp(0.0, _state.momStats.maxEnergy);

    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: updatedPantry,
      cookedDishes: [..._state.cookedDishes, dish],
      momStats: _state.momStats.copyWith(energy: nextEnergy),
      mealsCookedToday: _state.mealsCookedToday + 1,
    );
    _grantXp(resolvedQuality.xpBonus);
    _advanceQuest('cook', 1);

    _lastFeedbackMessage = nextEnergy <= 15
        ? 'Cooked ${dish.name} (${resolvedQuality.label})! Take a kape break soon ☕'
        : 'Cooked ${dish.name} (${resolvedQuality.label})! 🍲';
    _commit();
    return dish;
  }

  /// Mom enjoys 1 serving of a home-cooked dish (+25 Energy, +10 XP).
  bool eatDishAsMom(String dishId) {
    final dish = _consumeServing(dishId);
    if (dish == null) return false;
    final mom = _state.momStats;
    _state = _state.copyWith(
      momStats: mom.copyWith(
        energy: (mom.energy + 25.0).clamp(0.0, mom.maxEnergy),
      ),
    );
    _grantXp(10);
    _lastFeedbackMessage =
        'Yum! Enjoyed ${dish.name} (+25 Energy, +10 XP) 🍽️';
    _commit();
    return true;
  }

  bool serveDishToToddler(String dishId) {
    final dish = _consumeServing(dishId);
    if (dish == null) return false;

    final t = _state.toddler;
    final favBonus = dish.toddlerFavorite ? 10.0 : 0.0;
    final vegBonus = dish.hasVeggies ? 8.0 : 0.0;
    final updatedToddler = t.copyWith(
      isNapping: false,
      tummy: (t.tummy + 36.0).clamp(0.0, 100.0),
      nutrition:
          (t.nutrition + dish.nutritionScore * 0.25 + vegBonus).clamp(0.0, 100.0),
      joy: (t.joy + dish.quality.joyBonus + favBonus).clamp(0.0, 100.0),
      mealsEatenToday: t.mealsEatenToday + 1,
      veggiesEatenToday: t.veggiesEatenToday + (dish.hasVeggies ? 1 : 0),
      totalMealsEaten: t.totalMealsEaten + 1,
      totalVeggiesEaten: t.totalVeggiesEaten + (dish.hasVeggies ? 1 : 0),
      moodBubble: DialogueCatalog.toddlerBubbleVariant(
        kind: dish.toddlerFavorite ? 'fav_meal' : 'meal',
        seed: t.totalMealsEaten + _state.day,
      ),
    );

    _state = _state.copyWith(toddler: updatedToddler);
    _grantXp(18);
    _advanceQuest('toddler_feed', 1);
    if (dish.hasVeggies) _advanceQuest('veggie', 1);
    _checkToddlerMilestones();
    _lastFeedbackMessage =
        '${t.name} loved ${dish.name}! ${dish.hasVeggies ? 'Glow veggies! 🥦' : '😋'}';
    _commit();
    return true;
  }

  bool packBaonForHusband(String dishId) {
    final dish = _consumeServing(dishId);
    if (dish == null) return false;

    final favBonus = dish.husbandFavorite ? 8.0 : 0.0;
    final loveGain = dish.quality.loveBonus + favBonus;
    final msg = ChatMessage(
      id: _nextId('msg_baon'),
      senderName: _state.phone.husbandName,
      senderRole: 'husband',
      text: DialogueCatalog.baonReplyVariant(
        dishName: dish.name,
        seed: _state.day + _state.phone.messages.length,
      ),
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
    );

    _addLove(loveGain);
    _earnCash(
      50,
      title: 'Baon warmth bonus (${dish.name})',
      category: 'Bonus',
    );
    _state = _state.copyWith(
      phone: _state.phone.copyWith(
        baonPackedToday: true,
        baonQuality: dish.quality,
        messages: _appendMessage(_state.phone.messages, msg),
      ),
    );
    _grantXp(22);
    _advanceQuest('baon', 1);
    _lastFeedbackMessage =
        'Packed ${dish.name} baon for ${_state.phone.husbandName}! +${loveGain.round()} Love & +₱50';
    _commit();
    return true;
  }

  bool serveFamilyDinner(String dishId) {
    final dish = _consumeServing(dishId);
    if (dish == null) return false;

    final t = _state.toddler;
    final loveGain =
        dish.quality.loveBonus + (dish.husbandFavorite ? 8.0 : 4.0);
    _addLove(loveGain);
    _earnCash(
      65,
      title: 'Family dinner warmth bonus (${dish.name})',
      category: 'Bonus',
    );
    _state = _state.copyWith(
      toddler: t.copyWith(
        isNapping: false,
        tummy: (t.tummy + 30.0).clamp(0.0, 100.0),
        nutrition: (t.nutrition + dish.nutritionScore * 0.22).clamp(0.0, 100.0),
        joy: (t.joy + dish.quality.joyBonus + 6.0).clamp(0.0, 100.0),
        mealsEatenToday: t.mealsEatenToday + 1,
        veggiesEatenToday: t.veggiesEatenToday + (dish.hasVeggies ? 1 : 0),
        totalMealsEaten: t.totalMealsEaten + 1,
        totalVeggiesEaten: t.totalVeggiesEaten + (dish.hasVeggies ? 1 : 0),
        moodBubble: 'Family dinner! 💛',
      ),
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy + 18.0)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
      familyDinnerServedToday: true,
    );
    _grantXp(28);
    _advanceQuest('toddler_feed', 1);
    if (dish.hasVeggies) _advanceQuest('veggie', 1);
    _checkToddlerMilestones();
    _lastFeedbackMessage =
        'Warm family dinner together! +${loveGain.round()} Love & +₱65 🍽️';
    _commit();
    return true;
  }

  // --- Toddler Care ---

  void playWithToddler() {
    final t = _state.toddler;
    _state = _state.copyWith(
      toddler: t.copyWith(
        isNapping: false,
        joy: (t.joy + 22.0).clamp(0.0, 100.0),
        freshness: (t.freshness - 5.0).clamp(15.0, 100.0),
        totalPlayCount: t.totalPlayCount + 1,
        moodBubble: DialogueCatalog.toddlerBubbleVariant(
          kind: 'play',
          seed: t.totalPlayCount + _state.day,
        ),
      ),
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy - 6.0)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
    );
    _grantXp(16);
    _advanceQuest('toddler_play', 1);
    _checkToddlerMilestones();
    _lastFeedbackMessage = 'Big giggles with ${t.name}! +22 Joy';
    _commit();
  }

  void batheToddler() {
    final t = _state.toddler;
    _state = _state.copyWith(
      toddler: t.copyWith(
        isNapping: false,
        freshness: (t.freshness + 38.0).clamp(0.0, 100.0),
        joy: (t.joy + 10.0).clamp(0.0, 100.0),
        totalBathCount: t.totalBathCount + 1,
        moodBubble: DialogueCatalog.toddlerBubbleVariant(
          kind: 'bath',
          seed: t.totalBathCount + _state.day,
        ),
      ),
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy - 6.0)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
    );
    _grantXp(16);
    _advanceQuest('toddler_bath', 1);
    _checkToddlerMilestones();
    _lastFeedbackMessage = 'Fresh & cozy baby powder smell! 🫧';
    _commit();
  }

  void tuckToddlerForNap() {
    final t = _state.toddler;
    final napRoom = unlockedRooms.contains(RoomId.nursery)
        ? RoomId.nursery
        : RoomId.bedroom;
    _state = _state.copyWith(
      toddler: t.copyWith(
        isNapping: true,
        currentRoom: napRoom,
        joy: (t.joy + 15.0).clamp(0.0, 100.0),
        totalNapCount: t.totalNapCount + 1,
        moodBubble: 'Zzz... 🌙',
      ),
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy + 12.0)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
    );
    _grantXp(14);
    _checkToddlerMilestones();
    _lastFeedbackMessage = '${t.name} is napping sweetly. +12 Mom Energy 🌙';
    _commit();
  }

  // --- Chores ---

  bool completeChore(String choreId) {
    final idx = _state.chores.indexWhere((c) => c.id == choreId);
    if (idx < 0 || _state.chores[idx].isCompleted) return false;

    final chore = _state.chores[idx];
    final discount = AppliancesCatalog.bestChoreDiscount(
      chore.type,
      _state.ownedApplianceIds,
    );
    final effectiveEnergy = (chore.energyCost * (1.0 - discount)).round();

    final updatedChores = List<ActiveChore>.from(_state.chores);
    updatedChores[idx] = chore.copyWith(isCompleted: true, progress: 1.0);

    var updatedStorage = _state.storage;
    if (chore.type == ChoreType.harvestHerbs) {
      final updatedBag = Map<String, int>.from(updatedStorage.unpackedBag);
      updatedBag['malunggay'] = (updatedBag['malunggay'] ?? 0) + 2;
      updatedBag['kangkong'] = (updatedBag['kangkong'] ?? 0) + 1;
      final baseStorage = updatedStorage.copyWith(
        unpackedBag: updatedBag,
        restockRewardEligible: true,
      );
      updatedStorage = baseStorage.copyWith(
        neatnessScore: _computeNeatnessScore(baseStorage),
      );
    }

    var updatedWatered = _state.wateredPlantIdsToday;
    if (chore.type == ChoreType.waterPlants) {
      final nextWatered = List<String>.from(_state.wateredPlantIdsToday);
      for (final f in _state.placedFurniture) {
        if (f.isAppliance) continue;
        if (FurnitureCatalog.byId(f.itemId)?.category ==
                FurnitureCategory.plant &&
            !nextWatered.contains(f.instanceId)) {
          nextWatered.add(f.instanceId);
        }
      }
      updatedWatered = nextWatered;
    }

    _state = _state.copyWith(
      chores: updatedChores,
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
      wateredPlantIdsToday: updatedWatered,
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy - effectiveEnergy)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
      choresDoneToday: _state.choresDoneToday + 1,
    );

    if (chore.cashBonus > 0) {
      _earnCash(
        chore.cashBonus,
        title: 'Chore bonus: ${chore.title}',
        category: 'Bonus',
      );
    }
    _grantXp(chore.xpReward);
    _advanceQuest('chore', 1);

    final pct = (discount * 100).round();
    _lastFeedbackMessage = pct > 0
        ? 'Finished ${chore.title}! ($pct% energy saved!)'
        : 'Finished ${chore.title}! Sparkly clean ✨';
    _commit();
    return true;
  }

  // --- Interactive Lamps & Plants ---

  /// Returns true if the placed lamp [instanceId] is currently switched on.
  /// Defaults to auto-ON at dusk/night (`daylightFactor < 0.55`).
  bool isLampLit(String instanceId) {
    final override = _state.lampOverrides[instanceId];
    if (override != null) return override;
    return daylightFactor < 0.55;
  }

  /// Flips the current lit state of placed lamp [instanceId] and persists the override.
  /// Returns `false` if [instanceId] is not currently placed.
  bool toggleLamp(String instanceId) {
    final exists = _state.placedFurniture.any(
      (f) => f.instanceId == instanceId,
    );
    if (!exists) return false;
    final nextLit = !isLampLit(instanceId);
    final updated = Map<String, bool>.from(_state.lampOverrides);
    updated[instanceId] = nextLit;
    _state = _state.copyWith(lampOverrides: updated);
    _lastFeedbackMessage =
        nextLit ? 'Lamp switched ON 💡' : 'Lamp switched OFF 🌙';
    _commit();
    return nextLit;
  }

  /// Returns true if plant [instanceId] has already been watered today.
  bool isPlantWateredToday(String instanceId) =>
      _state.wateredPlantIdsToday.contains(instanceId);

  /// Waters a placed plant once per day, granting XP, chore bonus cash when
  /// finishing `waterPlants`, and optional malunggay harvest into bayong.
  bool waterPlant(String instanceId) {
    final placedMatch = _state.placedFurniture.where(
      (f) => f.instanceId == instanceId,
    );
    if (placedMatch.isEmpty) return false;

    if (isPlantWateredToday(instanceId)) {
      _lastFeedbackMessage =
          'Plant is already fresh & hydrated today! 🌿';
      notifyListeners();
      return false;
    }

    final grantsMalunggay =
        _herbBonusPlantItemIds.contains(placedMatch.first.itemId);

    var updatedStorage = _state.storage;
    if (grantsMalunggay) {
      final updatedBag = Map<String, int>.from(updatedStorage.unpackedBag);
      updatedBag['malunggay'] = (updatedBag['malunggay'] ?? 0) + 1;
      final baseStorage = updatedStorage.copyWith(
        unpackedBag: updatedBag,
        restockRewardEligible: true,
      );
      updatedStorage = baseStorage.copyWith(
        neatnessScore: _computeNeatnessScore(baseStorage),
      );
    }

    var updatedChores = _state.chores;
    ActiveChore? completedChore;
    final waterIdx = _state.chores.indexWhere(
      (c) => !c.isCompleted && c.type == ChoreType.waterPlants,
    );
    if (waterIdx >= 0) {
      updatedChores = List<ActiveChore>.from(_state.chores);
      completedChore = updatedChores[waterIdx].copyWith(
        isCompleted: true,
        progress: 1.0,
      );
      updatedChores[waterIdx] = completedChore;
    }

    _state = _state.copyWith(
      wateredPlantIdsToday: [..._state.wateredPlantIdsToday, instanceId],
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
      chores: updatedChores,
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy - ChoreType.waterPlants.baseEnergyCost)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
      choresDoneToday: completedChore != null
          ? _state.choresDoneToday + 1
          : _state.choresDoneToday,
    );

    if (completedChore != null && completedChore.cashBonus > 0) {
      _earnCash(
        completedChore.cashBonus,
        title: 'Chore bonus: ${completedChore.title}',
        category: 'Bonus',
      );
    }
    _grantXp(16);
    if (completedChore != null) {
      _advanceQuest('chore', 1);
    }
    _lastFeedbackMessage = grantsMalunggay
        ? 'Watered the plant! +1 Malunggay! Leaves look fresh & happy 🌿💧'
        : 'Watered the plant! Leaves look fresh & happy 🌿💧';
    _commit();
    return true;
  }

  // --- Grocery & Laptop ---

  bool buyGroceryCart(Map<String, int> cart) {
    final cleanCart = <String, int>{};
    var totalCost = 0;
    cart.forEach((itemId, qty) {
      if (qty <= 0 || GroceryCatalog.byId(itemId) == null) return;
      cleanCart[itemId] = qty;
      totalCost +=
          GroceryCatalog.effectivePrice(itemId, _state.dailyDealItemIds) * qty;
    });
    if (cleanCart.isEmpty) return false;
    if (_state.finance.cash < totalCost) {
      _lastFeedbackMessage = 'Need ₱$totalCost for this grocery basket.';
      notifyListeners();
      return false;
    }

    final updatedBag = Map<String, int>.from(_state.storage.unpackedBag);
    final updatedList = Map<String, int>.from(_state.finance.groceryList);
    cleanCart.forEach((itemId, qty) {
      updatedBag[itemId] = (updatedBag[itemId] ?? 0) + qty;
      final remaining = (updatedList[itemId] ?? 0) - qty;
      if (remaining <= 0) {
        updatedList.remove(itemId);
      } else {
        updatedList[itemId] = remaining;
      }
    });

    final baseStorage = _state.storage.copyWith(
      unpackedBag: updatedBag,
      restockRewardEligible: true,
    );
    final updatedStorage = baseStorage.copyWith(
      neatnessScore: _computeNeatnessScore(baseStorage),
    );

    _spendCash(totalCost, title: 'Palengke / Mart Haul', category: 'Groceries');
    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
      finance: _state.finance.copyWith(groceryList: updatedList),
    );
    _grantXp(16);
    _advanceQuest('grocery', 1);
    _lastFeedbackMessage =
        'Groceries stocked in bayong! Ready to unpack 🧊 (₱$totalCost)';
    _commit();
    return true;
  }

  // --- TikTok Fridge, Freezer & Pantry Storage ---

  String _nonIdealChillNote(String itemId, StorageContainerSlot container) {
    final name = GroceryCatalog.byId(itemId)?.name ?? itemId;
    if (itemId == 'eggs' && container.zone == StorageZone.freezer) {
      return 'Stored $name in ${container.title} — eggs chill best in the Fridge tray! 🥚';
    }
    return 'Stored $name in ${container.title} — chills best in its ideal bin! 🧊';
  }

  /// Stocks [qty] of [itemId] into an unlocked organizer container.
  /// Allows placing any item anywhere (ideal matches earn Perfect Chill!).
  bool stockItemIntoContainer({
    required String itemId,
    required String containerId,
    int qty = 1,
    bool fromUnpackedBag = true,
  }) {
    if (qty <= 0) return false;
    final idx =
        _state.storage.containers.indexWhere((c) => c.id == containerId);
    if (idx < 0) return false;
    final container = _state.storage.containers[idx];
    if (!container.unlocked || container.remainingCapacity < qty) return false;

    final hadBagItemsBefore = _state.storage.unpackedCount > 0;
    final updatedBag = Map<String, int>.from(_state.storage.unpackedBag);
    if (fromUnpackedBag) {
      final have = updatedBag[itemId] ?? 0;
      if (have < qty) return false;
      final remaining = have - qty;
      if (remaining <= 0) {
        updatedBag.remove(itemId);
      } else {
        updatedBag[itemId] = remaining;
      }
    }

    final updatedStored = Map<String, int>.from(container.storedItems);
    updatedStored[itemId] = (updatedStored[itemId] ?? 0) + qty;
    final updatedContainers =
        List<StorageContainerSlot>.from(_state.storage.containers);
    updatedContainers[idx] = container.copyWith(storedItems: updatedStored);

    final baseStorage = _state.storage.copyWith(
      containers: updatedContainers,
      unpackedBag: updatedBag,
    );
    final updatedStorage = baseStorage.copyWith(
      neatnessScore: _computeNeatnessScore(baseStorage),
    );

    final isIdeal = container.isIdealFor(itemId);
    final name = GroceryCatalog.byId(itemId)?.name ?? itemId;
    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
    );
    _lastFeedbackMessage = isIdeal
        ? '✨ Perfect Chill! Stored $name in ${container.title}'
        : _nonIdealChillNote(itemId, container);

    if (fromUnpackedBag &&
        hadBagItemsBefore &&
        updatedStorage.unpackedCount == 0 &&
        updatedStorage.restockRewardEligible) {
      _grantRestockBonus();
    }
    _commit();
    return true;
  }

  /// Moves [qty] of [itemId] freely between two unlocked organizer containers.
  bool moveStorageItem({
    required String itemId,
    required String fromContainerId,
    required String toContainerId,
    int qty = 1,
  }) {
    if (qty <= 0 || fromContainerId == toContainerId) return false;
    final containers = _state.storage.containers;
    final fromIdx = containers.indexWhere((c) => c.id == fromContainerId);
    final toIdx = containers.indexWhere((c) => c.id == toContainerId);
    if (fromIdx < 0 || toIdx < 0) return false;

    final from = containers[fromIdx];
    final to = containers[toIdx];
    if (!from.unlocked || !to.unlocked) return false;
    final have = from.storedItems[itemId] ?? 0;
    if (have < qty || to.remainingCapacity < qty) return false;

    final fromStored = Map<String, int>.from(from.storedItems);
    final left = have - qty;
    if (left <= 0) {
      fromStored.remove(itemId);
    } else {
      fromStored[itemId] = left;
    }

    final toStored = Map<String, int>.from(to.storedItems);
    toStored[itemId] = (toStored[itemId] ?? 0) + qty;

    final updatedContainers = List<StorageContainerSlot>.from(containers);
    updatedContainers[fromIdx] = from.copyWith(storedItems: fromStored);
    updatedContainers[toIdx] = to.copyWith(storedItems: toStored);

    final baseStorage = _state.storage.copyWith(containers: updatedContainers);
    final updatedStorage = baseStorage.copyWith(
      neatnessScore: _computeNeatnessScore(baseStorage),
    );
    final name = GroceryCatalog.byId(itemId)?.name ?? itemId;
    final isIdeal = to.isIdealFor(itemId);

    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
    );
    _lastFeedbackMessage = isIdeal
        ? '✨ Perfect Chill! Moved $name to ${to.title}'
        : _nonIdealChillNote(itemId, to);
    _commit();
    return true;
  }

  /// Pulls [qty] of [itemId] from an unlocked container back into [unpackedBag].
  /// Never re-enables [HomeStorageState.restockRewardEligible].
  bool removeStorageItem({
    required String itemId,
    required String containerId,
    int qty = 1,
  }) {
    if (qty <= 0) return false;
    final idx =
        _state.storage.containers.indexWhere((c) => c.id == containerId);
    if (idx < 0) return false;
    final container = _state.storage.containers[idx];
    if (!container.unlocked) return false;
    final have = container.storedItems[itemId] ?? 0;
    if (have < qty) return false;

    final updatedStored = Map<String, int>.from(container.storedItems);
    final left = have - qty;
    if (left <= 0) {
      updatedStored.remove(itemId);
    } else {
      updatedStored[itemId] = left;
    }
    final updatedContainers =
        List<StorageContainerSlot>.from(_state.storage.containers);
    updatedContainers[idx] = container.copyWith(storedItems: updatedStored);

    final updatedBag = Map<String, int>.from(_state.storage.unpackedBag);
    updatedBag[itemId] = (updatedBag[itemId] ?? 0) + qty;

    final baseStorage = _state.storage.copyWith(
      containers: updatedContainers,
      unpackedBag: updatedBag,
    );
    final updatedStorage = baseStorage.copyWith(
      neatnessScore: _computeNeatnessScore(baseStorage),
    );
    final name = GroceryCatalog.byId(itemId)?.name ?? itemId;

    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
    );
    _lastFeedbackMessage = 'Unpacked $name back to your basket 🧺';
    _commit();
    return true;
  }

  /// Unlocks a premium organizer container using household cash.
  bool buyStorageContainer(String containerId) {
    final idx =
        _state.storage.containers.indexWhere((c) => c.id == containerId);
    if (idx < 0) return false;
    final container = _state.storage.containers[idx];
    if (container.unlocked) return false;
    if (_state.finance.cash < container.unlockPrice) {
      _lastFeedbackMessage =
          'Need ₱${container.unlockPrice} for ${container.title}.';
      notifyListeners();
      return false;
    }

    _spendCash(
      container.unlockPrice,
      title: 'Bought ${container.title}',
      category: 'Kitchen',
    );
    final updatedContainers =
        List<StorageContainerSlot>.from(_state.storage.containers);
    updatedContainers[idx] = container.copyWith(unlocked: true);
    final baseStorage = _state.storage.copyWith(containers: updatedContainers);
    final updatedStorage = baseStorage.copyWith(
      neatnessScore: _computeNeatnessScore(baseStorage),
    );

    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
    );
    _lastFeedbackMessage =
        'Unlocked ${container.title}! (+10 Neatness Bonus) 🧊✨';
    _commit();
    return true;
  }

  /// Automatically sorts unpacked groceries into ideal unlocked containers
  /// (never putting raw groceries into Glass Meal-Prep). When [unpackedCount]
  /// is 0, runs **"Tidy Misplaced"** moving non-ideal items into ideal bins.
  int autoOrganizeStorage() {
    final hadBagItemsBefore = _state.storage.unpackedCount > 0;
    final updatedContainers =
        List<StorageContainerSlot>.from(_state.storage.containers);

    bool isMealLock(StorageContainerSlot c) =>
        c.kind == ContainerKind.cookedMealLock || c.id == 'ref_meal_locks';

    List<int> idealContainerIndices(String itemId, {int? excludeIndex}) {
      final indices = <int>[];
      for (var i = 0; i < updatedContainers.length; i++) {
        if (i == excludeIndex) continue;
        final c = updatedContainers[i];
        if (c.unlocked &&
            !isMealLock(c) &&
            c.isIdealFor(itemId) &&
            c.remainingCapacity > 0) {
          indices.add(i);
        }
      }
      indices.sort((a, b) {
        final ca = updatedContainers[a];
        final cb = updatedContainers[b];
        final priceCmp = ca.unlockPrice.compareTo(cb.unlockPrice);
        if (priceCmp != 0) return priceCmp;
        final specificityCmp =
            ca.idealItemIds.length.compareTo(cb.idealItemIds.length);
        if (specificityCmp != 0) return specificityCmp;
        return a.compareTo(b);
      });
      return indices;
    }

    // Mode B: Tidy Misplaced when bayong is empty.
    if (!hadBagItemsBefore) {
      var movedCount = 0;
      for (var fromIdx = 0; fromIdx < updatedContainers.length; fromIdx++) {
        final from = updatedContainers[fromIdx];
        if (!from.unlocked || isMealLock(from)) continue;
        final itemEntries = List<MapEntry<String, int>>.from(
          from.storedItems.entries,
        );
        final updatedFromStored = Map<String, int>.from(from.storedItems);
        var fromChanged = false;

        for (final entry in itemEntries) {
          final itemId = entry.key;
          var qty = entry.value;
          if (qty <= 0 || from.isIdealFor(itemId)) continue;
          final targets = idealContainerIndices(itemId, excludeIndex: fromIdx);
          for (final toIdx in targets) {
            if (qty <= 0) break;
            final to = updatedContainers[toIdx];
            if (to.remainingCapacity <= 0) continue;
            final toMove = qty.clamp(0, to.remainingCapacity);
            final toStored = Map<String, int>.from(to.storedItems);
            toStored[itemId] = (toStored[itemId] ?? 0) + toMove;
            updatedContainers[toIdx] = to.copyWith(storedItems: toStored);
            qty -= toMove;
            movedCount += toMove;
            fromChanged = true;
          }
          if (qty <= 0) {
            updatedFromStored.remove(itemId);
          } else {
            updatedFromStored[itemId] = qty;
          }
        }
        if (fromChanged) {
          updatedContainers[fromIdx] =
              updatedContainers[fromIdx].copyWith(storedItems: updatedFromStored);
        }
      }

      if (movedCount == 0) return 0;
      final baseStorage = _state.storage.copyWith(containers: updatedContainers);
      final updatedStorage = baseStorage.copyWith(
        neatnessScore: _computeNeatnessScore(baseStorage),
      );
      _state = _state.copyWith(
        storage: updatedStorage,
        pantry: _recomputePantryFromStorage(updatedStorage),
      );
      _lastFeedbackMessage =
          'Tidied $movedCount misplaced item${movedCount == 1 ? '' : 's'} into ideal bins! ✨';
      _commit();
      return movedCount;
    }

    // Mode A: Sort unpacked groceries from bayong.
    final updatedBag = Map<String, int>.from(_state.storage.unpackedBag);
    var sortedCount = 0;

    final entries = List<MapEntry<String, int>>.from(updatedBag.entries);
    for (final entry in entries) {
      final itemId = entry.key;
      var remaining = entry.value;
      if (remaining <= 0) {
        updatedBag.remove(itemId);
        continue;
      }

      // Pass 1: ideal unlocked containers (preferring dedicated starter organizers).
      for (final i in idealContainerIndices(itemId)) {
        if (remaining <= 0) break;
        final c = updatedContainers[i];
        if (c.remainingCapacity <= 0) continue;
        final toPlace = remaining.clamp(0, c.remainingCapacity);
        final stored = Map<String, int>.from(c.storedItems);
        stored[itemId] = (stored[itemId] ?? 0) + toPlace;
        updatedContainers[i] = c.copyWith(storedItems: stored);
        remaining -= toPlace;
        sortedCount += toPlace;
      }

      // Pass 2: fallback to any unlocked non-meal-lock container with capacity.
      for (var i = 0; i < updatedContainers.length && remaining > 0; i++) {
        final c = updatedContainers[i];
        if (!c.unlocked || isMealLock(c) || c.remainingCapacity <= 0) continue;
        final toPlace = remaining.clamp(0, c.remainingCapacity);
        final stored = Map<String, int>.from(c.storedItems);
        stored[itemId] = (stored[itemId] ?? 0) + toPlace;
        updatedContainers[i] = c.copyWith(storedItems: stored);
        remaining -= toPlace;
        sortedCount += toPlace;
      }

      if (remaining <= 0) {
        updatedBag.remove(itemId);
      } else {
        updatedBag[itemId] = remaining;
      }
    }

    if (sortedCount == 0) return 0;

    final baseStorage = _state.storage.copyWith(
      containers: updatedContainers,
      unpackedBag: updatedBag,
    );
    final updatedStorage = baseStorage.copyWith(
      neatnessScore: _computeNeatnessScore(baseStorage),
    );
    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
    );
    _lastFeedbackMessage =
        'Auto-organized $sortedCount item${sortedCount == 1 ? '' : 's'} into cozy containers! ✨';

    if (updatedStorage.unpackedCount == 0 &&
        updatedStorage.restockRewardEligible) {
      _grantRestockBonus();
    }
    _commit();
    return sortedCount;
  }

  void pinRecipeToGroceryList(String recipeId) {
    final recipe = RecipesCatalog.byId(recipeId);
    if (recipe == null) return;
    final pinned = _state.finance.pinnedRecipeIds.contains(recipeId)
        ? _state.finance.pinnedRecipeIds
        : [..._state.finance.pinnedRecipeIds, recipeId];
    final list = Map<String, int>.from(_state.finance.groceryList);
    recipe.ingredients.forEach((itemId, qty) {
      final have = _state.pantry[itemId] ?? 0;
      if (have < qty) {
        final shortfall = qty - have;
        if ((list[itemId] ?? 0) < shortfall) {
          list[itemId] = shortfall;
        }
      }
    });
    _state = _state.copyWith(
      finance: _state.finance.copyWith(
        pinnedRecipeIds: pinned,
        groceryList: list,
      ),
    );
    _lastFeedbackMessage = 'Pinned ${recipe.name} to grocery planner.';
    _commit();
  }

  void unpinRecipeFromGroceryList(String recipeId) {
    final pinned = List<String>.from(_state.finance.pinnedRecipeIds)
      ..remove(recipeId);
    _state = _state.copyWith(
      finance: _state.finance.copyWith(pinnedRecipeIds: pinned),
    );
    _commit();
  }

  void clearGroceryListItem(String itemId) {
    final list = Map<String, int>.from(_state.finance.groceryList)
      ..remove(itemId);
    _state = _state.copyWith(
      finance: _state.finance.copyWith(groceryList: list),
    );
    _commit();
  }

  bool payBill(String billId) {
    final idx = _state.finance.bills.indexWhere((b) => b.id == billId);
    if (idx < 0 || _state.finance.bills[idx].isPaid) return false;
    final bill = _state.finance.bills[idx];
    if (_state.finance.cash < bill.amount) {
      _lastFeedbackMessage = 'Need ₱${bill.amount} to pay ${bill.title}.';
      notifyListeners();
      return false;
    }

    final onTime = _state.day <= bill.dueDay;
    final updatedBills = List<HouseholdBill>.from(_state.finance.bills);
    updatedBills[idx] = bill.copyWith(isPaid: true, paidOnDay: _state.day);

    _spendCash(bill.amount, title: 'Paid ${bill.title}', category: 'Bills');
    _state = _state.copyWith(
      finance: _state.finance.copyWith(
        bills: updatedBills,
        onTimeBillStreak: onTime
            ? (_state.finance.onTimeBillStreak + 1)
                .clamp(0, FinanceState.maxOnTimeBillStreak)
            : 0,
      ),
      billPaidOnTimeToday: _state.billPaidOnTimeToday || onTime,
    );
    _grantXp(24);
    _advanceQuest('bill', 1);
    _lastFeedbackMessage = onTime
        ? 'Paid ${bill.title} on time! Streak +1 🎉'
        : 'Paid ${bill.title}! Streak reset — zero stress.';
    _commit();
    return true;
  }

  void toggleBillAutoPay(String billId) {
    final idx = _state.finance.bills.indexWhere((b) => b.id == billId);
    if (idx < 0) return;
    final updatedBills = List<HouseholdBill>.from(_state.finance.bills);
    updatedBills[idx] = updatedBills[idx].copyWith(
      autoPay: !updatedBills[idx].autoPay,
    );
    _state = _state.copyWith(
      finance: _state.finance.copyWith(bills: updatedBills),
    );
    _commit();
  }

  void setSavingsGoal(String title, int target) {
    final cleanTitle = title.trim().isEmpty ? 'Family Goal' : title.trim();
    final safeTarget = target.clamp(100, 1000000);
    _state = _state.copyWith(
      finance: _state.finance.copyWith(
        savingsGoal: SavingsGoal(
          title: cleanTitle,
          targetAmount: safeTarget,
          currentSaved: _state.finance.savingsGoal.currentSaved
              .clamp(0, safeTarget),
        ),
      ),
    );
    _lastFeedbackMessage = 'Savings goal updated: $cleanTitle!';
    _commit();
  }

  /// Transfers [amount] from wallet cash into the family savings bucket.
  bool depositToSavingsGoal(int amount) {
    if (amount <= 0) return false;
    final fin = _state.finance;
    final goal = fin.savingsGoal;
    final remaining = (goal.targetAmount - goal.currentSaved).clamp(0, 1000000);
    if (remaining <= 0) {
      _lastFeedbackMessage =
          '${goal.title} is already 100% funded! 🎉';
      notifyListeners();
      return false;
    }
    if (fin.cash < amount) {
      _lastFeedbackMessage = 'Need ₱$amount in wallet to deposit.';
      notifyListeners();
      return false;
    }
    final deposit = amount.clamp(1, remaining);
    final entry = TransactionEntry(
      id: _nextId('tx_save'),
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      title: 'Saved to ${goal.title}',
      category: 'Savings',
      amount: -deposit,
      isIncome: false,
    );
    _state = _state.copyWith(
      finance: fin.copyWith(
        cash: (fin.cash - deposit).clamp(0, 10000000),
        savingsGoal: goal.copyWith(currentSaved: goal.currentSaved + deposit),
        transactions: [entry, ...fin.transactions].take(60).toList(),
      ),
    );
    _lastFeedbackMessage = 'Saved ₱$deposit toward ${goal.title}! 🐷✨';
    _commit();
    return true;
  }

  /// Moves [amount] back from the family savings bucket into wallet cash.
  bool withdrawFromSavingsGoal(int amount) {
    if (amount <= 0) return false;
    final fin = _state.finance;
    final goal = fin.savingsGoal;
    if (goal.currentSaved <= 0) {
      _lastFeedbackMessage = 'No savings left in ${goal.title} to withdraw.';
      notifyListeners();
      return false;
    }
    final withdraw = amount.clamp(1, goal.currentSaved);
    final entry = TransactionEntry(
      id: _nextId('tx_unsave'),
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      title: 'Withdrew from ${goal.title}',
      category: 'Savings',
      amount: withdraw,
      isIncome: true,
    );
    _state = _state.copyWith(
      finance: fin.copyWith(
        cash: (fin.cash + withdraw).clamp(0, 10000000),
        savingsGoal: goal.copyWith(currentSaved: goal.currentSaved - withdraw),
        transactions: [entry, ...fin.transactions].take(60).toList(),
      ),
    );
    _lastFeedbackMessage = 'Moved ₱$withdraw back to wallet.';
    _commit();
    return true;
  }

  // --- Phone, Calls & Dates ---

  String? answerIncomingCall(int optionIndex) {
    final call = _state.phone.activeIncomingCall;
    if (call == null || optionIndex < 0 || optionIndex >= call.options.length) {
      return null;
    }
    final option = call.options[optionIndex];
    final pending = Map<String, int>.from(_state.phone.pendingHusbandDelivery);
    if (option.schedulesDelivery && option.deliverItemId != null) {
      final qty = option.deliverItemQty > 0 ? option.deliverItemQty : 1;
      pending[option.deliverItemId!] =
          (pending[option.deliverItemId!] ?? 0) + qty;
    }

    if (option.cashBonus > 0) {
      _earnCash(
        option.cashBonus,
        title: 'From ${_state.phone.husbandName} 💕',
        category: 'Family',
      );
    }
    if (option.loveDelta != 0) _addLove(option.loveDelta.toDouble());

    final callRecap = ChatMessage(
      id: _nextId('msg_call'),
      senderName: call.callerName,
      senderRole: 'husband',
      text: option.responseText,
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      isRead: true,
    );

    _state = _state.copyWith(
      toddler: _state.toddler.copyWith(
        joy: (_state.toddler.joy + option.toddlerJoyDelta).clamp(0.0, 100.0),
      ),
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy + option.energyDelta)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
      phone: _state.phone.copyWith(
        clearActiveIncomingCall: true,
        pendingHusbandDelivery: pending,
        calledHusbandToday: true,
        messages: _appendMessage(_state.phone.messages, callRecap),
      ),
    );
    _grantXp(16);
    _advanceQuest('call_husband', 1);
    _lastFeedbackMessage = option.schedulesDelivery
        ? '${call.callerName} will bring groceries at 5:00 PM! 🛍️'
        : 'Sweet call with ${call.callerName}! 💛';
    _commit();
    return option.responseText;
  }

  void dismissIncomingCall() {
    if (_state.phone.activeIncomingCall == null) return;
    _state = _state.copyWith(
      phone: _state.phone.copyWith(clearActiveIncomingCall: true),
    );
    _commit();
  }

  String? callHusbandAction(String actionType, {String? requestedItemId}) {
    final phone = _state.phone;
    final name = phone.husbandName;
    final pending = Map<String, int>.from(phone.pendingHusbandDelivery);
    String response;
    var loveDelta = 0.0;
    var cashBonus = 0;
    var nextBudgetRequested = phone.budgetRequestedToday;
    var nextPabiliCount = phone.pabiliCountToday;
    var nextMissYouCount = phone.missYouCountToday;

    switch (actionType) {
      case 'check_in':
        loveDelta = 8.0;
        response = DialogueCatalog.outgoingReplyVariant(
          actionType: actionType,
          seed: _state.day + phone.messages.length,
          toddlerName: _state.toddler.name,
        );
      case 'ask_grocery':
        if (phone.remainingPabiliToday <= 0) {
          _lastFeedbackMessage =
              '$name’s bayong is full for today (2/2 pabili)! Try tomorrow 🛍️';
          notifyListeners();
          return null;
        }
        final itemId = requestedItemId != null &&
                GroceryCatalog.byId(requestedItemId) != null
            ? requestedItemId
            : 'malunggay';
        final item = GroceryCatalog.byId(itemId)!;
        final qty = item.category == GroceryCategory.protein ? 1 : 2;
        pending[itemId] = (pending[itemId] ?? 0) + qty;
        nextPabiliCount++;
        loveDelta = 5.0;
        response = DialogueCatalog.outgoingReplyVariant(
          actionType: actionType,
          seed: _state.day + nextPabiliCount,
          toddlerName: _state.toddler.name,
          itemLabel: item.name,
          qty: qty,
        );
      case 'request_budget':
        if (!phone.canRequestBudgetToday) {
          _lastFeedbackMessage =
              'Already requested extra palengke budget today (1/1)! 💸';
          notifyListeners();
          return null;
        }
        nextBudgetRequested = true;
        loveDelta = 2.0;
        cashBonus = 350;
        response = DialogueCatalog.outgoingReplyVariant(
          actionType: actionType,
          seed: _state.day,
          toddlerName: _state.toddler.name,
        );
      case 'miss_you':
        if (!phone.canMissYouToday) {
          _lastFeedbackMessage =
              '$name is blushing nonstop (2/2 today)! Give him a big hug at 5:00 PM 💕';
          notifyListeners();
          return null;
        }
        nextMissYouCount++;
        loveDelta = 12.0;
        response = DialogueCatalog.outgoingReplyVariant(
          actionType: actionType,
          seed: _state.day + nextMissYouCount,
          toddlerName: _state.toddler.name,
        );
      default:
        return null;
    }

    if (cashBonus > 0) {
      _earnCash(
        cashBonus,
        title: 'Extra budget from $name',
        category: 'Family',
      );
    }
    _addLove(loveDelta);

    final msg = ChatMessage(
      id: _nextId('msg_outcall'),
      senderName: name,
      senderRole: 'husband',
      text: response,
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      isRead: true,
    );

    _state = _state.copyWith(
      phone: _state.phone.copyWith(
        calledHusbandToday: true,
        budgetRequestedToday: nextBudgetRequested,
        pabiliCountToday: nextPabiliCount,
        missYouCountToday: nextMissYouCount,
        pendingHusbandDelivery: pending,
        messages: _appendMessage(_state.phone.messages, msg),
      ),
    );
    _grantXp(14);
    _advanceQuest('call_husband', 1);
    _lastFeedbackMessage = response;
    _commit();
    return response;
  }

  bool replyToMessage(String messageId, int choiceIndex) {
    final idx = _state.phone.messages.indexWhere((m) => m.id == messageId);
    if (idx < 0) return false;
    final msg = _state.phone.messages[idx];
    if (msg.selectedChoiceIndex != null ||
        choiceIndex < 0 ||
        choiceIndex >= msg.choices.length) {
      return false;
    }

    final choice = msg.choices[choiceIndex];
    var updatedMessages = List<ChatMessage>.from(_state.phone.messages);
    updatedMessages[idx] = msg.copyWith(
      isRead: true,
      selectedChoiceIndex: choiceIndex,
    );
    updatedMessages = _appendMessage(
      updatedMessages,
      ChatMessage(
        id: _nextId('msg_player'),
        senderName: _state.momStats.name,
        senderRole: 'mom',
        text: choice.replyText,
        day: _state.day,
        minuteOfDay: _state.minuteOfDay,
        isFromPlayer: true,
        isRead: true,
      ),
    );
    updatedMessages = _appendMessage(
      updatedMessages,
      ChatMessage(
        id: _nextId('msg_reply'),
        senderName: msg.senderName,
        senderRole: msg.senderRole,
        text: choice.responseText,
        day: _state.day,
        minuteOfDay: _state.minuteOfDay,
        isRead: true,
      ),
    );

    if (choice.cashBonus > 0) {
      _earnCash(
        choice.cashBonus,
        title: 'Gift from ${msg.senderName}',
        category: 'Gift',
      );
    }
    if (choice.loveDelta != 0) {
      _addLove(choice.loveDelta.toDouble());
    }

    var updatedStorage = _state.storage;
    if (choice.addsGroceryItemId != null && choice.addsGroceryQty > 0) {
      final id = choice.addsGroceryItemId!;
      final updatedBag = Map<String, int>.from(updatedStorage.unpackedBag);
      updatedBag[id] = (updatedBag[id] ?? 0) + choice.addsGroceryQty;
      final baseStorage = updatedStorage.copyWith(
        unpackedBag: updatedBag,
        restockRewardEligible: true,
      );
      updatedStorage = baseStorage.copyWith(
        neatnessScore: _computeNeatnessScore(baseStorage),
      );
    }

    _state = _state.copyWith(
      storage: updatedStorage,
      pantry: _recomputePantryFromStorage(updatedStorage),
      momStats: _state.momStats.copyWith(
        energy: (_state.momStats.energy + choice.energyDelta)
            .clamp(0.0, _state.momStats.maxEnergy),
      ),
      phone: _state.phone.copyWith(messages: updatedMessages),
    );
    _grantXp(12);
    _lastFeedbackMessage = choice.responseText;
    _commit();
    return true;
  }

  void markMessagesRead() {
    final hasUnread =
        _state.phone.messages.any((m) => !m.isFromPlayer && !m.isRead);
    if (!hasUnread) return;
    final updated = _state.phone.messages
        .map((m) => m.copyWith(isRead: true))
        .toList();
    _state = _state.copyWith(
      phone: _state.phone.copyWith(messages: updated),
    );
    _commit();
  }

  PlannedDate? planDate(DateTheme theme, int day) {
    final safeDay = day < _state.day ? _state.day : day;
    final duplicate = _state.phone.plannedDates.any(
      (d) => !d.isCelebrated && d.theme == theme && d.scheduledDay == safeDay,
    );
    if (duplicate) {
      _lastFeedbackMessage =
          '${theme.label} is already planned for Day $safeDay! 💕';
      notifyListeners();
      return null;
    }
    if (_state.finance.cash < theme.cost) {
      _lastFeedbackMessage = 'Need ₱${theme.cost} to plan ${theme.label}.';
      notifyListeners();
      return null;
    }
    final date = PlannedDate(
      id: _nextId('date'),
      theme: theme,
      title: theme.label,
      scheduledDay: safeDay,
      isAnniversary: theme == DateTheme.anniversaryStaycation,
    );
    _spendCash(theme.cost, title: 'Planned ${theme.label}', category: 'Dates');
    _state = _state.copyWith(
      phone: _state.phone.copyWith(
        plannedDates: [..._state.phone.plannedDates, date],
      ),
    );
    _lastFeedbackMessage =
        'Planned ${theme.label} for Day $safeDay! ${theme.emoji}';
    _commit();
    return date;
  }

  FamilyMemory? celebratePlannedDate(String dateId, {bool allowEarly = false}) {
    final idx = _state.phone.plannedDates.indexWhere((d) => d.id == dateId);
    if (idx < 0 || _state.phone.plannedDates[idx].isCelebrated) return null;

    final planned = _state.phone.plannedDates[idx];
    if (!allowEarly && _state.day < planned.scheduledDay) {
      _lastFeedbackMessage =
          'Scheduled for Day ${planned.scheduledDay}! Wait until then or celebrate early 💕';
      notifyListeners();
      return null;
    }

    final script = DialogueCatalog.dateScript(
      planned.theme,
      momName: _state.momStats.name,
      husbandName: _state.phone.husbandName,
    );
    final memory = FamilyMemory(
      id: _nextId('mem_date'),
      title: script.memoryTitle,
      caption: script.memoryCaption,
      day: _state.day,
      theme: planned.theme,
      emoji: planned.theme.emoji,
      category: planned.isAnniversary ? 'anniversary' : 'date',
    );

    final updatedDates = List<PlannedDate>.from(_state.phone.plannedDates);
    updatedDates[idx] = planned.copyWith(
      isCelebrated: true,
      memoryUnlockedId: memory.id,
    );

    final onScheduleBonus = _state.day == planned.scheduledDay ? 5.0 : 0.0;
    _addLove(planned.theme.loveGain + onScheduleBonus);
    _state = _state.copyWith(
      phone: _state.phone.copyWith(
        plannedDates: updatedDates,
        memories: _appendMemory(_state.phone.memories, memory),
        nextAnniversaryDay: planned.isAnniversary
            ? _state.day + 14
            : _state.phone.nextAnniversaryDay,
      ),
    );
    _activeDateCutscene = script;
    _grantXp(45);
    _lastFeedbackMessage = onScheduleBonus > 0
        ? 'New memory unlocked: ${memory.title}! (+5 On-Time Love!) 📸'
        : 'New memory unlocked: ${memory.title}! 📸';
    _commit();
    return memory;
  }

  // --- Quests & Settings ---

  bool claimQuest(String questId) {
    final idx = _state.quests.indexWhere((q) => q.id == questId);
    if (idx < 0) return false;
    final quest = _state.quests[idx];
    if (!quest.isCompleted || quest.isClaimed) return false;

    final updated = List<DailyQuest>.from(_state.quests);
    updated[idx] = quest.copyWith(isClaimed: true);
    _state = _state.copyWith(quests: updated);

    if (quest.rewardCash > 0) {
      _earnCash(
        quest.rewardCash,
        title: 'Quest: ${quest.title}',
        category: 'Quest',
      );
    }
    _grantXp(quest.rewardXp);
    _lastFeedbackMessage =
        'Claimed ${quest.title}! +₱${quest.rewardCash}, +${quest.rewardXp} XP 🌟';
    _commit();
    return true;
  }

  void updateSettings(GameSettings settings) {
    _state = _state.copyWith(
      settings: settings,
      weather: settings.weatherEnabled ? _state.weather : WeatherKind.sunny,
    );
    _commit();
  }

  // --- Internal Helpers ---

  bool _applyTimeOfDayTriggers(int minuteOfDay) {
    var didTrigger = false;

    // Husband work hours unified with husbandActivity (485..1014).
    final atWork = minuteOfDay >= 485 && minuteOfDay < 1015;
    if (_state.phone.husbandAtWork != atWork) {
      _state = _state.copyWith(
        phone: _state.phone.copyWith(husbandAtWork: atWork),
      );
    }

    // Natural afternoon incoming call (1:00 PM / minute 780..1079).
    if (_state.phone.activeIncomingCall == null &&
        _state.phone.lastIncomingCallDay < _state.day &&
        minuteOfDay >= 780 &&
        minuteOfDay < 1080) {
      final call = DialogueCatalog.incomingCallForDay(
        husbandName: _state.phone.husbandName,
        toddlerName: _state.toddler.name,
        day: _state.day,
        minuteOfDay: minuteOfDay,
        nextAnniversaryDay: _state.phone.nextAnniversaryDay,
      );
      _state = _state.copyWith(
        day1CallTriggered: _state.day == 1 ? true : _state.day1CallTriggered,
        phone: _state.phone.copyWith(
          activeIncomingCall: call,
          incomingCallCount: _state.phone.incomingCallCount + 1,
          lastIncomingCallDay: _state.day,
        ),
      );
      _lastFeedbackMessage = '${_state.phone.husbandName} is calling! 📞';
      didTrigger = true;
    }

    // 5:00 PM (1020): Husband returns home carrying any requested groceries!
    if (!_state.husbandDeliveryArrivedToday &&
        minuteOfDay >= 1020 &&
        _state.phone.pendingHusbandDelivery.isNotEmpty) {
      final updatedBag = Map<String, int>.from(_state.storage.unpackedBag);
      var itemCount = 0;
      _state.phone.pendingHusbandDelivery.forEach((itemId, qty) {
        if (qty <= 0) return;
        updatedBag[itemId] = (updatedBag[itemId] ?? 0) + qty;
        itemCount += qty;
      });
      final baseStorage = _state.storage.copyWith(
        unpackedBag: updatedBag,
        restockRewardEligible: true,
      );
      final updatedStorage = baseStorage.copyWith(
        neatnessScore: _computeNeatnessScore(baseStorage),
      );

      final msg = ChatMessage(
        id: _nextId('msg_delivery'),
        senderName: _state.phone.husbandName,
        senderRole: 'husband',
        text:
            'Nandito na ako, mahal! Put $itemCount grocery item${itemCount == 1 ? '' : 's'} right inside the pantry! 🛍️',
        day: _state.day,
        minuteOfDay: minuteOfDay,
      );

      _addLove(4.0);
      _state = _state.copyWith(
        storage: updatedStorage,
        pantry: _recomputePantryFromStorage(updatedStorage),
        husbandDeliveryArrivedToday: true,
        deliveryReceivedTodayCount:
            _state.deliveryReceivedTodayCount + itemCount,
        phone: _state.phone.copyWith(
          pendingHusbandDelivery: const {},
          messages: _appendMessage(_state.phone.messages, msg),
        ),
      );
      _lastFeedbackMessage =
          '${_state.phone.husbandName} arrived with $itemCount groceries! 🏡';
      didTrigger = true;
    }

    return didTrigger;
  }

  /// Prepares the end-of-day journal modal while keeping `day` at Day N (10:00 PM night).
  void _prepareDaySummary() {
    final finishedDay = _state.day;
    final highlight = _state.familyDinnerServedToday
        ? 'Shared a warm family dinner together!'
        : _state.phone.baonPackedToday
            ? 'Sent ${_state.phone.husbandName} off with a loving baon!'
            : _state.toddler.veggiesEatenToday > 0
                ? '${_state.toddler.name} ate healthy Glow veggies today!'
                : 'A calm, restful day inside Tahanan.';

    final summary = DaySummaryData(
      day: finishedDay,
      mealsCooked: _state.mealsCookedToday,
      veggiesFed: _state.toddler.veggiesEatenToday,
      choresDone: _state.choresDoneToday,
      cashEarned: _state.cashEarnedToday,
      cashSpent: _state.cashSpentToday,
      xpEarnedToday: _state.xpEarnedToday,
      loveGained: _state.loveGainedToday,
      toddlerHappinessAvg: _state.toddler.happinessAverage,
      baonPacked: _state.phone.baonPackedToday,
      billPaidOnTime: _state.billPaidOnTimeToday,
      deliveryReceivedCount: _state.deliveryReceivedTodayCount,
      milestonesUnlockedToday: _state.milestonesUnlockedToday,
      highlightNote: highlight,
    );

    _state = _state.copyWith(
      minuteOfDay: 1320, // 10:00 PM cozy night behind the Day Journal
      isPaused: true,
      lastDaySummary: summary,
      showDaySummary: true,
    );
  }

  /// Advances state cleanly from Day N into fresh morning Day N+1 (7:00 AM).
  void _advanceToNextDay() {
    final nextDay = _state.day + 1;
    _minuteFraction = 0.0;

    final nextWeather = _state.settings.weatherEnabled
        ? (nextDay % 4 == 0
            ? WeatherKind.rainy
            : nextDay % 3 == 0
                ? WeatherKind.breezy
                : WeatherKind.sunny)
        : WeatherKind.sunny;

    // Advance state into fresh morning (7:00 AM).
    _state = _state.copyWith(
      day: nextDay,
      minuteOfDay: 420,
      isPaused: false,
      weather: nextWeather,
      dailyDealItemIds: GroceryCatalog.dailyDealsForDay(nextDay),
      quests: DialogueCatalog.generateDailyQuests(
        day: nextDay,
        toddlerName: _state.toddler.name,
        husbandName: _state.phone.husbandName,
      ),
      chores: _spawnDailyChores(nextDay),
      momStats: _state.momStats.copyWith(
        energy: _state.momStats.maxEnergy,
        kapeBreaksToday: 0,
      ),
      toddler: _state.toddler.copyWith(
        isNapping: false,
        mealsEatenToday: 0,
        veggiesEatenToday: 0,
        tummy: (_state.toddler.tummy + 12.0).clamp(55.0, 100.0),
        freshness: (_state.toddler.freshness + 10.0).clamp(55.0, 100.0),
        moodBubble: 'Good morning! ☀️',
      ),
      phone: _state.phone.copyWith(
        husbandAtWork: false,
        baonPackedToday: false,
        clearBaonQuality: true,
        calledHusbandToday: false,
        budgetRequestedToday: false,
        pabiliCountToday: 0,
        missYouCountToday: 0,
        clearActiveIncomingCall: true,
      ),
      mealsCookedToday: 0,
      choresDoneToday: 0,
      cashEarnedToday: 0,
      cashSpentToday: 0,
      xpEarnedToday: 0,
      loveGainedToday: 0.0,
      billPaidOnTimeToday: false,
      deliveryReceivedTodayCount: 0,
      milestonesUnlockedToday: const [],
      husbandDeliveryArrivedToday: false,
      familyDinnerServedToday: false,
      roboWalisAutoCleanBuffer: 0.0,
      wateredPlantIdsToday: const [],
      focusClaimsToday: 0,
    );

    if (nextWeather == WeatherKind.rainy) {
      _autoWaterBalconyPlantsForRain();
    }

    // Payday check every paydayIntervalDays (default 3).
    if (nextDay >= _state.finance.nextPaydayDay) {
      final streakBonus =
          _state.finance.onTimeBillStreak.clamp(0, FinanceState.maxOnTimeBillStreak) *
              100;
      final totalAllowance = _state.finance.baseAllowance + streakBonus;
      _earnCash(
        totalAllowance,
        title: streakBonus > 0
            ? 'Payday Allowance (+₱$streakBonus streak)'
            : 'Payday Allowance',
        category: 'Allowance',
      );
      _state = _state.copyWith(
        finance: _state.finance.copyWith(
          nextPaydayDay: nextDay + _state.finance.paydayIntervalDays,
        ),
      );
    }

    // Auto-pay bills due on/before nextDay and reset streak if any bill is overdue.
    final updatedBills = List<HouseholdBill>.from(_state.finance.bills);
    var nextStreak = _state.finance.onTimeBillStreak;
    var anyOverdue = false;
    for (var i = 0; i < updatedBills.length; i++) {
      final b = updatedBills[i];
      if (!b.isPaid && b.autoPay && b.dueDay <= nextDay) {
        if (_state.finance.cash >= b.amount) {
          final isOnTime = b.dueDay >= nextDay;
          updatedBills[i] = b.copyWith(isPaid: true, paidOnDay: nextDay);
          _spendCash(
            b.amount,
            title: 'Auto-paid ${b.title}',
            category: 'Bills',
          );
          if (isOnTime) {
            nextStreak =
                (nextStreak + 1).clamp(0, FinanceState.maxOnTimeBillStreak);
          } else {
            anyOverdue = true;
          }
        } else if (b.dueDay < nextDay) {
          anyOverdue = true;
        }
      } else if (!b.isPaid && b.dueDay < nextDay) {
        anyOverdue = true;
      }
    }
    if (anyOverdue) {
      nextStreak = 0;
    }
    _state = _state.copyWith(
      finance: _state.finance.copyWith(
        bills: updatedBills,
        onTimeBillStreak: nextStreak.clamp(0, FinanceState.maxOnTimeBillStreak),
      ),
    );

    // Deliver a cozy daily neighborhood/Lola message.
    final dailyMsg = DialogueCatalog.dailyNeighborhoodMessage(
      day: nextDay,
      momName: _state.momStats.name,
      toddlerName: _state.toddler.name,
    );
    if (dailyMsg != null) {
      _state = _state.copyWith(
        phone: _state.phone.copyWith(
          messages: _appendMessage(_state.phone.messages, dailyMsg),
        ),
      );
    }

    // Recurring bills without duplicating already-unpaid bills of the same type.
    final newBills = <HouseholdBill>[];
    bool hasUnpaidType(BillType type) =>
        _state.finance.bills.any((b) => !b.isPaid && b.type == type);

    if (nextDay % 7 == 0) {
      if (!hasUnpaidType(BillType.electricity)) {
        newBills.add(
          HouseholdBill(
            id: 'bill_d${nextDay}_elec',
            type: BillType.electricity,
            title: 'Electricity (Meralco)',
            amount: 880,
            dueDay: nextDay + 3,
          ),
        );
      }
      if (!hasUnpaidType(BillType.rent)) {
        newBills.add(
          HouseholdBill(
            id: 'bill_d${nextDay}_rent',
            type: BillType.rent,
            title: 'House Rent',
            amount: 1600,
            dueDay: nextDay + 5,
          ),
        );
      }
    }

    if (nextDay % 14 == 0) {
      if (!hasUnpaidType(BillType.water)) {
        newBills.add(
          HouseholdBill(
            id: 'bill_d${nextDay}_water',
            type: BillType.water,
            title: 'Water Utility',
            amount: 320,
            dueDay: nextDay + 4,
          ),
        );
      }
      if (!hasUnpaidType(BillType.toddlerSupplies)) {
        newBills.add(
          HouseholdBill(
            id: 'bill_d${nextDay}_toddler',
            type: BillType.toddlerSupplies,
            title: 'Toddler Diapers & Milk',
            amount: 650,
            dueDay: nextDay + 5,
          ),
        );
      }
      if (!hasUnpaidType(BillType.wifi)) {
        newBills.add(
          HouseholdBill(
            id: 'bill_d${nextDay}_wifi',
            type: BillType.wifi,
            title: 'Home Wi-Fi Fiber',
            amount: 999,
            dueDay: nextDay + 6,
          ),
        );
      }
    }

    if (newBills.isNotEmpty) {
      _state = _state.copyWith(
        finance: _state.finance.copyWith(
          bills: [..._state.finance.bills, ...newBills],
        ),
      );
    }
  }

  /// Convenience rollover used by multi-day/midnight Cozy Check-In sync.
  void _rolloverDay() {
    _prepareDaySummary();
    _advanceToNextDay();
  }

  int _autoWaterBalconyPlantsForRain() {
    final watered = List<String>.from(_state.wateredPlantIdsToday);
    var count = 0;
    for (final f in _state.placedFurniture) {
      if (f.room != RoomId.balcony || f.isAppliance) continue;
      final item = FurnitureCatalog.byId(f.itemId);
      if (item?.category != FurnitureCategory.plant) continue;
      if (!watered.contains(f.instanceId)) {
        watered.add(f.instanceId);
        count++;
      }
    }
    if (count > 0) {
      _state = _state.copyWith(wateredPlantIdsToday: watered);
    }
    return count;
  }

  List<ActiveChore> _spawnDailyChores(int day) {
    final chores = <ActiveChore>[
      // CRITICAL: Keep ChoreType.tidyToys FIRST.
      ActiveChore(
        id: 'ch_d${day}_toys',
        type: ChoreType.tidyToys,
        title: 'Tidy Toddler Toys',
        room: unlockedRooms.contains(RoomId.nursery)
            ? RoomId.nursery
            : RoomId.living,
        gridX: 3,
        gridY: 4,
        energyCost: ChoreType.tidyToys.baseEnergyCost,
        xpReward: ChoreType.tidyToys.baseXpReward,
        cashBonus: ChoreType.tidyToys.baseCashBonus,
      ),
      ActiveChore(
        id: 'ch_d${day}_sweep',
        type: ChoreType.sweepFloor,
        title: 'Sweep Living Room',
        room: RoomId.living,
        gridX: 4,
        gridY: 3,
        energyCost: ChoreType.sweepFloor.baseEnergyCost,
        xpReward: ChoreType.sweepFloor.baseXpReward,
        cashBonus: ChoreType.sweepFloor.baseCashBonus,
      ),
      ActiveChore(
        id: 'ch_d${day}_dishes',
        type: ChoreType.washDishes,
        title: 'Wash Kitchen Dishes',
        room: RoomId.kitchen,
        gridX: 3,
        gridY: 1,
        energyCost: ChoreType.washDishes.baseEnergyCost,
        xpReward: ChoreType.washDishes.baseXpReward,
        cashBonus: ChoreType.washDishes.baseCashBonus,
      ),
      ActiveChore(
        id: 'ch_d${day}_water',
        type: ChoreType.waterPlants,
        title: 'Water Potted Plants',
        room: RoomId.living,
        gridX: 5,
        gridY: 1,
        energyCost: ChoreType.waterPlants.baseEnergyCost,
        xpReward: ChoreType.waterPlants.baseXpReward,
        cashBonus: ChoreType.waterPlants.baseCashBonus,
      ),
    ];

    if (unlockedRooms.contains(RoomId.laundry)) {
      chores.add(
        ActiveChore(
          id: 'ch_d${day}_laundry',
          type: ChoreType.laundry,
          title: 'Wash & Hang Laundry',
          room: RoomId.laundry,
          gridX: 2,
          gridY: 2,
          energyCost: ChoreType.laundry.baseEnergyCost,
          xpReward: ChoreType.laundry.baseXpReward,
          cashBonus: ChoreType.laundry.baseCashBonus,
        ),
      );
    }

    if (unlockedRooms.contains(RoomId.balcony)) {
      chores.add(
        ActiveChore(
          id: 'ch_d${day}_herbs',
          type: ChoreType.harvestHerbs,
          title: 'Harvest Balcony Herbs',
          room: RoomId.balcony,
          gridX: 2,
          gridY: 2,
          energyCost: ChoreType.harvestHerbs.baseEnergyCost,
          xpReward: ChoreType.harvestHerbs.baseXpReward,
          cashBonus: ChoreType.harvestHerbs.baseCashBonus,
        ),
      );
    }
    return chores;
  }

  bool _completeOneRoboWalisChore() =>
      _completeOneAutoCleanChore(byRoboWalis: true);

  bool _completeOneAutoCleanChore({required bool byRoboWalis}) {
    var idx = _state.chores.indexWhere(
      (c) =>
          !c.isCompleted &&
          (c.type == ChoreType.sweepFloor || c.type == ChoreType.tidyToys),
    );
    if (idx < 0 && !byRoboWalis) {
      idx = _state.chores.indexWhere((c) => !c.isCompleted);
    }
    if (idx < 0) return false;
    final chore = _state.chores[idx];
    final updatedChores = List<ActiveChore>.from(_state.chores);
    updatedChores[idx] = chore.copyWith(isCompleted: true, progress: 1.0);
    _state = _state.copyWith(
      chores: updatedChores,
      choresDoneToday: _state.choresDoneToday + 1,
    );
    _earnCash(
      chore.cashBonus,
      title: byRoboWalis
          ? 'Robo-Walis auto-cleaned ${chore.title}'
          : 'Away tidy bonus: ${chore.title}',
      category: 'Bonus',
    );
    _grantXp(chore.xpReward);
    _advanceQuest('chore', 1);
    return true;
  }

  CookedDish? _consumeServing(String dishId) {
    final idx = _state.cookedDishes.indexWhere((d) => d.dishId == dishId);
    if (idx < 0) return null;
    final dish = _state.cookedDishes[idx];
    final updated = List<CookedDish>.from(_state.cookedDishes);
    if (dish.servingsRemaining <= 1) {
      updated.removeAt(idx);
    } else {
      updated[idx] = dish.copyWith(
        servingsRemaining: dish.servingsRemaining - 1,
      );
    }
    _state = _state.copyWith(cookedDishes: updated);
    return dish;
  }

  void _checkToddlerMilestones() {
    final t = _state.toddler;
    final unlocked = List<String>.from(t.unlockedMilestoneIds);
    final unlockedToday = List<String>.from(_state.milestonesUnlockedToday);
    var memories = List<FamilyMemory>.from(_state.phone.memories);

    for (final m in DialogueCatalog.toddlerMilestones) {
      if (unlocked.contains(m.id)) continue;
      final met = switch (m.id) {
        'ms_first_meal' => t.totalMealsEaten >= 1,
        'ms_veggie_hero' => t.totalVeggiesEaten >= 3,
        'ms_giggle_buddy' => t.totalPlayCount >= 3,
        'ms_squeaky_clean' => t.totalBathCount >= 2,
        'ms_sweet_dreamer' => t.totalNapCount >= 2,
        'ms_glowing_heart' => t.happinessAverage >= 92.0,
        _ => false,
      };
      if (!met) continue;

      unlocked.add(m.id);
      unlockedToday.add(m.title);
      memories = _appendMemory(
        memories,
        FamilyMemory(
          id: _nextId('mem_ms'),
          title: '${m.emoji} ${m.title}',
          caption: '${t.name}: ${m.description}',
          day: _state.day,
          emoji: m.emoji,
          category: 'milestone',
        ),
      );
      _grantXp(m.rewardXp);
      _earnCash(
        m.rewardCash,
        title: 'Milestone: ${m.title}',
        category: 'Milestone',
      );
    }

    if (unlocked.length != t.unlockedMilestoneIds.length) {
      _state = _state.copyWith(
        toddler: _state.toddler.copyWith(unlockedMilestoneIds: unlocked),
        milestonesUnlockedToday: unlockedToday,
        phone: _state.phone.copyWith(memories: memories),
      );
    }
  }

  void _grantXp(int amount) {
    if (amount <= 0) return;
    var mom = _state.momStats;
    var xp = mom.xp + amount;
    var level = mom.level;
    var needed = mom.xpToNextLevel;
    var maxEnergy = mom.maxEnergy;

    while (xp >= needed) {
      xp -= needed;
      level++;
      needed = 100 + (level - 1) * 50;
      maxEnergy = (maxEnergy + 10.0).clamp(100.0, 160.0);
    }

    _state = _state.copyWith(
      momStats: mom.copyWith(
        level: level,
        xp: xp,
        xpToNextLevel: needed,
        maxEnergy: maxEnergy,
        energy: level > mom.level ? maxEnergy : mom.energy,
      ),
      xpEarnedToday: _state.xpEarnedToday + amount,
    );
  }

  void _earnCash(
    int amount, {
    required String title,
    required String category,
  }) {
    if (amount <= 0) return;
    final fin = _state.finance;
    final newCash = fin.cash + amount;
    final entry = TransactionEntry(
      id: _nextId('tx'),
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      title: title,
      category: category,
      amount: amount,
      isIncome: true,
    );
    _state = _state.copyWith(
      finance: fin.copyWith(
        cash: newCash,
        totalEarned: fin.totalEarned + amount,
        transactions: [entry, ...fin.transactions].take(60).toList(),
      ),
      cashEarnedToday: _state.cashEarnedToday + amount,
    );
  }

  void _spendCash(
    int amount, {
    required String title,
    required String category,
  }) {
    if (amount <= 0) return;
    final fin = _state.finance;
    final newCash = (fin.cash - amount).clamp(0, 10000000);
    final entry = TransactionEntry(
      id: _nextId('tx'),
      day: _state.day,
      minuteOfDay: _state.minuteOfDay,
      title: title,
      category: category,
      amount: -amount,
      isIncome: false,
    );
    _state = _state.copyWith(
      finance: fin.copyWith(
        cash: newCash,
        totalSpent: fin.totalSpent + amount,
        transactions: [entry, ...fin.transactions].take(60).toList(),
      ),
      cashSpentToday: _state.cashSpentToday + amount,
    );
  }

  void _addLove(double delta) {
    final nextLove = (_state.phone.loveScore + delta).clamp(0.0, 100.0);
    _state = _state.copyWith(
      phone: _state.phone.copyWith(loveScore: nextLove),
      loveGainedToday: _state.loveGainedToday + (delta > 0 ? delta : 0),
    );
  }

  void _advanceQuest(String kind, int amount) {
    final updated = _state.quests.map((q) {
      if (q.kind == kind && !q.isCompleted && !q.isClaimed) {
        return q.copyWith(
          currentCount: (q.currentCount + amount).clamp(0, q.targetCount),
        );
      }
      return q;
    }).toList();
    _state = _state.copyWith(quests: updated);
  }

  void _applySurfaceInternal(RoomId room, SurfaceStyle style) {
    if (style.kind == SurfaceKind.wallpaper) {
      final map = Map<RoomId, String>.from(_state.roomWallpapers);
      map[room] = style.id;
      _state = _state.copyWith(roomWallpapers: map);
    } else {
      final map = Map<RoomId, String>.from(_state.roomFloorings);
      map[room] = style.id;
      _state = _state.copyWith(roomFloorings: map);
    }
  }

  bool _isRugItemId(String itemId, {required bool isAppliance}) {
    if (isAppliance) return false;
    final iconKey = FurnitureCatalog.byId(itemId)?.iconKey;
    return iconKey == 'rug' || iconKey == 'play_mat';
  }

  static const Set<String> _tabletopLampIds = {
    'table_lamp_peach',
    'bedside_amber_lamp',
    'nursery_cloud_lamp',
    'laundry_glow_lamp',
  };

  static const Set<String> _supportSurfaceIds = {
    'cozy_desk',
    'nightstand_rattan',
    'prep_counter',
  };

  bool _isDeskLaptopPair(String aId, String bId) =>
      (aId == 'cozy_laptop' && bId == 'cozy_desk') ||
      (aId == 'cozy_desk' && bId == 'cozy_laptop');

  bool _isTabletopSurfacePair(String aId, String bId) =>
      _isDeskLaptopPair(aId, bId) ||
      (_tabletopLampIds.contains(aId) && _supportSurfaceIds.contains(bId)) ||
      (_supportSurfaceIds.contains(aId) && _tabletopLampIds.contains(bId));

  (int, int)? _findOpenSurfaceCell(
    RoomId room, {
    required int width,
    required int height,
    required String itemId,
    String? ignoreInstanceId,
    bool isAppliance = false,
  }) {
    for (final surface in _state.placedFurniture) {
      if (surface.room != room ||
          !_supportSurfaceIds.contains(surface.itemId)) {
        continue;
      }
      if (!_hasCollision(
        room,
        surface.gridX,
        surface.gridY,
        width,
        height,
        ignoreInstanceId: ignoreInstanceId,
        itemId: itemId,
        isAppliance: isAppliance,
      )) {
        return (surface.gridX, surface.gridY);
      }
    }
    return null;
  }

  (int, int)? _findOpenCell(
    RoomId room, {
    int width = 1,
    int height = 1,
    String? itemId,
    bool isAppliance = false,
  }) {
    for (var y = 0; y <= 6 - height; y++) {
      for (var x = 0; x <= 6 - width; x++) {
        if (!_hasCollision(
          room,
          x,
          y,
          width,
          height,
          itemId: itemId,
          isAppliance: isAppliance,
        )) {
          return (x, y);
        }
      }
    }
    return null;
  }

  bool _hasCollision(
    RoomId room,
    int x,
    int y,
    int width,
    int height, {
    String? ignoreInstanceId,
    String? itemId,
    bool isAppliance = false,
  }) {
    // Floor rugs and play mats act as non-blocking under-layers.
    if (itemId != null && _isRugItemId(itemId, isAppliance: isAppliance)) {
      return false;
    }

    for (final placed in _state.placedFurniture) {
      if (placed.room != room || placed.instanceId == ignoreInstanceId) {
        continue;
      }
      if (_isRugItemId(placed.itemId, isAppliance: placed.isAppliance)) {
        continue;
      }
      if (itemId != null && _isTabletopSurfacePair(itemId, placed.itemId)) {
        continue;
      }
      final item =
          placed.isAppliance ? null : FurnitureCatalog.byId(placed.itemId);
      final w = item?.width ?? 1;
      final h = item?.height ?? 1;
      final effW = placed.rotationQuarterTurns % 2 == 0 ? w : h;
      final effH = placed.rotationQuarterTurns % 2 == 0 ? h : w;

      final overlapsX = x < placed.gridX + effW && x + width > placed.gridX;
      final overlapsY = y < placed.gridY + effH && y + height > placed.gridY;
      if (overlapsX && overlapsY) return true;
    }
    return false;
  }

  Map<String, int> _recomputePantryFromStorage(HomeStorageState storage) =>
      storage.computePantryTotals();

  int _computeNeatnessScore(HomeStorageState storage) =>
      HomeStorageState.computeNeatnessScore(
        containers: storage.containers,
        unpackedBag: storage.unpackedBag,
      );

  /// Deducts [ingredients] from [storage] FIFO:
  /// unpackedBag first -> non-ideal containers -> ideal containers.
  HomeStorageState _deductIngredientsFifo(
    HomeStorageState storage,
    Map<String, int> ingredients,
  ) {
    final updatedBag = Map<String, int>.from(storage.unpackedBag);
    final updatedContainers =
        List<StorageContainerSlot>.from(storage.containers);

    ingredients.forEach((itemId, needed) {
      var remaining = needed;
      if (remaining <= 0) return;

      // 1. Unpacked bag first
      final bagHave = updatedBag[itemId] ?? 0;
      if (bagHave > 0) {
        final take = remaining.clamp(0, bagHave);
        final left = bagHave - take;
        if (left <= 0) {
          updatedBag.remove(itemId);
        } else {
          updatedBag[itemId] = left;
        }
        remaining -= take;
      }

      // 2. Non-ideal unlocked containers
      for (var i = 0; i < updatedContainers.length && remaining > 0; i++) {
        final c = updatedContainers[i];
        if (c.isIdealFor(itemId)) continue;
        final have = c.storedItems[itemId] ?? 0;
        if (have <= 0) continue;
        final take = remaining.clamp(0, have);
        final stored = Map<String, int>.from(c.storedItems);
        final left = have - take;
        if (left <= 0) {
          stored.remove(itemId);
        } else {
          stored[itemId] = left;
        }
        updatedContainers[i] = c.copyWith(storedItems: stored);
        remaining -= take;
      }

      // 3. Ideal containers
      for (var i = 0; i < updatedContainers.length && remaining > 0; i++) {
        final c = updatedContainers[i];
        if (!c.isIdealFor(itemId)) continue;
        final have = c.storedItems[itemId] ?? 0;
        if (have <= 0) continue;
        final take = remaining.clamp(0, have);
        final stored = Map<String, int>.from(c.storedItems);
        final left = have - take;
        if (left <= 0) {
          stored.remove(itemId);
        } else {
          stored[itemId] = left;
        }
        updatedContainers[i] = c.copyWith(storedItems: stored);
        remaining -= take;
      }
    });

    final base = storage.copyWith(
      containers: updatedContainers,
      unpackedBag: updatedBag,
    );
    return base.copyWith(neatnessScore: _computeNeatnessScore(base));
  }

  List<ChatMessage> _appendMessage(List<ChatMessage> current, ChatMessage msg) {
    final next = [...current, msg];
    if (next.length <= _maxMessages) return next;
    return next.sublist(next.length - _maxMessages);
  }

  List<FamilyMemory> _appendMemory(List<FamilyMemory> current, FamilyMemory mem) {
    final next = [...current, mem];
    if (next.length <= _maxMemories) return next;
    return next.sublist(next.length - _maxMemories);
  }

  void _grantRestockBonus() {
    if (!_state.storage.restockRewardEligible) return;
    _grantXp(25);
    _earnCash(
      80,
      title: 'ASMR Ref Restock Bonus',
      category: 'Bonus',
    );
    final storage = _state.storage;
    final unlockMemory = !storage.unlockedRestockMemory;
    final nextStorage = storage.copyWith(
      restocksCompleted: storage.restocksCompleted + 1,
      unlockedRestockMemory: true,
      restockRewardEligible: false,
    );
    if (unlockMemory) {
      final memory = FamilyMemory(
        id: _nextId('mem_restock'),
        title: 'ASMR Ref Restocked! 🧊',
        caption:
            'Every jar, egg tray, and crisper bin sparkles in Tahanan on Day ${_state.day}!',
        day: _state.day,
        emoji: '🧊',
        category: 'home',
      );
      _state = _state.copyWith(
        storage: nextStorage,
        phone: _state.phone.copyWith(
          memories: _appendMemory(_state.phone.memories, memory),
        ),
      );
    } else {
      _state = _state.copyWith(storage: nextStorage);
    }
    _lastFeedbackMessage =
        '${_lastFeedbackMessage ?? 'All stocked!'} • Restock Bonus +₱80 & +25 XP!';
  }

  String _nextId(String prefix) {
    final ts = _clock().microsecondsSinceEpoch;
    return '${prefix}_${_state.day}_${ts}_${_idCounter++}';
  }

  void _commit({DateTime? timestampOverride}) {
    _hasSavedGame = true;
    _state = _state.copyWith(
      lastActiveEpochMs: (timestampOverride ?? _clock()).millisecondsSinceEpoch,
    );
    notifyListeners();
    unawaited(_repository.save(_state));
  }
}
