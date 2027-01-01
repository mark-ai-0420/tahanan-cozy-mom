import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/screens/chore_minigames.dart';
import 'package:tahanan_cozy_mom/screens/cooking_screen.dart';
import 'package:tahanan_cozy_mom/screens/decor_shop_sheet.dart';
import 'package:tahanan_cozy_mom/screens/grocery_screen.dart';
import 'package:tahanan_cozy_mom/screens/home_screen.dart';
import 'package:tahanan_cozy_mom/screens/outing_world_screen.dart';
import 'package:tahanan_cozy_mom/screens/travel_loading_screen.dart';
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
  return MaterialApp(
    home: child,
  );
}

void _expectNoError(WidgetTester tester) {
  final ex = tester.takeException();
  if (ex != null) {
    final details = ex is FlutterError ? ex.toStringDeep() : ex.toString();
    fail('Unexpected exception:\n$details');
  }
}

void main() {
  const sizes = [
    Size(360, 780),
    Size(412, 915),
  ];

  for (final size in sizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('HomeScreen renders cleanly at $label with live preview & call',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      await tester.pumpWidget(
        _wrap(HomeScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Cook'), findsOneWidget);
      expect(find.text('Chores'), findsOneWidget);
      expect(find.text('Decor'), findsOneWidget);
      expect(find.text('Grocery'), findsOneWidget);
      expect(find.text('Notes'), findsOneWidget);
      expect(find.text('Phone'), findsOneWidget);
      _expectNoError(tester);

      // Trigger incoming call banner and live preview confirm bar
      controller.triggerIncomingCallNow();
      controller.setPreviewFurniture(FurnitureCatalog.all.first);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.textContaining('Preview tile ('), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      _expectNoError(tester);

      // Cancel preview
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.previewFurniture, isNull);
      _expectNoError(tester);
    });

    testWidgets('DecorShopSheet renders & triggers Live Preview at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      var previewTriggered = false;
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: DecorShopSheet(
              controller: controller,
              audio: audio,
              onPreviewStarted: () => previewTriggered = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Decor & Upgrades'), findsOneWidget);
      expect(find.text('Arrange Room'), findsOneWidget);

      await tester.tap(find.text('Preview').first);
      await tester.pump(const Duration(milliseconds: 100));

      expect(previewTriggered, isTrue);
      expect(controller.previewFurniture, isNotNull);

      // Switch through remaining tabs to ensure zero overflow
      await tester.tap(find.text('Appliances'));
      await tester.pumpAndSettle();
      expect(find.text('Pastel Rice Cooker'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Cozy Mom Laptop'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Cozy Mom Laptop'), findsOneWidget);

      await tester.tap(find.text('Walls'));
      await tester.pumpAndSettle();
      expect(find.text('Capiz Butter Stripes'), findsOneWidget);

      await tester.tap(find.text('House Tier'));
      await tester.pumpAndSettle();
      expect(find.text('Bahay Maliit'), findsOneWidget);
      _expectNoError(tester);
    });

    testWidgets('CookingScreen completes 3-step cozy flow at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      await tester.pumpWidget(
        _wrap(CookingScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Warm Champorado'), findsOneWidget);
      await tester.tap(find.text('Cook!').first);
      await tester.pump(const Duration(milliseconds: 300));

      // Step 1: Prep — toss every ingredient chip for Warm Champorado
      expect(find.text('Toss each ingredient into the pot!'), findsOneWidget);
      await tester.tap(find.text('1× Jasmine Rice'));
      await tester.pump();
      await tester.tap(find.text('1× Tablea Cocoa'));
      await tester.pump();
      await tester.tap(find.text('1× Fresh Milk / Yogurt'));
      await tester.pump();

      await tester.tap(find.text('Start Simmering'));
      await tester.pump(const Duration(milliseconds: 300));

      // Step 2: Simmer & Stir — tap Stir! 3 times
      expect(find.text('Simmer & Stir Gently'), findsOneWidget);
      await tester.tap(find.text('Stir! (0/3)'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('Stir! (1/3)'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(find.text('Stir! (2/3)'));
      await tester.pump(const Duration(milliseconds: 300));

      // Step 3: Serve
      expect(controller.state.cookedDishes, hasLength(1));
      expect(find.text('Feed Milo'), findsOneWidget);
      expect(find.text("Pack Paolo's Baon"), findsOneWidget);
      expect(find.text('Save in Fridge'), findsOneWidget);

      await tester.tap(find.text('Feed Milo'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(controller.state.toddler.mealsEatenToday, 1);
      _expectNoError(tester);
    });

    testWidgets('ChoresSheet & ToddlerCareSheet complete mini-games at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      // Test ChoresSheet sparkle mini-game
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: ChoresSheet(controller: controller, audio: audio),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start').first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Block'));
      await tester.pump();
      await tester.tap(find.text('Rattle'));
      await tester.pump();
      await tester.tap(find.text('Plushie'));
      await tester.pump();
      await tester.tap(find.text('Book'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.state.choresDoneToday, 1);
      expect(find.text('Back to Chores'), findsOneWidget);
      _expectNoError(tester);

      // Test ToddlerCareSheet + Play Blocks 3-tap game
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: ToddlerCareSheet(controller: controller, audio: audio),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tummy'), findsOneWidget);
      expect(find.text('Nutrition'), findsOneWidget);
      expect(find.text('Freshness'), findsOneWidget);
      expect(find.text('Joy'), findsOneWidget);

      await tester.tap(find.text('Play Blocks'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Stack Block (0/3)'));
      await tester.pump();
      await tester.tap(find.text('Stack Block (1/3)'));
      await tester.pump();
      await tester.tap(find.text('Stack Block (2/3)'));
      await tester.pump(const Duration(milliseconds: 300));

      expect(controller.state.toddler.totalPlayCount, 1);
      _expectNoError(tester);
    });

    testWidgets('GroceryScreen pins missing list & checks out cleanly at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      // Pin recipe requiring broccoli/salmon (missing from starter pantry)
      controller.pinRecipeToGroceryList('salmon_broccoli');
      final initialCash = controller.state.finance.cash;

      await tester.pumpWidget(
        _wrap(GroceryScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Palengke & Market'), findsOneWidget);
      expect(find.text('Add Missing from List'), findsOneWidget);
      await tester.tap(find.text('Add Missing from List'));
      await tester.pump(const Duration(milliseconds: 150));

      await tester.tap(find.text('Checkout'));
      await tester.pump(const Duration(milliseconds: 150));

      expect(controller.state.finance.cash, lessThan(initialCash));
      expect(controller.state.pantry['salmon'], greaterThanOrEqualTo(1));
      _expectNoError(tester);
    });
  }

  testWidgets('ChoresSheet laundry 3-stage mini-game works smoothly',
      (tester) async {
    final repo = SaveRepository(store: _InMemoryStore());
    final controller = GameController(repository: repo);
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    // Seed Lv.3 + ₱15,000 to satisfy v5 Tier 2 expansion requirements (+Laundry chore).
    await repo.save(
      controller.state.copyWith(
        momStats: controller.state.momStats.copyWith(level: 3),
        finance: controller.state.finance.copyWith(cash: 15000),
      ),
    );
    await controller.loadGame();
    expect(controller.upgradeHouseTier(), isTrue);

    final laundryChore = controller.state.chores
        .firstWhere((c) => c.type == ChoreType.laundry && !c.isCompleted);

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: ChoresSheet(
            controller: controller,
            audio: audio,
            initialChore: laundryChore,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // Stage 1: Sort
    await tester.tap(find.text('White Tee'));
    await tester.pump();
    await tester.tap(find.text('Peach Dress'));
    await tester.pump();
    await tester.tap(find.text('Blue Towel'));
    await tester.pump(const Duration(milliseconds: 300));

    // Stage 2: Wash spin (3 taps without washer)
    await tester.tap(find.text('Spin Clean!'));
    await tester.pump();
    await tester.tap(find.text('Spin Clean!'));
    await tester.pump();
    await tester.tap(find.text('Spin Clean!'));
    await tester.pump(const Duration(milliseconds: 300));

    // Stage 3: Fold
    await tester.tap(find.text('Fold #1'));
    await tester.pump();
    await tester.tap(find.text('Fold #2'));
    await tester.pump();
    await tester.tap(find.text('Fold #3'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('${laundryChore.title} Done!'), findsOneWidget);
    _expectNoError(tester);
  });

  for (final size in sizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('TravelLoadingScreen renders & tap-skips cleanly at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var completed = false;
      await tester.pumpWidget(
        _wrap(
          TravelLoadingScreen(
            destination: OutingDestination.palengkeMarket,
            momOutfitColorHex: '#F2C1C8',
            enableAutoTimer: false,
            onComplete: () => completed = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Heading to the Palengke & Market...'), findsOneWidget);
      expect(find.text('Tap anywhere to skip'), findsOneWidget);
      _expectNoError(tester);

      await tester.tap(find.text('Tap anywhere to skip'));
      await tester.pump();
      expect(completed, isTrue);

      await tester.pumpWidget(
        _wrap(
          TravelLoadingScreen(
            destination: OutingDestination.applianceStore,
            momOutfitColorHex: '#F2C1C8',
            returningHome: true,
            enableAutoTimer: false,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Heading back home to Tahanan...'), findsOneWidget);
      _expectNoError(tester);
    });

    testWidgets('OutingWorldScreen Palengke walks stalls & buys basket at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      // Pin recipe so On List badge appears on Fish / Veggies stalls.
      controller.pinRecipeToGroceryList('salmon_broccoli');
      final initialCash = controller.state.finance.cash;

      await tester.pumpWidget(
        _wrap(
          OutingWorldScreen(
            destination: OutingDestination.palengkeMarket,
            controller: controller,
            audio: audio,
            enableTravelDelay: false,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Palengke & Market'), findsOneWidget);
      expect(find.text('Fruits'), findsOneWidget);
      expect(find.text('Veggies'), findsOneWidget);
      expect(find.text('Fish'), findsOneWidget);
      expect(find.text('Meat'), findsOneWidget);
      expect(find.text('Racks'), findsOneWidget);
      _expectNoError(tester);

      // Switch to Fish stall and add Salmon Fillet
      await tester.tap(find.text('Fish'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Salmon Fillet'), findsOneWidget);
      expect(find.text('On List'), findsWidgets);

      // Tap '+' next to Bangus/Salmon (first + icon in stall picker list)
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pump(const Duration(milliseconds: 120));

      // Switch to Meat stall to verify walking & browsing
      await tester.tap(find.text('Meat'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Native Chicken Cut'), findsOneWidget);
      _expectNoError(tester);

      // Buy basket and verify cash decreased
      final buyBtn = find.textContaining('Buy Basket (');
      expect(buyBtn, findsOneWidget);
      await tester.tap(buyBtn);
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.state.finance.cash, lessThan(initialCash));
      _expectNoError(tester);
    });

    testWidgets(
        'OutingWorldScreen Appliance Store browses aisles & previews at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      FurnitureCatalogItem? previewed;
      await tester.pumpWidget(
        _wrap(
          OutingWorldScreen(
            destination: OutingDestination.applianceStore,
            controller: controller,
            audio: audio,
            enableTravelDelay: false,
            onPreviewFurniture: (item) => previewed = item,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Home & Appliances'), findsOneWidget);
      final artworkIds = tester
          .widgetList<ItemArtwork>(find.byType(ItemArtwork))
          .map((w) => w.itemId)
          .toSet();
      expect(artworkIds, containsAll(['rice_cooker', 'blender', 'air_fryer']));
      expect(find.text('Kitchen'), findsOneWidget);
      expect(find.text('Laundry'), findsOneWidget);
      expect(find.text('Tech/Laptop'), findsOneWidget);
      expect(find.text('Decor'), findsOneWidget);

      await tester.ensureVisible(find.text('Decor'));
      await tester.pump();
      await tester.tap(find.text('Decor'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Preview at Home').first, findsOneWidget);
      await tester.tap(find.text('Preview at Home').first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(previewed, isNotNull);
      _expectNoError(tester);
    });

    testWidgets(
        'HomeScreen peekable Notes/Phone sheets & outing navigation at $label',
        (tester) async {
      tester.view.physicalSize = size;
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
      await tester.pump(const Duration(milliseconds: 100));

      // Open peekable Notes/Laptop drawer -> Mom sits at desk & room refits above drawer
      await tester.tap(find.text('Notes'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.momActivity, MomActivity.sittingDeskBudget);
      final peekPad = tester.widget<AnimatedPadding>(
        find.byType(AnimatedPadding).first,
      );
      expect(
        peekPad.padding.resolve(TextDirection.ltr).bottom,
        greaterThan(180),
      );
      _expectNoError(tester);

      // Dismiss bottom sheet -> Mom returns idle
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.pop();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.momActivity, MomActivity.idle);

      // Open peekable Phone drawer -> Mom sits on couch
      await tester.tap(find.text('Phone'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.momActivity, MomActivity.sittingCouchPhone);
      _expectNoError(tester);

      nav.pop();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.momActivity, MomActivity.idle);

      // Tap Grocery dock -> TravelLoadingScreen (instant mode) -> skip -> Palengke
      await tester.tap(find.text('Grocery'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Heading to the Palengke & Market...'), findsOneWidget);
      await tester.tap(find.text('Tap anywhere to skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Palengke & Market'), findsOneWidget);
      expect(find.byTooltip('Add Guimaras Mango'), findsOneWidget);
      _expectNoError(tester);

      // Go Home cleanly -> restores MomActivity.idle
      await tester.tap(find.text('Go Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.momActivity, MomActivity.idle);

      // Check DecorShopSheet Visit Store button
      await tester.tap(find.text('Decor'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Visit Store'), findsOneWidget);
      _expectNoError(tester);
    });
  }

  testWidgets('ChoresSheet waterPlants chore completes & grants rewards',
      (tester) async {
    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    final waterChore = controller.state.chores
        .firstWhere((c) => c.type == ChoreType.waterPlants && !c.isCompleted);

    await tester.pumpWidget(
      _wrap(
        Scaffold(
          body: ChoresSheet(
            controller: controller,
            audio: audio,
            initialChore: waterChore,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Tap every potted plant to water it!'), findsOneWidget);
    await tester.tap(find.text('Malunggay'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Monstera'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Herb Pot'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Kalamansi'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('${waterChore.title} Done!'), findsOneWidget);
    expect(controller.state.choresDoneToday, 1);
    _expectNoError(tester);
  });

  testWidgets('HomeScreen plant watering & lamp toggle controller flows work',
      (tester) async {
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
    await tester.pump(const Duration(milliseconds: 100));

    final lamp = controller.state.placedFurniture.firstWhere(
      (p) => FurnitureCatalog.byId(p.itemId)?.emitsWarmLight == true,
      orElse: () => controller.state.placedFurniture.first,
    );
    final beforeLit = controller.isLampLit(lamp.instanceId);
    controller.toggleLamp(lamp.instanceId);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.isLampLit(lamp.instanceId), !beforeLit);

    final plant = controller.state.placedFurniture.firstWhere(
      (p) => FurnitureCatalog.byId(p.itemId)?.category == FurnitureCategory.plant,
      orElse: () => controller.state.placedFurniture.first,
    );
    controller.waterPlant(plant.instanceId);
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.isPlantWateredToday(plant.instanceId), isTrue);
    _expectNoError(tester);
  });
}
