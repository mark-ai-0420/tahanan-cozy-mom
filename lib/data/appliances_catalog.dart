import 'package:tahanan_cozy_mom/models/chore_models.dart';
import 'package:tahanan_cozy_mom/models/room_models.dart';

/// Static catalog of 10 household appliances granting real cozy gameplay buffs.
abstract final class AppliancesCatalog {
  static const List<ApplianceItem> all = [
    ApplianceItem(
      id: 'rice_cooker',
      name: 'Pastel Rice Cooker',
      subtitle: 'Warm fluffy rice every time',
      description:
          'Saves 15% cooking energy and adds a gentle quality boost to every meal.',
      price: 1500,
      unlockLevel: 1,
      room: RoomId.kitchen,
      energyDiscount: 0.15,
      qualityBonus: 0.15,
      affectsCooking: true,
      iconKey: 'rice_cooker',
      warmthPoints: 8,
      primaryColorHex: '#F7E7DA',
      accentColorHex: '#E5A8A0',
    ),
    ApplianceItem(
      id: 'blender',
      name: 'Smoothie Blender',
      subtitle: 'Unlocks mango & fruit merienda',
      description:
          'Cuts cooking prep effort by 10%, unlocks Mango Cream Parfait, and delights toddlers.',
      price: 1800,
      unlockLevel: 1,
      room: RoomId.kitchen,
      energyDiscount: 0.10,
      qualityBonus: 0.12,
      affectsCooking: true,
      iconKey: 'blender',
      warmthPoints: 8,
      primaryColorHex: '#E9F2EC',
      accentColorHex: '#8CC4A8',
    ),
    ApplianceItem(
      id: 'twin_tub_washer',
      name: 'Twin-Tub Washer',
      subtitle: 'Huge relief on laundry days',
      description:
          'Reduces laundry chore energy by 40% so wash days stay light and breezy.',
      price: 2400,
      unlockLevel: 1,
      room: RoomId.laundry,
      energyDiscount: 0.40,
      affectsChores: [ChoreType.laundry],
      iconKey: 'twin_tub_washer',
      warmthPoints: 10,
      primaryColorHex: '#EAF1F5',
      accentColorHex: '#8EB8CE',
    ),
    ApplianceItem(
      id: 'stick_vacuum',
      name: 'Cordless Stick Vacuum',
      subtitle: 'Fast sweeping, happy back',
      description:
          'Reduces sweeping and toy-tidying chore energy by 35%.',
      price: 2200,
      unlockLevel: 2,
      room: RoomId.living,
      energyDiscount: 0.35,
      affectsChores: [ChoreType.sweepFloor, ChoreType.tidyToys],
      iconKey: 'stick_vacuum',
      warmthPoints: 9,
      primaryColorHex: '#F4EDE6',
      accentColorHex: '#C7A98B',
    ),
    ApplianceItem(
      id: 'air_fryer',
      name: 'Mint Air Fryer',
      subtitle: 'Unlocks golden salmon dinners',
      description:
          'Saves 20% cooking energy, unlocks Air-Fryer Salmon & Broccoli, and boosts meal quality.',
      price: 2800,
      unlockLevel: 2,
      room: RoomId.kitchen,
      energyDiscount: 0.20,
      qualityBonus: 0.22,
      affectsCooking: true,
      iconKey: 'air_fryer',
      warmthPoints: 12,
      primaryColorHex: '#E2EFE9',
      accentColorHex: '#7DB59D',
    ),
    ApplianceItem(
      id: 'cozy_laptop',
      name: 'Cozy Mom Laptop',
      subtitle: 'Online groceries & budget hub',
      description:
          'Unlocks the full Laptop App for online Palengke shopping, bill auto-pay, and savings tracking!',
      price: 3200,
      unlockLevel: 2,
      room: RoomId.living,
      unlocksLaptop: true,
      iconKey: 'cozy_laptop',
      warmthPoints: 16,
      primaryColorHex: '#F5E7E1',
      accentColorHex: '#D8A2A6',
    ),
    ApplianceItem(
      id: 'dishwasher',
      name: 'Compact Dishwasher',
      subtitle: 'Sparkling plates, rested hands',
      description:
          'Reduces dishwashing chore energy by 55% after big family dinners.',
      price: 4800,
      unlockLevel: 6,
      room: RoomId.kitchen,
      energyDiscount: 0.55,
      affectsChores: [ChoreType.washDishes],
      iconKey: 'dishwasher',
      warmthPoints: 14,
      primaryColorHex: '#EEF2F3',
      accentColorHex: '#9AB8C2',
    ),
    ApplianceItem(
      id: 'smart_fridge',
      name: 'Smart Pastel Fridge',
      subtitle: 'Keeps produce crisp & fresh',
      description:
          'Grants +25% meal quality bonus and 15% energy savings across all kitchen cooking.',
      price: 5200,
      unlockLevel: 5,
      room: RoomId.kitchen,
      energyDiscount: 0.15,
      qualityBonus: 0.25,
      affectsCooking: true,
      iconKey: 'fridge',
      warmthPoints: 18,
      primaryColorHex: '#E7F0EC',
      accentColorHex: '#8FB8A9',
    ),
    ApplianceItem(
      id: 'robo_walis',
      name: 'Robo-Walis Helper',
      subtitle: 'Auto-sweeps while you sip kape',
      description:
          'Gently patrols Tahanan to auto-complete floor & toy chores over time and grants 60% discount!',
      price: 5800,
      unlockLevel: 6,
      room: RoomId.living,
      energyDiscount: 0.60,
      autoCleanEnabled: true,
      affectsChores: [ChoreType.sweepFloor, ChoreType.tidyToys],
      iconKey: 'robo_walis',
      warmthPoints: 22,
      primaryColorHex: '#F7EFE5',
      accentColorHex: '#D9A773',
    ),
    ApplianceItem(
      id: 'smart_washer_dryer',
      name: 'Smart Washer-Dryer',
      subtitle: 'Ultimate breezy laundry corner',
      description:
          'Slashes laundry energy by 70% — even rainy days leave clothes smelling like sunshine.',
      price: 6500,
      unlockLevel: 7,
      room: RoomId.laundry,
      energyDiscount: 0.70,
      affectsChores: [ChoreType.laundry],
      iconKey: 'smart_washer',
      warmthPoints: 22,
      primaryColorHex: '#EDF2F5',
      accentColorHex: '#7FAFC4',
    ),
  ];

  static final Map<String, ApplianceItem> _byId = {
    for (final item in all) item.id: item,
  };

  static ApplianceItem? byId(String id) => _byId[id];

  /// 50% trade-in credit when upgrading from an earlier starter appliance.
  static int tradeInCredit(String appId, List<String> ownedApplianceIds) {
    if (appId == 'smart_washer_dryer' &&
        ownedApplianceIds.contains('twin_tub_washer')) {
      return 1200;
    }
    if (appId == 'robo_walis' && ownedApplianceIds.contains('stick_vacuum')) {
      return 1100;
    }
    return 0;
  }

  /// Purchase price after applying any eligible trade-in rebate.
  static int effectivePrice(String appId, List<String> ownedApplianceIds) {
    final item = _byId[appId];
    if (item == null) return 0;
    final credit = tradeInCredit(appId, ownedApplianceIds);
    return (item.price - credit).clamp(0, item.price);
  }

  /// Computes best energy discount (capped at 0.70) for a given [choreType].
  static double bestChoreDiscount(
    ChoreType choreType,
    List<String> ownedApplianceIds,
  ) {
    var best = 0.0;
    for (final id in ownedApplianceIds) {
      final item = _byId[id];
      if (item == null) continue;
      if (item.affectsChores.contains(choreType) &&
          item.energyDiscount > best) {
        best = item.energyDiscount;
      }
    }
    return best.clamp(0.0, 0.7);
  }

  /// Computes combined cooking energy discount (capped at 0.60) from owned kitchen appliances.
  static double totalCookingEnergyDiscount(List<String> ownedApplianceIds) {
    var total = 0.0;
    for (final id in ownedApplianceIds) {
      final item = _byId[id];
      if (item == null || !item.affectsCooking) continue;
      total += item.energyDiscount;
    }
    return total.clamp(0.0, 0.60);
  }

  /// Computes combined meal quality bonus from owned kitchen appliances.
  static double totalCookingQualityBonus(List<String> ownedApplianceIds) {
    var total = 0.0;
    for (final id in ownedApplianceIds) {
      final item = _byId[id];
      if (item == null || !item.affectsCooking) continue;
      total += item.qualityBonus;
    }
    return total.clamp(0.0, 1.0);
  }

  /// Extra cooking mini-game sweet-spot width granted by owned kitchen appliances
  /// (capped at 0.14 so player timing still feels rewarding).
  static double cookingSweetSpotBonus(List<String> ownedApplianceIds) {
    var total = 0.0;
    for (final id in ownedApplianceIds) {
      total += switch (id) {
        'rice_cooker' => 0.04,
        'blender' => 0.03,
        'air_fryer' => 0.04,
        'smart_fridge' => 0.05,
        _ => 0.0,
      };
    }
    return total.clamp(0.0, 0.14);
  }

  /// True when player owns any appliance that unlocks the Laptop hub.
  static bool hasLaptop(List<String> ownedApplianceIds) {
    for (final id in ownedApplianceIds) {
      if (_byId[id]?.unlocksLaptop == true) return true;
    }
    return false;
  }

  /// True when player owns an auto-clean robot (Robo-Walis).
  static bool hasAutoClean(List<String> ownedApplianceIds) {
    for (final id in ownedApplianceIds) {
      if (_byId[id]?.autoCleanEnabled == true) return true;
    }
    return false;
  }
}
