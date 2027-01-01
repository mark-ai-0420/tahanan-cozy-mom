import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/room_viewport.dart';
import 'package:tahanan_cozy_mom/screens/decor_shop_sheet.dart';
import 'package:tahanan_cozy_mom/screens/home_screen.dart';
import 'package:tahanan_cozy_mom/screens/laptop_screen.dart';
import 'package:tahanan_cozy_mom/screens/outing_world_screen.dart';
import 'package:tahanan_cozy_mom/screens/phone_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_focus_companion.dart';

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

GameController _createController({DateTime Function()? clock}) {
  return GameController(
    repository: SaveRepository(store: _InMemoryStore()),
    clock: clock,
  );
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
  test('CozyFocusTimerController manages presets, ticking, reset & completion',
      () {
    final timer = CozyFocusTimerController();
    addTearDown(timer.dispose);

    expect(CozyFocusTimerController.presets, [15, 25, 45]);
    expect(timer.selectedMinutes, 25);
    expect(timer.totalSeconds, 1500);
    expect(timer.remainingSeconds, 1500);
    expect(timer.formattedTime, '25:00');
    expect(timer.isRunning, isFalse);
    expect(timer.isFinished, isFalse);
    expect(timer.progress, 0.0);

    timer.selectPreset(15);
    expect(timer.selectedMinutes, 15);
    expect(timer.formattedTime, '15:00');

    timer.toggleRunning();
    expect(timer.isRunning, isTrue);
    timer.tickOneSecond();
    expect(timer.remainingSeconds, 899);
    expect(timer.formattedTime, '14:59');
    expect(timer.progress, greaterThan(0.0));

    timer.reset();
    expect(timer.isRunning, isFalse);
    expect(timer.remainingSeconds, 900);

    var finishedCalls = 0;
    timer.completeNow(onFinished: () => finishedCalls++);
    expect(finishedCalls, 1);
    expect(timer.isRunning, isFalse);
    expect(timer.isFinished, isTrue);
    expect(timer.progress, 1.0);
  });

  const desktopSizes = [
    Size(1280, 800),
    Size(1024, 700),
  ];

  for (final size in desktopSizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets(
        'HomeScreen desktop split view renders side-by-side at $label with docking & live preview',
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
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.byType(RoomViewport), findsOneWidget);
      expect(find.byType(CozyDeskCompanionPanel), findsOneWidget);
      expect(find.text('Tahanan Desk Companion'), findsOneWidget);

      final roomRect = tester.getRect(find.byType(RoomViewport));
      final panelRect = tester.getRect(find.byType(CozyDeskCompanionPanel));
      expect(panelRect.left, greaterThanOrEqualTo(roomRect.right - 1.0));
      _expectNoError(tester);

      // Dock Phone -> sets Mom sitting on couch & displays PhoneScreen beside room
      await tester.tap(find.text('Phone'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.momActivity, MomActivity.sittingCouchPhone);
      expect(find.byType(PhoneScreen), findsOneWidget);
      expect(find.byType(RoomViewport), findsOneWidget);
      _expectNoError(tester);

      // Dock Notes -> sets Mom at desk & displays LaptopScreen beside room
      await tester.tap(find.text('Notes'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.momActivity, MomActivity.sittingDeskBudget);
      expect(find.byType(LaptopScreen), findsOneWidget);
      expect(find.byType(RoomViewport), findsOneWidget);
      _expectNoError(tester);

      // Dock Decor -> Preview keeps shop open alongside Live Preview confirm bar
      await tester.tap(find.text('Decor'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(DecorShopSheet), findsOneWidget);
      expect(controller.momActivity, MomActivity.idle);

      await tester.tap(find.text('Preview').first);
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.previewFurniture, isNotNull);
      expect(find.byType(DecorShopSheet), findsOneWidget);
      expect(find.textContaining('Preview tile ('), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      _expectNoError(tester);

      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(controller.previewFurniture, isNull);

      // Return Home -> back to companion panel
      await tester.tap(find.text('Home'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(CozyDeskCompanionPanel), findsOneWidget);
      _expectNoError(tester);
    });

    testWidgets(
        'HomeScreen Zen View completes focus session and exits cleanly at $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = _createController();
      final audio = CozyAudioService(enablePlatformAudio: false);
      addTearDown(controller.dispose);
      addTearDown(audio.dispose);

      // Pause sim clock so advancing the focus timer does not trigger 11 PM summary.
      controller.togglePause();

      await tester.pumpWidget(
        _wrap(HomeScreen(controller: controller, audio: audio)),
      );
      await tester.pump(const Duration(milliseconds: 120));

      final startCash = controller.state.finance.cash;
      final startXp = controller.state.momStats.xp;

      await tester.tap(find.text('Zen View'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(CozyDeskCompanionPanel), findsNothing);
      expect(find.byType(ZenFocusOverlayBar), findsOneWidget);
      expect(find.text('Exit Zen'), findsOneWidget);
      _expectNoError(tester);

      // Claim stays disabled before 50% elapsed time.
      await tester.tap(find.text('Claim'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.state.focusSessionsCompleted, 0);

      // Switch to 15m preset, start timer, advance past 50% (450s), then Claim.
      await tester.tap(find.text('15m'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Start'));
      await tester.pump(const Duration(seconds: 451));
      await tester.tap(find.text('Claim'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(controller.state.focusSessionsCompleted, 1);
      expect(controller.state.finance.cash, greaterThan(startCash));
      expect(controller.state.momStats.xp, greaterThan(startXp));
      _expectNoError(tester);

      await tester.tap(find.text('Exit Zen'));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byType(CozyDeskCompanionPanel), findsOneWidget);
      expect(find.text('Focus: 1'), findsOneWidget);
      _expectNoError(tester);
    });
  }

  testWidgets('WelcomeBackDialog displays and dismisses on pendingAwaySummary',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var now = DateTime(2026, 12, 29, 9, 0);
    final controller = _createController(clock: () => now);
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    controller.setPacingMode(GamePacingMode.cozyCheckIn);
    now = now.add(const Duration(hours: 3, minutes: 15));
    final summary = controller.applyRealTimeCheckIn(nowOverride: now);
    expect(summary, isNotNull);

    await tester.pumpWidget(
      _wrap(HomeScreen(controller: controller, audio: audio)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(WelcomeBackDialog), findsOneWidget);
    expect(find.text('Welcome Back to Tahanan! 🏡'), findsOneWidget);
    expect(find.textContaining('3h 15m'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    _expectNoError(tester);

    await tester.tap(find.text('Back to Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(controller.pendingAwaySummary, isNull);
    expect(find.byType(WelcomeBackDialog), findsNothing);
    _expectNoError(tester);
  });

  testWidgets('CozyCheckInMode Live Next chip advances period on HUD',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fixedNow = DateTime(2026, 12, 29, 7, 15);
    final controller = _createController(clock: () => fixedNow);
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    controller.setPacingMode(GamePacingMode.cozyCheckIn);

    await tester.pumpWidget(
      _wrap(HomeScreen(controller: controller, audio: audio)),
    );
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.text('Live'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.byIcon(Icons.skip_next_rounded), findsOneWidget);
    final beforeMin = controller.state.minuteOfDay;
    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(controller.state.minuteOfDay, greaterThan(beforeMin));
    _expectNoError(tester);
  });

  testWidgets('OutingWorldScreen renders side-by-side at 1280x800 (Palengke & Store)',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = _createController();
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(controller.dispose);
    addTearDown(audio.dispose);

    // Palengke Market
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
    final marketHeaderRect = tester.getRect(find.text('Palengke & Market'));
    final marketListRect = tester.getRect(find.byType(ListView).first);
    expect(marketListRect.left, greaterThan(marketHeaderRect.left + 200));
    _expectNoError(tester);

    // Appliance Store
    await tester.pumpWidget(
      _wrap(
        OutingWorldScreen(
          destination: OutingDestination.applianceStore,
          controller: controller,
          audio: audio,
          enableTravelDelay: false,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Home & Appliances'), findsOneWidget);
    final storeHeaderRect = tester.getRect(find.text('Home & Appliances'));
    final storeListRect = tester.getRect(find.byType(ListView).first);
    expect(storeListRect.left, greaterThan(storeHeaderRect.left + 200));
    _expectNoError(tester);
  });

  testWidgets('Mobile 360x780 keeps portrait layout and toggles Zen mode cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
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
    await tester.pump(const Duration(milliseconds: 120));

    expect(find.byType(CozyDeskCompanionPanel), findsNothing);
    expect(find.text('Home'), findsNothing);
    expect(find.byTooltip('Zen Desk Mode'), findsOneWidget);
    _expectNoError(tester);

    await tester.tap(find.byTooltip('Zen Desk Mode'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(ZenFocusOverlayBar), findsOneWidget);
    _expectNoError(tester);

    await tester.tap(find.text('Exit Zen'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.byType(ZenFocusOverlayBar), findsNothing);
    expect(find.byType(CozyDeskCompanionPanel), findsNothing);
    _expectNoError(tester);
  });

  testWidgets(
      'Docked desktop panels keep left-pane & header controls visible in semantics',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(1280, 800);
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
      await tester.pump(const Duration(milliseconds: 120));

      // Dock Phone, Notes, and Decor and verify no BlockSemantics/scopesRoute
      // hides parent HUD, room switcher, dock, or Back to Companion semantics.
      for (final dockLabel in ['Phone', 'Notes', 'Decor']) {
        await tester.tap(find.text(dockLabel));
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.descendant(
            of: find.byType(Navigator).last,
            matching: find.byType(BlockSemantics),
          ),
          findsNothing,
          reason:
              '$dockLabel should not wrap its docked panel in BlockSemantics',
        );

        final semanticsRoot = tester.binding.renderViews.first.owner!
            .semanticsOwner!.rootSemanticsNode!;
        final labels = <String>{};
        var nestedScopesRoutes = 0;
        void collect(dynamic node) {
          if (node.isMergedIntoParent == true) return;
          final label = (node.label as String?) ?? '';
          final tooltip = (node.tooltip as String?) ?? '';
          if (label.isNotEmpty) labels.add(label);
          if (tooltip.isNotEmpty) labels.add(tooltip);
          if (node.getSemanticsData().flagsCollection.scopesRoute == true) {
            nestedScopesRoutes++;
          }
          node.visitChildren((dynamic child) {
            collect(child);
            return true;
          });
        }

        collect(semanticsRoot);
        // Only the outer MaterialApp home route should scope the route.
        expect(
          nestedScopesRoutes,
          lessThanOrEqualTo(1),
          reason: '$dockLabel introduced an extra scopesRoute node',
        );

        for (final expected in [
          'Home',
          'Cook',
          'Chores',
          'Decor',
          'Grocery',
          'Notes',
          'Phone',
          'Living',
          'Zen Desk Mode',
          'Back to Companion',
        ]) {
          expect(
            labels.any((l) => l.contains(expected)),
            isTrue,
            reason:
                'Expected "$expected" to stay visible in semantics while $dockLabel is docked',
          );
        }

        // Close via Back to Companion -> returns cleanly
        await tester.tap(find.byTooltip('Back to Companion'));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.byType(CozyDeskCompanionPanel), findsOneWidget);
      }
      _expectNoError(tester);
    } finally {
      handle.dispose();
    }
  });
}
