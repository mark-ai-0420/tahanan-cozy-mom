import 'package:tahanan_cozy_mom/models/json_helpers.dart';
import 'package:tahanan_cozy_mom/models/room_models.dart';

/// Milestone definition unlocked by caring for the toddler.
class ToddlerMilestone {
  const ToddlerMilestone({
    required this.id,
    required this.title,
    required this.description,
    required this.rewardXp,
    required this.rewardCash,
    this.emoji = '🌟',
  });

  final String id;
  final String title;
  final String description;
  final int rewardXp;
  final int rewardCash;
  final String emoji;

  ToddlerMilestone copyWith({
    String? id,
    String? title,
    String? description,
    int? rewardXp,
    int? rewardCash,
    String? emoji,
  }) {
    return ToddlerMilestone(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      rewardXp: rewardXp ?? this.rewardXp,
      rewardCash: rewardCash ?? this.rewardCash,
      emoji: emoji ?? this.emoji,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'rewardXp': rewardXp,
        'rewardCash': rewardCash,
        'emoji': emoji,
      };

  factory ToddlerMilestone.fromJson(Map<String, dynamic> json) {
    return ToddlerMilestone(
      id: readString(json, 'id', 'milestone_0'),
      title: readString(json, 'title', 'Sweet Milestone'),
      description: readString(json, 'description'),
      rewardXp: readInt(json, 'rewardXp', 25),
      rewardCash: readInt(json, 'rewardCash', 100),
      emoji: readString(json, 'emoji', '🌟'),
    );
  }
}

/// Live emotional and physical state of the toddler (zero fail state — always cozy).
class ToddlerState {
  const ToddlerState({
    required this.name,
    this.tummy = 75.0,
    this.nutrition = 72.0,
    this.freshness = 82.0,
    this.joy = 80.0,
    this.isNapping = false,
    this.currentRoom = RoomId.living,
    this.gridX = 2,
    this.gridY = 3,
    this.moodBubble = 'Mama! 😊',
    this.unlockedMilestoneIds = const [],
    this.mealsEatenToday = 0,
    this.veggiesEatenToday = 0,
    this.totalMealsEaten = 0,
    this.totalVeggiesEaten = 0,
    this.totalPlayCount = 0,
    this.totalBathCount = 0,
    this.totalNapCount = 0,
  });

  final String name;
  final double tummy;
  final double nutrition;
  final double freshness;
  final double joy;
  final bool isNapping;
  final RoomId currentRoom;
  final int gridX;
  final int gridY;
  final String moodBubble;
  final List<String> unlockedMilestoneIds;
  final int mealsEatenToday;
  final int veggiesEatenToday;
  final int totalMealsEaten;
  final int totalVeggiesEaten;
  final int totalPlayCount;
  final int totalBathCount;
  final int totalNapCount;

  /// Average wellbeing score across all four cozy meters (0..100).
  double get happinessAverage =>
      ((tummy + nutrition + freshness + joy) / 4.0).clamp(0.0, 100.0);

  ToddlerState copyWith({
    String? name,
    double? tummy,
    double? nutrition,
    double? freshness,
    double? joy,
    bool? isNapping,
    RoomId? currentRoom,
    int? gridX,
    int? gridY,
    String? moodBubble,
    List<String>? unlockedMilestoneIds,
    int? mealsEatenToday,
    int? veggiesEatenToday,
    int? totalMealsEaten,
    int? totalVeggiesEaten,
    int? totalPlayCount,
    int? totalBathCount,
    int? totalNapCount,
  }) {
    return ToddlerState(
      name: name ?? this.name,
      tummy: (tummy ?? this.tummy).clamp(0.0, 100.0),
      nutrition: (nutrition ?? this.nutrition).clamp(0.0, 100.0),
      freshness: (freshness ?? this.freshness).clamp(0.0, 100.0),
      joy: (joy ?? this.joy).clamp(0.0, 100.0),
      isNapping: isNapping ?? this.isNapping,
      currentRoom: currentRoom ?? this.currentRoom,
      gridX: (gridX ?? this.gridX).clamp(0, 5),
      gridY: (gridY ?? this.gridY).clamp(0, 5),
      moodBubble: moodBubble ?? this.moodBubble,
      unlockedMilestoneIds: unlockedMilestoneIds ?? this.unlockedMilestoneIds,
      mealsEatenToday: mealsEatenToday ?? this.mealsEatenToday,
      veggiesEatenToday: veggiesEatenToday ?? this.veggiesEatenToday,
      totalMealsEaten: totalMealsEaten ?? this.totalMealsEaten,
      totalVeggiesEaten: totalVeggiesEaten ?? this.totalVeggiesEaten,
      totalPlayCount: totalPlayCount ?? this.totalPlayCount,
      totalBathCount: totalBathCount ?? this.totalBathCount,
      totalNapCount: totalNapCount ?? this.totalNapCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'tummy': tummy,
        'nutrition': nutrition,
        'freshness': freshness,
        'joy': joy,
        'isNapping': isNapping,
        'currentRoom': currentRoom.name,
        'gridX': gridX,
        'gridY': gridY,
        'moodBubble': moodBubble,
        'unlockedMilestoneIds': unlockedMilestoneIds,
        'mealsEatenToday': mealsEatenToday,
        'veggiesEatenToday': veggiesEatenToday,
        'totalMealsEaten': totalMealsEaten,
        'totalVeggiesEaten': totalVeggiesEaten,
        'totalPlayCount': totalPlayCount,
        'totalBathCount': totalBathCount,
        'totalNapCount': totalNapCount,
      };

  factory ToddlerState.fromJson(Map<String, dynamic> json) {
    return ToddlerState(
      name: readString(json, 'name', 'Milo'),
      tummy: readDouble(json, 'tummy', 75.0).clamp(0.0, 100.0),
      nutrition: readDouble(json, 'nutrition', 72.0).clamp(0.0, 100.0),
      freshness: readDouble(json, 'freshness', 82.0).clamp(0.0, 100.0),
      joy: readDouble(json, 'joy', 80.0).clamp(0.0, 100.0),
      isNapping: readBool(json, 'isNapping'),
      currentRoom: readEnum(RoomId.values, json['currentRoom'], RoomId.living),
      gridX: readInt(json, 'gridX', 2).clamp(0, 5),
      gridY: readInt(json, 'gridY', 3).clamp(0, 5),
      moodBubble: readString(json, 'moodBubble', 'Mama! 😊'),
      unlockedMilestoneIds: readStringList(json, 'unlockedMilestoneIds'),
      mealsEatenToday: readInt(json, 'mealsEatenToday', 0),
      veggiesEatenToday: readInt(json, 'veggiesEatenToday', 0),
      totalMealsEaten: readInt(json, 'totalMealsEaten', 0),
      totalVeggiesEaten: readInt(json, 'totalVeggiesEaten', 0),
      totalPlayCount: readInt(json, 'totalPlayCount', 0),
      totalBathCount: readInt(json, 'totalBathCount', 0),
      totalNapCount: readInt(json, 'totalNapCount', 0),
    );
  }
}
