import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/app.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';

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

void main() {
  testWidgets('TahananApp boots to TitleScreen and enters HomeScreen cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = _InMemoryStore();
    final controller = GameController(
      repository: SaveRepository(store: store),
    );
    final audio = CozyAudioService(enablePlatformAudio: false);
    addTearDown(() async {
      await audio.dispose();
      controller.dispose();
    });

    await tester.pumpWidget(TahananApp(controller: controller, audio: audio));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Tahanan'), findsOneWidget);
    expect(find.text('Start New Family'), findsOneWidget);

    await tester.tap(find.text('Start New Family'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final moveInButton = find.text('Move Into Tahanan');
    await tester.ensureVisible(moveInButton);
    await tester.tap(moveInButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(controller.hasSavedGame, isTrue);
    expect(controller.state.hasCompletedOnboarding, isTrue);
    expect(find.text('Cook'), findsOneWidget);
    expect(find.text('Chores'), findsOneWidget);
    expect(find.text('Decor'), findsOneWidget);
    expect(find.text('Grocery'), findsOneWidget);
    expect(find.text('Phone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
