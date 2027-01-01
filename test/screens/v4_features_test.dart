import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/screens/decor_shop_sheet.dart';
import 'package:tahanan_cozy_mom/screens/fridge_restock_screen.dart';
import 'package:tahanan_cozy_mom/screens/grocery_screen.dart';
import 'package:tahanan_cozy_mom/screens/home_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

class _InMemoryStore implements SaveKeyValueStore {
  final Map<String, String> _data = {};

  @override
  String? getString(String key) => _data[key];

  @override
  Future<bool> setString(String key, String value) async {
    _data[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _data.remove(key);
    return true;
  }
}

GameController _createController() {
  return GameController(repository: SaveRepository(store: _InMemoryStore()));
}

Widget _wrap(Widget child) {
  return MaterialApp(home: child);
}

void _expectNoError(WidgetTester tester) {
  final ex = tester.takeException();
  if (ex != null) {
    final details = ex is FlutterError ? ex.toStringDeep() : ex.toString();
    fail('Unexpected exception:\n$details');
  }
}

void main() {
  testWidgets(
      'DecorShopSheet has 5 tabs and Inventory Place in Room triggers onPlaceAndArrange',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    // Store one starter placed item so Inventory has an unplaced owned item.
    final starterPlaced = controller.state.placedFurniture.first;
    expect(controller.storeFurniture(starterPlaced.instanceId), isTrue);
    expect(controller.unplacedOwnedFurnitureIds, contains(starterPlaced.itemId));

    String? placedInstanceId;
    RoomId? placedRoom;

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: DecorShopSheet(
            controller: controller,
            audio: audio,
            onPlaceAndArrange: (instanceId, room) {
              placedInstanceId = instanceId;
              placedRoom = room;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Furniture'), findsOneWidget);
    expect(find.text('Appliances'), findsOneWidget);
    expect(find.text('Walls'), findsOneWidget);
    expect(find.text('House Tier'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.byType(ItemArtwork), findsWidgets);

    await tester.ensureVisible(find.text('Inventory'));
    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();

    expect(find.text('All Owned'), findsOneWidget);
    expect(find.text('Unplaced Only'), findsOneWidget);
    expect(find.textContaining('placed in home'), findsOneWidget);
    expect(find.textContaining('in storage'), findsOneWidget);

    await tester.tap(find.text('Unplaced Only'));
    await tester.pumpAndSettle();
    expect(find.text('Place in Room'), findsOneWidget);

    await tester.tap(find.text('Place in Room'));
    await tester.pumpAndSettle();

    expect(placedInstanceId, isNotNull);
    expect(placedRoom, isNotNull);
    expect(
      controller.placedCountForItem(starterPlaced.itemId),
      greaterThanOrEqualTo(1),
    );
    _expectNoError(tester);
  });

  testWidgets(
      'FridgeRestockScreen places Eggs freely in Freezer and Auto-Sort empties bayong',
      (tester) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    final initialScore = controller.state.storage.neatnessScore;
    expect(controller.state.storage.unpackedBag['eggs'], greaterThanOrEqualTo(1));

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: FridgeRestockScreen(
            controller: controller,
            audio: audio,
            onVisitPalengke: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('Fridge & Pantry Restock'), findsOneWidget);
    expect(find.textContaining('Freezer'), findsOneWidget);
    expect(find.textContaining('Fridge'), findsWidgets);
    expect(find.textContaining('Pantry'), findsWidgets);
    expect(find.textContaining('Unpacked Bayong'), findsOneWidget);
    expect(find.byType(ItemArtwork), findsWidgets);
    _expectNoError(tester);

    // Select Farm Eggs from Unpacked Bayong
    await tester.tap(find.text('Farm Eggs').last);
    await tester.pump(const Duration(milliseconds: 100));

    // Switch to Freezer zone & place Eggs freely into Meat Tub
    await tester.tap(find.text('❄️ Freezer'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Meat Tub'), findsOneWidget);
    expect(find.text('Place here'), findsWidgets);
    await tester.tap(find.text('Meat Tub'));
    await tester.pump(const Duration(milliseconds: 150));

    final meatTub = controller.state.storage.containerById('freezer_meat_tub');
    expect(meatTub?.storedItems['eggs'], 1);
    _expectNoError(tester);

    // Switch to Pantry to verify zero overflow there too
    await tester.tap(find.text('🧺 Pantry'));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('Rice & Oats Jars'), findsOneWidget);
    _expectNoError(tester);

    // Tap Auto-Sort to clear remaining unpacked bayong items and raise neatness score
    await tester.tap(find.text('Auto-Sort ✨'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.state.storage.unpackedCount, 0);
    expect(
      controller.state.storage.neatnessScore,
      greaterThan(initialScore),
    );
    expect(find.text('Go to Palengke'), findsOneWidget);
    _expectNoError(tester);
  });

  testWidgets(
      'HomeScreen desktop 1280x800 opens FridgeRestockScreen in right docked panel without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    await tester.pumpWidget(
      _wrap(
        HomeScreen(
          controller: controller,
          audio: audio,
          enableTravelDelay: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Restock Ref 🧊'), findsOneWidget);
    await tester.ensureVisible(find.text('Restock Ref 🧊'));
    await tester.tap(find.text('Restock Ref 🧊'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(FridgeRestockScreen), findsOneWidget);
    expect(find.text('Fridge & Pantry'), findsOneWidget);
    expect(find.text('Fridge & Pantry Restock'), findsNothing);
    expect(controller.state.activeRoom, RoomId.kitchen);
    expect(find.text('🧊 Ref'), findsOneWidget);
    _expectNoError(tester);
  });

  testWidgets(
      'HomeScreen mobile 412x915 renders Kitchen Ref pill and opens FridgeRestockScreen sheet without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    await tester.pumpWidget(
      _wrap(
        HomeScreen(
          controller: controller,
          audio: audio,
          enableTravelDelay: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    _expectNoError(tester);

    // Switch to Kitchen room to verify floating "🧊 Ref" pill
    await tester.tap(find.text('Kitchen'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('🧊 Ref'), findsOneWidget);
    _expectNoError(tester);

    await tester.tap(find.text('🧊 Ref'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(FridgeRestockScreen), findsOneWidget);
    _expectNoError(tester);
  });

  testWidgets('GroceryScreen renders ItemArtwork and Restock Ref action on checkout',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    var openedRef = false;
    await tester.pumpWidget(
      _wrap(
        GroceryScreen(
          controller: controller,
          audio: audio,
          onOpenFridgeRestock: () => openedRef = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.byType(ItemArtwork), findsWidgets);
    await tester.tap(find.byTooltip('Add Malunggay Leaves'));
    await tester.pump();
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();

    expect(find.text('Restock Ref'), findsOneWidget);
    await tester.tap(find.text('Restock Ref'));
    await tester.pump();
    expect(openedRef, isTrue);
    _expectNoError(tester);
  });
}
