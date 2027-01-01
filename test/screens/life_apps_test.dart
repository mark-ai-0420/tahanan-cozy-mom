import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/screens/day_summary_dialog.dart';
import 'package:tahanan_cozy_mom/screens/laptop_screen.dart';
import 'package:tahanan_cozy_mom/screens/phone_screen.dart';
import 'package:tahanan_cozy_mom/screens/settings_dialog.dart';
import 'package:tahanan_cozy_mom/screens/title_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';

class _InMemoryStore implements SaveKeyValueStore {
  final Map<String, String> _data = {};

  @override
  String? getString(String key) => _data[key];

  @override
  Future<bool> remove(String key) async {
    _data.remove(key);
    return true;
  }

  @override
  Future<bool> setString(String key, String value) async {
    _data[key] = value;
    return true;
  }
}

Future<GameController> _makeLoadedController({
  bool completedOnboarding = true,
  bool buyLaptop = false,
}) async {
  final repo = SaveRepository(store: _InMemoryStore());
  final controller = GameController(repository: repo);
  await controller.loadGame();
  if (completedOnboarding) {
    await controller.startNewFamily(
      momName: 'Maya',
      toddlerName: 'Milo',
      husbandName: 'Paolo',
      outfitColorHex: '#E8A5A5',
    );
  }
  if (buyLaptop) {
    final seeded = controller.state.copyWith(
      momStats: controller.state.momStats.copyWith(level: 2),
      finance: controller.state.finance.copyWith(cash: 6000),
    );
    await repo.save(seeded);
    await controller.loadGame();
    final bought = controller.buyAppliance('cozy_laptop');
    assert(bought, 'Expected cozy_laptop purchase to succeed in test helper');
  }
  return controller;
}

Widget _wrapTestApp(Widget child) {
  return MaterialApp(
    theme: ThemeData(useMaterial3: true),
    home: child,
  );
}

void main() {
  const sizes = <Size>[Size(360, 780), Size(412, 915)];

  for (final size in sizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('TitleScreen renders cleanly at $label & starts new family',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController(completedOnboarding: false);
      var entered = false;

      await tester.pumpWidget(
        _wrapTestApp(
          TitleScreen(
            controller: controller,
            audio: audio,
            onEnterHome: () => entered = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Tahanan'), findsOneWidget);
      expect(find.text('Continue Family'), findsNothing);
      expect(find.text('Meet Your Cozy Family'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Move Into Tahanan'));
      await tester.tap(find.text('Move Into Tahanan'));
      await tester.pumpAndSettle();

      expect(entered, isTrue);
      expect(controller.state.hasCompletedOnboarding, isTrue);
      expect(tester.takeException(), isNull);

      // Verify Continue Family appears when a save exists.
      await tester.pumpWidget(
        _wrapTestApp(
          TitleScreen(
            controller: controller,
            audio: audio,
            onEnterHome: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Continue Family'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LaptopScreen Paper Notebook works at $label', (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController(buyLaptop: false);
      var openedShop = false;

      await tester.pumpWidget(
        _wrapTestApp(
          LaptopScreen(
            controller: controller,
            audio: audio,
            onOpenAppliancesShop: () => openedShop = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Paper Budget Notebook'), findsOneWidget);
      expect(
        find.text('Upgrade to Cozy Laptop (₱3,200 • Lv 2)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      final beforeCash = controller.state.finance.cash;
      final payButtons = find.text('Pay');
      await tester.ensureVisible(payButtons.first);
      await tester.tap(payButtons.first);
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.state.finance.cash, lessThan(beforeCash));
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Visit Appliances Shop'));
      await tester.tap(find.text('Visit Appliances Shop'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(openedShop, isTrue);
    });

    testWidgets('LaptopScreen TahananOS all 4 tabs work at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController(buyLaptop: true);
      var openedGrocery = false;

      await tester.pumpWidget(
        _wrapTestApp(
          LaptopScreen(
            controller: controller,
            audio: audio,
            onOpenGrocery: () => openedGrocery = true,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('TahananOS'), findsOneWidget);
      expect(find.textContaining('On-Time Streak'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Toggle auto-pay switch on first bill
      final switchFinder = find.byType(Switch).first;
      await tester.tap(switchFinder);
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.state.finance.bills.first.autoPay, isTrue);
      expect(tester.takeException(), isNull);

      // Switch to Budget tab
      await tester.tap(find.text('Budget'));
      await tester.pumpAndSettle();
      expect(find.text('Spending Breakdown'), findsOneWidget);
      expect(find.text('Recent Ledger'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Switch to Grocery tab & pin recipe
      await tester.tap(find.text('Grocery'));
      await tester.pumpAndSettle();
      expect(find.text('Pin Recipes for Meal Planning'), findsOneWidget);
      final sinigangFinder = find.text('Sinigang na Baboy');
      await tester.scrollUntilVisible(
        sinigangFinder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(sinigangFinder);
      await tester.tap(sinigangFinder);
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        controller.state.finance.pinnedRecipeIds,
        contains('sinigang'),
      );
      final shopFinder = find.text('Shop at Palengke');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 1000));
      await tester.pumpAndSettle();
      await tester.ensureVisible(shopFinder);
      await tester.pumpAndSettle();
      await tester.tap(shopFinder);
      expect(openedGrocery, isTrue);
      expect(tester.takeException(), isNull);

      // Switch to Goals tab
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      expect(find.text('Home Upgrade Roadmap'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Appliances Wishlist'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Appliances Wishlist'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('PhoneScreen calls, messages, dates & album work at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController();
      controller.triggerIncomingCallNow();

      await tester.pumpWidget(
        _wrapTestApp(PhoneScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      // Incoming call card visible & answerable
      expect(find.textContaining('Incoming Call'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final firstOption = controller.state.phone.activeIncomingCall!.options.first.label;
      await tester.ensureVisible(find.text(firstOption));
      await tester.tap(find.text(firstOption));
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller.hasIncomingCall, isFalse);

      // Outgoing call action
      final callButtons = find.text('Call');
      await tester.ensureVisible(callButtons.first);
      await tester.tap(callButtons.first);
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.state.phone.calledHusbandToday, isTrue);
      expect(tester.takeException(), isNull);

      // Messages tab marks read & replies
      await tester.tap(find.text('Messages'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(controller.unreadMessagesCount, 0);
      final lolaChoice = controller.state.phone.messages.first.choices.first.label;
      await tester.ensureVisible(find.text(lolaChoice));
      await tester.tap(find.text(lolaChoice));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        controller.state.phone.messages.first.selectedChoiceIndex,
        0,
      );
      expect(tester.takeException(), isNull);

      // Dates tab: plan & celebrate date + cutscene dismissal
      await tester.tap(find.text('Dates'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Plan a Date or Anniversary'), findsOneWidget);
      final planBalconyFinder = find.text('Plan Balcony Coffee');
      await tester.scrollUntilVisible(
        planBalconyFinder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(planBalconyFinder);
      await tester.tap(planBalconyFinder);
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.state.phone.plannedDates, hasLength(1));

      final celebrateFinder = find.text('Celebrate');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(celebrateFinder);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(celebrateFinder);
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.activeDateCutscene, isNotNull);
      expect(tester.takeException(), isNull);

      // Step through cutscene lines until Save to Album
      for (var i = 0; i < 4 && controller.activeDateCutscene != null; i++) {
        final saveBtn = find.text('Save to Album');
        if (saveBtn.evaluate().isNotEmpty) {
          await tester.tap(saveBtn);
        } else {
          await tester.tap(find.text('Next'));
        }
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(controller.activeDateCutscene, isNull);
      expect(tester.takeException(), isNull);

      // Should land on Album tab showing Polaroids
      expect(controller.state.phone.memories.length, greaterThanOrEqualTo(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('DaySummaryDialog renders & dismisses cleanly at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController();
      controller.cookRecipe('malunggay_omelette', MealQuality.delicious);
      controller.endDayEarly();

      await tester.pumpWidget(
        _wrapTestApp(
          Scaffold(
            body: Center(
              child: DaySummaryDialog(controller: controller, audio: audio),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Day 1 Journal'), findsOneWidget);
      expect(find.text('Nutrition Stars'), findsOneWidget);
      expect(controller.state.showDaySummary, isTrue);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Goodnight & Start Next Day'));
      await tester.tap(find.text('Goodnight & Start Next Day'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.state.showDaySummary, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsDialog toggles, warmth, save & reset at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController();
      var resetCalled = false;

      await tester.pumpWidget(
        _wrapTestApp(
          Scaffold(
            body: Center(
              child: SettingsDialog(
                controller: controller,
                audio: audio,
                onResetToTitle: () => resetCalled = true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Cozy Settings'), findsOneWidget);
      expect(find.text('Night Lighting Warmth'), findsOneWidget);
      expect(find.text('Golden lamp glow at night'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Toggle BGM
      await tester.tap(find.byType(Switch).first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.state.settings.bgmEnabled, isFalse);

      // Adjust Night Lighting Warmth slider
      final sliders = find.byType(Slider);
      await tester.drag(sliders.last, const Offset(-80, 0));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.state.settings.nightWarmth, lessThan(0.85));

      // Save Now
      await tester.ensureVisible(find.text('Save Now'));
      await tester.tap(find.text('Save Now'));
      await tester.pump(const Duration(milliseconds: 150));

      // Expand How to Play
      await tester.ensureVisible(find.text('How to Play'));
      await tester.tap(find.text('How to Play'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.textContaining('Cook nourishing'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Reset Family confirmation flow
      await tester.ensureVisible(find.text('Reset Family'));
      await tester.tap(find.text('Reset Family'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Yes, Reset'), findsOneWidget);

      await tester.ensureVisible(find.text('Yes, Reset'));
      await tester.tap(find.text('Yes, Reset'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(resetCalled, isTrue);
      expect(controller.hasSavedGame, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  const compactSizes = <Size>[Size(360, 480), Size(412, 560)];

  for (final size in compactSizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('LaptopScreen Paper Notebook fits peekable drawer at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController(buyLaptop: false);
      controller.pinRecipeToGroceryList('sinigang');

      await tester.pumpWidget(
        _wrapTestApp(LaptopScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey('laptop_drag_handle')), findsOneWidget);
      expect(find.text('Paper Budget Notebook'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final scrollable = find.byType(Scrollable).first;
      await tester.drag(scrollable, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Quick Grocery Notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('LaptopScreen TahananOS all 4 tabs fit peekable drawer at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController(buyLaptop: true);
      controller.pinRecipeToGroceryList('sinigang');

      await tester.pumpWidget(
        _wrapTestApp(LaptopScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey('laptop_drag_handle')), findsOneWidget);
      expect(find.text('TahananOS'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Bills tab scroll
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Budget tab scroll
      await tester.tap(find.text('Budget'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Spending Breakdown'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Spending Breakdown'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Grocery tab scroll
      await tester.tap(find.text('Grocery'));
      await tester.pumpAndSettle();
      expect(find.text('Pin Recipes for Meal Planning'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Goals tab scroll
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      expect(find.text('Home Upgrade Roadmap'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'PhoneScreen all 4 tabs & 5:00 PM copy fit peekable drawer at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController();
      // Set clock inside Paolo's 8:00 AM–5:00 PM work shift so work-status text shows.
      controller.debugSetMinuteOfDay(540);
      controller.callHusbandAction('ask_grocery', requestedItemId: 'malunggay');
      controller.triggerIncomingCallNow();

      await tester.pumpWidget(
        _wrapTestApp(PhoneScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey('phone_drag_handle')), findsOneWidget);
      expect(find.textContaining('6:30 PM'), findsNothing);
      expect(find.text('At work • home at 5:00 PM'), findsOneWidget);
      expect(find.textContaining('Bringing at 5:00 PM'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Scroll to Pabili dropdown and verify comfortable gap above it.
      final dropdownFinder = find.byType(DropdownButtonFormField<String>);
      await tester.scrollUntilVisible(
        dropdownFinder,
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(dropdownFinder);
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.text('Pick grocery item for 5:00 PM'), findsOneWidget);
      final subtitleFinder = find.text('Husband brings an item at 5:00 PM');
      expect(subtitleFinder, findsOneWidget);
      final subtitleBottom = tester.getBottomLeft(subtitleFinder).dy;
      final dropdownTop = tester.getTopLeft(dropdownFinder).dy;
      expect(dropdownTop - subtitleBottom, greaterThanOrEqualTo(12));
      expect(tester.takeException(), isNull);

      // Messages tab
      await tester.tap(find.text('Messages'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pump();
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 260));
      expect(tester.takeException(), isNull);

      // Dates tab + cutscene overlay
      await tester.tap(find.text('Dates'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pump();
      final planBalconyFinder = find.text('Plan Balcony Coffee');
      await tester.scrollUntilVisible(
        planBalconyFinder,
        220,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(planBalconyFinder);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(planBalconyFinder);
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.state.phone.plannedDates, hasLength(1));

      await tester.drag(find.byType(Scrollable).first, const Offset(0, 600));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('Celebrate'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Celebrate'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.activeDateCutscene, isNotNull);
      expect(tester.takeException(), isNull);

      for (var i = 0; i < 4 && controller.activeDateCutscene != null; i++) {
        final saveBtn = find.text('Save to Album');
        if (saveBtn.evaluate().isNotEmpty) {
          await tester.tap(saveBtn);
        } else {
          await tester.tap(find.text('Next'));
        }
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(controller.activeDateCutscene, isNull);

      // Album tab
      expect(controller.state.phone.memories.length, greaterThanOrEqualTo(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Drag handles stay hidden on full-height viewports',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final controller = await _makeLoadedController(buyLaptop: true);
    await tester.pumpWidget(_wrapTestApp(LaptopScreen(controller: controller)));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('laptop_drag_handle')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(_wrapTestApp(PhoneScreen(controller: controller)));
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(const ValueKey('phone_drag_handle')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'TitleScreen desktop 2-column layout passes Cozy Check-In & fits 1024x700',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final audio = CozyAudioService(enablePlatformAudio: false);
    final controller = await _makeLoadedController(completedOnboarding: false);
    var entered = false;

    await tester.pumpWidget(
      _wrapTestApp(
        TitleScreen(
          controller: controller,
          audio: audio,
          onEnterHome: () => entered = true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const ValueKey('title_desktop_layout')), findsOneWidget);
    expect(
      find.text('100% Offline • Zero Ads • Phone & Desktop'),
      findsOneWidget,
    );
    expect(
      tester.getTopLeft(find.text('Tahanan')).dx,
      lessThan(tester.getTopLeft(find.text('Start New Family')).dx),
    );
    expect(find.text('Daily Pace'), findsOneWidget);
    expect(find.text('Playable Days'), findsOneWidget);
    expect(find.text('Cozy Check-In'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Cozy Check-In'));
    await tester.tap(find.text('Cozy Check-In'));
    await tester.pumpAndSettle();
    expect(
      find.text(GamePacingMode.cozyCheckIn.subtitle),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Move Into Tahanan'));
    await tester.tap(find.text('Move Into Tahanan'));
    await tester.pumpAndSettle();

    expect(entered, isTrue);
    expect(
      controller.state.settings.pacingMode,
      GamePacingMode.cozyCheckIn,
    );
    expect(controller.isCozyCheckInMode, isTrue);
    expect(tester.takeException(), isNull);

    // Re-check saved family + expanded form at tighter 1024x700 desktop size.
    await tester.binding.setSurfaceSize(const Size(1024, 700));
    await tester.pumpWidget(
      _wrapTestApp(
        TitleScreen(
          key: const ValueKey('title_1024'),
          controller: controller,
          audio: audio,
          onEnterHome: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const ValueKey('title_desktop_layout')), findsOneWidget);
    expect(find.text('Continue Family'), findsOneWidget);
    await tester.tap(find.text('Start New Family'));
    await tester.pumpAndSettle();
    expect(find.text('Daily Pace'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const <Size>[Size(360, 780), Size(1280, 800)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('SettingsDialog switches Daily Pace cleanly at $label',
        (tester) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final audio = CozyAudioService(enablePlatformAudio: false);
      final controller = await _makeLoadedController();
      expect(
        controller.state.settings.pacingMode,
        GamePacingMode.playableDays,
      );

      await tester.pumpWidget(
        _wrapTestApp(
          Scaffold(
            body: Center(
              child: SettingsDialog(controller: controller, audio: audio),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Daily Pace'), findsOneWidget);
      expect(
        find.text('~6 min/day at 1× · pause or speed up anytime'),
        findsOneWidget,
      );
      expect(
        find.text('Real local clock · check in 2–3×/day w/ away catch-up'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Cozy Check-In'));
      await tester.tap(find.text('Cozy Check-In'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        controller.state.settings.pacingMode,
        GamePacingMode.cozyCheckIn,
      );
      expect(controller.isCozyCheckInMode, isTrue);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Playable Days'));
      await tester.tap(find.text('Playable Days'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(
        controller.state.settings.pacingMode,
        GamePacingMode.playableDays,
      );
      expect(controller.isCozyCheckInMode, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
