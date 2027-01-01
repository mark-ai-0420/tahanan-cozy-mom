import 'package:tahanan_cozy_mom/models/chore_models.dart';
import 'package:tahanan_cozy_mom/models/finance_models.dart';
import 'package:tahanan_cozy_mom/models/json_helpers.dart';
import 'package:tahanan_cozy_mom/models/phone_models.dart';
import 'package:tahanan_cozy_mom/models/recipe_models.dart';
import 'package:tahanan_cozy_mom/models/room_models.dart';
import 'package:tahanan_cozy_mom/models/storage_models.dart';
import 'package:tahanan_cozy_mom/models/toddler_models.dart';

/// Daily cozy goal rewarding XP and household budget bonus.
class DailyQuest {
  const DailyQuest({
    required this.id,
    required this.title,
    required this.description,
    required this.kind,
    required this.targetCount,
    this.currentCount = 0,
    required this.rewardCash,
    required this.rewardXp,
    this.isClaimed = false,
  });

  final String id;
  final String title;
  final String description;
  /// Action key: cook, chore, toddler_feed, toddler_play, toddler_bath, baon,
  /// grocery, bill, decor, call_husband, veggie.
  final String kind;
  final int targetCount;
  final int currentCount;
  final int rewardCash;
  final int rewardXp;
  final bool isClaimed;

  bool get isCompleted => currentCount >= targetCount;

  double get progress =>
      targetCount <= 0 ? 1.0 : (currentCount / targetCount).clamp(0.0, 1.0);

  DailyQuest copyWith({
    String? id,
    String? title,
    String? description,
    String? kind,
    int? targetCount,
    int? currentCount,
    int? rewardCash,
    int? rewardXp,
    bool? isClaimed,
  }) {
    return DailyQuest(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      kind: kind ?? this.kind,
      targetCount: (targetCount ?? this.targetCount).clamp(1, 99),
      currentCount: (currentCount ?? this.currentCount).clamp(0, 99),
      rewardCash: rewardCash ?? this.rewardCash,
      rewardXp: rewardXp ?? this.rewardXp,
      isClaimed: isClaimed ?? this.isClaimed,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'kind': kind,
        'targetCount': targetCount,
        'currentCount': currentCount,
        'rewardCash': rewardCash,
        'rewardXp': rewardXp,
        'isClaimed': isClaimed,
      };

  factory DailyQuest.fromJson(Map<String, dynamic> json) {
    return DailyQuest(
      id: readString(json, 'id', 'quest_0'),
      title: readString(json, 'title', 'Cozy Task'),
      description: readString(json, 'description'),
      kind: readString(json, 'kind', 'cook'),
      targetCount: readInt(json, 'targetCount', 1).clamp(1, 99),
      currentCount: readInt(json, 'currentCount', 0).clamp(0, 99),
      rewardCash: readInt(json, 'rewardCash', 120),
      rewardXp: readInt(json, 'rewardXp', 25),
      isClaimed: readBool(json, 'isClaimed'),
    );
  }
}

/// Snapshot displayed at the end of each cozy day.
class DaySummaryData {
  const DaySummaryData({
    required this.day,
    this.mealsCooked = 0,
    this.veggiesFed = 0,
    this.choresDone = 0,
    this.cashEarned = 0,
    this.cashSpent = 0,
    this.xpEarnedToday = 0,
    this.loveGained = 0.0,
    this.toddlerHappinessAvg = 80.0,
    this.baonPacked = false,
    this.billPaidOnTime = false,
    this.deliveryReceivedCount = 0,
    this.milestonesUnlockedToday = const [],
    this.highlightNote = 'Another warm day inside Tahanan.',
  });

  final int day;
  final int mealsCooked;
  final int veggiesFed;
  final int choresDone;
  final int cashEarned;
  final int cashSpent;
  final int xpEarnedToday;
  final double loveGained;
  final double toddlerHappinessAvg;
  final bool baonPacked;
  final bool billPaidOnTime;
  final int deliveryReceivedCount;
  final List<String> milestonesUnlockedToday;
  final String highlightNote;

  DaySummaryData copyWith({
    int? day,
    int? mealsCooked,
    int? veggiesFed,
    int? choresDone,
    int? cashEarned,
    int? cashSpent,
    int? xpEarnedToday,
    double? loveGained,
    double? toddlerHappinessAvg,
    bool? baonPacked,
    bool? billPaidOnTime,
    int? deliveryReceivedCount,
    List<String>? milestonesUnlockedToday,
    String? highlightNote,
  }) {
    return DaySummaryData(
      day: day ?? this.day,
      mealsCooked: mealsCooked ?? this.mealsCooked,
      veggiesFed: veggiesFed ?? this.veggiesFed,
      choresDone: choresDone ?? this.choresDone,
      cashEarned: cashEarned ?? this.cashEarned,
      cashSpent: cashSpent ?? this.cashSpent,
      xpEarnedToday: xpEarnedToday ?? this.xpEarnedToday,
      loveGained: loveGained ?? this.loveGained,
      toddlerHappinessAvg: toddlerHappinessAvg ?? this.toddlerHappinessAvg,
      baonPacked: baonPacked ?? this.baonPacked,
      billPaidOnTime: billPaidOnTime ?? this.billPaidOnTime,
      deliveryReceivedCount:
          deliveryReceivedCount ?? this.deliveryReceivedCount,
      milestonesUnlockedToday:
          milestonesUnlockedToday ?? this.milestonesUnlockedToday,
      highlightNote: highlightNote ?? this.highlightNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'day': day,
        'mealsCooked': mealsCooked,
        'veggiesFed': veggiesFed,
        'choresDone': choresDone,
        'cashEarned': cashEarned,
        'cashSpent': cashSpent,
        'xpEarnedToday': xpEarnedToday,
        'loveGained': loveGained,
        'toddlerHappinessAvg': toddlerHappinessAvg,
        'baonPacked': baonPacked,
        'billPaidOnTime': billPaidOnTime,
        'deliveryReceivedCount': deliveryReceivedCount,
        'milestonesUnlockedToday': milestonesUnlockedToday,
        'highlightNote': highlightNote,
      };

  factory DaySummaryData.fromJson(Map<String, dynamic> json) {
    return DaySummaryData(
      day: readInt(json, 'day', 1).clamp(1, 99999),
      mealsCooked: readInt(json, 'mealsCooked', 0),
      veggiesFed: readInt(json, 'veggiesFed', 0),
      choresDone: readInt(json, 'choresDone', 0),
      cashEarned: readInt(json, 'cashEarned', 0),
      cashSpent: readInt(json, 'cashSpent', 0),
      xpEarnedToday: readInt(json, 'xpEarnedToday', 0).clamp(0, 1000000),
      loveGained: readDouble(json, 'loveGained', 0.0),
      toddlerHappinessAvg: readDouble(json, 'toddlerHappinessAvg', 80.0),
      baonPacked: readBool(json, 'baonPacked'),
      billPaidOnTime: readBool(json, 'billPaidOnTime'),
      deliveryReceivedCount: readInt(json, 'deliveryReceivedCount', 0),
      milestonesUnlockedToday: readStringList(json, 'milestonesUnlockedToday'),
      highlightNote: readString(
        json,
        'highlightNote',
        'Another warm day inside Tahanan.',
      ),
    );
  }
}

/// Ambient Philippine weather state affecting atmosphere and balcony plants.
enum WeatherKind {
  sunny,
  breezy,
  rainy;

  String get label => switch (this) {
        WeatherKind.sunny => 'Sunny',
        WeatherKind.breezy => 'Breezy',
        WeatherKind.rainy => 'Rainy',
      };

  String get emoji => switch (this) {
        WeatherKind.sunny => '☀️',
        WeatherKind.breezy => '🍃',
        WeatherKind.rainy => '🌧️',
      };
}

/// Time progression style: fast playable days or real-clock cozy check-ins.
enum GamePacingMode {
  playableDays,
  cozyCheckIn;

  String get label => switch (this) {
        GamePacingMode.playableDays => 'Playable Days',
        GamePacingMode.cozyCheckIn => 'Cozy Check-In',
      };

  String get subtitle => switch (this) {
        GamePacingMode.playableDays =>
          '~6 min cozy days (pause or speed up anytime)',
        GamePacingMode.cozyCheckIn =>
          'Follows your real clock — check in 2–3× a day',
      };
}

/// Welcome-back recap snapshot shown after returning in Cozy Check-In mode.
class AwaySummaryData {
  const AwaySummaryData({
    required this.elapsedMinutes,
    required this.daysPassed,
    required this.choresAutoCleaned,
    required this.herbsHarvested,
    required this.energyRestored,
    required this.newTimeLabel,
    this.highlights = const [],
  });

  final int elapsedMinutes;
  final int daysPassed;
  final int choresAutoCleaned;
  final int herbsHarvested;
  final int energyRestored;
  final String newTimeLabel;
  final List<String> highlights;
}

/// Audio & cozy evening ambiance settings persisted with the save file.
class GameSettings {
  const GameSettings({
    this.bgmEnabled = true,
    this.sfxEnabled = true,
    this.ambientEnabled = true,
    this.weatherEnabled = true,
    this.bgmVolume = 0.35,
    this.sfxVolume = 0.65,
    this.nightWarmth = 0.85,
    this.pacingMode = GamePacingMode.playableDays,
  });

  final bool bgmEnabled;
  final bool sfxEnabled;
  final bool ambientEnabled;
  final bool weatherEnabled;
  final double bgmVolume;
  final double sfxVolume;
  /// Controls warm amber glow strength at night (0.5 .. 1.0).
  final double nightWarmth;
  final GamePacingMode pacingMode;

  GameSettings copyWith({
    bool? bgmEnabled,
    bool? sfxEnabled,
    bool? ambientEnabled,
    bool? weatherEnabled,
    double? bgmVolume,
    double? sfxVolume,
    double? nightWarmth,
    GamePacingMode? pacingMode,
  }) {
    return GameSettings(
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      ambientEnabled: ambientEnabled ?? this.ambientEnabled,
      weatherEnabled: weatherEnabled ?? this.weatherEnabled,
      bgmVolume: (bgmVolume ?? this.bgmVolume).clamp(0.0, 1.0),
      sfxVolume: (sfxVolume ?? this.sfxVolume).clamp(0.0, 1.0),
      nightWarmth: (nightWarmth ?? this.nightWarmth).clamp(0.5, 1.0),
      pacingMode: pacingMode ?? this.pacingMode,
    );
  }

  Map<String, dynamic> toJson() => {
        'bgmEnabled': bgmEnabled,
        'sfxEnabled': sfxEnabled,
        'ambientEnabled': ambientEnabled,
        'weatherEnabled': weatherEnabled,
        'bgmVolume': bgmVolume,
        'sfxVolume': sfxVolume,
        'nightWarmth': nightWarmth,
        'pacingMode': pacingMode.name,
      };

  factory GameSettings.fromJson(Map<String, dynamic> json) {
    return GameSettings(
      bgmEnabled: readBool(json, 'bgmEnabled', true),
      sfxEnabled: readBool(json, 'sfxEnabled', true),
      ambientEnabled: readBool(json, 'ambientEnabled', true),
      weatherEnabled: readBool(json, 'weatherEnabled', true),
      bgmVolume: readDouble(json, 'bgmVolume', 0.35).clamp(0.0, 1.0),
      sfxVolume: readDouble(json, 'sfxVolume', 0.65).clamp(0.0, 1.0),
      nightWarmth: readDouble(json, 'nightWarmth', 0.85).clamp(0.5, 1.0),
      pacingMode: readEnum(
        GamePacingMode.values,
        json['pacingMode'],
        GamePacingMode.playableDays,
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GameSettings &&
        other.bgmEnabled == bgmEnabled &&
        other.sfxEnabled == sfxEnabled &&
        other.ambientEnabled == ambientEnabled &&
        other.weatherEnabled == weatherEnabled &&
        other.bgmVolume == bgmVolume &&
        other.sfxVolume == sfxVolume &&
        other.nightWarmth == nightWarmth &&
        other.pacingMode == pacingMode;
  }

  @override
  int get hashCode => Object.hash(
        bgmEnabled,
        sfxEnabled,
        ambientEnabled,
        weatherEnabled,
        bgmVolume,
        sfxVolume,
        nightWarmth,
        pacingMode,
      );
}

/// Player character stats & level progression.
class MomStats {
  const MomStats({
    required this.name,
    this.outfitColorHex = '#E8A5A5',
    this.level = 1,
    this.xp = 0,
    this.xpToNextLevel = 100,
    this.energy = 100.0,
    this.maxEnergy = 100.0,
    this.kapeBreaksToday = 0,
  });

  final String name;
  final String outfitColorHex;
  final int level;
  final int xp;
  final int xpToNextLevel;
  final double energy;
  final double maxEnergy;
  final int kapeBreaksToday;

  double get xpProgress =>
      xpToNextLevel <= 0 ? 1.0 : (xp / xpToNextLevel).clamp(0.0, 1.0);

  double get energyFraction =>
      maxEnergy <= 0 ? 1.0 : (energy / maxEnergy).clamp(0.0, 1.0);

  MomStats copyWith({
    String? name,
    String? outfitColorHex,
    int? level,
    int? xp,
    int? xpToNextLevel,
    double? energy,
    double? maxEnergy,
    int? kapeBreaksToday,
  }) {
    final resolvedMax = (maxEnergy ?? this.maxEnergy).clamp(50.0, 200.0);
    return MomStats(
      name: name ?? this.name,
      outfitColorHex: outfitColorHex ?? this.outfitColorHex,
      level: (level ?? this.level).clamp(1, 50),
      xp: (xp ?? this.xp).clamp(0, 1000000),
      xpToNextLevel: (xpToNextLevel ?? this.xpToNextLevel).clamp(50, 10000),
      energy: (energy ?? this.energy).clamp(0.0, resolvedMax),
      maxEnergy: resolvedMax,
      kapeBreaksToday: (kapeBreaksToday ?? this.kapeBreaksToday).clamp(0, 99),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'outfitColorHex': outfitColorHex,
        'level': level,
        'xp': xp,
        'xpToNextLevel': xpToNextLevel,
        'energy': energy,
        'maxEnergy': maxEnergy,
        'kapeBreaksToday': kapeBreaksToday,
      };

  factory MomStats.fromJson(Map<String, dynamic> json) {
    final maxEnergy = readDouble(json, 'maxEnergy', 100.0).clamp(50.0, 200.0);
    return MomStats(
      name: readString(json, 'name', 'Maya'),
      outfitColorHex: readString(json, 'outfitColorHex', '#E8A5A5'),
      level: readInt(json, 'level', 1).clamp(1, 50),
      xp: readInt(json, 'xp', 0).clamp(0, 1000000),
      xpToNextLevel: readInt(json, 'xpToNextLevel', 100).clamp(50, 10000),
      energy: readDouble(json, 'energy', maxEnergy).clamp(0.0, maxEnergy),
      maxEnergy: maxEnergy,
      kapeBreaksToday: readInt(json, 'kapeBreaksToday', 0).clamp(0, 99),
    );
  }
}

/// Complete immutable root state saved atomically to SharedPreferences.
class GameState {
  const GameState({
    this.schemaVersion = 1,
    this.hasCompletedOnboarding = false,
    this.day = 1,
    this.minuteOfDay = 420,
    this.isPaused = false,
    this.speedMultiplier = 1,
    this.houseTier = HouseTier.bahayMaliit,
    this.activeRoom = RoomId.living,
    this.placedFurniture = const [],
    this.ownedFurnitureIds = const [],
    this.ownedApplianceIds = const [],
    this.ownedSurfaceIds = const [],
    this.roomWallpapers = const {},
    this.roomFloorings = const {},
    this.pantry = const {},
    this.cookedDishes = const [],
    this.dailyDealItemIds = const [],
    this.chores = const [],
    this.quests = const [],
    this.lastDaySummary,
    this.showDaySummary = false,
    this.settings = const GameSettings(),
    required this.toddler,
    required this.finance,
    required this.phone,
    required this.momStats,
    this.mealsCookedToday = 0,
    this.choresDoneToday = 0,
    this.cashEarnedToday = 0,
    this.cashSpentToday = 0,
    this.xpEarnedToday = 0,
    this.loveGainedToday = 0.0,
    this.billPaidOnTimeToday = false,
    this.deliveryReceivedTodayCount = 0,
    this.milestonesUnlockedToday = const [],
    this.husbandDeliveryArrivedToday = false,
    this.familyDinnerServedToday = false,
    this.day1CallTriggered = false,
    this.roboWalisAutoCleanBuffer = 0.0,
    this.lampOverrides = const {},
    this.wateredPlantIdsToday = const [],
    this.lastActiveEpochMs = 0,
    this.focusSessionsCompleted = 0,
    this.focusClaimsToday = 0,
    this.checkInClockOffsetMinutes = 0,
    this.weather = WeatherKind.sunny,
    this.storage = const HomeStorageState(),
  });

  static const int maxFocusClaimsPerDay = 4;

  final int schemaVersion;
  final bool hasCompletedOnboarding;
  final int day;
  /// Minutes since midnight (0..1439). Day starts at 420 (7:00 AM).
  final int minuteOfDay;
  final bool isPaused;
  final int speedMultiplier;
  final HouseTier houseTier;
  final RoomId activeRoom;
  final List<PlacedFurniture> placedFurniture;
  final List<String> ownedFurnitureIds;
  final List<String> ownedApplianceIds;
  final List<String> ownedSurfaceIds;
  final Map<RoomId, String> roomWallpapers;
  final Map<RoomId, String> roomFloorings;
  final Map<String, int> pantry;
  final List<CookedDish> cookedDishes;
  final List<String> dailyDealItemIds;
  final List<ActiveChore> chores;
  final List<DailyQuest> quests;
  final DaySummaryData? lastDaySummary;
  final bool showDaySummary;
  final GameSettings settings;
  final ToddlerState toddler;
  final FinanceState finance;
  final PhoneState phone;
  final MomStats momStats;

  // Per-day trackers used to compile DaySummaryData cleanly on rollover.
  final int mealsCookedToday;
  final int choresDoneToday;
  final int cashEarnedToday;
  final int cashSpentToday;
  final int xpEarnedToday;
  final double loveGainedToday;
  final bool billPaidOnTimeToday;
  final int deliveryReceivedTodayCount;
  final List<String> milestonesUnlockedToday;
  final bool husbandDeliveryArrivedToday;
  final bool familyDinnerServedToday;
  final bool day1CallTriggered;
  final double roboWalisAutoCleanBuffer;
  /// Maps placed furniture instanceId -> explicit user ON/OFF override.
  final Map<String, bool> lampOverrides;
  /// Plant instanceIds watered today; resets on day rollover.
  final List<String> wateredPlantIdsToday;
  /// Wall-clock timestamp of last persisted activity (ms since epoch).
  final int lastActiveEpochMs;
  /// Lifetime count of completed Cozy Focus companion sessions.
  final int focusSessionsCompleted;
  /// Daily count of Cozy Focus reward claims (capped at [maxFocusClaimsPerDay]).
  final int focusClaimsToday;
  /// Offset from real wall-clock minute used by Cozy Check-In period skipping.
  final int checkInClockOffsetMinutes;
  /// Current ambient weather state.
  final WeatherKind weather;
  /// TikTok-style Freezer, Refrigerator, and Pantry container state.
  final HomeStorageState storage;

  int get remainingFocusClaimsToday =>
      (maxFocusClaimsPerDay - focusClaimsToday).clamp(0, maxFocusClaimsPerDay);
  bool get canClaimFocusToday => focusClaimsToday < maxFocusClaimsPerDay;

  /// Sum of unpaid household bills due within the next 3 days (inclusive).
  int get unpaidDueSoonTotal => finance.bills
      .where((b) => !b.isPaid && b.dueDay <= day + 3)
      .fold<int>(0, (sum, b) => sum + b.amount);

  /// Wallet cash minus unpaid bills due soon, helping avoid cash crunches.
  int get safeToSpendCash => finance.cash - unpaidDueSoonTotal;

  /// Rich starter home state with non-overlapping 6x6 furniture, warm lamps,
  /// unified storage/pantry, Lola's welcome chat, bills, chores, and 3 starter quests.
  factory GameState.initial({
    String momName = 'Maya',
    String toddlerName = 'Milo',
    String husbandName = 'Paolo',
    String outfitColorHex = '#E8A5A5',
    bool hasCompletedOnboarding = false,
  }) {
    final starterFurniture = <PlacedFurniture>[
      // Living Room (non-overlapping 6x6 layout with desk & warm lamps)
      const PlacedFurniture(
        instanceId: 'st_living_lamp',
        itemId: 'warm_floor_lamp',
        room: RoomId.living,
        gridX: 0,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_sofa',
        itemId: 'rattan_sofa',
        room: RoomId.living,
        gridX: 1,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_desk',
        itemId: 'cozy_desk',
        room: RoomId.living,
        gridX: 4,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_plant',
        itemId: 'monstera_pot',
        room: RoomId.living,
        gridX: 5,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_table_lamp',
        itemId: 'table_lamp_peach',
        room: RoomId.living,
        gridX: 4,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_coffee',
        itemId: 'cozy_coffee_table',
        room: RoomId.living,
        gridX: 2,
        gridY: 2,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_rug',
        itemId: 'woven_rug',
        room: RoomId.living,
        gridX: 1,
        gridY: 2,
      ),
      const PlacedFurniture(
        instanceId: 'st_living_toybox',
        itemId: 'toddler_toy_box',
        room: RoomId.living,
        gridX: 0,
        gridY: 3,
      ),

      // Kitchen (non-overlapping 6x6 layout)
      const PlacedFurniture(
        instanceId: 'st_kitchen_fridge',
        itemId: 'classic_fridge',
        room: RoomId.kitchen,
        gridX: 0,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_kitchen_stove',
        itemId: 'pastel_stove',
        room: RoomId.kitchen,
        gridX: 1,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_kitchen_counter',
        itemId: 'prep_counter',
        room: RoomId.kitchen,
        gridX: 2,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_kitchen_lamp',
        itemId: 'pendant_glow_lamp',
        room: RoomId.kitchen,
        gridX: 4,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_kitchen_herb',
        itemId: 'malunggay_pot',
        room: RoomId.kitchen,
        gridX: 5,
        gridY: 1,
      ),
      const PlacedFurniture(
        instanceId: 'st_kitchen_dining',
        itemId: 'dining_table_wood',
        room: RoomId.kitchen,
        gridX: 2,
        gridY: 3,
      ),

      // Bedroom (non-overlapping 6x6 layout)
      const PlacedFurniture(
        instanceId: 'st_bed_lamp',
        itemId: 'bedside_amber_lamp',
        room: RoomId.bedroom,
        gridX: 0,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_bed_main',
        itemId: 'queen_linen_bed',
        room: RoomId.bedroom,
        gridX: 1,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_bed_nightstand',
        itemId: 'nightstand_rattan',
        room: RoomId.bedroom,
        gridX: 3,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_bed_wardrobe',
        itemId: 'bamboo_wardrobe',
        room: RoomId.bedroom,
        gridX: 4,
        gridY: 0,
      ),
      const PlacedFurniture(
        instanceId: 'st_bed_crib',
        itemId: 'toddler_crib_starter',
        room: RoomId.bedroom,
        gridX: 4,
        gridY: 3,
      ),
    ];

    final starterOwnedFurniture = starterFurniture
        .map((f) => f.itemId)
        .toSet()
        .toList();

    final starterBills = <HouseholdBill>[
      const HouseholdBill(
        id: 'bill_d1_elec',
        type: BillType.electricity,
        title: 'Electricity (Meralco)',
        amount: 850,
        dueDay: 4,
      ),
      const HouseholdBill(
        id: 'bill_d1_water',
        type: BillType.water,
        title: 'Water Utility',
        amount: 320,
        dueDay: 5,
      ),
      const HouseholdBill(
        id: 'bill_d1_toddler',
        type: BillType.toddlerSupplies,
        title: 'Toddler Diapers & Milk',
        amount: 650,
        dueDay: 6,
      ),
      const HouseholdBill(
        id: 'bill_d1_wifi',
        type: BillType.wifi,
        title: 'Home Wi-Fi Fiber',
        amount: 999,
        dueDay: 7,
      ),
    ];

    final starterMessages = <ChatMessage>[
      ChatMessage(
        id: 'msg_lola_welcome',
        senderName: 'Lola Ising',
        senderRole: 'lola',
        text:
            'Magandang umaga, $momName! I left a small basket of malunggay thoughts for you — cook something warm for baby $toddlerName today, ha? Remember to drink kape and rest too!',
        day: 1,
        minuteOfDay: 420,
        choices: [
          const ChatChoice(
            label: 'Thank you, Lola! Will cook tinola soon.',
            replyText: 'Salamat po, Lola! I will cook warm tinola for us today.',
            responseText:
                'Ay ang galing talaga! Sending extra love and ₱150 pang-merienda!',
            loveDelta: 4,
            cashBonus: 150,
          ),
          ChatChoice(
            label: 'Visit us this weekend, Lola!',
            replyText: 'Come visit us for merienda soon, Lola Ising!',
            responseText:
                'Sigurado iyan, apo! I will bring suman and warm hugs for $toddlerName.',
            loveDelta: 6,
            energyDelta: 10,
          ),
        ],
      ),
    ];

    final starterQuests = <DailyQuest>[
      const DailyQuest(
        id: 'q_d1_cook',
        title: 'Warm Kitchen Start',
        description: 'Cook any cozy meal for the family.',
        kind: 'cook',
        targetCount: 1,
        rewardCash: 160,
        rewardXp: 30,
      ),
      DailyQuest(
        id: 'q_d1_feed',
        title: 'Happy Little Tummy',
        description: 'Serve a home-cooked dish to $toddlerName.',
        kind: 'toddler_feed',
        targetCount: 1,
        rewardCash: 150,
        rewardXp: 30,
      ),
      const DailyQuest(
        id: 'q_d1_chore',
        title: 'Tidy Tahanan',
        description: 'Finish 2 light chores around the house.',
        kind: 'chore',
        targetCount: 2,
        rewardCash: 180,
        rewardXp: 35,
      ),
    ];

    final starterChores = <ActiveChore>[
      const ActiveChore(
        id: 'ch_d1_toys',
        type: ChoreType.tidyToys,
        title: 'Tidy Wooden Blocks',
        room: RoomId.living,
        gridX: 3,
        gridY: 4,
        energyCost: 8,
        xpReward: 15,
        cashBonus: 25,
      ),
      const ActiveChore(
        id: 'ch_d1_sweep',
        type: ChoreType.sweepFloor,
        title: 'Sweep Living Room',
        room: RoomId.living,
        gridX: 4,
        gridY: 3,
        energyCost: 12,
        xpReward: 18,
        cashBonus: 30,
      ),
      const ActiveChore(
        id: 'ch_d1_dishes',
        type: ChoreType.washDishes,
        title: 'Rinse Morning Mugs',
        room: RoomId.kitchen,
        gridX: 3,
        gridY: 1,
        energyCost: 12,
        xpReward: 18,
        cashBonus: 30,
      ),
      const ActiveChore(
        id: 'ch_d1_water',
        type: ChoreType.waterPlants,
        title: 'Water Potted Plants',
        room: RoomId.living,
        gridX: 5,
        gridY: 1,
        energyCost: 6,
        xpReward: 16,
        cashBonus: 25,
      ),
    ];

    final starterStorage = HomeStorageState.initial();

    return GameState(
      hasCompletedOnboarding: hasCompletedOnboarding,
      placedFurniture: starterFurniture,
      ownedFurnitureIds: starterOwnedFurniture,
      ownedApplianceIds: const [],
      ownedSurfaceIds: const ['wall_warm_cream', 'floor_honey_wood'],
      roomWallpapers: const {
        RoomId.living: 'wall_warm_cream',
        RoomId.kitchen: 'wall_warm_cream',
        RoomId.bedroom: 'wall_warm_cream',
        RoomId.laundry: 'wall_warm_cream',
        RoomId.nursery: 'wall_warm_cream',
        RoomId.balcony: 'wall_warm_cream',
      },
      roomFloorings: const {
        RoomId.living: 'floor_honey_wood',
        RoomId.kitchen: 'floor_honey_wood',
        RoomId.bedroom: 'floor_honey_wood',
        RoomId.laundry: 'floor_honey_wood',
        RoomId.nursery: 'floor_honey_wood',
        RoomId.balcony: 'floor_honey_wood',
      },
      pantry: starterStorage.computePantryTotals(),
      dailyDealItemIds: const ['malunggay', 'chicken', 'banana_saba'],
      chores: starterChores,
      quests: starterQuests,
      toddler: ToddlerState(
        name: toddlerName,
        tummy: 72.0,
        nutrition: 70.0,
        freshness: 84.0,
        joy: 82.0,
        currentRoom: RoomId.living,
        gridX: 2,
        gridY: 4,
        moodBubble: 'Play, Mama! 😊',
      ),
      finance: FinanceState(
        cash: 2200,
        totalEarned: 2200,
        totalSpent: 0,
        paydayIntervalDays: 3,
        nextPaydayDay: 3,
        baseAllowance: 3500,
        bills: starterBills,
        transactions: const [
          TransactionEntry(
            id: 'tx_starter_budget',
            day: 1,
            minuteOfDay: 420,
            title: 'Starter Household Budget',
            category: 'Allowance',
            amount: 2200,
            isIncome: true,
          ),
        ],
        savingsGoal: const SavingsGoal(
          title: 'Cozy Laptop Fund',
          targetAmount: 3200,
          currentSaved: 600,
        ),
      ),
      phone: PhoneState(
        husbandName: husbandName,
        loveScore: 78.0,
        husbandAtWork: false,
        messages: starterMessages,
        nextAnniversaryDay: 14,
        memories: [
          FamilyMemory(
            id: 'mem_welcome',
            title: 'First Morning in Tahanan',
            caption:
                '$momName, $husbandName, and baby $toddlerName woke up to golden sunlight in their cozy new home.',
            day: 1,
            emoji: '🏡',
            category: 'home',
          ),
        ],
      ),
      momStats: MomStats(
        name: momName,
        outfitColorHex: outfitColorHex,
      ),
      storage: starterStorage,
    );
  }

  GameState copyWith({
    int? schemaVersion,
    bool? hasCompletedOnboarding,
    int? day,
    int? minuteOfDay,
    bool? isPaused,
    int? speedMultiplier,
    HouseTier? houseTier,
    RoomId? activeRoom,
    List<PlacedFurniture>? placedFurniture,
    List<String>? ownedFurnitureIds,
    List<String>? ownedApplianceIds,
    List<String>? ownedSurfaceIds,
    Map<RoomId, String>? roomWallpapers,
    Map<RoomId, String>? roomFloorings,
    Map<String, int>? pantry,
    List<CookedDish>? cookedDishes,
    List<String>? dailyDealItemIds,
    List<ActiveChore>? chores,
    List<DailyQuest>? quests,
    DaySummaryData? lastDaySummary,
    bool clearLastDaySummary = false,
    bool? showDaySummary,
    GameSettings? settings,
    ToddlerState? toddler,
    FinanceState? finance,
    PhoneState? phone,
    MomStats? momStats,
    int? mealsCookedToday,
    int? choresDoneToday,
    int? cashEarnedToday,
    int? cashSpentToday,
    int? xpEarnedToday,
    double? loveGainedToday,
    bool? billPaidOnTimeToday,
    int? deliveryReceivedTodayCount,
    List<String>? milestonesUnlockedToday,
    bool? husbandDeliveryArrivedToday,
    bool? familyDinnerServedToday,
    bool? day1CallTriggered,
    double? roboWalisAutoCleanBuffer,
    Map<String, bool>? lampOverrides,
    List<String>? wateredPlantIdsToday,
    int? lastActiveEpochMs,
    int? focusSessionsCompleted,
    int? focusClaimsToday,
    int? checkInClockOffsetMinutes,
    WeatherKind? weather,
    HomeStorageState? storage,
  }) {
    final resolvedLastActive = lastActiveEpochMs ?? this.lastActiveEpochMs;
    return GameState(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      day: (day ?? this.day).clamp(1, 99999),
      minuteOfDay: (minuteOfDay ?? this.minuteOfDay).clamp(0, 1439),
      isPaused: isPaused ?? this.isPaused,
      speedMultiplier: (speedMultiplier ?? this.speedMultiplier).clamp(1, 3),
      houseTier: houseTier ?? this.houseTier,
      activeRoom: activeRoom ?? this.activeRoom,
      placedFurniture: placedFurniture ?? this.placedFurniture,
      ownedFurnitureIds: ownedFurnitureIds ?? this.ownedFurnitureIds,
      ownedApplianceIds: ownedApplianceIds ?? this.ownedApplianceIds,
      ownedSurfaceIds: ownedSurfaceIds ?? this.ownedSurfaceIds,
      roomWallpapers: roomWallpapers ?? this.roomWallpapers,
      roomFloorings: roomFloorings ?? this.roomFloorings,
      pantry: pantry ?? this.pantry,
      cookedDishes: cookedDishes ?? this.cookedDishes,
      dailyDealItemIds: dailyDealItemIds ?? this.dailyDealItemIds,
      chores: chores ?? this.chores,
      quests: quests ?? this.quests,
      lastDaySummary: clearLastDaySummary
          ? null
          : (lastDaySummary ?? this.lastDaySummary),
      showDaySummary: showDaySummary ?? this.showDaySummary,
      settings: settings ?? this.settings,
      toddler: toddler ?? this.toddler,
      finance: finance ?? this.finance,
      phone: phone ?? this.phone,
      momStats: momStats ?? this.momStats,
      mealsCookedToday: mealsCookedToday ?? this.mealsCookedToday,
      choresDoneToday: choresDoneToday ?? this.choresDoneToday,
      cashEarnedToday: cashEarnedToday ?? this.cashEarnedToday,
      cashSpentToday: cashSpentToday ?? this.cashSpentToday,
      xpEarnedToday: (xpEarnedToday ?? this.xpEarnedToday).clamp(0, 1000000),
      loveGainedToday: loveGainedToday ?? this.loveGainedToday,
      billPaidOnTimeToday: billPaidOnTimeToday ?? this.billPaidOnTimeToday,
      deliveryReceivedTodayCount:
          deliveryReceivedTodayCount ?? this.deliveryReceivedTodayCount,
      milestonesUnlockedToday:
          milestonesUnlockedToday ?? this.milestonesUnlockedToday,
      husbandDeliveryArrivedToday:
          husbandDeliveryArrivedToday ?? this.husbandDeliveryArrivedToday,
      familyDinnerServedToday:
          familyDinnerServedToday ?? this.familyDinnerServedToday,
      day1CallTriggered: day1CallTriggered ?? this.day1CallTriggered,
      roboWalisAutoCleanBuffer:
          roboWalisAutoCleanBuffer ?? this.roboWalisAutoCleanBuffer,
      lampOverrides: lampOverrides ?? this.lampOverrides,
      wateredPlantIdsToday: wateredPlantIdsToday ?? this.wateredPlantIdsToday,
      lastActiveEpochMs: resolvedLastActive < 0 ? 0 : resolvedLastActive,
      focusSessionsCompleted:
          (focusSessionsCompleted ?? this.focusSessionsCompleted)
              .clamp(0, 1000000),
      focusClaimsToday: (focusClaimsToday ?? this.focusClaimsToday).clamp(0, 99),
      checkInClockOffsetMinutes:
          (checkInClockOffsetMinutes ?? this.checkInClockOffsetMinutes)
              .clamp(-1439, 1439),
      weather: weather ?? this.weather,
      storage: storage ?? this.storage,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'day': day,
        'minuteOfDay': minuteOfDay,
        'isPaused': isPaused,
        'speedMultiplier': speedMultiplier,
        'houseTier': houseTier.name,
        'activeRoom': activeRoom.name,
        'placedFurniture': placedFurniture.map((f) => f.toJson()).toList(),
        'ownedFurnitureIds': ownedFurnitureIds,
        'ownedApplianceIds': ownedApplianceIds,
        'ownedSurfaceIds': ownedSurfaceIds,
        'roomWallpapers': roomWallpapers.map((k, v) => MapEntry(k.name, v)),
        'roomFloorings': roomFloorings.map((k, v) => MapEntry(k.name, v)),
        'pantry': pantry,
        'cookedDishes': cookedDishes.map((d) => d.toJson()).toList(),
        'dailyDealItemIds': dailyDealItemIds,
        'chores': chores.map((c) => c.toJson()).toList(),
        'quests': quests.map((q) => q.toJson()).toList(),
        'lastDaySummary': lastDaySummary?.toJson(),
        'showDaySummary': showDaySummary,
        'settings': settings.toJson(),
        'toddler': toddler.toJson(),
        'finance': finance.toJson(),
        'phone': phone.toJson(),
        'momStats': momStats.toJson(),
        'mealsCookedToday': mealsCookedToday,
        'choresDoneToday': choresDoneToday,
        'cashEarnedToday': cashEarnedToday,
        'cashSpentToday': cashSpentToday,
        'xpEarnedToday': xpEarnedToday,
        'loveGainedToday': loveGainedToday,
        'billPaidOnTimeToday': billPaidOnTimeToday,
        'deliveryReceivedTodayCount': deliveryReceivedTodayCount,
        'milestonesUnlockedToday': milestonesUnlockedToday,
        'husbandDeliveryArrivedToday': husbandDeliveryArrivedToday,
        'familyDinnerServedToday': familyDinnerServedToday,
        'day1CallTriggered': day1CallTriggered,
        'roboWalisAutoCleanBuffer': roboWalisAutoCleanBuffer,
        'lampOverrides': lampOverrides,
        'wateredPlantIdsToday': wateredPlantIdsToday,
        'lastActiveEpochMs': lastActiveEpochMs,
        'focusSessionsCompleted': focusSessionsCompleted,
        'focusClaimsToday': focusClaimsToday,
        'checkInClockOffsetMinutes': checkInClockOffsetMinutes,
        'weather': weather.name,
        'storage': storage.toJson(),
      };

  static RoomId? _tryParseRoomId(Object? raw) {
    if (raw is String) {
      for (final room in RoomId.values) {
        if (room.name == raw) return room;
      }
    } else if (raw is int && raw >= 0 && raw < RoomId.values.length) {
      return RoomId.values[raw];
    }
    return null;
  }

  factory GameState.fromJson(Map<String, dynamic> json) {
    final fallback = GameState.initial();
    final rawWallpapers = readMap(json, 'roomWallpapers');
    final wallMap = <RoomId, String>{};
    if (rawWallpapers != null) {
      rawWallpapers.forEach((k, v) {
        final room = _tryParseRoomId(k);
        if (room != null && v != null) wallMap[room] = v.toString();
      });
    }
    for (final room in RoomId.values) {
      wallMap.putIfAbsent(room, () => 'wall_warm_cream');
    }

    final rawFloorings = readMap(json, 'roomFloorings');
    final floorMap = <RoomId, String>{};
    if (rawFloorings != null) {
      rawFloorings.forEach((k, v) {
        final room = _tryParseRoomId(k);
        if (room != null && v != null) floorMap[room] = v.toString();
      });
    }
    for (final room in RoomId.values) {
      floorMap.putIfAbsent(room, () => 'floor_honey_wood');
    }

    final rawLampOverrides = readMap(json, 'lampOverrides');
    final lampOverridesMap = <String, bool>{};
    if (rawLampOverrides != null) {
      rawLampOverrides.forEach((k, v) {
        if (v is bool) {
          lampOverridesMap[k] = v;
        } else if (v is String) {
          final lower = v.toLowerCase();
          if (lower == 'true') lampOverridesMap[k] = true;
          if (lower == 'false') lampOverridesMap[k] = false;
        } else if (v is num) {
          lampOverridesMap[k] = v != 0;
        }
      });
    }

    final summaryMap = readMap(json, 'lastDaySummary');
    final settingsMap = readMap(json, 'settings');
    final toddlerMap = readMap(json, 'toddler');
    final financeMap = readMap(json, 'finance');
    final phoneMap = readMap(json, 'phone');
    final momMap = readMap(json, 'momStats');
    final storageMap = readMap(json, 'storage');

    final ownedSurfaces = readStringList(json, 'ownedSurfaceIds');
    final resolvedStorage = storageMap == null
        ? HomeStorageState.initial()
        : HomeStorageState.fromJson(storageMap);
    final resolvedPantry = storageMap != null
        ? resolvedStorage.computePantryTotals()
        : readStringIntMap(json, 'pantry');

    return GameState(
      schemaVersion: readInt(json, 'schemaVersion', 1),
      hasCompletedOnboarding: readBool(json, 'hasCompletedOnboarding'),
      day: readInt(json, 'day', 1).clamp(1, 99999),
      minuteOfDay: readInt(json, 'minuteOfDay', 420).clamp(0, 1439),
      isPaused: readBool(json, 'isPaused'),
      speedMultiplier: readInt(json, 'speedMultiplier', 1).clamp(1, 3),
      houseTier: readEnum(
        HouseTier.values,
        json['houseTier'],
        HouseTier.bahayMaliit,
      ),
      activeRoom: readEnum(RoomId.values, json['activeRoom'], RoomId.living),
      placedFurniture: readObjectList(json, 'placedFurniture')
          .map(PlacedFurniture.fromJson)
          .toList(),
      ownedFurnitureIds: readStringList(json, 'ownedFurnitureIds'),
      ownedApplianceIds: readStringList(json, 'ownedApplianceIds'),
      ownedSurfaceIds: ownedSurfaces.isEmpty
          ? const ['wall_warm_cream', 'floor_honey_wood']
          : ownedSurfaces,
      roomWallpapers: wallMap,
      roomFloorings: floorMap,
      pantry: resolvedPantry,
      cookedDishes: readObjectList(json, 'cookedDishes')
          .map(CookedDish.fromJson)
          .toList(),
      dailyDealItemIds: readStringList(json, 'dailyDealItemIds'),
      chores: readObjectList(json, 'chores')
          .map(ActiveChore.fromJson)
          .toList(),
      quests: readObjectList(json, 'quests').map(DailyQuest.fromJson).toList(),
      lastDaySummary: summaryMap == null
          ? null
          : DaySummaryData.fromJson(summaryMap),
      showDaySummary: readBool(json, 'showDaySummary'),
      settings: settingsMap == null
          ? const GameSettings()
          : GameSettings.fromJson(settingsMap),
      toddler: toddlerMap == null
          ? fallback.toddler
          : ToddlerState.fromJson(toddlerMap),
      finance: financeMap == null
          ? fallback.finance
          : FinanceState.fromJson(financeMap),
      phone: phoneMap == null ? fallback.phone : PhoneState.fromJson(phoneMap),
      momStats: momMap == null ? fallback.momStats : MomStats.fromJson(momMap),
      mealsCookedToday: readInt(json, 'mealsCookedToday', 0),
      choresDoneToday: readInt(json, 'choresDoneToday', 0),
      cashEarnedToday: readInt(json, 'cashEarnedToday', 0),
      cashSpentToday: readInt(json, 'cashSpentToday', 0),
      xpEarnedToday: readInt(json, 'xpEarnedToday', 0).clamp(0, 1000000),
      loveGainedToday: readDouble(json, 'loveGainedToday', 0.0),
      billPaidOnTimeToday: readBool(json, 'billPaidOnTimeToday'),
      deliveryReceivedTodayCount: readInt(json, 'deliveryReceivedTodayCount', 0),
      milestonesUnlockedToday: readStringList(json, 'milestonesUnlockedToday'),
      husbandDeliveryArrivedToday: readBool(json, 'husbandDeliveryArrivedToday'),
      familyDinnerServedToday: readBool(json, 'familyDinnerServedToday'),
      day1CallTriggered: readBool(json, 'day1CallTriggered'),
      roboWalisAutoCleanBuffer: readDouble(json, 'roboWalisAutoCleanBuffer'),
      lampOverrides: lampOverridesMap.isEmpty ? const {} : lampOverridesMap,
      wateredPlantIdsToday: readStringList(json, 'wateredPlantIdsToday'),
      lastActiveEpochMs:
          readInt(json, 'lastActiveEpochMs', 0).clamp(0, 8640000000000000),
      focusSessionsCompleted:
          readInt(json, 'focusSessionsCompleted', 0).clamp(0, 1000000),
      focusClaimsToday: readInt(json, 'focusClaimsToday', 0).clamp(0, 99),
      checkInClockOffsetMinutes:
          readInt(json, 'checkInClockOffsetMinutes', 0).clamp(-1439, 1439),
      weather: readEnum(
        WeatherKind.values,
        json['weather'],
        WeatherKind.sunny,
      ),
      storage: resolvedStorage,
    );
  }
}
