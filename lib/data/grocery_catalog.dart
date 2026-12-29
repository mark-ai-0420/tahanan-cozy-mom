import 'package:tahanan_cozy_mom/models/finance_models.dart';

/// Static catalog of 24 Filipino household groceries with realistic PH peso prices.
abstract final class GroceryCatalog {
  static const List<GroceryItem> all = [
    // Fresh Produce (9 items)
    GroceryItem(
      id: 'malunggay',
      name: 'Malunggay Leaves',
      category: GroceryCategory.produce,
      unitLabel: 'bundle',
      basePrice: 25,
      emoji: '🌿',
      colorHex: '#7FB77E',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'sayote',
      name: 'Fresh Sayote',
      category: GroceryCategory.produce,
      unitLabel: '2 pcs',
      basePrice: 35,
      emoji: '🍐',
      colorHex: '#A7D18C',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'kangkong',
      name: 'Kangkong Bunch',
      category: GroceryCategory.produce,
      unitLabel: 'bundle',
      basePrice: 30,
      emoji: '🥬',
      colorHex: '#6EAD7B',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'tomato',
      name: 'Ripe Tomatoes',
      category: GroceryCategory.produce,
      unitLabel: '1/4 kg',
      basePrice: 40,
      emoji: '🍅',
      colorHex: '#E98A7A',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'banana_saba',
      name: 'Saba Bananas',
      category: GroceryCategory.produce,
      unitLabel: 'bunch',
      basePrice: 45,
      emoji: '🍌',
      colorHex: '#F3D27A',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'kalabasa',
      name: 'Sweet Kalabasa',
      category: GroceryCategory.produce,
      unitLabel: 'wedge',
      basePrice: 50,
      emoji: '🎃',
      colorHex: '#F0AE68',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'broccoli',
      name: 'Crisp Broccoli',
      category: GroceryCategory.produce,
      unitLabel: 'head',
      basePrice: 85,
      emoji: '🥦',
      colorHex: '#76B082',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'mango',
      name: 'Guimaras Mango',
      category: GroceryCategory.produce,
      unitLabel: '2 pcs',
      basePrice: 95,
      emoji: '🥭',
      colorHex: '#F6C667',
      isProduceFresh: true,
    ),
    GroceryItem(
      id: 'spinach',
      name: 'Baby Spinach',
      category: GroceryCategory.produce,
      unitLabel: 'pack',
      basePrice: 65,
      emoji: '🌱',
      colorHex: '#6CA97B',
      isProduceFresh: true,
    ),

    // Protein & Seafood (8 items)
    GroceryItem(
      id: 'chicken',
      name: 'Native Chicken Cut',
      category: GroceryCategory.protein,
      unitLabel: '1/2 kg',
      basePrice: 130,
      emoji: '🍗',
      colorHex: '#EBC2A0',
    ),
    GroceryItem(
      id: 'eggs',
      name: 'Farm Eggs',
      category: GroceryCategory.protein,
      unitLabel: '6 pcs',
      basePrice: 55,
      emoji: '🥚',
      colorHex: '#F6EAD5',
    ),
    GroceryItem(
      id: 'pork',
      name: 'Pork Kasim',
      category: GroceryCategory.protein,
      unitLabel: '1/2 kg',
      basePrice: 175,
      emoji: '🥩',
      colorHex: '#E6A8A8',
    ),
    GroceryItem(
      id: 'fish',
      name: 'Bangus / Tilapia',
      category: GroceryCategory.protein,
      unitLabel: '2 pcs',
      basePrice: 120,
      emoji: '🐟',
      colorHex: '#B6CDD9',
    ),
    GroceryItem(
      id: 'beef',
      name: 'Beef Brisket',
      category: GroceryCategory.protein,
      unitLabel: '1/2 kg',
      basePrice: 225,
      emoji: '🍖',
      colorHex: '#D89B9B',
    ),
    GroceryItem(
      id: 'salmon',
      name: 'Salmon Fillet',
      category: GroceryCategory.protein,
      unitLabel: 'pack',
      basePrice: 240,
      emoji: '🐠',
      colorHex: '#F2A994',
    ),
    GroceryItem(
      id: 'shrimp',
      name: 'Fresh Suahe Shrimp',
      category: GroceryCategory.protein,
      unitLabel: '1/4 kg',
      basePrice: 185,
      emoji: '🦐',
      colorHex: '#F0AE99',
    ),
    GroceryItem(
      id: 'tuna',
      name: 'Tuna in Water',
      category: GroceryCategory.protein,
      unitLabel: 'can',
      basePrice: 58,
      emoji: '🥫',
      colorHex: '#B8C9D8',
    ),

    // Pantry Staples (6 items)
    GroceryItem(
      id: 'rice',
      name: 'Jasmine Rice',
      category: GroceryCategory.pantry,
      unitLabel: '1 kg',
      basePrice: 62,
      emoji: '🍚',
      colorHex: '#F6F1E6',
    ),
    GroceryItem(
      id: 'oats',
      name: 'Rolled Oats',
      category: GroceryCategory.pantry,
      unitLabel: 'pack',
      basePrice: 75,
      emoji: '🥣',
      colorHex: '#E8D8BE',
    ),
    GroceryItem(
      id: 'cocoa',
      name: 'Tablea Cocoa',
      category: GroceryCategory.pantry,
      unitLabel: 'pack',
      basePrice: 68,
      emoji: '🍫',
      colorHex: '#B68E7A',
    ),
    GroceryItem(
      id: 'pasta',
      name: 'Penne / Bihon Noodles',
      category: GroceryCategory.pantry,
      unitLabel: 'pack',
      basePrice: 52,
      emoji: '🍝',
      colorHex: '#F0D7A7',
    ),
    GroceryItem(
      id: 'milk',
      name: 'Fresh Milk / Yogurt',
      category: GroceryCategory.pantry,
      unitLabel: 'carton',
      basePrice: 92,
      emoji: '🥛',
      colorHex: '#F5F2EC',
    ),
    GroceryItem(
      id: 'sampalok_mix',
      name: 'Sampalok Soup Mix',
      category: GroceryCategory.pantry,
      unitLabel: 'sachet',
      basePrice: 28,
      emoji: '🍋',
      colorHex: '#D8CA8F',
    ),

    // Household (1 item)
    GroceryItem(
      id: 'detergent',
      name: 'Baby-Safe Detergent',
      category: GroceryCategory.household,
      unitLabel: 'pouch',
      basePrice: 110,
      emoji: '🫧',
      colorHex: '#A7D3E8',
    ),
  ];

  static final Map<String, GroceryItem> _byId = {
    for (final item in all) item.id: item,
  };

  static GroceryItem? byId(String id) => _byId[id];

  static List<GroceryItem> byCategory(GroceryCategory category) =>
      all.where((i) => i.category == category).toList();

  /// Effective price accounting for daily palengke deals (25% off).
  static int effectivePrice(String itemId, List<String> dailyDealItemIds) {
    final item = _byId[itemId];
    if (item == null) return 0;
    if (dailyDealItemIds.contains(itemId)) {
      return (item.basePrice * 0.75).round().clamp(1, item.basePrice);
    }
    return item.basePrice;
  }

  /// Picks 3 rotating daily deal item IDs deterministically per [day].
  static List<String> dailyDealsForDay(int day) {
    final pool = all.where((i) => i.category != GroceryCategory.household).toList();
    final start = ((day - 1) * 3) % pool.length;
    return [
      pool[start % pool.length].id,
      pool[(start + 5) % pool.length].id,
      pool[(start + 11) % pool.length].id,
    ];
  }
}
