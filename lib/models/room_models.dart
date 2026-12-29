import 'package:tahanan_cozy_mom/models/json_helpers.dart';

/// Rooms inside Tahanan. Higher [HouseTier] values unlock additional rooms.
enum RoomId {
  living,
  kitchen,
  bedroom,
  laundry,
  nursery,
  balcony;

  /// Friendly display label.
  String get label {
    switch (this) {
      case RoomId.living:
        return 'Living Room';
      case RoomId.kitchen:
        return 'Kitchen';
      case RoomId.bedroom:
        return 'Bedroom';
      case RoomId.laundry:
        return 'Laundry';
      case RoomId.nursery:
        return 'Nursery';
      case RoomId.balcony:
        return 'Balcony';
    }
  }

  /// Compact tab label for narrow mobile bars.
  String get shortLabel {
    switch (this) {
      case RoomId.living:
        return 'Living';
      case RoomId.kitchen:
        return 'Kitchen';
      case RoomId.bedroom:
        return 'Bed';
      case RoomId.laundry:
        return 'Laundry';
      case RoomId.nursery:
        return 'Nursery';
      case RoomId.balcony:
        return 'Balcony';
    }
  }

  /// Small icon emoji suitable for pills/badges.
  String get emoji {
    switch (this) {
      case RoomId.living:
        return '🛋️';
      case RoomId.kitchen:
        return '🍲';
      case RoomId.bedroom:
        return '🛏️';
      case RoomId.laundry:
        return '🫧';
      case RoomId.nursery:
        return '🧸';
      case RoomId.balcony:
        return '🌿';
    }
  }

  /// Minimum [HouseTier] required to visit and decorate this room.
  HouseTier get requiredTier {
    switch (this) {
      case RoomId.living:
      case RoomId.kitchen:
      case RoomId.bedroom:
        return HouseTier.bahayMaliit;
      case RoomId.laundry:
      case RoomId.nursery:
        return HouseTier.tahanangMaaliwalas;
      case RoomId.balcony:
        return HouseTier.pangarapNaTahanan;
    }
  }
}

/// Home expansion tiers with cozy Filipino naming.
enum HouseTier {
  bahayMaliit,
  tahanangMaaliwalas,
  pangarapNaTahanan;

  String get label {
    switch (this) {
      case HouseTier.bahayMaliit:
        return 'Bahay Maliit';
      case HouseTier.tahanangMaaliwalas:
        return 'Tahanang Maaliwalas';
      case HouseTier.pangarapNaTahanan:
        return 'Pangarap na Tahanan';
    }
  }

  String get subtitle {
    switch (this) {
      case HouseTier.bahayMaliit:
        return 'Cozy starter nest (Living, Kitchen, Bedroom)';
      case HouseTier.tahanangMaaliwalas:
        return 'Unlocks Laundry Nook & Toddler Nursery';
      case HouseTier.pangarapNaTahanan:
        return 'Unlocks Sunlit Balcony Herb Garden';
    }
  }

  /// Cost in PHP to upgrade TO this tier.
  int get upgradeCost {
    switch (this) {
      case HouseTier.bahayMaliit:
        return 0;
      case HouseTier.tahanangMaaliwalas:
        return 6500;
      case HouseTier.pangarapNaTahanan:
        return 14000;
    }
  }

  /// Recommended Mom level to upgrade to this tier.
  int get requiredLevel {
    switch (this) {
      case HouseTier.bahayMaliit:
        return 1;
      case HouseTier.tahanangMaaliwalas:
        return 2;
      case HouseTier.pangarapNaTahanan:
        return 3;
    }
  }

  /// Rooms unlocked at this tier.
  List<RoomId> get unlockedRooms {
    switch (this) {
      case HouseTier.bahayMaliit:
        return const [RoomId.living, RoomId.kitchen, RoomId.bedroom];
      case HouseTier.tahanangMaaliwalas:
        return const [
          RoomId.living,
          RoomId.kitchen,
          RoomId.bedroom,
          RoomId.laundry,
          RoomId.nursery,
        ];
      case HouseTier.pangarapNaTahanan:
        return RoomId.values;
    }
  }

  HouseTier? get nextTier {
    final idx = HouseTier.values.indexOf(this);
    if (idx + 1 >= HouseTier.values.length) return null;
    return HouseTier.values[idx + 1];
  }
}

/// Aesthetic decor collections.
enum DecorTheme {
  filipinoRattan,
  pastelJapandi,
  softCottagecore;

  String get label {
    switch (this) {
      case DecorTheme.filipinoRattan:
        return 'Filipino Rattan';
      case DecorTheme.pastelJapandi:
        return 'Pastel Japandi';
      case DecorTheme.softCottagecore:
        return 'Soft Cottagecore';
    }
  }

  String get accentHex {
    switch (this) {
      case DecorTheme.filipinoRattan:
        return '#D9A066';
      case DecorTheme.pastelJapandi:
        return '#A8C3B8';
      case DecorTheme.softCottagecore:
        return '#E8B4BC';
    }
  }
}

/// Furniture classification for shop filtering and rendering hints.
enum FurnitureCategory {
  seating,
  table,
  storage,
  decor,
  plant,
  toddler,
  lighting,
  appliance;

  String get label {
    switch (this) {
      case FurnitureCategory.seating:
        return 'Seating';
      case FurnitureCategory.table:
        return 'Tables';
      case FurnitureCategory.storage:
        return 'Storage';
      case FurnitureCategory.decor:
        return 'Decor';
      case FurnitureCategory.plant:
        return 'Plants';
      case FurnitureCategory.toddler:
        return 'Toddler';
      case FurnitureCategory.lighting:
        return 'Lighting';
      case FurnitureCategory.appliance:
        return 'Appliances';
    }
  }
}

/// Kind of surface finish applied to a room.
enum SurfaceKind {
  wallpaper,
  flooring;

  String get label =>
      this == SurfaceKind.wallpaper ? 'Wallpaper' : 'Flooring';
}

/// Live animation & task activity performed by Mom inside Tahanan.
enum MomActivity {
  idle,
  walking,
  sittingCouchPhone,
  sittingDeskBudget,
  cookingAtStove,
  wateringPlants,
  doingLaundry,
  sweepingFloor,
  tidyingToys,
  washingDishes,
  playingWithToddler,
  leavingHouse,
}

/// Daily presence schedule state for Husband around the 8:00 AM–5:00 PM workday.
enum HusbandActivity {
  morningHome,
  leavingForWork,
  atWork,
  returningHome,
  eveningHome,
}

/// Destinations Mom can visit outside the home.
enum OutingDestination {
  none,
  palengkeMarket,
  applianceStore,
}

/// Catalog definition for a purchasable & placeable furniture piece.
class FurnitureCatalogItem {
  const FurnitureCatalogItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.category,
    required this.theme,
    required this.room,
    required this.price,
    this.unlockLevel = 1,
    this.warmthPoints = 5,
    this.width = 1,
    this.height = 1,
    this.primaryColorHex = '#E9D5C0',
    this.accentColorHex = '#C69C6D',
    required this.iconKey,
    this.emitsWarmLight = false,
    this.canPlaceOnWall = false,
    this.allowedRooms = const [],
  });

  final String id;
  final String name;
  final String subtitle;
  final String description;
  final FurnitureCategory category;
  final DecorTheme theme;
  final RoomId room;
  final int price;
  final int unlockLevel;
  final int warmthPoints;
  final int width;
  final int height;
  final String primaryColorHex;
  final String accentColorHex;
  final String iconKey;
  final bool emitsWarmLight;
  final bool canPlaceOnWall;
  final List<RoomId> allowedRooms;

  /// Returns true if the item is intended for [targetRoom].
  bool fitsInRoom(RoomId targetRoom) {
    if (allowedRooms.isEmpty) return true;
    return allowedRooms.contains(targetRoom);
  }

  FurnitureCatalogItem copyWith({
    String? id,
    String? name,
    String? subtitle,
    String? description,
    FurnitureCategory? category,
    DecorTheme? theme,
    RoomId? room,
    int? price,
    int? unlockLevel,
    int? warmthPoints,
    int? width,
    int? height,
    String? primaryColorHex,
    String? accentColorHex,
    String? iconKey,
    bool? emitsWarmLight,
    bool? canPlaceOnWall,
    List<RoomId>? allowedRooms,
  }) {
    return FurnitureCatalogItem(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      category: category ?? this.category,
      theme: theme ?? this.theme,
      room: room ?? this.room,
      price: price ?? this.price,
      unlockLevel: unlockLevel ?? this.unlockLevel,
      warmthPoints: warmthPoints ?? this.warmthPoints,
      width: width ?? this.width,
      height: height ?? this.height,
      primaryColorHex: primaryColorHex ?? this.primaryColorHex,
      accentColorHex: accentColorHex ?? this.accentColorHex,
      iconKey: iconKey ?? this.iconKey,
      emitsWarmLight: emitsWarmLight ?? this.emitsWarmLight,
      canPlaceOnWall: canPlaceOnWall ?? this.canPlaceOnWall,
      allowedRooms: allowedRooms ?? this.allowedRooms,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'description': description,
        'category': category.name,
        'theme': theme.name,
        'room': room.name,
        'price': price,
        'unlockLevel': unlockLevel,
        'warmthPoints': warmthPoints,
        'width': width,
        'height': height,
        'primaryColorHex': primaryColorHex,
        'accentColorHex': accentColorHex,
        'iconKey': iconKey,
        'emitsWarmLight': emitsWarmLight,
        'canPlaceOnWall': canPlaceOnWall,
        'allowedRooms': allowedRooms.map((r) => r.name).toList(),
      };

  factory FurnitureCatalogItem.fromJson(Map<String, dynamic> json) {
    final room = readEnum(RoomId.values, json['room'], RoomId.living);
    final rawAllowed = readStringList(json, 'allowedRooms');
    return FurnitureCatalogItem(
      id: readString(json, 'id', 'unknown_furniture'),
      name: readString(json, 'name', 'Cozy Item'),
      subtitle: readString(json, 'subtitle'),
      description: readString(json, 'description'),
      category: readEnum(
        FurnitureCategory.values,
        json['category'],
        FurnitureCategory.decor,
      ),
      theme: readEnum(
        DecorTheme.values,
        json['theme'],
        DecorTheme.filipinoRattan,
      ),
      room: room,
      price: readInt(json, 'price', 0),
      unlockLevel: readInt(json, 'unlockLevel', 1).clamp(1, 99),
      warmthPoints: readInt(json, 'warmthPoints', 5),
      width: readInt(json, 'width', 1).clamp(1, 4),
      height: readInt(json, 'height', 1).clamp(1, 4),
      primaryColorHex: readString(json, 'primaryColorHex', '#E9D5C0'),
      accentColorHex: readString(json, 'accentColorHex', '#C69C6D'),
      iconKey: readString(json, 'iconKey', 'decor'),
      emitsWarmLight: readBool(json, 'emitsWarmLight'),
      canPlaceOnWall: readBool(json, 'canPlaceOnWall'),
      allowedRooms: rawAllowed
          .map((name) => readEnum(RoomId.values, name, room))
          .toList(),
    );
  }
}

/// An instance of furniture or appliance placed on a room's 6x6 isometric grid.
class PlacedFurniture {
  const PlacedFurniture({
    required this.instanceId,
    required this.itemId,
    required this.room,
    required this.gridX,
    required this.gridY,
    this.rotationQuarterTurns = 0,
    this.isAppliance = false,
  });

  final String instanceId;
  final String itemId;
  final RoomId room;
  final int gridX;
  final int gridY;
  final int rotationQuarterTurns;
  final bool isAppliance;

  PlacedFurniture copyWith({
    String? instanceId,
    String? itemId,
    RoomId? room,
    int? gridX,
    int? gridY,
    int? rotationQuarterTurns,
    bool? isAppliance,
  }) {
    return PlacedFurniture(
      instanceId: instanceId ?? this.instanceId,
      itemId: itemId ?? this.itemId,
      room: room ?? this.room,
      gridX: gridX ?? this.gridX,
      gridY: gridY ?? this.gridY,
      rotationQuarterTurns:
          (rotationQuarterTurns ?? this.rotationQuarterTurns) % 4,
      isAppliance: isAppliance ?? this.isAppliance,
    );
  }

  Map<String, dynamic> toJson() => {
        'instanceId': instanceId,
        'itemId': itemId,
        'room': room.name,
        'gridX': gridX,
        'gridY': gridY,
        'rotationQuarterTurns': rotationQuarterTurns,
        'isAppliance': isAppliance,
      };

  factory PlacedFurniture.fromJson(Map<String, dynamic> json) {
    return PlacedFurniture(
      instanceId: readString(json, 'instanceId', 'placed_0'),
      itemId: readString(json, 'itemId', 'rattan_sofa'),
      room: readEnum(RoomId.values, json['room'], RoomId.living),
      gridX: readInt(json, 'gridX', 0).clamp(0, 5),
      gridY: readInt(json, 'gridY', 0).clamp(0, 5),
      rotationQuarterTurns: readInt(json, 'rotationQuarterTurns', 0) % 4,
      isAppliance: readBool(json, 'isAppliance'),
    );
  }
}

/// Wallpaper or flooring style applied per room.
class SurfaceStyle {
  const SurfaceStyle({
    required this.id,
    required this.name,
    required this.kind,
    required this.theme,
    required this.price,
    this.unlockLevel = 1,
    this.warmthPoints = 4,
    required this.primaryColorHex,
    required this.secondaryColorHex,
    required this.patternKey,
  });

  final String id;
  final String name;
  final SurfaceKind kind;
  final DecorTheme theme;
  final int price;
  final int unlockLevel;
  final int warmthPoints;
  final String primaryColorHex;
  final String secondaryColorHex;
  final String patternKey;

  SurfaceStyle copyWith({
    String? id,
    String? name,
    SurfaceKind? kind,
    DecorTheme? theme,
    int? price,
    int? unlockLevel,
    int? warmthPoints,
    String? primaryColorHex,
    String? secondaryColorHex,
    String? patternKey,
  }) {
    return SurfaceStyle(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      theme: theme ?? this.theme,
      price: price ?? this.price,
      unlockLevel: unlockLevel ?? this.unlockLevel,
      warmthPoints: warmthPoints ?? this.warmthPoints,
      primaryColorHex: primaryColorHex ?? this.primaryColorHex,
      secondaryColorHex: secondaryColorHex ?? this.secondaryColorHex,
      patternKey: patternKey ?? this.patternKey,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'theme': theme.name,
        'price': price,
        'unlockLevel': unlockLevel,
        'warmthPoints': warmthPoints,
        'primaryColorHex': primaryColorHex,
        'secondaryColorHex': secondaryColorHex,
        'patternKey': patternKey,
      };

  factory SurfaceStyle.fromJson(Map<String, dynamic> json) {
    return SurfaceStyle(
      id: readString(json, 'id', 'wall_cream'),
      name: readString(json, 'name', 'Warm Cream'),
      kind: readEnum(SurfaceKind.values, json['kind'], SurfaceKind.wallpaper),
      theme: readEnum(
        DecorTheme.values,
        json['theme'],
        DecorTheme.filipinoRattan,
      ),
      price: readInt(json, 'price', 0),
      unlockLevel: readInt(json, 'unlockLevel', 1).clamp(1, 99),
      warmthPoints: readInt(json, 'warmthPoints', 4),
      primaryColorHex: readString(json, 'primaryColorHex', '#FAF0E1'),
      secondaryColorHex: readString(json, 'secondaryColorHex', '#EFE0C9'),
      patternKey: readString(json, 'patternKey', 'solid'),
    );
  }
}
