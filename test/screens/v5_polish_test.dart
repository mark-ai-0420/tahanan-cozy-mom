import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/screens/chore_minigames.dart';
import 'package:tahanan_cozy_mom/screens/cooking_screen.dart';
import 'package:tahanan_cozy_mom/screens/day_summary_dialog.dart';
import 'package:tahanan_cozy_mom/screens/decor_shop_sheet.dart';
import 'package:tahanan_cozy_mom/screens/fridge_restock_screen.dart';
import 'package:tahanan_cozy_mom/screens/laptop_screen.dart';
import 'package:tahanan_cozy_mom/screens/phone_screen.dart';
import 'package:tahanan_cozy_mom/screens/title_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_focus_companion.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';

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

Future<GameController> _createLoadedController({
  bool completedOnboarding = true,
  int level = 1,
  int cash = 2200,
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
  if (level != 1 || cash != 2200) {
    await repo.save(
      controller.state.copyWith(
        momStats: controller.state.momStats.copyWith(level: level),
        finance: controller.state.finance.copyWith(cash: cash),
      ),
    );
    await controller.loadGame();
  }
  if (buyLaptop) {
    final bought = controller.buyAppliance('cozy_laptop');
    expect(bought, isTrue);
  }
  return controller;
}

Widget _wrap(Widget child) => MaterialApp(home: child);

void _expectNoError(WidgetTester tester) {
  final ex = tester.takeException();
  if (ex != null) {
    final details = ex is FlutterError ? ex.toStringDeep() : ex.toString();
    fail('Unexpected exception:\n$details');
  }
}

void main() {
  group('v5.0.0 docked chrome', () {
    testWidgets(
      'all 7 docked screens omit duplicate inner close buttons and headers',
      (tester) async {
        tester.view.physicalSize = const Size(420, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final audio = CozyAudioService(enablePlatformAudio: false);
        final notebookCtrl = await _createLoadedController();
        final laptopCtrl = await _createLoadedController(
          level: 2,
          cash: 6000,
          buyLaptop: true,
        );
        addTearDown(audio.dispose);
        addTearDown(notebookCtrl.dispose);
        addTearDown(laptopCtrl.dispose);

        final cases = <(String, Widget, String?)>[
          (
            'PhoneScreen',
            PhoneScreen(controller: notebookCtrl, audio: audio, isDocked: true),
            null,
          ),
          (
            'LaptopScreen (Notebook)',
            LaptopScreen(
              controller: notebookCtrl,
              audio: audio,
              isDocked: true,
            ),
            null,
          ),
          (
            'LaptopScreen (TahananOS)',
            LaptopScreen(
              controller: laptopCtrl,
              audio: audio,
              isDocked: true,
            ),
            null,
          ),
          (
            'DecorShopSheet',
            Scaffold(
              body: DecorShopSheet(
                controller: notebookCtrl,
                audio: audio,
                isDocked: true,
              ),
            ),
            'Decor & Upgrades',
          ),
          (
            'CookingScreen',
            CookingScreen(
              controller: notebookCtrl,
              audio: audio,
              isDocked: true,
            ),
            'Cozy Kitchen',
          ),
          (
            'FridgeRestockScreen',
            Scaffold(
              body: FridgeRestockScreen(
                controller: notebookCtrl,
                audio: audio,
                isDocked: true,
                onClose: () {},
              ),
            ),
            'Fridge & Pantry Restock',
          ),
          (
            'ChoresSheet',
            Scaffold(
              body: ChoresSheet(
                controller: notebookCtrl,
                audio: audio,
                isDocked: true,
              ),
            ),
            null,
          ),
          (
            'ToddlerCareSheet',
            Scaffold(
              body: ToddlerCareSheet(
                controller: notebookCtrl,
                audio: audio,
                isDocked: true,
              ),
            ),
            null,
          ),
        ];

        for (final (name, widget, hiddenHeader) in cases) {
          await tester.pumpWidget(_wrap(widget));
          await tester.pump(const Duration(milliseconds: 180));

          expect(
            find.byIcon(Icons.close_rounded),
            findsNothing,
            reason: '$name should not show an inner close icon when docked',
          );
          expect(
            find.byTooltip('Close Phone'),
            findsNothing,
            reason: '$name should hide Close Phone tooltip when docked',
          );
          expect(
            find.byTooltip('Close Notebook'),
            findsNothing,
            reason: '$name should hide Close Notebook tooltip when docked',
          );
          expect(
            find.byTooltip('Close Laptop'),
            findsNothing,
            reason: '$name should hide Close Laptop tooltip when docked',
          );
          expect(
            find.byTooltip('Close'),
            findsNothing,
            reason: '$name should hide Close tooltip when docked',
          );
          if (hiddenHeader != null) {
            expect(
              find.text(hiddenHeader),
              findsNothing,
              reason: '$name should hide duplicate header "$hiddenHeader" when docked',
            );
          }
          _expectNoError(tester);
        }
      },
    );
  });

  group('v5.0.0 CozyFocusTimerController.canClaim & button gating', () {
    test('canClaim is false at 25:00 idle and true at >= 50% elapsed', () {
      final timer = CozyFocusTimerController();
      addTearDown(timer.dispose);

      expect(timer.formattedTime, '25:00');
      expect(timer.elapsedSeconds, 0);
      expect(timer.canClaim, isFalse);

      timer.toggleRunning();
      for (var i = 0; i < 749; i++) {
        timer.tickOneSecond();
      }
      expect(timer.elapsedSeconds, 749);
      expect(timer.canClaim, isFalse);

      timer.tickOneSecond();
      expect(timer.elapsedSeconds, 750);
      expect(timer.canClaim, isTrue);

      timer.selectPreset(15);
      expect(timer.canClaim, isFalse);
      timer.toggleRunning();
      for (var i = 0; i < 449; i++) {
        timer.tickOneSecond();
      }
      expect(timer.canClaim, isFalse);
      timer.tickOneSecond();
      expect(timer.canClaim, isTrue);
    });

    testWidgets(
      'Finish & Claim and Zen Claim stay disabled until >= 50% elapsed',
      (tester) async {
        tester.view.physicalSize = const Size(420, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = _createController();
        final audio = CozyAudioService(enablePlatformAudio: false);
        final timer = CozyFocusTimerController();
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);
        addTearDown(timer.dispose);

        var claimedCount = 0;

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: CozyDeskCompanionPanel(
                controller: controller,
                audio: audio,
                focusTimer: timer,
                onCompleteFocus: () => claimedCount++,
                onEnterZenMode: () {},
                onOpenToddler: () {},
                onWaterPlants: () {},
                onOpenPalengke: () {},
                onOpenAppliances: () {},
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));

        final finishButton = tester.widget<CozyPrimaryButton>(
          find.widgetWithText(CozyPrimaryButton, 'Finish & Claim ☕'),
        );
        expect(finishButton.onPressed, isNull);
        expect(find.text('Claim unlocks at 50% time.'), findsOneWidget);

        timer.selectPreset(15);
        timer.toggleRunning();
        for (var i = 0; i < 450; i++) {
          timer.tickOneSecond();
        }
        await tester.pump(const Duration(milliseconds: 120));

        final enabledFinish = tester.widget<CozyPrimaryButton>(
          find.widgetWithText(CozyPrimaryButton, 'Finish & Claim ☕'),
        );
        expect(enabledFinish.onPressed, isNotNull);
        await tester.tap(find.text('Finish & Claim ☕'));
        await tester.pump();
        expect(claimedCount, 1);
        _expectNoError(tester);

        // Verify ZenFocusOverlayBar Claim pill gating too.
        timer.reset();
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Center(
                child: ZenFocusOverlayBar(
                  focusTimer: timer,
                  audio: audio,
                  onClaim: () => claimedCount++,
                  onExitZen: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));

        final disabledClaim = tester.widget<CozyPillBadge>(
          find.ancestor(
            of: find.text('Claim'),
            matching: find.byType(CozyPillBadge),
          ),
        );
        expect(disabledClaim.onTap, isNull);

        timer.completeNow();
        await tester.pump(const Duration(milliseconds: 120));

        final enabledClaim = tester.widget<CozyPillBadge>(
          find.ancestor(
            of: find.text('Claim'),
            matching: find.byType(CozyPillBadge),
          ),
        );
        expect(enabledClaim.onTap, isNotNull);
        await tester.tap(find.text('Claim'));
        await tester.pump();
        expect(claimedCount, 2);
        _expectNoError(tester);
      },
    );
  });

  group('v5.0.0 polish flows', () {
    testWidgets(
      'DecorShopSheet renders all 5 tabs cleanly at 360x740 without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = _createController();
        final audio = CozyAudioService(enablePlatformAudio: false);
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: DecorShopSheet(controller: controller, audio: audio),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final tab in [
          'Furniture',
          'Appliances',
          'Walls',
          'House Tier',
          'Inventory',
        ]) {
          expect(find.text(tab), findsOneWidget);
          await tester.ensureVisible(find.text(tab));
          await tester.tap(find.text(tab));
          await tester.pumpAndSettle();
          _expectNoError(tester);
        }
      },
    );

    testWidgets(
      'FridgeRestockScreen counts cookedDishes, shows Tidy Misplaced, and nudges Eggs in Freezer',
      (tester) async {
        tester.view.physicalSize = const Size(390, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = _createController();
        final audio = CozyAudioService(enablePlatformAudio: false);
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);

        // Cook one dish so Glass Meal-Prep displays 1 cooked dish.
        expect(
          controller.cookRecipe('champorado', MealQuality.warm),
          isNotNull,
        );
        expect(controller.state.cookedDishes, hasLength(1));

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
        await tester.pump(const Duration(milliseconds: 150));

        // Glass Meal-Prep container card shows 1 / <capacity> inside its header row.
        final mealLock =
            controller.state.storage.containerById('ref_meal_locks')!;
        expect(find.text('Glass Meal-Prep'), findsOneWidget);
        final mealLockHeader = find.ancestor(
          of: find.text('Glass Meal-Prep'),
          matching: find.byType(Row),
        );
        expect(
          find.descendant(
            of: mealLockHeader.first,
            matching: find.text(
              '${mealLock.totalCount + controller.state.cookedDishes.length}/${mealLock.capacity}',
            ),
          ),
          findsOneWidget,
        );

        // Select Farm Eggs and place into Freezer -> gentle chill nudge toast.
        await tester.tap(find.text('Farm Eggs').last);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text('❄️ Freezer'));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(find.text('Meat Tub'));
        await tester.pump(const Duration(milliseconds: 150));

        expect(
          find.text(
            'Eggs chill best in the Fridge tray! Kept in Freezer for now.',
          ),
          findsOneWidget,
        );
        _expectNoError(tester);

        // Empty the bayong via Auto-Sort -> button switches to Tidy Misplaced ✨.
        await tester.tap(find.text('Auto-Sort ✨'));
        await tester.pump(const Duration(milliseconds: 450));
        expect(controller.state.storage.unpackedCount, 0);
        expect(find.text('Tidy Misplaced ✨'), findsOneWidget);
        _expectNoError(tester);
      },
    );

    testWidgets(
      'DaySummaryDialog holds Day N behind modal and shows real xpEarnedToday',
      (tester) async {
        tester.view.physicalSize = const Size(390, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = _createController();
        final audio = CozyAudioService(enablePlatformAudio: false);
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);

        expect(
          controller.cookRecipe('malunggay_omelette', MealQuality.delicious),
          isNotNull,
        );
        final earnedXp = controller.state.xpEarnedToday;
        expect(earnedXp, greaterThan(0));
        expect(controller.state.day, 1);

        controller.endDayEarly();
        expect(controller.state.day, 1);
        expect(controller.state.showDaySummary, isTrue);
        expect(controller.state.lastDaySummary?.xpEarnedToday, earnedXp);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Center(
                child: DaySummaryDialog(controller: controller, audio: audio),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Day 1 Journal'), findsOneWidget);
        expect(find.text('+$earnedXp XP today'), findsOneWidget);
        expect(controller.state.day, 1);
        _expectNoError(tester);

        await tester.ensureVisible(find.text('Goodnight & Start Next Day'));
        await tester.tap(find.text('Goodnight & Start Next Day'));
        await tester.pumpAndSettle();

        expect(controller.state.showDaySummary, isFalse);
        expect(controller.state.day, 2);
        _expectNoError(tester);
      },
    );

    testWidgets(
      'PhoneScreen caps Extra Palengke Budget at 1/1 today and opens Polaroid lightbox',
      (tester) async {
        tester.view.physicalSize = const Size(390, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = await _createLoadedController();
        final audio = CozyAudioService(enablePlatformAudio: false);
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);

        await tester.pumpWidget(
          _wrap(PhoneScreen(controller: controller, audio: audio)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('1/1 today'), findsOneWidget);
        expect(find.text('0/1 today'), findsNothing);

        final budgetCard = find.ancestor(
          of: find.text('Extra Palengke Budget'),
          matching: find.byType(Container),
        );
        final budgetCallBtn = find.descendant(
          of: budgetCard.first,
          matching: find.widgetWithText(ElevatedButton, 'Call'),
        );
        await tester.ensureVisible(budgetCallBtn);
        await tester.tap(budgetCallBtn);
        await tester.pump(const Duration(milliseconds: 200));

        expect(controller.canRequestBudgetToday, isFalse);
        expect(find.text('0/1 today'), findsOneWidget);
        expect(
          tester.widget<ElevatedButton>(budgetCallBtn).onPressed,
          isNull,
        );
        expect(
          find.text('Daily limit reached — resets tomorrow morning'),
          findsOneWidget,
        );
        _expectNoError(tester);

        // Open Album tab and tap the first Polaroid memory to open the lightbox.
        await tester.tap(find.text('Album'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 280));
        await tester.pump();

        final firstMemory = controller.state.phone.memories.first;
        await tester.tap(find.text(firstMemory.title).first);
        await tester.pumpAndSettle();

        expect(find.text('Close Polaroid'), findsOneWidget);
        expect(find.text(firstMemory.caption), findsWidgets);
        _expectNoError(tester);

        await tester.tap(find.text('Close Polaroid'));
        await tester.pumpAndSettle();
        expect(find.text('Close Polaroid'), findsNothing);
        _expectNoError(tester);
      },
    );

    testWidgets(
      'LaptopScreen True Savings Bucket updates currentSaved separately from wallet cash',
      (tester) async {
        tester.view.physicalSize = const Size(390, 840);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = await _createLoadedController(
          level: 2,
          cash: 6000,
          buyLaptop: true,
        );
        final audio = CozyAudioService(enablePlatformAudio: false);
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);

        await tester.pumpWidget(
          _wrap(LaptopScreen(controller: controller, audio: audio)),
        );
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('Budget'));
        await tester.pumpAndSettle();

        final cashBefore = controller.state.finance.cash;
        final savedBefore = controller.state.finance.savingsGoal.currentSaved;

        await tester.ensureVisible(find.text('+₱500 Save'));
        await tester.tap(find.text('+₱500 Save'));
        await tester.pumpAndSettle();

        expect(controller.state.finance.cash, cashBefore - 500);
        expect(
          controller.state.finance.savingsGoal.currentSaved,
          savedBefore + 500,
        );
        _expectNoError(tester);

        final withdrawBtn = find.widgetWithText(OutlinedButton, '-₱500');
        await tester.ensureVisible(withdrawBtn);
        await tester.tap(withdrawBtn);
        await tester.pumpAndSettle();

        expect(controller.state.finance.cash, cashBefore);
        expect(
          controller.state.finance.savingsGoal.currentSaved,
          savedBefore,
        );
        _expectNoError(tester);
      },
    );

    testWidgets(
      'TitleScreen keeps Move Into Tahanan visible above the fold at 360x740',
      (tester) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = await _createLoadedController(
          completedOnboarding: false,
        );
        final audio = CozyAudioService(enablePlatformAudio: false);
        addTearDown(controller.dispose);
        addTearDown(audio.dispose);

        await tester.pumpWidget(
          _wrap(
            TitleScreen(
              controller: controller,
              audio: audio,
              onEnterHome: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final moveInFinder = find.text('Move Into Tahanan');
        expect(moveInFinder, findsOneWidget);
        final rect = tester.getRect(moveInFinder);
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(740));
        _expectNoError(tester);
      },
    );
  });
}
