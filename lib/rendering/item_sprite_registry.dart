import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Singleton cache that asynchronously decodes all 76 illustrated watercolor
/// item sprites (`assets/images/items/<id>.png`) into `dart:ui` images for
/// crisp, zero-jank isometric canvas rendering.
class ItemSpriteRegistry extends ChangeNotifier {
  ItemSpriteRegistry._();

  static final ItemSpriteRegistry instance = ItemSpriteRegistry._();

  /// Exact 76 item sprite IDs covering all plants, appliances, furniture,
  /// TikTok fridge storage containers, and groceries.
  static const List<String> allItemIds = [
    // Plants (4)
    'monstera_pot',
    'malunggay_pot',
    'kalamansi_pot',
    'balcony_herb_garden',
    // Appliances (10)
    'rice_cooker',
    'blender',
    'twin_tub_washer',
    'stick_vacuum',
    'air_fryer',
    'cozy_laptop',
    'dishwasher',
    'smart_fridge',
    'robo_walis',
    'smart_washer_dryer',
    // Furniture (32)
    'rattan_sofa',
    'japandi_sofa',
    'cottage_rattan_chair',
    'cozy_coffee_table',
    'cozy_desk',
    'warm_floor_lamp',
    'table_lamp_peach',
    'woven_rug',
    'bookshelf_oak',
    'fairy_lights_garland',
    'classic_fridge',
    'pastel_stove',
    'prep_counter',
    'dining_table_wood',
    'pendant_glow_lamp',
    'kitchen_spice_frame',
    'queen_linen_bed',
    'nightstand_rattan',
    'bedside_amber_lamp',
    'bamboo_wardrobe',
    'cottage_vanity',
    'floral_bedroom_rug',
    'wash_basin_classic',
    'laundry_hamper_rattan',
    'detergent_shelf_mint',
    'laundry_glow_lamp',
    'toddler_crib_starter',
    'toddler_toy_box',
    'foam_play_mat',
    'nursery_cloud_lamp',
    'patio_coffee_set',
    'duyan_hammock_chair',
    // Containers (6)
    'container_egg_tray',
    'container_crisper_bin',
    'container_freezer_tub',
    'container_milk_caddy',
    'container_glass_jar',
    'container_tupperware',
    // Groceries (24)
    'malunggay',
    'sayote',
    'kangkong',
    'tomato',
    'banana_saba',
    'kalabasa',
    'broccoli',
    'mango',
    'spinach',
    'chicken',
    'eggs',
    'pork',
    'fish',
    'beef',
    'salmon',
    'shrimp',
    'tuna',
    'rice',
    'oats',
    'cocoa',
    'pasta',
    'milk',
    'sampalok_mix',
    'detergent',
  ];

  final Map<String, ui.Image> _images = {};
  Future<void>? _preloadFuture;

  /// Number of successfully decoded sprites currently cached in memory.
  int get loadedCount => _images.length;

  /// Returns the decoded [ui.Image] for [itemId], or `null` if not yet loaded
  /// (or unavailable in headless tests).
  ui.Image? get(String itemId) => _images[itemId];

  /// Idempotently preloads all 76 sprites in the background without throwing.
  Future<void> ensurePreloaded() => _preloadFuture ??= _loadAll();

  Future<void> _loadAll() async {
    const batchSize = 10;

    for (var i = 0; i < allItemIds.length; i += batchSize) {
      final end = (i + batchSize < allItemIds.length)
          ? i + batchSize
          : allItemIds.length;
      final batch = allItemIds.sublist(i, end);
      final loaded = await Future.wait(batch.map(_loadOne));
      if (loaded.any((ok) => ok)) {
        notifyListeners();
      }
    }
  }

  Future<bool> _loadOne(String id) async {
    if (_images.containsKey(id)) return false;
    ui.Codec? codec;
    try {
      final data = await rootBundle.load('assets/images/items/$id.png');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      _images[id] = frame.image;
      return true;
    } catch (_) {
      // Silently fall back to vector painters in headless tests or if missing.
      return false;
    } finally {
      codec?.dispose();
    }
  }
}
