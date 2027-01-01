import 'package:tahanan_cozy_mom/models/json_helpers.dart';

/// Household bill categories.
enum BillType {
  electricity,
  water,
  wifi,
  rent,
  toddlerSupplies;

  String get label {
    switch (this) {
      case BillType.electricity:
        return 'Electricity (Meralco)';
      case BillType.water:
        return 'Water Utility';
      case BillType.wifi:
        return 'Home Wi-Fi';
      case BillType.rent:
        return 'House Rent';
      case BillType.toddlerSupplies:
        return 'Toddler Supplies';
    }
  }

  String get emoji {
    switch (this) {
      case BillType.electricity:
        return '💡';
      case BillType.water:
        return '💧';
      case BillType.wifi:
        return '📶';
      case BillType.rent:
        return '🏡';
      case BillType.toddlerSupplies:
        return '🍼';
    }
  }
}

/// Grocery aisle category for online Palengke / Mart.
enum GroceryCategory {
  produce,
  protein,
  pantry,
  household;

  String get label {
    switch (this) {
      case GroceryCategory.produce:
        return 'Fresh Produce';
      case GroceryCategory.protein:
        return 'Meat & Seafood';
      case GroceryCategory.pantry:
        return 'Pantry Staples';
      case GroceryCategory.household:
        return 'Household';
    }
  }
}

/// Static grocery catalog item with PH peso pricing.
class GroceryItem {
  const GroceryItem({
    required this.id,
    required this.name,
    required this.category,
    required this.unitLabel,
    required this.basePrice,
    this.emoji = '🧺',
    this.colorHex = '#A8C3A0',
    this.isProduceFresh = false,
  });

  final String id;
  final String name;
  final GroceryCategory category;
  final String unitLabel;
  final int basePrice;
  final String emoji;
  final String colorHex;
  final bool isProduceFresh;

  GroceryItem copyWith({
    String? id,
    String? name,
    GroceryCategory? category,
    String? unitLabel,
    int? basePrice,
    String? emoji,
    String? colorHex,
    bool? isProduceFresh,
  }) {
    return GroceryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      unitLabel: unitLabel ?? this.unitLabel,
      basePrice: basePrice ?? this.basePrice,
      emoji: emoji ?? this.emoji,
      colorHex: colorHex ?? this.colorHex,
      isProduceFresh: isProduceFresh ?? this.isProduceFresh,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'unitLabel': unitLabel,
        'basePrice': basePrice,
        'emoji': emoji,
        'colorHex': colorHex,
        'isProduceFresh': isProduceFresh,
      };

  factory GroceryItem.fromJson(Map<String, dynamic> json) {
    return GroceryItem(
      id: readString(json, 'id', 'rice'),
      name: readString(json, 'name', 'Grocery Item'),
      category: readEnum(
        GroceryCategory.values,
        json['category'],
        GroceryCategory.pantry,
      ),
      unitLabel: readString(json, 'unitLabel', 'pack'),
      basePrice: readInt(json, 'basePrice', 50).clamp(1, 50000),
      emoji: readString(json, 'emoji', '🧺'),
      colorHex: readString(json, 'colorHex', '#A8C3A0'),
      isProduceFresh: readBool(json, 'isProduceFresh'),
    );
  }
}

/// Recurring household bill tracked inside Mom's laptop budget tracker.
class HouseholdBill {
  const HouseholdBill({
    required this.id,
    required this.type,
    required this.title,
    required this.amount,
    required this.dueDay,
    this.isPaid = false,
    this.autoPay = false,
    this.paidOnDay,
  });

  final String id;
  final BillType type;
  final String title;
  final int amount;
  final int dueDay;
  final bool isPaid;
  final bool autoPay;
  final int? paidOnDay;

  HouseholdBill copyWith({
    String? id,
    BillType? type,
    String? title,
    int? amount,
    int? dueDay,
    bool? isPaid,
    bool? autoPay,
    int? paidOnDay,
    bool clearPaidOnDay = false,
  }) {
    return HouseholdBill(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      amount: (amount ?? this.amount).clamp(0, 1000000),
      dueDay: (dueDay ?? this.dueDay).clamp(1, 99999),
      isPaid: isPaid ?? this.isPaid,
      autoPay: autoPay ?? this.autoPay,
      paidOnDay: clearPaidOnDay ? null : (paidOnDay ?? this.paidOnDay),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'title': title,
        'amount': amount,
        'dueDay': dueDay,
        'isPaid': isPaid,
        'autoPay': autoPay,
        'paidOnDay': paidOnDay,
      };

  factory HouseholdBill.fromJson(Map<String, dynamic> json) {
    final type = readEnum(BillType.values, json['type'], BillType.electricity);
    return HouseholdBill(
      id: readString(json, 'id', 'bill_0'),
      type: type,
      title: readString(json, 'title', type.label),
      amount: readInt(json, 'amount', 500).clamp(0, 1000000),
      dueDay: readInt(json, 'dueDay', 3).clamp(1, 99999),
      isPaid: readBool(json, 'isPaid'),
      autoPay: readBool(json, 'autoPay'),
      paidOnDay: readNullableInt(json, 'paidOnDay'),
    );
  }
}

/// Ledger entry shown in the household budget history.
class TransactionEntry {
  const TransactionEntry({
    required this.id,
    required this.day,
    required this.minuteOfDay,
    required this.title,
    required this.category,
    required this.amount,
    required this.isIncome,
  });

  final String id;
  final int day;
  final int minuteOfDay;
  final String title;
  final String category;
  final int amount;
  final bool isIncome;

  TransactionEntry copyWith({
    String? id,
    int? day,
    int? minuteOfDay,
    String? title,
    String? category,
    int? amount,
    bool? isIncome,
  }) {
    return TransactionEntry(
      id: id ?? this.id,
      day: day ?? this.day,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      title: title ?? this.title,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      isIncome: isIncome ?? this.isIncome,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'day': day,
        'minuteOfDay': minuteOfDay,
        'title': title,
        'category': category,
        'amount': amount,
        'isIncome': isIncome,
      };

  factory TransactionEntry.fromJson(Map<String, dynamic> json) {
    return TransactionEntry(
      id: readString(json, 'id', 'tx_0'),
      day: readInt(json, 'day', 1).clamp(1, 99999),
      minuteOfDay: readInt(json, 'minuteOfDay', 420).clamp(0, 1439),
      title: readString(json, 'title', 'Entry'),
      category: readString(json, 'category', 'General'),
      amount: readInt(json, 'amount', 0),
      isIncome: readBool(json, 'isIncome'),
    );
  }
}

/// Cozy family savings target displayed in Mom's laptop budget tab.
class SavingsGoal {
  const SavingsGoal({
    required this.title,
    required this.targetAmount,
    this.currentSaved = 0,
  });

  final String title;
  final int targetAmount;
  final int currentSaved;

  double get progress =>
      targetAmount <= 0 ? 0.0 : (currentSaved / targetAmount).clamp(0.0, 1.0);

  SavingsGoal copyWith({
    String? title,
    int? targetAmount,
    int? currentSaved,
  }) {
    return SavingsGoal(
      title: title ?? this.title,
      targetAmount: (targetAmount ?? this.targetAmount).clamp(100, 1000000),
      currentSaved: (currentSaved ?? this.currentSaved).clamp(0, 1000000),
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'targetAmount': targetAmount,
        'currentSaved': currentSaved,
      };

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    return SavingsGoal(
      title: readString(json, 'title', 'Cozy Laptop Fund'),
      targetAmount: readInt(json, 'targetAmount', 3200).clamp(100, 1000000),
      currentSaved: readInt(json, 'currentSaved', 0).clamp(0, 1000000),
    );
  }
}

/// Complete household finance, grocery planner, and bills state.
class FinanceState {
  const FinanceState({
    this.cash = 2200,
    this.totalEarned = 2200,
    this.totalSpent = 0,
    this.paydayIntervalDays = 3,
    this.nextPaydayDay = 3,
    this.baseAllowance = 3500,
    this.onTimeBillStreak = 0,
    this.bills = const [],
    this.transactions = const [],
    this.groceryList = const {},
    this.pinnedRecipeIds = const [],
    this.savingsGoal = const SavingsGoal(
      title: 'Cozy Laptop Fund',
      targetAmount: 3200,
      currentSaved: 600,
    ),
  });

  static const int maxOnTimeBillStreak = 5;

  final int cash;
  final int totalEarned;
  final int totalSpent;
  final int paydayIntervalDays;
  final int nextPaydayDay;
  final int baseAllowance;
  final int onTimeBillStreak;
  final List<HouseholdBill> bills;
  final List<TransactionEntry> transactions;
  final Map<String, int> groceryList;
  final List<String> pinnedRecipeIds;
  final SavingsGoal savingsGoal;

  FinanceState copyWith({
    int? cash,
    int? totalEarned,
    int? totalSpent,
    int? paydayIntervalDays,
    int? nextPaydayDay,
    int? baseAllowance,
    int? onTimeBillStreak,
    List<HouseholdBill>? bills,
    List<TransactionEntry>? transactions,
    Map<String, int>? groceryList,
    List<String>? pinnedRecipeIds,
    SavingsGoal? savingsGoal,
  }) {
    return FinanceState(
      cash: (cash ?? this.cash).clamp(0, 10000000),
      totalEarned: totalEarned ?? this.totalEarned,
      totalSpent: totalSpent ?? this.totalSpent,
      paydayIntervalDays: (paydayIntervalDays ?? this.paydayIntervalDays).clamp(
        1,
        30,
      ),
      nextPaydayDay: (nextPaydayDay ?? this.nextPaydayDay).clamp(1, 99999),
      baseAllowance: (baseAllowance ?? this.baseAllowance).clamp(0, 1000000),
      onTimeBillStreak: (onTimeBillStreak ?? this.onTimeBillStreak).clamp(
        0,
        maxOnTimeBillStreak,
      ),
      bills: bills ?? this.bills,
      transactions: transactions ?? this.transactions,
      groceryList: groceryList ?? this.groceryList,
      pinnedRecipeIds: pinnedRecipeIds ?? this.pinnedRecipeIds,
      savingsGoal: savingsGoal ?? this.savingsGoal,
    );
  }

  Map<String, dynamic> toJson() => {
        'cash': cash,
        'totalEarned': totalEarned,
        'totalSpent': totalSpent,
        'paydayIntervalDays': paydayIntervalDays,
        'nextPaydayDay': nextPaydayDay,
        'baseAllowance': baseAllowance,
        'onTimeBillStreak': onTimeBillStreak,
        'bills': bills.map((b) => b.toJson()).toList(),
        'transactions': transactions.map((t) => t.toJson()).toList(),
        'groceryList': groceryList,
        'pinnedRecipeIds': pinnedRecipeIds,
        'savingsGoal': savingsGoal.toJson(),
      };

  factory FinanceState.fromJson(Map<String, dynamic> json) {
    final savingsMap = readMap(json, 'savingsGoal');
    return FinanceState(
      cash: readInt(json, 'cash', 2200).clamp(0, 10000000),
      totalEarned: readInt(json, 'totalEarned', 2200),
      totalSpent: readInt(json, 'totalSpent', 0),
      paydayIntervalDays: readInt(json, 'paydayIntervalDays', 3).clamp(1, 30),
      nextPaydayDay: readInt(json, 'nextPaydayDay', 3).clamp(1, 99999),
      baseAllowance: readInt(json, 'baseAllowance', 3500).clamp(0, 1000000),
      onTimeBillStreak:
          readInt(json, 'onTimeBillStreak', 0).clamp(0, maxOnTimeBillStreak),
      bills: readObjectList(json, 'bills')
          .map(HouseholdBill.fromJson)
          .toList(),
      transactions: readObjectList(json, 'transactions')
          .map(TransactionEntry.fromJson)
          .toList(),
      groceryList: readStringIntMap(json, 'groceryList'),
      pinnedRecipeIds: readStringList(json, 'pinnedRecipeIds'),
      savingsGoal: savingsMap == null
          ? const SavingsGoal(
              title: 'Cozy Laptop Fund',
              targetAmount: 3200,
              currentSaved: 600,
            )
          : SavingsGoal.fromJson(savingsMap),
    );
  }
}
