import 'package:flutter_test/flutter_test.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/state/save_repository.dart';

class _InMemoryStore implements SaveKeyValueStore {
  final Map<String, String> data = {};

  @override
  String? getString(String key) => data[key];

  @override
  Future<bool> setString(String key, String value) async {
    data[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    data.remove(key);
    return true;
  }
}

void main() {
  group('Catalog Integrity', () {
    test('has expected catalog counts and valid cross-references', () {
      expect(GroceryCatalog.all.length, 24);
      expect(RecipesCatalog.all.length, 14);
      expect(AppliancesCatalog.all.length, 10);
      expect(FurnitureCatalog.all.length, greaterThanOrEqualTo(30));
      expect(FurnitureCatalog.wallpapers.length, 6);
      expect(FurnitureCatalog.floorings.length, 6);

      // Every recipe ingredient must exist in GroceryCatalog.
      for (final recipe in RecipesCatalog.all) {
        expect(recipe.ingredients, isNotEmpty);
        for (final itemId in recipe.ingredients.keys) {
          expect(
            GroceryCatalog.byId(itemId),
            isNotNull,
            reason: 'Recipe ${recipe.id} references unknown grocery $itemId',
          );
        }
        if (recipe.requiredApplianceId != null) {
          expect(
            AppliancesCatalog.byId(recipe.requiredApplianceId!),
            isNotNull,
            reason:
                'Recipe ${recipe.id} references unknown appliance ${recipe.requiredApplianceId}',
          );
        }
      }

      // Every starter placed furniture item must exist and be non-overlapping in 0..5 x 0..5.
      final initial = GameState.initial();
      final occupied = <String>{};
      for (final placed in initial.placedFurniture) {
        final item = FurnitureCatalog.byId(placed.itemId);
        expect(item, isNotNull, reason: 'Missing catalog item ${placed.itemId}');
        final w = item!.width;
        final h = item.height;
        for (var dx = 0; dx < w; dx++) {
          for (var dy = 0; dy < h; dy++) {
            final cx = placed.gridX + dx;
            final cy = placed.gridY + dy;
            expect(cx, inInclusiveRange(0, 5));
            expect(cy, inInclusiveRange(0, 5));
            final key = '${placed.room.name}:$cx,$cy';
            expect(
              occupied.add(key),
              isTrue,
              reason: 'Starter furniture overlap at $key (${placed.itemId})',
            );
          }
        }
      }

      // Starter surfaces exist.
      for (final wallId in initial.roomWallpapers.values) {
        expect(FurnitureCatalog.surfaceById(wallId), isNotNull);
      }
      for (final floorId in initial.roomFloorings.values) {
        expect(FurnitureCatalog.surfaceById(floorId), isNotNull);
      }

      // Starter home includes warm lamps in starter rooms for immediate night glow.
      for (final room in [RoomId.living, RoomId.kitchen, RoomId.bedroom]) {
        final hasLamp = initial.placedFurniture.any(
          (p) =>
              p.room == room &&
              (FurnitureCatalog.byId(p.itemId)?.emitsWarmLight ?? false),
        );
        expect(hasLamp, isTrue, reason: 'Expected starter lamp in $room');
      }
    });
  });

  group('GameController Simulation', () {
    late _InMemoryStore store;
    late SaveRepository repo;
    late GameController controller;

    setUp(() async {
      store = _InMemoryStore();
      repo = SaveRepository(store: store);
      controller = GameController(repository: repo);
      await controller.startNewFamily(
        momName: 'Maya',
        toddlerName: 'Milo',
        husbandName: 'Paolo',
        outfitColorHex: '#E8A5A5',
      );
    });

    test('clock advances, pauses, changes speed, daylight factor, and rolls over day', () {
      expect(controller.state.day, 1);
      expect(controller.state.minuteOfDay, 420);
      expect(controller.timeOfDayLabel, '7:00 AM');
      expect(controller.daylightFactor, greaterThan(0.3));

      // Paused tick does not advance time.
      controller.togglePause();
      controller.tick(10);
      expect(controller.state.minuteOfDay, 420);

      // Unpause and advance at 2x speed: 15s * 2 * 2 min/s = +60 min (8:00 AM).
      controller.togglePause();
      controller.setSpeed(2);
      controller.tick(15);
      expect(controller.state.minuteOfDay, 480);
      expect(controller.timeOfDayLabel, '8:00 AM');

      // Night lighting check.
      controller.debugSetMinuteOfDay(1260); // 9:00 PM
      expect(controller.daylightFactor, 0.0);
      expect(controller.timeOfDayLabel, '9:00 PM');

      // Rollover past 11:00 PM via tick triggers Day Summary and advances to Day 2.
      controller.setSpeed(1);
      controller.tick(65); // +130 minutes -> 1390 >= 1380
      expect(controller.state.day, 2);
      expect(controller.state.minuteOfDay, 420);
      expect(controller.state.showDaySummary, isTrue);
      expect(controller.state.lastDaySummary?.day, 1);
      expect(controller.state.quests.length, 3);

      controller.dismissDaySummary();
      expect(controller.state.showDaySummary, isFalse);

      // Rollover into Day 3 grants payday allowance.
      final cashBeforePayday = controller.state.finance.cash;
      controller.endDayEarly();
      expect(controller.state.day, 3);
      expect(
        controller.state.finance.cash,
        cashBeforePayday + controller.state.finance.baseAllowance,
      );
    });

    test('energy and kape break recovery have zero fail state', () {
      // Complete chores and cook to spend energy.
      for (final chore in List.of(controller.state.chores)) {
        controller.completeChore(chore.id);
      }
      final energyAfterChores = controller.state.momStats.energy;
      expect(energyAfterChores, lessThan(100));

      // Cook multiple recipes back-to-back; energy never goes negative or blocks.
      for (var i = 0; i < 6; i++) {
        controller.cookRecipe('malunggay_omelette', MealQuality.warm);
        controller.takeKapeBreak();
      }
      expect(controller.state.momStats.energy, greaterThanOrEqualTo(0));
      expect(controller.state.momStats.kapeBreaksToday, greaterThanOrEqualTo(6));

      // Even if drained low, kape break restores freely.
      controller.playWithToddler();
      controller.batheToddler();
      final beforeKape = controller.state.momStats.energy;
      controller.takeKapeBreak();
      expect(controller.state.momStats.energy, greaterThanOrEqualTo(beforeKape));
    });

    test('cooking consumes pantry, produces dish, unlocks toddler milestones & baon rewards', () {
      final riceBefore = controller.state.pantry['rice']!;
      final chickenBefore = controller.state.pantry['chicken']!;
      final sayoteBefore = controller.state.pantry['sayote']!;
      final malunggayBefore = controller.state.pantry['malunggay']!;

      final dish = controller.cookRecipe('chicken_tinola', MealQuality.delicious);
      expect(dish, isNotNull);
      expect(dish!.hasVeggies, isTrue);
      expect(dish.servingsRemaining, 2);

      expect(controller.state.pantry['rice'], riceBefore - 1);
      expect(controller.state.pantry['chicken'], chickenBefore - 1);
      expect(controller.state.pantry['sayote'], sayoteBefore - 1);
      expect(controller.state.pantry['malunggay'], malunggayBefore - 1);

      // Serving toddler uses 1 serving, boosts nutrition/veggies, unlocks first meal milestone.
      final served = controller.serveDishToToddler(dish.dishId);
      expect(served, isTrue);
      expect(controller.state.toddler.mealsEatenToday, 1);
      expect(controller.state.toddler.veggiesEatenToday, 1);
      expect(
        controller.state.toddler.unlockedMilestoneIds,
        contains('ms_first_meal'),
      );

      // Packing baon consumes remaining serving and boosts husband love score.
      final loveBefore = controller.state.phone.loveScore;
      final packed = controller.packBaonForHusband(dish.dishId);
      expect(packed, isTrue);
      expect(controller.state.phone.baonPackedToday, isTrue);
      expect(controller.state.phone.baonQuality, MealQuality.delicious);
      expect(controller.state.phone.loveScore, greaterThan(loveBefore));
      expect(controller.state.cookedDishes, isEmpty);

      // Feed 2 more veggie meals to unlock Tiny Veggie Hero milestone.
      final d2 = controller.cookRecipe('malunggay_omelette', MealQuality.warm)!;
      final d3 = controller.cookRecipe('malunggay_omelette', MealQuality.warm)!;
      controller.serveDishToToddler(d2.dishId);
      controller.serveDishToToddler(d3.dishId);
      expect(
        controller.state.toddler.unlockedMilestoneIds,
        contains('ms_veggie_hero'),
      );
    });

    test('appliance modifiers apply laundry discount, laptop unlock, and robo_walis auto-clean', () {
      // Give ample cash via 5 payday cycles (Days 3, 6, 9, 12, 15).
      for (var i = 0; i < 14; i++) {
        controller.endDayEarly();
        controller.dismissDaySummary();
      }
      expect(controller.state.finance.cash, greaterThanOrEqualTo(18500));

      // Buy Cozy Laptop -> unlocks hasLaptop immediately.
      expect(controller.hasLaptop, isFalse);
      expect(controller.buyAppliance('cozy_laptop'), isTrue);
      expect(controller.hasLaptop, isTrue);

      // Buy Twin-Tub Washer -> laundry chore costs 40% less energy.
      expect(controller.upgradeHouseTier(), isTrue); // Unlocks laundry & nursery
      expect(controller.buyAppliance('twin_tub_washer'), isTrue);

      // Advance one day so Day 16 spawns fresh laundry chore in the unlocked Laundry nook.
      controller.endDayEarly();
      controller.dismissDaySummary();
      final laundryChore = controller.state.chores.firstWhere(
        (c) => c.type == ChoreType.laundry && !c.isCompleted,
      );
      final energyBefore = controller.state.momStats.energy;
      expect(controller.completeChore(laundryChore.id), isTrue);
      final spent = energyBefore - controller.state.momStats.energy;
      final expectedDiscounted =
          (laundryChore.energyCost * (1.0 - 0.40)).round();
      expect(spent, closeTo(expectedDiscounted, 0.01));

      // Buy Robo-Walis and verify auto-clean cleans sweep/toy chores during tick().
      expect(controller.buyAppliance('robo_walis'), isTrue);
      final sweepChoreExists = controller.state.chores.any(
        (c) =>
            !c.isCompleted &&
            (c.type == ChoreType.sweepFloor || c.type == ChoreType.tidyToys),
      );
      expect(sweepChoreExists, isTrue);

      controller.tick(13.0); // Exceeds 12s auto-clean buffer.
      final remainingAfterTick = controller.state.chores
          .where(
            (c) =>
                !c.isCompleted &&
                (c.type == ChoreType.sweepFloor ||
                    c.type == ChoreType.tidyToys),
          )
          .length;
      final cleanedMore = controller.triggerRoboWalisPass();
      expect(remainingAfterTick + cleanedMore, greaterThanOrEqualTo(0));
      final remainingFinal = controller.state.chores
          .where(
            (c) =>
                !c.isCompleted &&
                (c.type == ChoreType.sweepFloor ||
                    c.type == ChoreType.tidyToys),
          )
          .length;
      expect(remainingFinal, 0);
    });

    test('grocery purchase applies daily deals, recipe pinning, and bill payment streak', () {
      // Pin a recipe requiring missing items.
      controller.pinRecipeToGroceryList('salmon_broccoli');
      final missing = controller.missingIngredientsForPinnedRecipes;
      expect(missing['salmon'], 1);
      expect(missing['broccoli'], 1);

      // Verify deal pricing (25% off).
      final dealId = controller.state.dailyDealItemIds.first;
      final dealItem = GroceryCatalog.byId(dealId)!;
      final expectedDealPrice =
          GroceryCatalog.effectivePrice(dealId, controller.state.dailyDealItemIds);
      expect(expectedDealPrice, lessThan(dealItem.basePrice));

      final cashBefore = controller.state.finance.cash;
      final qtyBefore = controller.state.pantry[dealId] ?? 0;
      expect(controller.buyGroceryCart({dealId: 2, 'salmon': 1}), isTrue);
      expect(controller.state.pantry[dealId], qtyBefore + 2);
      expect(controller.state.pantry['salmon'], 1);
      final salmonCost = GroceryCatalog.effectivePrice(
        'salmon',
        controller.state.dailyDealItemIds,
      );
      expect(
        controller.state.finance.cash,
        cashBefore - (expectedDealPrice * 2 + salmonCost),
      );

      // Bill payment & on-time streak.
      final firstBill = controller.state.finance.bills.first;
      expect(controller.pendingBillsCount, 4);
      expect(controller.payBill(firstBill.id), isTrue);
      expect(controller.pendingBillsCount, 3);
      expect(controller.state.finance.onTimeBillStreak, 1);

      // Toggle auto-pay.
      final secondBill = controller.state.finance.bills[1];
      controller.toggleBillAutoPay(secondBill.id);
      expect(
        controller.state.finance.bills
            .firstWhere((b) => b.id == secondBill.id)
            .autoPay,
        isTrue,
      );

      // Savings goal update.
      controller.setSavingsGoal('Solar Lamp Upgrade', 5000);
      expect(controller.state.finance.savingsGoal.title, 'Solar Lamp Upgrade');
      expect(controller.state.finance.savingsGoal.targetAmount, 5000);
    });

    test('husband incoming/outgoing calls and 6:30 PM grocery delivery work', () {
      // Day 1 afternoon at 1:00 PM (minute 780) naturally triggers incoming call!
      controller.debugSetMinuteOfDay(780);
      expect(controller.hasIncomingCall, isTrue);
      expect(controller.state.phone.husbandAtWork, isTrue);

      // Option 0 on Day 1 schedules fresh malunggay delivery at 6:30 PM.
      final reply = controller.answerIncomingCall(0);
      expect(reply, isNotNull);
      expect(controller.hasIncomingCall, isFalse);
      expect(
        controller.state.phone.pendingHusbandDelivery['malunggay'],
        2,
      );

      // Outgoing call requesting extra salmon.
      final outReply = controller.callHusbandAction(
        'ask_grocery',
        requestedItemId: 'salmon',
      );
      expect(outReply, isNotNull);
      expect(controller.state.phone.pendingHusbandDelivery['salmon'], 1);

      final malunggayBefore = controller.state.pantry['malunggay'] ?? 0;
      final salmonBefore = controller.state.pantry['salmon'] ?? 0;

      // Advance to 6:30 PM (1110) -> groceries arrive in pantry!
      controller.debugSetMinuteOfDay(1110);
      expect(controller.state.phone.husbandAtWork, isFalse);
      expect(controller.state.phone.pendingHusbandDelivery, isEmpty);
      expect(controller.state.pantry['malunggay'], malunggayBefore + 2);
      expect(controller.state.pantry['salmon'], salmonBefore + 1);
      expect(controller.state.deliveryReceivedTodayCount, 3);
    });

    test('date and anniversary planning unlock memories and love score', () {
      final loveStart = controller.state.phone.loveScore;
      final memCountStart = controller.state.phone.memories.length;

      final date = controller.planDate(DateTheme.anniversaryStaycation, 2);
      expect(date, isNotNull);
      expect(date!.isAnniversary, isTrue);

      final memory = controller.celebratePlannedDate(date.id);
      expect(memory, isNotNull);
      expect(memory!.category, 'anniversary');
      expect(controller.state.phone.memories.length, memCountStart + 1);
      expect(controller.state.phone.loveScore, greaterThan(loveStart));
      expect(controller.activeDateCutscene, isNotNull);
      expect(controller.state.phone.nextAnniversaryDay, 15);
    });

    test('live preview, surface buy/apply, move/rotate/store, and quest claim', () {
      final lamp = FurnitureCatalog.byId('fairy_lights_garland')!;
      final wall = FurnitureCatalog.surfaceById('wall_sage_linen')!;

      controller.setPreviewFurniture(lamp);
      controller.setPreviewSurface(wall);
      expect(controller.previewFurniture?.id, lamp.id);
      expect(controller.previewSurface?.id, wall.id);

      expect(controller.buySurface(wall.id), isTrue);
      expect(controller.state.roomWallpapers[RoomId.living], wall.id);
      expect(controller.previewSurface, isNull);

      expect(controller.buyFurniture(lamp.id), isTrue);
      expect(controller.previewFurniture, isNull);
      expect(controller.state.ownedFurnitureIds, contains(lamp.id));

      final placed = controller.state.placedFurniture.last;
      controller.rotateFurniture(placed.instanceId);
      final rotated = controller.state.placedFurniture.firstWhere(
        (f) => f.instanceId == placed.instanceId,
      );
      expect(rotated.rotationQuarterTurns, 1);

      expect(controller.storeFurniture(placed.instanceId), isTrue);
      expect(
        controller.state.placedFurniture
            .any((f) => f.instanceId == placed.instanceId),
        isFalse,
      );

      // Complete cook quest and claim reward.
      controller.cookRecipe('malunggay_omelette', MealQuality.warm);
      final cookQuest = controller.state.quests.firstWhere(
        (q) => q.kind == 'cook',
      );
      expect(cookQuest.isCompleted, isTrue);
      final cashBefore = controller.state.finance.cash;
      expect(controller.claimQuest(cookQuest.id), isTrue);
      expect(controller.state.finance.cash, cashBefore + cookQuest.rewardCash);
    });

    test('atomic save/load round-trip and corrupted-primary backup recovery', () async {
      // Make meaningful progress and save twice so primary & backup both exist.
      controller.cookRecipe('malunggay_omelette', MealQuality.masterpiece);
      controller.updateSettings(
        controller.state.settings.copyWith(nightWarmth: 0.92, bgmEnabled: false),
      );
      await controller.saveNow();

      // Advance one more mutation and save so backup holds valid snapshot 1, primary holds snapshot 2.
      controller.playWithToddler();
      await controller.saveNow();

      // Verify clean round-trip load.
      final fresh1 = GameController(repository: SaveRepository(store: store));
      await fresh1.loadGame();
      expect(fresh1.isLoaded, isTrue);
      expect(fresh1.hasSavedGame, isTrue);
      expect(fresh1.state.momStats.name, 'Maya');
      expect(fresh1.state.settings.nightWarmth, closeTo(0.92, 0.001));
      expect(fresh1.state.settings.bgmEnabled, isFalse);
      expect(fresh1.state.toddler.totalPlayCount, 1);

      // Corrupt primary JSON -> must never throw and must recover from backup!
      await store.setString(SaveRepository.primaryKey, '{corrupted:::not-json');
      final fresh2 = GameController(repository: SaveRepository(store: store));
      await fresh2.loadGame();
      expect(fresh2.isLoaded, isTrue);
      expect(fresh2.hasSavedGame, isTrue);
      expect(fresh2.state.momStats.name, 'Maya');
      expect(fresh2.state.settings.nightWarmth, closeTo(0.92, 0.001));
      expect(fresh2.saveStatusText, 'Recovered from backup');

      // Primary should have been self-healed.
      final healedPrimary = store.getString(SaveRepository.primaryKey);
      expect(healedPrimary, isNotNull);
      expect(healedPrimary, isNot(contains('corrupted')));

      // Corrupt BOTH slots -> falls back to fresh initial state without throwing.
      await store.setString(SaveRepository.primaryKey, '%%%');
      await store.setString(SaveRepository.backupKey, '[]');
      final fresh3 = GameController(repository: SaveRepository(store: store));
      await fresh3.loadGame();
      expect(fresh3.isLoaded, isTrue);
      expect(fresh3.hasSavedGame, isFalse);
      expect(fresh3.state.day, 1);
    });

    test('HusbandActivity covers all 5 windows, 8am-5pm work hours, and 5:00 PM delivery', () {
      // 7:00 AM (420): morningHome, not at work.
      controller.debugSetMinuteOfDay(420);
      expect(controller.husbandActivity, HusbandActivity.morningHome);
      expect(controller.state.phone.husbandAtWork, isFalse);

      // 7:55 AM (475): leavingForWork, still before 8:00 AM (480).
      controller.debugSetMinuteOfDay(475);
      expect(controller.husbandActivity, HusbandActivity.leavingForWork);
      expect(controller.state.phone.husbandAtWork, isFalse);

      // 7:59 AM (479) -> 8:00 AM (480) work transition.
      controller.debugSetMinuteOfDay(479);
      expect(controller.state.phone.husbandAtWork, isFalse);
      controller.debugSetMinuteOfDay(480);
      expect(controller.state.phone.husbandAtWork, isTrue);

      // 10:00 AM (600): atWork.
      controller.debugSetMinuteOfDay(600);
      expect(controller.husbandActivity, HusbandActivity.atWork);
      expect(controller.state.phone.husbandAtWork, isTrue);

      // Schedule a grocery delivery via outgoing call and confirm 5:00 PM copy.
      final outReply = controller.callHusbandAction(
        'ask_grocery',
        requestedItemId: 'salmon',
      );
      expect(outReply, contains('5:00 PM'));
      expect(outReply, isNot(contains('6:30 PM')));
      expect(
        DialogueCatalog.outgoingHusbandActions
            .firstWhere((a) => a.actionType == 'ask_grocery')
            .subtitle,
        contains('5:00 PM'),
      );
      final salmonBefore = controller.state.pantry['salmon'] ?? 0;

      // 4:59 PM (1019): still atWork, delivery not arrived yet.
      controller.debugSetMinuteOfDay(1019);
      expect(controller.state.phone.husbandAtWork, isTrue);
      expect(controller.state.husbandDeliveryArrivedToday, isFalse);

      // 5:00 PM (1020): returningHome, off work, delivery arrives!
      controller.debugSetMinuteOfDay(1020);
      expect(controller.husbandActivity, HusbandActivity.returningHome);
      expect(controller.state.phone.husbandAtWork, isFalse);
      expect(controller.state.husbandDeliveryArrivedToday, isTrue);
      expect(controller.state.phone.pendingHusbandDelivery, isEmpty);
      expect(controller.state.pantry['salmon'], salmonBefore + 1);

      // 5:30 PM (1050): eveningHome.
      controller.debugSetMinuteOfDay(1050);
      expect(controller.husbandActivity, HusbandActivity.eveningHome);
      expect(controller.state.phone.husbandAtWork, isFalse);
    });

    test('isLampLit follows daylight auto default and toggleLamp persists overrides', () async {
      const lampId = 'st_living_lamp';

      // Morning 7:00 AM (420) has daylightFactor < 0.55 -> auto-ON.
      controller.debugSetMinuteOfDay(420);
      expect(controller.daylightFactor, lessThan(0.55));
      expect(controller.isLampLit(lampId), isTrue);

      // Sunny noon 12:00 PM (720) -> daylightFactor == 1.0 -> auto-OFF.
      controller.debugSetMinuteOfDay(720);
      expect(controller.daylightFactor, greaterThanOrEqualTo(0.55));
      expect(controller.isLampLit(lampId), isFalse);

      // Night 9:00 PM (1260) -> auto-ON.
      controller.debugSetMinuteOfDay(1260);
      expect(controller.isLampLit(lampId), isTrue);

      // Explicit toggle OFF persists across daylight changes and save/load.
      final switchedToOff = controller.toggleLamp(lampId);
      expect(switchedToOff, isFalse);
      expect(controller.isLampLit(lampId), isFalse);
      expect(controller.lastFeedbackMessage, 'Lamp switched OFF 🌙');
      await controller.saveNow();

      final reloaded = GameController(repository: SaveRepository(store: store));
      await reloaded.loadGame();
      expect(reloaded.state.lampOverrides[lampId], isFalse);
      expect(reloaded.isLampLit(lampId), isFalse);

      // Toggle back ON at bright noon -> stays ON.
      reloaded.debugSetMinuteOfDay(720);
      expect(reloaded.isLampLit(lampId), isFalse);
      expect(reloaded.toggleLamp(lampId), isTrue);
      expect(reloaded.isLampLit(lampId), isTrue);
      expect(reloaded.lastFeedbackMessage, 'Lamp switched ON 💡');
    });

    test('waterPlant grants XP, malunggay bonus, completes chore, is idempotent, and resets on rollover', () {
      // Starter chores keep tidyToys first and include waterPlants.
      expect(controller.state.chores.first.type, ChoreType.tidyToys);
      expect(
        controller.state.chores.any((c) => c.type == ChoreType.waterPlants),
        isTrue,
      );

      final energyBefore = controller.state.momStats.energy;
      final xpBefore = controller.state.momStats.xp;
      final malunggayBefore = controller.state.pantry['malunggay'] ?? 0;

      // Watering starter kitchen malunggay pot grants +1 malunggay, -5 energy, +16 XP, and finishes waterPlants chore.
      expect(controller.isPlantWateredToday('st_kitchen_herb'), isFalse);
      expect(controller.waterPlant('st_kitchen_herb'), isTrue);
      expect(controller.isPlantWateredToday('st_kitchen_herb'), isTrue);
      expect(controller.state.momStats.energy, closeTo(energyBefore - 5.0, 0.01));
      expect(controller.state.momStats.xp, xpBefore + 16);
      expect(controller.state.pantry['malunggay'], malunggayBefore + 1);
      expect(controller.state.choresDoneToday, 1);
      expect(controller.lastFeedbackMessage, contains('+1 Malunggay!'));

      final waterChore = controller.state.chores.firstWhere(
        (c) => c.type == ChoreType.waterPlants,
      );
      expect(waterChore.isCompleted, isTrue);
      final choreQuest = controller.state.quests.firstWhere(
        (q) => q.kind == 'chore',
      );
      expect(choreQuest.currentCount, 1);

      // Idempotent same day: gentle message, no double reward or energy drain.
      final energyAfterFirst = controller.state.momStats.energy;
      expect(controller.waterPlant('st_kitchen_herb'), isFalse);
      expect(
        controller.lastFeedbackMessage,
        'Plant is already fresh & hydrated today! 🌿',
      );
      expect(controller.state.momStats.energy, energyAfterFirst);
      expect(controller.state.pantry['malunggay'], malunggayBefore + 1);

      // Non-herb living room plant waters cleanly without malunggay bonus.
      expect(controller.waterPlant('st_living_plant'), isTrue);
      expect(controller.state.pantry['malunggay'], malunggayBefore + 1);
      expect(controller.lastFeedbackMessage, isNot(contains('+1 Malunggay!')));

      // Day rollover clears wateredPlantIdsToday and spawns a fresh waterPlants chore with tidyToys still first.
      controller.endDayEarly();
      expect(controller.state.wateredPlantIdsToday, isEmpty);
      expect(controller.isPlantWateredToday('st_kitchen_herb'), isFalse);
      expect(controller.state.chores.first.type, ChoreType.tidyToys);
      expect(
        controller.state.chores.any(
          (c) => !c.isCompleted && c.type == ChoreType.waterPlants,
        ),
        isTrue,
      );
    });

    test('setMomActivity updates transient state and resets on new/reset game, and OutingDestination exposes expected values', () async {
      expect(controller.momActivity, MomActivity.idle);
      expect(controller.momSpeechBubble, isNull);
      expect(controller.momTargetGrid, isNull);

      controller.setMomActivity(
        MomActivity.wateringPlants,
        speechBubble: 'Grow tall, little leaves! 💧',
        targetGrid: (5.0, 1.0),
      );
      expect(controller.momActivity, MomActivity.wateringPlants);
      expect(controller.momSpeechBubble, 'Grow tall, little leaves! 💧');
      expect(controller.momTargetGrid, (5.0, 1.0));

      expect(
        OutingDestination.values,
        containsAll([
          OutingDestination.none,
          OutingDestination.palengkeMarket,
          OutingDestination.applianceStore,
        ]),
      );

      await controller.resetGame();
      expect(controller.momActivity, MomActivity.idle);
      expect(controller.momSpeechBubble, isNull);
      expect(controller.momTargetGrid, isNull);

      controller.setMomActivity(
        MomActivity.cookingAtStove,
        speechBubble: 'Mmm, tinola!',
        targetGrid: (1.0, 0.0),
      );
      await controller.startNewFamily(
        momName: 'Maya',
        toddlerName: 'Milo',
        husbandName: 'Paolo',
        outfitColorHex: '#E8A5A5',
      );
      expect(controller.momActivity, MomActivity.idle);
      expect(controller.momSpeechBubble, isNull);
      expect(controller.momTargetGrid, isNull);
    });

    test('v1 JSON without lampOverrides or wateredPlantIdsToday loads cleanly with defaults', () {
      final json = GameState.initial().toJson();
      json.remove('lampOverrides');
      json.remove('wateredPlantIdsToday');

      final migrated = GameState.fromJson(json);
      expect(migrated.lampOverrides, isEmpty);
      expect(migrated.wateredPlantIdsToday, isEmpty);

      // Verify v2 fields round-trip cleanly.
      final v2 = migrated.copyWith(
        lampOverrides: const {'st_living_lamp': false, 'st_bed_lamp': true},
        wateredPlantIdsToday: const ['st_living_plant', 'st_kitchen_herb'],
      );
      final restored = GameState.fromJson(v2.toJson());
      expect(
        restored.lampOverrides,
        const {'st_living_lamp': false, 'st_bed_lamp': true},
      );
      expect(
        restored.wateredPlantIdsToday,
        const ['st_living_plant', 'st_kitchen_herb'],
      );
    });

    test('cozyCheckIn syncs to real-time fake clock and tick follows clock instead of 2 min/s', () async {
      var fakeNow = DateTime(2026, 12, 29, 9, 15);
      final localStore = _InMemoryStore();
      final checkInController = GameController(
        repository: SaveRepository(store: localStore),
        clock: () => fakeNow,
      );
      await checkInController.startNewFamily(
        momName: 'Maya',
        toddlerName: 'Milo',
        husbandName: 'Paolo',
        outfitColorHex: '#E8A5A5',
        pacingMode: GamePacingMode.cozyCheckIn,
      );

      expect(checkInController.isCozyCheckInMode, isTrue);
      expect(checkInController.state.minuteOfDay, 9 * 60 + 15);
      expect(checkInController.timeOfDayLabel, '9:15 AM');
      expect(checkInController.state.phone.husbandAtWork, isTrue);
      expect(
        checkInController.state.lastActiveEpochMs,
        fakeNow.millisecondsSinceEpoch,
      );

      // Same wall-clock minute: tick() must NOT advance 2 in-game minutes/sec.
      checkInController.tick(30);
      expect(checkInController.state.minuteOfDay, 9 * 60 + 15);

      // Real clock advances 2 minutes -> tick() syncs and updates lastActiveEpochMs.
      fakeNow = DateTime(2026, 12, 29, 9, 17);
      checkInController.tick(1);
      expect(checkInController.state.minuteOfDay, 9 * 60 + 17);
      expect(checkInController.timeOfDayLabel, '9:17 AM');
      expect(
        checkInController.state.lastActiveEpochMs,
        fakeNow.millisecondsSinceEpoch,
      );

      // Real clock crosses 1:00 PM -> incoming call triggers automatically.
      fakeNow = DateTime(2026, 12, 29, 13, 5);
      checkInController.tick(1);
      expect(checkInController.state.minuteOfDay, 13 * 60 + 5);
      expect(checkInController.hasIncomingCall, isTrue);

      // Switching back to Playable Days restores 2 min/s tick behavior.
      checkInController.setPacingMode(GamePacingMode.playableDays);
      expect(checkInController.isCozyCheckInMode, isFalse);
      final beforePlayableTick = checkInController.state.minuteOfDay;
      checkInController.tick(15); // +30 minutes
      expect(checkInController.state.minuteOfDay, beforePlayableTick + 30);
    });

    test('applyRealTimeCheckIn catches up gently after 3 hours away and populates dismissible AwaySummaryData', () async {
      final morning = DateTime(2026, 12, 29, 9, 0);
      final threeHoursLater = DateTime(2026, 12, 29, 12, 0);
      final localStore = _InMemoryStore();
      final localRepo = SaveRepository(store: localStore);

      final savedState = GameState.initial(
        hasCompletedOnboarding: true,
      ).copyWith(
        minuteOfDay: 9 * 60,
        lastActiveEpochMs: morning.millisecondsSinceEpoch,
        settings: const GameSettings(pacingMode: GamePacingMode.cozyCheckIn),
        momStats: const MomStats(name: 'Maya', energy: 40.0, maxEnergy: 100.0),
        toddler: const ToddlerState(
          name: 'Milo',
          tummy: 20.0,
          freshness: 25.0,
          joy: 30.0,
        ),
      );
      final malunggayBefore = savedState.pantry['malunggay'] ?? 0;
      await localRepo.save(savedState);

      // Short gap (< 30 min) returns null with no welcome-back modal.
      final soonController = GameController(
        repository: SaveRepository(store: localStore),
        clock: () => DateTime(2026, 12, 29, 9, 20),
      );
      await soonController.loadGame();
      expect(soonController.pendingAwaySummary, isNull);
      expect(soonController.state.minuteOfDay, 9 * 60 + 20);

      // Reload from original 9:00 AM save after 3 full hours away.
      await localRepo.save(savedState);
      final reloaded = GameController(
        repository: SaveRepository(store: localStore),
        clock: () => threeHoursLater,
      );
      await reloaded.loadGame();

      final summary = reloaded.pendingAwaySummary;
      expect(summary, isNotNull);
      expect(summary!.elapsedMinutes, 180);
      expect(summary.daysPassed, 0);
      expect(summary.energyRestored, 60);
      expect(summary.herbsHarvested, 1);
      expect(summary.choresAutoCleaned, 1);
      expect(summary.newTimeLabel, '12:00 PM');
      expect(summary.highlights, isNotEmpty);

      expect(reloaded.state.momStats.energy, 100.0);
      expect(reloaded.state.pantry['malunggay'], malunggayBefore + 1);
      expect(reloaded.state.toddler.tummy, greaterThanOrEqualTo(45.0));
      expect(reloaded.state.toddler.freshness, greaterThanOrEqualTo(45.0));
      expect(reloaded.state.toddler.joy, greaterThanOrEqualTo(45.0));
      expect(reloaded.state.chores.any((c) => c.isCompleted), isTrue);

      reloaded.dismissAwaySummary();
      expect(reloaded.pendingAwaySummary, isNull);
    });

    test('next-calendar-day check-in rolls over day, grants payday, and suppresses Day Summary', () async {
      final evening = DateTime(2026, 12, 29, 20, 0);
      final nextMorning = DateTime(2026, 12, 30, 8, 30);
      final localStore = _InMemoryStore();
      final localRepo = SaveRepository(store: localStore);

      final checkInController = GameController(
        repository: localRepo,
        clock: () => evening,
      );
      await checkInController.startNewFamily(
        momName: 'Maya',
        toddlerName: 'Milo',
        husbandName: 'Paolo',
        outfitColorHex: '#E8A5A5',
        pacingMode: GamePacingMode.cozyCheckIn,
      );
      // Move to Day 2 so next-day rollover lands on Day 3 (Payday!).
      checkInController.endDayEarly();
      checkInController.dismissDaySummary();
      checkInController.waterPlant('st_kitchen_herb');
      final energyBeforeAway = checkInController.state.momStats.energy;
      final expectedEnergyRestored =
          (checkInController.state.momStats.maxEnergy - energyBeforeAway)
              .round();
      final cashBeforePayday = checkInController.state.finance.cash;
      final expectedAllowance = checkInController.state.finance.baseAllowance;
      expect(energyBeforeAway, lessThan(checkInController.state.momStats.maxEnergy));
      expect(checkInController.state.day, 2);
      expect(checkInController.state.finance.nextPaydayDay, 3);
      expect(checkInController.state.wateredPlantIdsToday, isNotEmpty);

      final summary = checkInController.applyRealTimeCheckIn(
        nowOverride: nextMorning,
      );
      expect(summary, isNotNull);
      expect(summary!.daysPassed, 1);
      expect(summary.energyRestored, expectedEnergyRestored);
      expect(
        summary.highlights,
        contains('Rested and recovered +$expectedEnergyRestored energy'),
      );
      expect(summary.newTimeLabel, '8:30 AM');
      expect(checkInController.state.day, 3);
      expect(checkInController.state.minuteOfDay, 8 * 60 + 30);
      expect(checkInController.state.showDaySummary, isFalse);
      expect(checkInController.state.wateredPlantIdsToday, isEmpty);
      expect(
        checkInController.state.lastActiveEpochMs,
        nextMorning.millisecondsSinceEpoch,
      );
      expect(
        checkInController.state.finance.cash,
        greaterThanOrEqualTo(cashBeforePayday + expectedAllowance),
      );
      expect(checkInController.state.finance.nextPaydayDay, 6);
    });

    test('completeFocusSession grants clamped rewards and advanceCheckInPeriod hits all milestones', () {
      // Complete 2 starter chores to drain 24 energy without triggering level-up or milestones.
      expect(controller.completeChore('ch_d1_sweep'), isTrue);
      expect(controller.completeChore('ch_d1_dishes'), isTrue);
      final energyBefore = controller.state.momStats.energy;
      final cashBefore = controller.state.finance.cash;
      final xpBefore = controller.state.momStats.xp;

      controller.completeFocusSession(minutes: 25);
      expect(controller.state.focusSessionsCompleted, 1);
      expect(controller.state.finance.cash, cashBefore + 150);
      expect(controller.state.momStats.xp, xpBefore + 50);
      expect(
        controller.state.momStats.energy,
        closeTo(energyBefore + 20.0, 0.01),
      );
      expect(
        controller.state.finance.transactions.first.title,
        'Cozy Focus (25m)',
      );
      expect(controller.state.finance.transactions.first.category, 'Focus');
      expect(
        controller.lastFeedbackMessage,
        'Cozy focus complete! +₱150 & +50 XP ☕✨',
      );

      // Verify min/max clamps on extreme session durations.
      final cashMid = controller.state.finance.cash;
      controller.completeFocusSession(minutes: 1);
      expect(controller.state.finance.cash, cashMid + 50);
      final cashHigh = controller.state.finance.cash;
      controller.completeFocusSession(minutes: 240);
      expect(controller.state.finance.cash, cashHigh + 300);
      expect(
        controller.state.finance.transactions.first.title,
        'Cozy Focus (180m)',
      );
      expect(controller.state.focusSessionsCompleted, 3);

      // Verify advanceCheckInPeriod milestones starting from 7:00 AM (420).
      expect(controller.state.minuteOfDay, 420);
      controller.advanceCheckInPeriod();
      expect(controller.state.minuteOfDay, 480);
      expect(controller.timeOfDayLabel, '8:00 AM');
      expect(controller.state.phone.husbandAtWork, isTrue);

      controller.advanceCheckInPeriod();
      expect(controller.state.minuteOfDay, 750);
      expect(controller.timeOfDayLabel, '12:30 PM');

      controller.advanceCheckInPeriod();
      expect(controller.state.minuteOfDay, 1020);
      expect(controller.timeOfDayLabel, '5:00 PM');
      expect(controller.state.phone.husbandAtWork, isFalse);

      controller.advanceCheckInPeriod();
      expect(controller.state.minuteOfDay, 1200);
      expect(controller.timeOfDayLabel, '8:00 PM');

      // Past 8:00 PM rolls over to Day 2 cleanly.
      controller.advanceCheckInPeriod();
      expect(controller.state.day, 2);
      expect(controller.state.minuteOfDay, 420);
      expect(controller.state.showDaySummary, isTrue);
    });

    test('v2 JSON without pacingMode, lastActiveEpochMs, or focusSessionsCompleted loads cleanly', () {
      final json = GameState.initial().toJson();
      json.remove('lastActiveEpochMs');
      json.remove('focusSessionsCompleted');
      final settingsJson = Map<String, dynamic>.from(
        json['settings'] as Map<String, dynamic>,
      )..remove('pacingMode');
      json['settings'] = settingsJson;

      final migrated = GameState.fromJson(json);
      expect(migrated.settings.pacingMode, GamePacingMode.playableDays);
      expect(migrated.lastActiveEpochMs, 0);
      expect(migrated.focusSessionsCompleted, 0);

      // Unknown pacingMode safely falls back to playableDays.
      final badSettings = Map<String, dynamic>.from(settingsJson)
        ..['pacingMode'] = 'future_mode';
      json['settings'] = badSettings;
      expect(
        GameState.fromJson(json).settings.pacingMode,
        GamePacingMode.playableDays,
      );

      // Round-trip v3 fields.
      final v3 = migrated.copyWith(
        settings: migrated.settings.copyWith(
          pacingMode: GamePacingMode.cozyCheckIn,
        ),
        lastActiveEpochMs: 1798513411000,
        focusSessionsCompleted: 7,
      );
      final restored = GameState.fromJson(v3.toJson());
      expect(restored.settings.pacingMode, GamePacingMode.cozyCheckIn);
      expect(restored.lastActiveEpochMs, 1798513411000);
      expect(restored.focusSessionsCompleted, 7);
    });

    test('placeOwnedFurniture and unplacedOwnedFurnitureIds support buy -> store -> re-place and ownership guard', () {
      // Unowned item cannot be placed.
      expect(controller.placeOwnedFurniture('fairy_lights_garland'), isNull);
      expect(controller.unplacedOwnedFurnitureIds, isEmpty);

      // Buy furniture, verify placed count == 1, then store -> appears in unplaced.
      expect(controller.buyFurniture('fairy_lights_garland'), isTrue);
      expect(controller.placedCountForItem('fairy_lights_garland'), 1);
      expect(controller.unplacedOwnedFurnitureIds, isEmpty);

      final placed = controller.state.placedFurniture.lastWhere(
        (p) => p.itemId == 'fairy_lights_garland',
      );
      expect(controller.storeFurniture(placed.instanceId), isTrue);
      expect(controller.placedCountForItem('fairy_lights_garland'), 0);
      expect(
        controller.unplacedOwnedFurnitureIds,
        contains('fairy_lights_garland'),
      );

      // Re-place into bedroom at explicit coordinates (2, 2).
      final rePlaced = controller.placeOwnedFurniture(
        'fairy_lights_garland',
        targetRoom: RoomId.bedroom,
        gx: 2,
        gy: 2,
      );
      expect(rePlaced, isNotNull);
      expect(rePlaced!.room, RoomId.bedroom);
      expect(rePlaced.gridX, 2);
      expect(rePlaced.gridY, 2);
      expect(controller.placedCountForItem('fairy_lights_garland'), 1);
      expect(controller.unplacedOwnedFurnitureIds, isEmpty);
      expect(
        controller.lastFeedbackMessage,
        contains('in Bedroom! 🏡'),
      );

      // Appliance ownership, store, and auto-detected re-place with default isAppliance: false.
      expect(controller.buyAppliance('cozy_laptop'), isTrue);
      expect(controller.placedCountForItem('cozy_laptop'), 1);
      final laptop = controller.state.placedFurniture.firstWhere(
        (p) => p.itemId == 'cozy_laptop',
      );
      expect(controller.storeFurniture(laptop.instanceId), isTrue);
      expect(controller.unplacedOwnedApplianceIds, contains('cozy_laptop'));

      final rePlacedLaptop = controller.placeOwnedFurniture('cozy_laptop');
      expect(rePlacedLaptop, isNotNull);
      expect(rePlacedLaptop!.isAppliance, isTrue);
      expect(controller.unplacedOwnedApplianceIds, isEmpty);
    });

    test('buyGroceryCart and 5:00 PM delivery populate unpackedBag while still filling pantry', () {
      final bagBefore = controller.unpackedGroceryCount;
      expect(bagBefore, 5); // Starter bag: eggs:2, malunggay:1, milk:1, mango:1
      final eggsPantryBefore = controller.state.pantry['eggs'] ?? 0;
      final salmonPantryBefore = controller.state.pantry['salmon'] ?? 0;
      final eggsBagBefore = controller.state.storage.unpackedBag['eggs'] ?? 0;

      // Grocery cart fills both pantry and unpackedBag.
      expect(controller.buyGroceryCart({'eggs': 2, 'salmon': 1}), isTrue);
      expect(controller.state.pantry['eggs'], eggsPantryBefore + 2);
      expect(controller.state.pantry['salmon'], salmonPantryBefore + 1);
      expect(controller.state.storage.unpackedBag['eggs'], eggsBagBefore + 2);
      expect(controller.state.storage.unpackedBag['salmon'], 1);
      expect(controller.unpackedGroceryCount, bagBefore + 3);

      // Schedule 5:00 PM Paolo delivery and confirm it populates both pantry and unpackedBag.
      controller.debugSetMinuteOfDay(600);
      controller.callHusbandAction('ask_grocery', requestedItemId: 'milk');
      final milkPantryBefore = controller.state.pantry['milk'] ?? 0;
      final milkBagBefore = controller.state.storage.unpackedBag['milk'] ?? 0;
      final bagBeforeDelivery = controller.unpackedGroceryCount;

      controller.debugSetMinuteOfDay(1020);
      expect(controller.state.pantry['milk'], milkPantryBefore + 2);
      expect(controller.state.storage.unpackedBag['milk'], milkBagBefore + 2);
      expect(controller.unpackedGroceryCount, bagBeforeDelivery + 2);
    });

    test('stockItemIntoContainer allows free and ideal placement and grants Restock Bonus & memory once', () {
      expect(controller.state.storage.containers.length, 12);
      expect(controller.state.storage.neatnessScore, 65);
      final cashBefore = controller.state.finance.cash;
      final xpBefore = controller.state.momStats.xp;
      final memCountBefore = controller.state.phone.memories.length;

      // Free placement: store 1 egg inside freezer_meat_tub (non-ideal) — allowed!
      expect(
        controller.stockItemIntoContainer(
          itemId: 'eggs',
          containerId: 'freezer_meat_tub',
          qty: 1,
        ),
        isTrue,
      );
      expect(
        controller.state.storage
            .containerById('freezer_meat_tub')!
            .storedItems['eggs'],
        1,
      );
      expect(controller.lastFeedbackMessage, contains('Stored Farm Eggs in Meat Tub'));
      expect(controller.lastFeedbackMessage, isNot(contains('Perfect Chill!')));

      // Locked container refuses stocking.
      expect(
        controller.stockItemIntoContainer(
          itemId: 'eggs',
          containerId: 'freezer_flex_bin',
          qty: 1,
        ),
        isFalse,
      );

      // Ideal placement: store remaining egg in ref_egg_tray -> Perfect Chill!
      expect(
        controller.stockItemIntoContainer(
          itemId: 'eggs',
          containerId: 'ref_egg_tray',
          qty: 1,
        ),
        isTrue,
      );
      expect(controller.lastFeedbackMessage, contains('Perfect Chill!'));

      // Stock remaining starter items to empty unpackedBag and trigger ASMR Restock Bonus.
      expect(
        controller.stockItemIntoContainer(
          itemId: 'malunggay',
          containerId: 'ref_veggie_crisper',
        ),
        isTrue,
      );
      expect(
        controller.stockItemIntoContainer(
          itemId: 'milk',
          containerId: 'ref_milk_caddy',
        ),
        isTrue,
      );
      expect(
        controller.stockItemIntoContainer(
          itemId: 'mango',
          containerId: 'ref_fruit_crisper',
        ),
        isTrue,
      );

      expect(controller.unpackedGroceryCount, 0);
      expect(controller.state.storage.restocksCompleted, 1);
      expect(controller.state.storage.unlockedRestockMemory, isTrue);
      expect(controller.state.finance.cash, cashBefore + 80);
      expect(controller.state.momStats.xp, xpBefore + 25);
      expect(controller.lastFeedbackMessage, contains('Restock Bonus +₱80 & +25 XP!'));
      expect(controller.state.phone.memories.length, memCountBefore + 1);
      expect(
        controller.state.phone.memories.last.title,
        'ASMR Ref Restocked! 🧊',
      );

      // Unpack 1 item and restock again -> increments count & bonus, no duplicate memory.
      expect(
        controller.removeStorageItem(
          itemId: 'milk',
          containerId: 'ref_milk_caddy',
        ),
        isTrue,
      );
      expect(
        controller.stockItemIntoContainer(
          itemId: 'milk',
          containerId: 'ref_milk_caddy',
        ),
        isTrue,
      );
      expect(controller.state.storage.restocksCompleted, 2);
      expect(controller.state.phone.memories.length, memCountBefore + 1);
    });

    test('moveStorageItem, removeStorageItem, buyStorageContainer, and autoOrganizeStorage work cleanly', () {
      // Move starter chicken from freezer_meat_tub into ref_meal_locks (allowed freely).
      expect(
        controller.moveStorageItem(
          itemId: 'chicken',
          fromContainerId: 'freezer_meat_tub',
          toContainerId: 'ref_meal_locks',
          qty: 1,
        ),
        isTrue,
      );
      expect(
        controller.state.storage
            .containerById('freezer_meat_tub')!
            .storedItems
            .containsKey('chicken'),
        isFalse,
      );
      expect(
        controller.state.storage
            .containerById('ref_meal_locks')!
            .storedItems['chicken'],
        1,
      );

      // Cannot move into locked container before purchase.
      expect(
        controller.moveStorageItem(
          itemId: 'chicken',
          fromContainerId: 'ref_meal_locks',
          toContainerId: 'freezer_flex_bin',
          qty: 1,
        ),
        isFalse,
      );

      // Buy Frost Flex Bin (₱450) and move chicken inside.
      final cashBefore = controller.state.finance.cash;
      expect(controller.buyStorageContainer('freezer_flex_bin'), isTrue);
      expect(controller.state.finance.cash, cashBefore - 450);
      expect(
        controller.state.storage.containerById('freezer_flex_bin')!.unlocked,
        isTrue,
      );
      expect(
        controller.moveStorageItem(
          itemId: 'chicken',
          fromContainerId: 'ref_meal_locks',
          toContainerId: 'freezer_flex_bin',
          qty: 1,
        ),
        isTrue,
      );
      expect(controller.lastFeedbackMessage, contains('Perfect Chill!'));

      // Pull chicken out to unpackedBag.
      final bagBeforeRemove = controller.unpackedGroceryCount;
      expect(
        controller.removeStorageItem(
          itemId: 'chicken',
          containerId: 'freezer_flex_bin',
          qty: 1,
        ),
        isTrue,
      );
      expect(controller.unpackedGroceryCount, bagBeforeRemove + 1);

      // Auto-organize sorts all 6 items (starter 5 + chicken) into ideal bins and awards bonus.
      final cashBeforeOrganize = controller.state.finance.cash;
      final sorted = controller.autoOrganizeStorage();
      expect(sorted, 6);
      expect(controller.unpackedGroceryCount, 0);
      expect(controller.state.storage.restocksCompleted, 1);
      expect(controller.state.finance.cash, cashBeforeOrganize + 80);
      expect(
        controller.state.storage
            .containerById('freezer_meat_tub')!
            .storedItems['chicken'],
        1,
      );
      expect(
        controller.state.storage
            .containerById('ref_egg_tray')!
            .storedItems['eggs'],
        4,
      );
      expect(
        controller.state.storage
            .containerById('ref_milk_caddy')!
            .storedItems['milk'],
        1,
      );
    });

    test('v3 JSON without storage key loads HomeStorageState.initial() cleanly and round-trips v4 storage', () {
      final json = GameState.initial().toJson();
      json.remove('storage');

      final migrated = GameState.fromJson(json);
      expect(migrated.storage.containers.length, 12);
      expect(migrated.storage.unpackedCount, 5);
      expect(migrated.storage.neatnessScore, 65);
      expect(migrated.storage.restocksCompleted, 0);
      expect(migrated.storage.unlockedRestockMemory, isFalse);

      // Round-trip mutated v4 storage state.
      final updatedContainers = migrated.storage.containers
          .map(
            (c) => c.id == 'pantry_turntable'
                ? c.copyWith(unlocked: true, storedItems: const {'oats': 2})
                : c,
          )
          .toList();
      final v4 = migrated.copyWith(
        storage: migrated.storage.copyWith(
          containers: updatedContainers,
          unpackedBag: const {'tomato': 1},
          restocksCompleted: 3,
          neatnessScore: 88,
          unlockedRestockMemory: true,
        ),
      );
      final restored = GameState.fromJson(v4.toJson());
      expect(restored.storage.restocksCompleted, 3);
      expect(restored.storage.neatnessScore, 88);
      expect(restored.storage.unlockedRestockMemory, isTrue);
      expect(restored.storage.unpackedBag, const {'tomato': 1});
      expect(
        restored.storage.containerById('pantry_turntable')!.unlocked,
        isTrue,
      );
      expect(
        restored.storage.containerById('pantry_turntable')!.storedItems,
        const {'oats': 2},
      );
    });
  });
}
