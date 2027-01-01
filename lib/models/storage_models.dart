import 'package:tahanan_cozy_mom/models/json_helpers.dart';

/// Distinct storage areas inside Tahanan's TikTok-style kitchen organizer.
enum StorageZone {
  freezer,
  refrigerator,
  pantry;

  String get label => switch (this) {
        StorageZone.freezer => 'Freezer',
        StorageZone.refrigerator => 'Fridge',
        StorageZone.pantry => 'Pantry',
      };

  String get emoji => switch (this) {
        StorageZone.freezer => '❄️',
        StorageZone.refrigerator => '🧊',
        StorageZone.pantry => '🧺',
      };

  String get subtitle => switch (this) {
        StorageZone.freezer => 'Icy bins for meats, seafood & chill extras',
        StorageZone.refrigerator => 'Crisp greens, eggs, milk & meal-prep',
        StorageZone.pantry => 'Airtight bamboo jars & dry home staples',
      };
}

/// Visual and functional style of an organizer container.
enum ContainerKind {
  freezerMeatTub,
  freezerSeafoodTub,
  freezerFlexBin,
  eggDispenser,
  veggieCrisper,
  fruitCrisper,
  milkDoorCaddy,
  cookedMealLock,
  grainGlassJar,
  dryGoodsJar,
  homeSuppliesCaddy,
  acrylicTurntable,
}

/// Individual organizer bin, tray, caddy, or jar in the kitchen storage system.
class StorageContainerSlot {
  const StorageContainerSlot({
    required this.id,
    required this.zone,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.capacity,
    this.idealItemIds = const [],
    this.storedItems = const {},
    this.unlocked = true,
    this.unlockPrice = 0,
    required this.assetKey,
  });

  final String id;
  final StorageZone zone;
  final ContainerKind kind;
  final String title;
  final String subtitle;
  final int capacity;
  final List<String> idealItemIds;
  final Map<String, int> storedItems;
  final bool unlocked;
  final int unlockPrice;
  final String assetKey;

  int get totalCount =>
      storedItems.values.fold<int>(0, (sum, qty) => sum + (qty > 0 ? qty : 0));

  int get remainingCapacity => (capacity - totalCount).clamp(0, capacity);

  bool isIdealFor(String itemId) => idealItemIds.contains(itemId);

  StorageContainerSlot copyWith({
    String? id,
    StorageZone? zone,
    ContainerKind? kind,
    String? title,
    String? subtitle,
    int? capacity,
    List<String>? idealItemIds,
    Map<String, int>? storedItems,
    bool? unlocked,
    int? unlockPrice,
    String? assetKey,
  }) {
    final safeCapacity = (capacity ?? this.capacity).clamp(1, 999);
    final safePrice = (unlockPrice ?? this.unlockPrice).clamp(0, 1000000);
    return StorageContainerSlot(
      id: id ?? this.id,
      zone: zone ?? this.zone,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      capacity: safeCapacity,
      idealItemIds: idealItemIds ?? this.idealItemIds,
      storedItems: storedItems ?? this.storedItems,
      unlocked: unlocked ?? this.unlocked,
      unlockPrice: safePrice,
      assetKey: assetKey ?? this.assetKey,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'zone': zone.name,
        'kind': kind.name,
        'title': title,
        'subtitle': subtitle,
        'capacity': capacity,
        'idealItemIds': idealItemIds,
        'storedItems': storedItems,
        'unlocked': unlocked,
        'unlockPrice': unlockPrice,
        'assetKey': assetKey,
      };

  factory StorageContainerSlot.fromJson(Map<String, dynamic> json) {
    final rawStored = readStringIntMap(json, 'storedItems');
    final cleanStored = <String, int>{};
    rawStored.forEach((key, value) {
      if (value > 0) cleanStored[key] = value;
    });

    return StorageContainerSlot(
      id: readString(json, 'id', 'container_0'),
      zone: readEnum(
        StorageZone.values,
        json['zone'],
        StorageZone.refrigerator,
      ),
      kind: readEnum(
        ContainerKind.values,
        json['kind'],
        ContainerKind.veggieCrisper,
      ),
      title: readString(json, 'title', 'Storage Bin'),
      subtitle: readString(json, 'subtitle'),
      capacity: readInt(json, 'capacity', 8).clamp(1, 999),
      idealItemIds: readStringList(json, 'idealItemIds'),
      storedItems: cleanStored.isEmpty ? const {} : cleanStored,
      unlocked: readBool(json, 'unlocked', true),
      unlockPrice: readInt(json, 'unlockPrice', 0).clamp(0, 1000000),
      assetKey: readString(json, 'assetKey', 'container_crisper_bin'),
    );
  }
}

/// Complete state of the Freezer, Refrigerator, and Pantry organizer system.
class HomeStorageState {
  const HomeStorageState({
    this.containers = const [],
    this.unpackedBag = const {},
    this.restocksCompleted = 0,
    this.neatnessScore = 50,
    this.unlockedRestockMemory = false,
    this.restockRewardEligible = true,
  });

  final List<StorageContainerSlot> containers;
  final Map<String, int> unpackedBag;
  final int restocksCompleted;
  final int neatnessScore;
  final bool unlockedRestockMemory;
  final bool restockRewardEligible;

  int get unpackedCount =>
      unpackedBag.values.fold<int>(0, (sum, qty) => sum + (qty > 0 ? qty : 0));

  StorageContainerSlot? containerById(String id) {
    for (final c in containers) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Computes unified ingredient totals across all containers and [unpackedBag].
  Map<String, int> computePantryTotals() => computePantryTotalsFrom(
        containers: containers,
        unpackedBag: unpackedBag,
      );

  /// Static helper summing positive ingredient quantities across bins & bayong.
  static Map<String, int> computePantryTotalsFrom({
    required List<StorageContainerSlot> containers,
    required Map<String, int> unpackedBag,
  }) {
    final totals = <String, int>{};
    for (final container in containers) {
      container.storedItems.forEach((itemId, qty) {
        if (qty > 0) totals[itemId] = (totals[itemId] ?? 0) + qty;
      });
    }
    unpackedBag.forEach((itemId, qty) {
      if (qty > 0) totals[itemId] = (totals[itemId] ?? 0) + qty;
    });
    return totals;
  }

  /// Computes a cozy 0..100 neatness score based on ideal placements,
  /// misplaced penalties (-6 each), unpacked groceries (-5 each), and
  /// unlocked paid organizers (+10 each). Empty storage starts at 50.
  static int computeNeatnessScore({
    required List<StorageContainerSlot> containers,
    required Map<String, int> unpackedBag,
  }) {
    var totalStored = 0;
    var idealStored = 0;
    var misplacedStored = 0;
    var unlockedExtras = 0;
    for (final container in containers) {
      if (container.unlocked && container.unlockPrice > 0) {
        unlockedExtras++;
      }
      container.storedItems.forEach((itemId, qty) {
        if (qty <= 0) return;
        totalStored += qty;
        if (container.isIdealFor(itemId)) {
          idealStored += qty;
        } else {
          misplacedStored += qty;
        }
      });
    }
    final unpackedTotal = unpackedBag.values.fold<int>(
      0,
      (sum, qty) => sum + (qty > 0 ? qty : 0),
    );
    final baseScore = totalStored == 0
        ? 50
        : 50 + ((idealStored / totalStored) * 40).round();
    final unpackedPenalty = (unpackedTotal * 5).clamp(0, 40);
    final misplacedPenalty = (misplacedStored * 6).clamp(0, 40);
    final extraBonus = (unlockedExtras * 10).clamp(0, 20);
    return (baseScore - unpackedPenalty - misplacedPenalty + extraBonus)
        .clamp(0, 100);
  }

  /// Starter layout with 12 TikTok-style organizer containers and a Day 1
  /// grocery bag synced directly with pantry totals for Day 1 recipes.
  factory HomeStorageState.initial() {
    const starterContainers = <StorageContainerSlot>[
      // Freezer
      StorageContainerSlot(
        id: 'freezer_meat_tub',
        zone: StorageZone.freezer,
        kind: ContainerKind.freezerMeatTub,
        title: 'Meat Tub',
        subtitle: 'Chicken, pork & beef',
        capacity: 6,
        idealItemIds: ['chicken', 'pork', 'beef'],
        storedItems: {'chicken': 2},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_freezer_tub',
      ),
      StorageContainerSlot(
        id: 'freezer_seafood_tub',
        zone: StorageZone.freezer,
        kind: ContainerKind.freezerSeafoodTub,
        title: 'Seafood Tub',
        subtitle: 'Fish, salmon, shrimp & tuna',
        capacity: 6,
        idealItemIds: ['fish', 'salmon', 'shrimp', 'tuna'],
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_freezer_tub',
      ),
      StorageContainerSlot(
        id: 'freezer_flex_bin',
        zone: StorageZone.freezer,
        kind: ContainerKind.freezerFlexBin,
        title: 'Frost Flex Bin',
        subtitle: 'Extra icy bin — chill anything!',
        capacity: 8,
        idealItemIds: [
          'eggs',
          'mango',
          'banana_saba',
          'chicken',
          'fish',
          'milk',
        ],
        unlocked: false,
        unlockPrice: 450,
        assetKey: 'container_freezer_tub',
      ),

      // Refrigerator
      StorageContainerSlot(
        id: 'ref_egg_tray',
        zone: StorageZone.refrigerator,
        kind: ContainerKind.eggDispenser,
        title: 'Rolling Egg Tray',
        subtitle: 'Auto-roll clear egg organizer',
        capacity: 6,
        idealItemIds: ['eggs'],
        storedItems: {'eggs': 2},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_egg_tray',
      ),
      StorageContainerSlot(
        id: 'ref_veggie_crisper',
        zone: StorageZone.refrigerator,
        kind: ContainerKind.veggieCrisper,
        title: 'Veggie Crisper',
        subtitle: 'Breathable leafy green bin',
        capacity: 6,
        idealItemIds: [
          'malunggay',
          'sayote',
          'kangkong',
          'broccoli',
          'spinach',
        ],
        storedItems: {'sayote': 1, 'malunggay': 1},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_crisper_bin',
      ),
      StorageContainerSlot(
        id: 'ref_fruit_crisper',
        zone: StorageZone.refrigerator,
        kind: ContainerKind.fruitCrisper,
        title: 'Fruit & Produce Bin',
        subtitle: 'Sweet mangoes, saba & tomatoes',
        capacity: 6,
        idealItemIds: ['mango', 'banana_saba', 'tomato', 'kalabasa'],
        storedItems: {'banana_saba': 2, 'tomato': 2},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_crisper_bin',
      ),
      StorageContainerSlot(
        id: 'ref_milk_caddy',
        zone: StorageZone.refrigerator,
        kind: ContainerKind.milkDoorCaddy,
        title: 'Door Milk Caddy',
        subtitle: 'Chilled milk & drinks shelf',
        capacity: 6,
        idealItemIds: ['milk'],
        storedItems: {'milk': 1},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_milk_caddy',
      ),
      StorageContainerSlot(
        id: 'ref_meal_locks',
        zone: StorageZone.refrigerator,
        kind: ContainerKind.cookedMealLock,
        title: 'Glass Meal-Prep',
        subtitle: 'Cooked dishes stay fresh!',
        capacity: 6,
        idealItemIds: [],
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_tupperware',
      ),

      // Pantry
      StorageContainerSlot(
        id: 'pantry_grain_jars',
        zone: StorageZone.pantry,
        kind: ContainerKind.grainGlassJar,
        title: 'Rice & Oats Jars',
        subtitle: 'Airtight bamboo-lid glass jars',
        capacity: 8,
        idealItemIds: ['rice', 'oats'],
        storedItems: {'rice': 3, 'oats': 2},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_glass_jar',
      ),
      StorageContainerSlot(
        id: 'pantry_dry_jars',
        zone: StorageZone.pantry,
        kind: ContainerKind.dryGoodsJar,
        title: 'Pasta & Tablea Jars',
        subtitle: 'Dry staples & sinigang mix',
        capacity: 6,
        idealItemIds: ['pasta', 'cocoa', 'sampalok_mix'],
        storedItems: {'cocoa': 2},
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_glass_jar',
      ),
      StorageContainerSlot(
        id: 'pantry_home_caddy',
        zone: StorageZone.pantry,
        kind: ContainerKind.homeSuppliesCaddy,
        title: 'Supplies Caddy',
        subtitle: 'Detergent & home care bin',
        capacity: 6,
        idealItemIds: ['detergent'],
        unlocked: true,
        unlockPrice: 0,
        assetKey: 'container_crisper_bin',
      ),
      StorageContainerSlot(
        id: 'pantry_turntable',
        zone: StorageZone.pantry,
        kind: ContainerKind.acrylicTurntable,
        title: 'Acrylic Turntable',
        subtitle: 'Spinning TikTok lazy Susan',
        capacity: 8,
        idealItemIds: ['cocoa', 'sampalok_mix', 'oats', 'pasta', 'tomato'],
        unlocked: false,
        unlockPrice: 550,
        assetKey: 'container_glass_jar',
      ),
    ];

    const starterBag = <String, int>{
      'eggs': 2,
      'sayote': 1,
      'malunggay': 1,
      'mango': 1,
      'milk': 1,
    };

    return HomeStorageState(
      containers: starterContainers,
      unpackedBag: starterBag,
      restocksCompleted: 0,
      neatnessScore: computeNeatnessScore(
        containers: starterContainers,
        unpackedBag: starterBag,
      ),
      unlockedRestockMemory: false,
      restockRewardEligible: true,
    );
  }

  HomeStorageState copyWith({
    List<StorageContainerSlot>? containers,
    Map<String, int>? unpackedBag,
    int? restocksCompleted,
    int? neatnessScore,
    bool? unlockedRestockMemory,
    bool? restockRewardEligible,
  }) {
    return HomeStorageState(
      containers: containers ?? this.containers,
      unpackedBag: unpackedBag ?? this.unpackedBag,
      restocksCompleted:
          (restocksCompleted ?? this.restocksCompleted).clamp(0, 1000000),
      neatnessScore: (neatnessScore ?? this.neatnessScore).clamp(0, 100),
      unlockedRestockMemory:
          unlockedRestockMemory ?? this.unlockedRestockMemory,
      restockRewardEligible:
          restockRewardEligible ?? this.restockRewardEligible,
    );
  }

  Map<String, dynamic> toJson() => {
        'containers': containers.map((c) => c.toJson()).toList(),
        'unpackedBag': unpackedBag,
        'restocksCompleted': restocksCompleted,
        'neatnessScore': neatnessScore,
        'unlockedRestockMemory': unlockedRestockMemory,
        'restockRewardEligible': restockRewardEligible,
      };

  factory HomeStorageState.fromJson(Map<String, dynamic> json) {
    final fallback = HomeStorageState.initial();
    final hasContainersKey = json['containers'] is List;
    final parsedContainers = readObjectList(json, 'containers')
        .map(StorageContainerSlot.fromJson)
        .toList();
    final containers = !hasContainersKey || parsedContainers.isEmpty
        ? fallback.containers
        : parsedContainers;

    final rawBag = readStringIntMap(json, 'unpackedBag');
    final cleanBag = <String, int>{};
    rawBag.forEach((key, value) {
      if (value > 0) cleanBag[key] = value;
    });

    final computedNeatness = computeNeatnessScore(
      containers: containers,
      unpackedBag: cleanBag,
    );

    return HomeStorageState(
      containers: containers,
      unpackedBag: cleanBag.isEmpty ? const {} : cleanBag,
      restocksCompleted:
          readInt(json, 'restocksCompleted', 0).clamp(0, 1000000),
      neatnessScore: computedNeatness,
      unlockedRestockMemory: readBool(json, 'unlockedRestockMemory'),
      restockRewardEligible: readBool(
        json,
        'restockRewardEligible',
        cleanBag.isNotEmpty,
      ),
    );
  }
}
