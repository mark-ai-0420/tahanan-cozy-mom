import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/furniture_painter.dart';
import 'package:tahanan_cozy_mom/rendering/iso_math.dart';
import 'package:tahanan_cozy_mom/rendering/isometric_room_painter.dart';
import 'package:tahanan_cozy_mom/rendering/item_sprite_registry.dart';
import 'package:tahanan_cozy_mom/rendering/lighting_overlay.dart';
import 'package:tahanan_cozy_mom/rendering/outing_world_painter.dart';
import 'package:tahanan_cozy_mom/rendering/room_actor_controller.dart';
import 'package:tahanan_cozy_mom/rendering/room_viewport.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

void main() {
  group('IsoMath', () {
    test('gridToScreen and screenToGridFractional round-trip accurately', () {
      final iso = IsoMath.fitRoom(const Size(390, 420));

      for (var gx = 0; gx < IsoMath.gridSize; gx++) {
        for (var gy = 0; gy < IsoMath.gridSize; gy++) {
          final center = iso.tileCenter(gx.toDouble(), gy.toDouble());
          final frac = iso.screenToGridFractional(center);
          expect(frac.gx, closeTo(gx + 0.5, 1e-6));
          expect(frac.gy, closeTo(gy + 0.5, 1e-6));

          final snapped = iso.screenToGrid(center);
          expect(snapped, equals((gx, gy)));
        }
      }
    });

    test('screenToGrid rejects outside points unless clamped', () {
      final iso = IsoMath.fitRoom(const Size(412, 460));
      expect(iso.screenToGrid(const Offset(1, 1)), isNull);
      final clamped = iso.screenToGrid(const Offset(1, 1), clampToBounds: true);
      expect(clamped, isNotNull);
      expect(clamped!.$1, inInclusiveRange(0, IsoMath.gridSize - 1));
      expect(clamped.$2, inInclusiveRange(0, IsoMath.gridSize - 1));
    });

    test('depthKey increases monotonically toward viewer', () {
      expect(IsoMath.depthKey(0, 0), lessThan(IsoMath.depthKey(1, 0)));
      expect(IsoMath.depthKey(1, 0), lessThan(IsoMath.depthKey(2, 2)));
      expect(IsoMath.depthKey(2, 2), lessThan(IsoMath.depthKey(5, 5)));
    });
  });

  group('CozyPalette & CozyAudioService', () {
    test('colorFromHex parses valid strings and safely falls back', () {
      expect(CozyPalette.colorFromHex('#FFF8EE'), equals(CozyPalette.cream));
      expect(CozyPalette.colorFromHex('8DB39B'), equals(CozyPalette.sage));
      expect(CozyPalette.colorFromHex('invalid'), equals(CozyPalette.peach));
    });

    test('CozyAudioService disables platform calls safely in headless tests', () async {
      final audio = CozyAudioService(enablePlatformAudio: false);
      await audio.syncSettings(const GameSettings());
      await audio.startBgm();
      await audio.playTap();
      await audio.playSimmer();
      await audio.playSuccess();
      await audio.playCoin();
      await audio.playPhoneRing();
      await audio.playHeart();
      await audio.playLevelUp();
      await audio.stopBgm();
      await audio.dispose();
    });
  });

  group('CharacterPainter v2 poses & schedule', () {
    test('isHusbandHome matches 8:00 AM–5:00 PM workday window', () {
      expect(CharacterPainter.isHusbandHome(420), isTrue);
      expect(CharacterPainter.isHusbandHome(484), isTrue);
      expect(CharacterPainter.isHusbandHome(485), isFalse);
      expect(CharacterPainter.isHusbandHome(720), isFalse);
      expect(CharacterPainter.isHusbandHome(1014), isFalse);
      expect(CharacterPainter.isHusbandHome(1015), isTrue);
      expect(CharacterPainter.isHusbandHome(1200), isTrue);
    });

    test('paints all CharacterPose and ToddlerPose variants cleanly', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      for (final pose in CharacterPose.values) {
        CharacterPainter.paintMom(
          canvas,
          const Offset(100, 120),
          56,
          1.3,
          outfitColorHex: '#E8A5A5',
          holdingMug: true,
          pose: pose,
          facingLeft: pose.index.isOdd,
          speechBubble: pose == CharacterPose.wateringPlants ? 'Hydrated! 💧' : null,
        );
        CharacterPainter.paintHusband(
          canvas,
          const Offset(200, 120),
          56,
          2.1,
          minuteOfDay: pose.index.isEven ? 450 : 1025,
          pose: pose,
          facingLeft: pose.index.isEven,
          carryingBag: pose.index.isOdd,
          speechBubble: pose == CharacterPose.waving ? 'Nandito na ako!' : null,
        );
      }

      for (final tPose in ToddlerPose.values) {
        CharacterPainter.paintToddler(
          canvas,
          const Offset(150, 180),
          56,
          0.9,
          isNapping: tPose == ToddlerPose.napping,
          moodBubble: 'Blocks! 🧸',
          pose: tPose,
          facingLeft: tPose.index.isOdd,
        );
      }

      final picture = recorder.endRecording();
      expect(picture, isNotNull);
      picture.dispose();
    });
  });

  group('RoomActorController', () {
    test('routes Mom to furniture, waters plants for 2.2s, and walks to Front Door', () {
      final controller = GameController();
      final actors = RoomActorController();
      actors.update(0.016, controller, 0.0);

      // Couch phone activity
      controller.setMomActivity(MomActivity.sittingCouchPhone, speechBubble: 'Chatting!');
      for (var i = 0; i < 60; i++) {
        actors.update(0.08, controller, i * 0.08);
      }
      expect(actors.momPose, equals(CharacterPose.sittingCouchPhone));

      // Desk budget activity
      controller.setMomActivity(MomActivity.sittingDeskBudget);
      for (var i = 0; i < 60; i++) {
        actors.update(0.08, controller, i * 0.08);
      }
      expect(actors.momPose, equals(CharacterPose.sittingDeskBudget));

      // Watering plants: droplet burst then settles back to idle after ~2.2s
      controller.setMomActivity(
        MomActivity.wateringPlants,
        targetGrid: (4.6, 1.0),
        speechBubble: 'Watering!',
      );
      for (var i = 0; i < 30; i++) {
        actors.update(0.05, controller, i * 0.05);
      }
      expect(actors.momPose, equals(CharacterPose.wateringPlants));
      for (var i = 0; i < 60; i++) {
        actors.update(0.05, controller, 2.0 + i * 0.05);
      }
      expect(actors.momPose, equals(CharacterPose.idle));

      // Leaving house briskly carries bayong to Front Door
      controller.setMomActivity(MomActivity.leavingHouse);
      for (var i = 0; i < 60; i++) {
        actors.update(0.08, controller, i * 0.08);
      }
      expect(actors.momPose, equals(CharacterPose.carryingBayong));
      expect(actors.momX, closeTo(RoomActorController.frontDoorGrid.$1, 0.15));
      expect(actors.momY, closeTo(RoomActorController.frontDoorGrid.$2, 0.15));

      // Manual tile tap walks Mom smoothly when idle
      controller.setMomActivity(MomActivity.idle);
      actors.walkMomTo(2.5, 4.2);
      actors.update(0.08, controller, 1.0);
      expect(actors.momPose, equals(CharacterPose.walking));
      controller.dispose();
    });

    test('drives Husband 8-5 commute visibility and bubbles', () {
      final controller = GameController();
      final actors = RoomActorController();

      controller.debugSetMinuteOfDay(475); // leavingForWork
      actors.update(0.05, controller, 0.5);
      expect(actors.husbandVisible, isTrue);
      expect(actors.husbandCarryingBag, isTrue);
      expect(actors.husbandBubble, contains('work'));

      controller.debugSetMinuteOfDay(600); // atWork
      actors.update(0.05, controller, 1.0);
      expect(actors.husbandVisible, isFalse);

      controller.debugSetMinuteOfDay(1020); // returningHome
      actors.update(0.05, controller, 1.5);
      expect(actors.husbandVisible, isTrue);
      expect(actors.husbandCarryingBag, isTrue);
      expect(actors.husbandBubble, contains('Nandito'));

      controller.debugSetMinuteOfDay(1060); // eveningHome
      actors.update(0.05, controller, 2.0);
      expect(actors.husbandVisible, isTrue);
      expect(actors.husbandCarryingBag, isFalse);
      controller.dispose();
    });
  });

  group('LightingOverlay & darkened night lamp toggle', () {
    test('night saveLayer leaves unlit corner significantly darker than lit lamp pool', () async {
      Future<int> sampleBrightness({required List<LampAnchor> anchors}) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        const size = Size(120, 120);
        canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFF8EE));
        LightingOverlay.paintRoomLighting(
          canvas,
          size,
          minuteOfDay: 1380,
          daylightFactor: 0.0,
          nightWarmth: 0.9,
          timeSeconds: 0.0,
          lampAnchors: anchors,
        );
        final img = await recorder.endRecording().toImage(120, 120);
        final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final offset = (60 * 120 + 60) * 4;
        final r = data.getUint8(offset);
        final g = data.getUint8(offset + 1);
        final b = data.getUint8(offset + 2);
        img.dispose();
        return r + g + b;
      }

      final darkCenter = await sampleBrightness(anchors: const []);
      final litCenter = await sampleBrightness(
        anchors: const [
          LampAnchor(position: Offset(60, 60), radius: 36, strength: 1.0),
        ],
      );
      expect(litCenter, greaterThan(darkCenter + 120));
    });

    test('morning 7:06 AM backdrop and lighting stay bright warm cream without twilight veil', () async {
      final (bgTop, bgBot) = LightingOverlay.backdropColors(426, 0.85);
      expect(bgTop.r, greaterThan(0.95));
      expect(bgTop.g, greaterThan(0.90));
      expect(bgBot.r, greaterThan(0.92));

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(120, 120);
      canvas.drawRect(Offset.zero & size, Paint()..color = bgTop);
      LightingOverlay.paintRoomLighting(
        canvas,
        size,
        minuteOfDay: 426,
        daylightFactor: 0.453,
        nightWarmth: 0.85,
        timeSeconds: 0.0,
        lampAnchors: const [],
      );
      final img = await recorder.endRecording().toImage(120, 120);
      final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final offset = (60 * 120 + 60) * 4;
      final r = data.getUint8(offset);
      final g = data.getUint8(offset + 1);
      final b = data.getUint8(offset + 2);
      img.dispose();
      // Warm bright morning: high R/G and distinctly warmer than gray-lavender
      expect(r, greaterThan(235));
      expect(g, greaterThan(215));
      expect(r, greaterThan(b + 15));
    });

    test('IsometricRoomPainter renders morning sun, Front Door, watered plant, and unlit lamp', () {
      final controller = GameController();
      controller.debugSetMinuteOfDay(480); // Morning sun window
      controller.toggleLamp('st_living_lamp'); // Toggle OFF
      controller.waterPlant('st_living_plant'); // Mark watered

      final painter = IsometricRoomPainter(
        state: controller.state,
        hasLaptop: true,
        hasAutoClean: true,
        daylightFactor: controller.daylightFactor,
        timeSeconds: 1.2,
        isLampLit: controller.isLampLit,
        wateredPlantIds: controller.state.wateredPlantIdsToday.toSet(),
        momPose: CharacterPose.wateringPlants,
        husbandVisible: true,
        husbandPose: CharacterPose.waving,
      );

      final recorder = ui.PictureRecorder();
      painter.paint(Canvas(recorder), const Size(390, 440));
      recorder.endRecording().dispose();
      controller.dispose();
    });
  });

  group('OutingWorldPainter & TravelScenePainter', () {
    test('exposes exact stations, projection round-trip, and hit tests', () {
      expect(OutingWorldCatalog.palengkeStations.length, equals(6));
      expect(OutingWorldCatalog.applianceStations.length, equals(5));
      expect(
        OutingWorldCatalog.stationsFor(OutingDestination.palengkeMarket).length,
        equals(6),
      );
      expect(
        OutingWorldCatalog.stationsFor(OutingDestination.applianceStore).length,
        equals(5),
      );
      expect(OutingWorldCatalog.stationsFor(OutingDestination.none), isEmpty);

      const size = Size(390, 460);
      final iso = OutingWorldPainter.fitMarket(size);
      final center = iso.gridToScreen(4.0, 4.0);
      final back = OutingWorldPainter.screenToGrid(center, size);
      expect(back, isNotNull);
      expect(back!.$1, closeTo(4.0, 1e-4));
      expect(back.$2, closeTo(4.0, 1e-4));
      expect(OutingWorldPainter.screenToGrid(const Offset(1, 1), size), isNull);

      final veggie = OutingWorldCatalog.palengkeStations[1];
      final veggieScreen = iso.gridToScreen(veggie.gridX, veggie.gridY, z: 10);
      final hit = OutingWorldPainter.hitTestStation(
        veggieScreen,
        size,
        OutingDestination.palengkeMarket,
      );
      expect(hit?.id, equals('veggie'));
    });

    test('paints palengke, appliance showroom, and travel cutscenes cleanly', () {
      for (final dest in [
        OutingDestination.palengkeMarket,
        OutingDestination.applianceStore,
      ]) {
        final rec = ui.PictureRecorder();
        OutingWorldPainter(
          destination: dest,
          momX: 4.0,
          momY: 4.5,
          momFacingLeft: dest == OutingDestination.applianceStore,
          momWalking: true,
          momOutfitColorHex: '#E8A5A5',
          timeSeconds: 1.5,
          activeStationId: OutingWorldCatalog.stationsFor(dest).first.id,
          targetTile: (3.0, 3.0),
        ).paint(Canvas(rec), const Size(390, 460));
        rec.endRecording().dispose();

        for (final returning in [false, true]) {
          final tr = ui.PictureRecorder();
          TravelScenePainter(
            destination: dest,
            progress: 0.45,
            timeSeconds: 2.0,
            momOutfitColorHex: '#E8A5A5',
            returningHome: returning,
          ).paint(Canvas(tr), const Size(390, 320));
          tr.endRecording().dispose();
        }
      }
    });
  });

  group('RoomViewport smoke tests', () {
    testWidgets('renders smoothly across narrow portrait sizes and rooms', (tester) async {
      final controller = GameController();

      for (final size in [const Size(360, 400), const Size(412, 480)]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RoomViewport(
                controller: controller,
                buildMode: false,
                onTapPlant: (_) {},
                onTapLamp: (_) {},
                onTapFrontDoor: () {},
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byType(RoomViewport), findsOneWidget);
      }

      // Exercise live preview ghost + build mode + evening lighting
      controller.setPreviewFurniture(FurnitureCatalog.all.first);
      await tester.pump(const Duration(milliseconds: 80));
      controller.setPreviewSurface(FurnitureCatalog.wallpapers[2]);
      await tester.pump(const Duration(milliseconds: 80));
      controller.clearPreviews();
      controller.setActiveRoom(RoomId.kitchen);
      await tester.pump(const Duration(milliseconds: 80));

      await tester.binding.setSurfaceSize(null);
      controller.dispose();
    });

    testWidgets('tapping classic_fridge invokes onTapFridge', (tester) async {
      final controller = GameController();
      controller.setActiveRoom(RoomId.kitchen);
      final fridge = controller.state.placedFurniture.firstWhere(
        (p) => p.room == RoomId.kitchen && p.itemId == 'classic_fridge',
      );
      const size = Size(400, 460);
      await tester.binding.setSurfaceSize(size);

      var fridgeTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RoomViewport(
              controller: controller,
              onTapFridge: () => fridgeTapped = true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      final iso = IsoMath.fitRoom(size);
      final s = iso.tileWidth / 54.0;
      final tapPoint = iso.footprintCenter(
        fridge.gridX.toDouble(),
        fridge.gridY.toDouble(),
        1,
        1,
        z: 26 * s,
      );
      await tester.tapAt(tapPoint);
      await tester.pump(const Duration(milliseconds: 50));
      expect(fridgeTapped, isTrue);

      await tester.binding.setSurfaceSize(null);
      controller.dispose();
    });
  });

  group('ItemSpriteRegistry & v4 sprite rendering', () {
    test('allItemIds has exactly 76 unique entries covering catalogs and containers', () {
      const containerIds = [
        'container_egg_tray',
        'container_crisper_bin',
        'container_freezer_tub',
        'container_milk_caddy',
        'container_glass_jar',
        'container_tupperware',
      ];
      final all = ItemSpriteRegistry.allItemIds;
      expect(all.length, equals(76));
      final unique = all.toSet();
      expect(unique.length, equals(76));

      for (final item in FurnitureCatalog.all) {
        expect(unique.contains(item.id), isTrue, reason: 'Missing furniture ${item.id}');
      }
      for (final item in AppliancesCatalog.all) {
        expect(unique.contains(item.id), isTrue, reason: 'Missing appliance ${item.id}');
      }
      for (final item in GroceryCatalog.all) {
        expect(unique.contains(item.id), isTrue, reason: 'Missing grocery ${item.id}');
      }
      for (final id in containerIds) {
        expect(unique.contains(id), isTrue, reason: 'Missing container $id');
      }
      expect(
        FurnitureCatalog.all.length +
            AppliancesCatalog.all.length +
            GroceryCatalog.all.length +
            containerIds.length,
        equals(76),
      );
    });

    test('FurniturePainter renders spriteOverride across rug, wall, pendant, lamp, desk, and watered plant', () async {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(const Rect.fromLTWH(0, 0, 32, 32), Paint()..color = CozyPalette.sage);
      final sprite = await rec.endRecording().toImage(32, 32);

      final iso = IsoMath.fitRoom(const Size(390, 440));
      final outRec = ui.PictureRecorder();
      final out = Canvas(outRec);

      expect(
        FurniturePainter.paintItem(
          out,
          iso,
          iconKey: 'rug',
          itemId: 'woven_rug',
          gx: 1,
          gy: 1,
          width: 1,
          height: 1,
          primary: CozyPalette.cream,
          accent: CozyPalette.honeyWood,
          timeSeconds: 1.0,
          spriteOverride: sprite,
        ),
        isNull,
      );
      expect(
        FurniturePainter.paintItem(
          out,
          iso,
          iconKey: 'fairy_lights',
          itemId: 'fairy_lights_garland',
          gx: 1,
          gy: 0,
          width: 1,
          height: 1,
          primary: CozyPalette.warmAmber,
          accent: CozyPalette.honeyWood,
          timeSeconds: 1.0,
          emitsWarmLight: true,
          isLit: true,
          spriteOverride: sprite,
        ),
        isNotNull,
      );
      expect(
        FurniturePainter.paintItem(
          out,
          iso,
          iconKey: 'floor_lamp',
          itemId: 'warm_floor_lamp',
          gx: 4,
          gy: 1,
          width: 1,
          height: 1,
          primary: CozyPalette.warmAmber,
          accent: CozyPalette.honeyWood,
          timeSeconds: 1.0,
          emitsWarmLight: true,
          isLit: false,
          spriteOverride: sprite,
        ),
        isNull,
      );
      expect(
        FurniturePainter.paintItem(
          out,
          iso,
          iconKey: 'table_lamp',
          itemId: 'pendant_glow_lamp',
          gx: 2,
          gy: 2,
          width: 1,
          height: 1,
          primary: CozyPalette.warmAmber,
          accent: CozyPalette.honeyWood,
          timeSeconds: 1.0,
          emitsWarmLight: true,
          isLit: true,
          spriteOverride: sprite,
        ),
        isNotNull,
      );
      expect(
        FurniturePainter.paintItem(
          out,
          iso,
          iconKey: 'desk',
          itemId: 'cozy_desk',
          gx: 3,
          gy: 1,
          width: 1,
          height: 1,
          primary: CozyPalette.honeyWood,
          accent: CozyPalette.cocoaInk,
          timeSeconds: 1.0,
          rotationQuarterTurns: 1,
          hasLaptopOverlay: true,
          spriteOverride: sprite,
        ),
        isNotNull,
      );
      FurniturePainter.paintItem(
        out,
        iso,
        iconKey: 'plant_monstera',
        itemId: 'monstera_pot',
        gx: 0,
        gy: 4,
        width: 1,
        height: 1,
        primary: CozyPalette.leafGreen,
        accent: CozyPalette.terracotta,
        timeSeconds: 1.0,
        isWatered: true,
        spriteOverride: sprite,
      );
      FurniturePainter.drawRoboWalisAt(
        out,
        const Offset(120, 220),
        iso.tileWidth,
        1.0,
        spriteOverride: sprite,
      );

      outRec.endRecording().dispose();
      sprite.dispose();
    });

    testWidgets('ItemArtwork mounts cleanly with optional background container', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                ItemArtwork(itemId: 'classic_fridge', size: 64),
                ItemArtwork(
                  itemId: 'missing_item_id',
                  size: 48,
                  backgroundColor: CozyPalette.creamWarm,
                  fallbackEmoji: '🍅',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ItemArtwork), findsNWidgets(2));
      expect(find.text('🍅'), findsOneWidget);
    });
  });

  group('Rendering v5.0.0 upgrades', () {
    test('CharacterPainter.truncateGraphemes never splits emojis', () {
      const text = 'Hi 👋🏽 mama! 🏡🍲✨';
      final truncated = CharacterPainter.truncateGraphemes(text, 6);
      expect(truncated.characters.length, equals(6));
      expect(truncated.endsWith('…'), isTrue);
      // Should keep complete waving hand + skin tone modifier intact
      expect(truncated, contains('👋🏽'));
    });

    test('LightingOverlay backdropColors and windowSkyColors are continuous at 7:00 AM', () {
      final (bTopBefore, bBotBefore) = LightingOverlay.backdropColors(419, 0.85);
      final (bTopAt, bBotAt) = LightingOverlay.backdropColors(420, 0.85);
      final (bTopAfter, bBotAfter) = LightingOverlay.backdropColors(421, 0.85);
      expect((bTopAt.r - bTopBefore.r).abs(), lessThan(0.02));
      expect((bTopAt.g - bTopBefore.g).abs(), lessThan(0.02));
      expect((bBotAt.b - bBotBefore.b).abs(), lessThan(0.02));
      expect((bTopAfter.r - bTopAt.r).abs(), lessThan(0.02));
      expect((bBotAfter.g - bBotAt.g).abs(), lessThan(0.02));

      final (wBefore, _) = LightingOverlay.windowSkyColors(389);
      final (wAt, _) = LightingOverlay.windowSkyColors(390);
      expect((wAt.r - wBefore.r).abs(), lessThan(0.03));
      expect((wAt.g - wBefore.g).abs(), lessThan(0.03));
    });

    test('LightingOverlay respects LampAnchor.color tinting', () async {
      Future<(int, int, int)> sampleRgb(Color tint) async {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        const size = Size(120, 120);
        canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF1E1E2A));
        LightingOverlay.paintRoomLighting(
          canvas,
          size,
          minuteOfDay: 1380,
          daylightFactor: 0.0,
          nightWarmth: 1.0,
          timeSeconds: 0.0,
          lampAnchors: [
            LampAnchor(position: const Offset(60, 60), radius: 50, color: tint, strength: 0.9),
          ],
        );
        final img = await recorder.endRecording().toImage(120, 120);
        final data = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final off = (60 * 120 + 95) * 4; // outer halo ring
        final rgb = (data.getUint8(off), data.getUint8(off + 1), data.getUint8(off + 2));
        img.dispose();
        return rgb;
      }

      final (_, _, blueWhenCool) = await sampleRgb(const Color(0xFF66CCFF));
      final (_, _, blueWhenWarm) = await sampleRgb(const Color(0xFFFFB24F));
      expect(blueWhenCool, greaterThan(blueWhenWarm + 15));
    });

    test('RoomActorController A* routes around appliances, clamps bounds, and runs Paolo arrival burst', () {
      final controller = GameController();
      final actors = RoomActorController();
      actors.update(0.016, controller, 0.0);

      // Out-of-bounds manual walk clamps strictly to 0..5 range
      actors.walkMomTo(9.9, -4.2);
      for (var i = 0; i < 80; i++) {
        actors.update(0.08, controller, i * 0.08);
      }
      expect(actors.momX, inInclusiveRange(0.0, 5.99));
      expect(actors.momY, inInclusiveRange(0.0, 5.99));

      // Tapping Milo triggers waving pose
      actors.notifyToddlerTapped();
      actors.update(0.05, controller, 1.0);
      expect(actors.toddlerPose, equals(ToddlerPose.waving));

      // New chore activities map to distinct poses
      controller.setMomActivity(MomActivity.washingDishes, targetGrid: (1.8, 1.5));
      for (var i = 0; i < 50; i++) {
        actors.update(0.08, controller, 2.0 + i * 0.08);
      }
      expect(actors.momPose, equals(CharacterPose.washingDishes));

      controller.setMomActivity(MomActivity.tidyingToys, targetGrid: (2.8, 3.8));
      for (var i = 0; i < 50; i++) {
        actors.update(0.08, controller, 6.0 + i * 0.08);
      }
      expect(actors.momPose, equals(CharacterPose.tidyingToys));

      // Paolo returningHome keeps work outfit until arriving home, then drops bag + heart burst + waves
      controller.debugSetMinuteOfDay(1020);
      actors.update(0.05, controller, 10.0);
      expect(actors.husbandCarryingBag, isTrue);
      expect(actors.husbandWearingWorkOutfit, isTrue);
      expect(actors.toddlerPose, equals(ToddlerPose.waving));

      for (var i = 0; i < 25; i++) {
        actors.update(0.08, controller, 10.1 + i * 0.08);
      }
      expect(actors.husbandCarryingBag, isFalse);
      expect(actors.husbandWearingWorkOutfit, isFalse);
      expect(actors.husbandPose, equals(CharacterPose.waving));
      expect(actors.consumePendingHeartBursts(), isNotEmpty);

      // Room-specific idle routines for Paolo
      controller.debugSetMinuteOfDay(1100); // eveningHome
      controller.setActiveRoom(RoomId.living);
      actors.update(0.1, controller, 20.0);
      expect(actors.husbandPose, equals(CharacterPose.readingBook));
      controller.setActiveRoom(RoomId.kitchen);
      actors.update(0.1, controller, 20.1);
      expect(actors.husbandPose, equals(CharacterPose.sippingKape));
      controller.setActiveRoom(RoomId.bedroom);
      actors.update(0.1, controller, 20.2);
      expect(actors.husbandPose, equals(CharacterPose.idle));

      controller.dispose();
    });

    test('FurniturePainter small surface tiers and ceiling pendant overlay pass', () async {
      expect(FurniturePainter.isSmallSurfaceItem('table_lamp_peach'), isTrue);
      expect(FurniturePainter.isSmallSurfaceItem('rice_cooker'), isTrue);
      expect(FurniturePainter.isSmallSurfaceItem('air_fryer'), isTrue);
      expect(FurniturePainter.isSmallSurfaceItem('classic_fridge'), isFalse);
      expect(FurniturePainter.surfaceElevationFor('cozy_desk', 1.0), greaterThan(0));
      expect(FurniturePainter.surfaceElevationFor('nightstand_rattan', 1.0), greaterThan(0));
      expect(FurniturePainter.surfaceElevationFor('prep_counter', 1.0), greaterThan(0));

      final iso = IsoMath.fitRoom(const Size(390, 440));
      final rec = ui.PictureRecorder();
      final anchor = FurniturePainter.paintPendantOverlay(
        Canvas(rec),
        iso,
        gx: 4,
        gy: 0,
        primary: CozyPalette.warmAmber,
        accent: CozyPalette.honeyWood,
        timeSeconds: 1.5,
        isLit: true,
        breezeMultiplier: 2.0,
      );
      expect(anchor, isNotNull);
      rec.endRecording().dispose();
    });

    test('IsometricRoomPainter shouldRepaint catches all v5 flags', () {
      final controller = GameController();
      final base = IsometricRoomPainter(
        state: controller.state,
        hasLaptop: false,
        hasAutoClean: false,
        daylightFactor: 0.8,
        timeSeconds: 1.0,
      );

      expect(
        IsometricRoomPainter(
          state: controller.state,
          hasLaptop: false,
          hasAutoClean: false,
          daylightFactor: 0.8,
          timeSeconds: 1.0,
          toddlerFacingLeft: true,
        ).shouldRepaint(base),
        isTrue,
      );
      expect(
        IsometricRoomPainter(
          state: controller.state,
          hasLaptop: false,
          hasAutoClean: false,
          daylightFactor: 0.8,
          timeSeconds: 1.0,
          husbandFacingLeft: true,
        ).shouldRepaint(base),
        isTrue,
      );
      expect(
        IsometricRoomPainter(
          state: controller.state,
          hasLaptop: false,
          hasAutoClean: false,
          daylightFactor: 0.8,
          timeSeconds: 1.0,
          husbandCarryingBag: true,
        ).shouldRepaint(base),
        isTrue,
      );
      expect(
        IsometricRoomPainter(
          state: controller.state,
          hasLaptop: false,
          hasAutoClean: false,
          daylightFactor: 0.8,
          timeSeconds: 1.0,
          zenMode: true,
        ).shouldRepaint(base),
        isTrue,
      );
      expect(
        IsometricRoomPainter(
          state: controller.state,
          hasLaptop: false,
          hasAutoClean: false,
          daylightFactor: 0.8,
          timeSeconds: 1.0,
          weather: WeatherKind.rainy,
        ).shouldRepaint(base),
        isTrue,
      );
      expect(
        IsometricRoomPainter(
          state: controller.state,
          hasLaptop: false,
          hasAutoClean: false,
          daylightFactor: 0.8,
          timeSeconds: 1.0,
          isLampLit: (_) => false,
        ).shouldRepaint(base),
        isTrue,
      );
      controller.dispose();
    });

    testWidgets('RoomViewport supports zenMode, rainy weather across rooms, and balcony sky parity', (tester) async {
      final controller = GameController();
      await tester.binding.setSurfaceSize(const Size(390, 440));
      for (final room in [RoomId.living, RoomId.kitchen, RoomId.balcony]) {
        controller.setActiveRoom(room);
        for (final w in WeatherKind.values) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: RoomViewport(
                  controller: controller,
                  zenMode: w == WeatherKind.rainy,
                  buildMode: w == WeatherKind.breezy,
                ),
              ),
            ),
          );
          final painter = IsometricRoomPainter(
            state: controller.state.copyWith(weather: w),
            hasLaptop: true,
            hasAutoClean: true,
            daylightFactor: w == WeatherKind.sunny ? 0.9 : 0.2,
            timeSeconds: 2.3,
            zenMode: w == WeatherKind.rainy,
            weather: w,
            momBubble: 'Fresh warm sinigang! 🍲✨',
            husbandBubble: 'Nandito na ako! 🏡',
            toddlerBathing: true,
          );
          final rec = ui.PictureRecorder();
          painter.paint(Canvas(rec), const Size(390, 440));
          rec.endRecording().dispose();
          await tester.pump(const Duration(milliseconds: 60));
        }
      }
      await tester.binding.setSurfaceSize(null);
      controller.dispose();
    });
  });
}
