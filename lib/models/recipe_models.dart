import 'package:tahanan_cozy_mom/models/json_helpers.dart';

/// Filipino Pinggang Pinoy-inspired nutrition tags.
enum NutritionTag {
  goCarbs,
  growProtein,
  glowVeggies;

  String get label {
    switch (this) {
      case NutritionTag.goCarbs:
        return 'Go';
      case NutritionTag.growProtein:
        return 'Grow';
      case NutritionTag.glowVeggies:
        return 'Glow';
    }
  }

  String get fullLabel {
    switch (this) {
      case NutritionTag.goCarbs:
        return 'Go (Energy Carbs)';
      case NutritionTag.growProtein:
        return 'Grow (Protein)';
      case NutritionTag.glowVeggies:
        return 'Glow (Veggies & Fruit)';
    }
  }

  String get colorHex {
    switch (this) {
      case NutritionTag.goCarbs:
        return '#F4C97A';
      case NutritionTag.growProtein:
        return '#EE9A9A';
      case NutritionTag.glowVeggies:
        return '#8CC99D';
    }
  }
}

/// Quality tier produced by cooking mini-interaction or appliance bonuses.
enum MealQuality {
  warm,
  delicious,
  masterpiece;

  String get label {
    switch (this) {
      case MealQuality.warm:
        return 'Warm';
      case MealQuality.delicious:
        return 'Delicious';
      case MealQuality.masterpiece:
        return 'Masterpiece';
    }
  }

  double get nutritionMultiplier {
    switch (this) {
      case MealQuality.warm:
        return 1.0;
      case MealQuality.delicious:
        return 1.2;
      case MealQuality.masterpiece:
        return 1.4;
    }
  }

  int get joyBonus {
    switch (this) {
      case MealQuality.warm:
        return 8;
      case MealQuality.delicious:
        return 14;
      case MealQuality.masterpiece:
        return 22;
    }
  }

  int get xpBonus {
    switch (this) {
      case MealQuality.warm:
        return 16;
      case MealQuality.delicious:
        return 26;
      case MealQuality.masterpiece:
        return 38;
    }
  }

  double get loveBonus {
    switch (this) {
      case MealQuality.warm:
        return 5.0;
      case MealQuality.delicious:
        return 9.0;
      case MealQuality.masterpiece:
        return 14.0;
    }
  }
}

/// Static recipe definition referencing exact grocery item IDs.
class Recipe {
  const Recipe({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.description,
    this.unlockLevel = 1,
    required this.energyCost,
    required this.ingredients,
    required this.nutritionScore,
    required this.tags,
    this.toddlerFavorite = false,
    this.husbandFavorite = false,
    this.isDateSpecial = false,
    this.requiredApplianceId,
    this.cookTimeSeconds = 8,
    this.accentColorHex = '#F5C18A',
  });

  final String id;
  final String name;
  final String subtitle;
  final String description;
  final int unlockLevel;
  final int energyCost;
  final Map<String, int> ingredients;
  final int nutritionScore;
  final List<NutritionTag> tags;
  final bool toddlerFavorite;
  final bool husbandFavorite;
  final bool isDateSpecial;
  final String? requiredApplianceId;
  final int cookTimeSeconds;
  final String accentColorHex;

  bool get hasVeggies => tags.contains(NutritionTag.glowVeggies);

  Recipe copyWith({
    String? id,
    String? name,
    String? subtitle,
    String? description,
    int? unlockLevel,
    int? energyCost,
    Map<String, int>? ingredients,
    int? nutritionScore,
    List<NutritionTag>? tags,
    bool? toddlerFavorite,
    bool? husbandFavorite,
    bool? isDateSpecial,
    String? requiredApplianceId,
    bool clearRequiredAppliance = false,
    int? cookTimeSeconds,
    String? accentColorHex,
  }) {
    return Recipe(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      description: description ?? this.description,
      unlockLevel: unlockLevel ?? this.unlockLevel,
      energyCost: energyCost ?? this.energyCost,
      ingredients: ingredients ?? this.ingredients,
      nutritionScore: (nutritionScore ?? this.nutritionScore).clamp(1, 100),
      tags: tags ?? this.tags,
      toddlerFavorite: toddlerFavorite ?? this.toddlerFavorite,
      husbandFavorite: husbandFavorite ?? this.husbandFavorite,
      isDateSpecial: isDateSpecial ?? this.isDateSpecial,
      requiredApplianceId: clearRequiredAppliance
          ? null
          : (requiredApplianceId ?? this.requiredApplianceId),
      cookTimeSeconds: cookTimeSeconds ?? this.cookTimeSeconds,
      accentColorHex: accentColorHex ?? this.accentColorHex,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'subtitle': subtitle,
        'description': description,
        'unlockLevel': unlockLevel,
        'energyCost': energyCost,
        'ingredients': ingredients,
        'nutritionScore': nutritionScore,
        'tags': tags.map((t) => t.name).toList(),
        'toddlerFavorite': toddlerFavorite,
        'husbandFavorite': husbandFavorite,
        'isDateSpecial': isDateSpecial,
        'requiredApplianceId': requiredApplianceId,
        'cookTimeSeconds': cookTimeSeconds,
        'accentColorHex': accentColorHex,
      };

  factory Recipe.fromJson(Map<String, dynamic> json) {
    final rawTags = readStringList(json, 'tags');
    return Recipe(
      id: readString(json, 'id', 'unknown_recipe'),
      name: readString(json, 'name', 'Home Dish'),
      subtitle: readString(json, 'subtitle'),
      description: readString(json, 'description'),
      unlockLevel: readInt(json, 'unlockLevel', 1).clamp(1, 99),
      energyCost: readInt(json, 'energyCost', 10).clamp(1, 100),
      ingredients: readStringIntMap(json, 'ingredients'),
      nutritionScore: readInt(json, 'nutritionScore', 60).clamp(1, 100),
      tags: rawTags
          .map((t) => readEnum(NutritionTag.values, t, NutritionTag.goCarbs))
          .toList(),
      toddlerFavorite: readBool(json, 'toddlerFavorite'),
      husbandFavorite: readBool(json, 'husbandFavorite'),
      isDateSpecial: readBool(json, 'isDateSpecial'),
      requiredApplianceId: readNullableString(json, 'requiredApplianceId'),
      cookTimeSeconds: readInt(json, 'cookTimeSeconds', 8).clamp(1, 120),
      accentColorHex: readString(json, 'accentColorHex', '#F5C18A'),
    );
  }
}

/// A freshly cooked dish sitting on the counter ready to serve or pack as baon.
class CookedDish {
  const CookedDish({
    required this.dishId,
    required this.recipeId,
    required this.name,
    required this.quality,
    required this.nutritionScore,
    required this.tags,
    required this.cookedOnDay,
    required this.cookedAtMinute,
    this.servingsRemaining = 2,
    this.toddlerFavorite = false,
    this.husbandFavorite = false,
    this.isDateSpecial = false,
  });

  final String dishId;
  final String recipeId;
  final String name;
  final MealQuality quality;
  final int nutritionScore;
  final List<NutritionTag> tags;
  final int cookedOnDay;
  final int cookedAtMinute;
  final int servingsRemaining;
  final bool toddlerFavorite;
  final bool husbandFavorite;
  final bool isDateSpecial;

  bool get hasVeggies => tags.contains(NutritionTag.glowVeggies);

  CookedDish copyWith({
    String? dishId,
    String? recipeId,
    String? name,
    MealQuality? quality,
    int? nutritionScore,
    List<NutritionTag>? tags,
    int? cookedOnDay,
    int? cookedAtMinute,
    int? servingsRemaining,
    bool? toddlerFavorite,
    bool? husbandFavorite,
    bool? isDateSpecial,
  }) {
    return CookedDish(
      dishId: dishId ?? this.dishId,
      recipeId: recipeId ?? this.recipeId,
      name: name ?? this.name,
      quality: quality ?? this.quality,
      nutritionScore: (nutritionScore ?? this.nutritionScore).clamp(1, 100),
      tags: tags ?? this.tags,
      cookedOnDay: cookedOnDay ?? this.cookedOnDay,
      cookedAtMinute: cookedAtMinute ?? this.cookedAtMinute,
      servingsRemaining: (servingsRemaining ?? this.servingsRemaining).clamp(
        0,
        10,
      ),
      toddlerFavorite: toddlerFavorite ?? this.toddlerFavorite,
      husbandFavorite: husbandFavorite ?? this.husbandFavorite,
      isDateSpecial: isDateSpecial ?? this.isDateSpecial,
    );
  }

  Map<String, dynamic> toJson() => {
        'dishId': dishId,
        'recipeId': recipeId,
        'name': name,
        'quality': quality.name,
        'nutritionScore': nutritionScore,
        'tags': tags.map((t) => t.name).toList(),
        'cookedOnDay': cookedOnDay,
        'cookedAtMinute': cookedAtMinute,
        'servingsRemaining': servingsRemaining,
        'toddlerFavorite': toddlerFavorite,
        'husbandFavorite': husbandFavorite,
        'isDateSpecial': isDateSpecial,
      };

  factory CookedDish.fromJson(Map<String, dynamic> json) {
    final rawTags = readStringList(json, 'tags');
    return CookedDish(
      dishId: readString(json, 'dishId', 'dish_0'),
      recipeId: readString(json, 'recipeId', 'arroz_caldo'),
      name: readString(json, 'name', 'Warm Meal'),
      quality: readEnum(MealQuality.values, json['quality'], MealQuality.warm),
      nutritionScore: readInt(json, 'nutritionScore', 65).clamp(1, 100),
      tags: rawTags
          .map((t) => readEnum(NutritionTag.values, t, NutritionTag.goCarbs))
          .toList(),
      cookedOnDay: readInt(json, 'cookedOnDay', 1).clamp(1, 99999),
      cookedAtMinute: readInt(json, 'cookedAtMinute', 480).clamp(0, 1439),
      servingsRemaining: readInt(json, 'servingsRemaining', 1).clamp(0, 10),
      toddlerFavorite: readBool(json, 'toddlerFavorite'),
      husbandFavorite: readBool(json, 'husbandFavorite'),
      isDateSpecial: readBool(json, 'isDateSpecial'),
    );
  }
}
