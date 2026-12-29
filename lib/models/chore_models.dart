import 'package:tahanan_cozy_mom/models/json_helpers.dart';
import 'package:tahanan_cozy_mom/models/room_models.dart';

/// Daily household chores around Tahanan.
enum ChoreType {
  laundry,
  sweepFloor,
  tidyToys,
  washDishes,
  harvestHerbs,
  waterPlants;

  String get label {
    switch (this) {
      case ChoreType.laundry:
        return 'Fold & Wash Laundry';
      case ChoreType.sweepFloor:
        return 'Sweep the Floor';
      case ChoreType.tidyToys:
        return 'Tidy Toddler Toys';
      case ChoreType.washDishes:
        return 'Wash Dishes';
      case ChoreType.harvestHerbs:
        return 'Harvest Balcony Herbs';
      case ChoreType.waterPlants:
        return 'Water Potted Plants';
    }
  }

  RoomId get defaultRoom {
    switch (this) {
      case ChoreType.laundry:
        return RoomId.laundry;
      case ChoreType.sweepFloor:
        return RoomId.living;
      case ChoreType.tidyToys:
        return RoomId.living;
      case ChoreType.washDishes:
        return RoomId.kitchen;
      case ChoreType.harvestHerbs:
        return RoomId.balcony;
      case ChoreType.waterPlants:
        return RoomId.living;
    }
  }

  int get baseEnergyCost {
    switch (this) {
      case ChoreType.laundry:
        return 18;
      case ChoreType.sweepFloor:
        return 12;
      case ChoreType.tidyToys:
        return 8;
      case ChoreType.washDishes:
        return 12;
      case ChoreType.harvestHerbs:
        return 6;
      case ChoreType.waterPlants:
        return 6;
    }
  }

  int get baseXpReward {
    switch (this) {
      case ChoreType.laundry:
        return 24;
      case ChoreType.sweepFloor:
        return 18;
      case ChoreType.tidyToys:
        return 15;
      case ChoreType.washDishes:
        return 18;
      case ChoreType.harvestHerbs:
        return 20;
      case ChoreType.waterPlants:
        return 16;
    }
  }

  int get baseCashBonus {
    switch (this) {
      case ChoreType.laundry:
        return 40;
      case ChoreType.sweepFloor:
        return 30;
      case ChoreType.tidyToys:
        return 25;
      case ChoreType.washDishes:
        return 30;
      case ChoreType.harvestHerbs:
        return 50;
      case ChoreType.waterPlants:
        return 25;
    }
  }
}

/// Active chore spotted inside a room waiting to be completed (or auto-cleaned).
class ActiveChore {
  const ActiveChore({
    required this.id,
    required this.type,
    required this.title,
    required this.room,
    this.gridX = 2,
    this.gridY = 2,
    required this.energyCost,
    required this.xpReward,
    required this.cashBonus,
    this.progress = 0.0,
    this.isCompleted = false,
  });

  final String id;
  final ChoreType type;
  final String title;
  final RoomId room;
  final int gridX;
  final int gridY;
  final int energyCost;
  final int xpReward;
  final int cashBonus;
  final double progress;
  final bool isCompleted;

  ActiveChore copyWith({
    String? id,
    ChoreType? type,
    String? title,
    RoomId? room,
    int? gridX,
    int? gridY,
    int? energyCost,
    int? xpReward,
    int? cashBonus,
    double? progress,
    bool? isCompleted,
  }) {
    return ActiveChore(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      room: room ?? this.room,
      gridX: (gridX ?? this.gridX).clamp(0, 5),
      gridY: (gridY ?? this.gridY).clamp(0, 5),
      energyCost: (energyCost ?? this.energyCost).clamp(0, 100),
      xpReward: xpReward ?? this.xpReward,
      cashBonus: cashBonus ?? this.cashBonus,
      progress: (progress ?? this.progress).clamp(0.0, 1.0),
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'room': room.name,
        'gridX': gridX,
        'gridY': gridY,
        'energyCost': energyCost,
        'xpReward': xpReward,
        'cashBonus': cashBonus,
        'progress': progress,
        'isCompleted': isCompleted,
      };

  factory ActiveChore.fromJson(Map<String, dynamic> json) {
    final type = readEnum(ChoreType.values, json['type'], ChoreType.sweepFloor);
    return ActiveChore(
      id: readString(json, 'id', 'chore_0'),
      type: type,
      title: readString(json, 'title', type.label),
      room: readEnum(RoomId.values, json['room'], type.defaultRoom),
      gridX: readInt(json, 'gridX', 2).clamp(0, 5),
      gridY: readInt(json, 'gridY', 2).clamp(0, 5),
      energyCost: readInt(json, 'energyCost', type.baseEnergyCost).clamp(0, 100),
      xpReward: readInt(json, 'xpReward', type.baseXpReward),
      cashBonus: readInt(json, 'cashBonus', type.baseCashBonus),
      progress: readDouble(json, 'progress', 0.0).clamp(0.0, 1.0),
      isCompleted: readBool(json, 'isCompleted'),
    );
  }
}

/// Purchasable household appliance that grants real gameplay modifiers.
class ApplianceItem {
  const ApplianceItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.price,
    this.unlockLevel = 1,
    required this.room,
    this.energyDiscount = 0.0,
    this.qualityBonus = 0.0,
    this.autoCleanEnabled = false,
    this.unlocksLaptop = false,
    required this.iconKey,
    this.affectsChores = const [],
    this.affectsCooking = false,
    this.warmthPoints = 8,
    this.primaryColorHex = '#F3ECE4',
    this.accentColorHex = '#9EBFA9',
  });

  final String id;
  final String name;
  final String subtitle;
  final String description;
  final int price;
  final int unlockLevel;
  final RoomId room;
  /// Fraction of energy cost saved (0.0 .. 0.7).
  final double energyDiscount;
  /// Bonus probability/score applied to cooked meal quality (0.0 .. 1.0).
  final double qualityBonus;
  /// Enables background auto-cleaning (e.g. Robo-Walis).
  final bool autoCleanEnabled;
  /// Unlocks the Mom's Laptop app for online grocery shopping & bills.
  final bool unlocksLaptop;
  final String iconKey;
  final List<ChoreType> affectsChores;
  final bool affectsCooking;
  final int warmthPoints;
  final String primaryColorHex;
  final String accentColorHex;

  ApplianceItem copyWith({
    String? id,
    String? name,
    String? subtitle,
    String? description,
    int? price,
    int? unlockLevel,
    RoomId? room,
    double? energyDiscount,
    double? qualityBonus,
    bool? autoCleanEnabled,
    bool? unlocksLaptop,
    String? iconKey,
    List<ChoreType>? affectsChores,
    bool? affectsCooking,
    int? warmthPoints,
    String? primaryColorHex,
    String? accentColorHex,
  }) {
    return ApplianceItem(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      price: price ?? this.price,
      unlockLevel: unlockLevel ?? this.unlockLevel,
      room: room ?? this.room,
      energyDiscount: (energyDiscount ?? this.energyDiscount).clamp(0.0, 0.7),
      qualityBonus: (qualityBonus ?? this.qualityBonus).clamp(0.0, 1.0),
      autoCleanEnabled: autoCleanEnabled ?? this.autoCleanEnabled,
      unlocksLaptop: unlocksLaptop ?? this.unlocksLaptop,
      iconKey: iconKey ?? this.iconKey,
      affectsChores: affectsChores ?? this.affectsChores,
      affectsCooking: affectsCooking ?? this.affectsCooking,
      warmthPoints: warmthPoints ?? this.warmthPoints,
      primaryColorHex: primaryColorHex ?? this.primaryColorHex,
      accentColorHex: accentColorHex ?? this.accentColorHex,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'description': description,
        'price': price,
        'unlockLevel': unlockLevel,
        'room': room.name,
        'energyDiscount': energyDiscount,
        'qualityBonus': qualityBonus,
        'autoCleanEnabled': autoCleanEnabled,
        'unlocksLaptop': unlocksLaptop,
        'iconKey': iconKey,
        'affectsChores': affectsChores.map((c) => c.name).toList(),
        'affectsCooking': affectsCooking,
        'warmthPoints': warmthPoints,
        'primaryColorHex': primaryColorHex,
        'accentColorHex': accentColorHex,
      };

  factory ApplianceItem.fromJson(Map<String, dynamic> json) {
    final rawChores = readStringList(json, 'affectsChores');
    return ApplianceItem(
      id: readString(json, 'id', 'unknown_appliance'),
      name: readString(json, 'name', 'Appliance'),
      subtitle: readString(json, 'subtitle'),
      description: readString(json, 'description'),
      price: readInt(json, 'price', 0),
      unlockLevel: readInt(json, 'unlockLevel', 1).clamp(1, 99),
      room: readEnum(RoomId.values, json['room'], RoomId.kitchen),
      energyDiscount: readDouble(json, 'energyDiscount', 0.0).clamp(0.0, 0.7),
      qualityBonus: readDouble(json, 'qualityBonus', 0.0).clamp(0.0, 1.0),
      autoCleanEnabled: readBool(json, 'autoCleanEnabled'),
      unlocksLaptop: readBool(json, 'unlocksLaptop'),
      iconKey: readString(json, 'iconKey', 'rice_cooker'),
      affectsChores: rawChores
          .map((c) => readEnum(ChoreType.values, c, ChoreType.sweepFloor))
          .toList(),
      affectsCooking: readBool(json, 'affectsCooking'),
      warmthPoints: readInt(json, 'warmthPoints', 8),
      primaryColorHex: readString(json, 'primaryColorHex', '#F3ECE4'),
      accentColorHex: readString(json, 'accentColorHex', '#9EBFA9'),
    );
  }
}
