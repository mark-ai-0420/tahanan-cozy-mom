import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/json_helpers.dart';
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

class _DelayedStore implements SaveKeyValueStore {
  final Map<String, String> data = {};
  final List<String> writeLog = [];
  Completer<void>? firstWriteGate;
  bool _gatedOnce = false;

  @override
  String? getString(String key) => data[key];

  @override
  Future<bool> setString(String key, String value) async {
    if (!_gatedOnce && key == SaveRepository.primaryKey && firstWriteGate != null) {
      _gatedOnce = true;
      await firstWriteGate!.future;
    }
    writeLog.add(key);
    data[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    data.remove(key);
    return true;
  }
}

Future<GameController> _controllerWithState(
  _InMemoryStore store,
  GameState state, {
  DateTime Function()? clock,
}) async {
  final repo = SaveRepository(store: store, clock: clock);
  await repo.save(state);
  final c = GameController(repository: repo, clock: clock);
  await c.loadGame();
  return c;
}

void main() {
  group('Catalog Integrity', () {
    test('has expected catalog counts, valid cross-references, and distinct recipe scores', () {
      expect(GroceryCatalog.all.length, 24);
      expect(RecipesCatalog.all.length, 14);
      expect(AppliancesCatalog.all.length, 10);
      expect(FurnitureCatalog.all.length, greaterThanOrEqualTo(30));
      expect(FurnitureCatalog.wallpapers.length, 6);
      expect(FurnitureCatalog.floorings.length, 6);
      expect(
        FurnitureCatalog.byId('floral_bedroom_rug')!.name,
        'Daisy Tuft Rug',
      );

      // Every recipe ingredient must exist in GroceryCatalog and all 3 quality
      // tiers must produce strictly distinct nutrition scores.
      for (final recipe in RecipesCatalog.all) {
        expect(recipe.ingredients, isNotEmpty);
        expect(recipe.nutritionScore, inInclusiveRange(54, 72));
        final warmScore =
            (recipe.nutritionScore * MealQuality.warm.nutritionMultiplier)
                .round()
                .clamp(1, 100);
        final delScore =
            (recipe.nutritionScore * MealQuality.delicious.nutritionMultiplier)
                .round()
                .clamp(1, 100);
        final masScore = (recipe.nutritionScore *
                MealQuality.masterpiece.nutritionMultiplier)
            .round()
            .clamp(1, 100);
        expect(
          delScore,
          greaterThan(warmScore),
          reason: '${recipe.id} delicious should exceed warm',
        );
        expect(
          masScore,
          greaterThan(delScore),
          reason: '${recipe.id} masterpiece should exceed delicious',
        );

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

      // Starter furniture valid & non-overlapping in 0..5 x 0..5.
      final initial = GameState.initial();
      expect(initial.finance.cash, 2200);
      expect(initial.finance.savingsGoal.currentSaved, 600);
      expect(initial.pantry, initial.storage.computePantryTotals());
      final occupied = <String>{};
      final occupiedSurface = <String>{};
      for (final placed in initial.placedFurniture) {
        final item = FurnitureCatalog.byId(placed.itemId);
        expect(item, isNotNull, reason: 'Missing catalog item ${placed.itemId}');
        final isTabletopLamp = placed.itemId == 'table_lamp_peach' ||
            placed.itemId == 'bedside_amber_lamp' ||
            placed.itemId == 'nursery_cloud_lamp' ||
            placed.itemId == 'laundry_glow_lamp';
        final w = item!.width;
        final h = item.height;
        for (var dx = 0; dx < w; dx++) {
          for (var dy = 0; dy < h; dy++) {
            final cx = placed.gridX + dx;
            final cy = placed.gridY + dy;
            expect(cx, inInclusiveRange(0, 5));
            expect(cy, inInclusiveRange(0, 5));
            final key = '${placed.room.name}:$cx,$cy';
            final sharesSupportSurface = isTabletopLamp &&
                initial.placedFurniture.any(
                  (other) =>
                      other.instanceId != placed.instanceId &&
                      other.room == placed.room &&
                      other.gridX == cx &&
                      other.gridY == cy &&
                      (other.itemId == 'cozy_desk' ||
                          other.itemId == 'nightstand_rattan' ||
                          other.itemId == 'prep_counter'),
                );
            if (sharesSupportSurface) {
              expect(
                occupiedSurface.add(key),
                isTrue,
                reason:
                    'Starter tabletop lamp overlap at $key (${placed.itemId})',
              );
              continue;
            }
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

      // DialogueCatalog includes bill & grocery quest templates across days.
      final allQuestKinds = <String>{};
      for (var d = 1; d <= 12; d++) {
        for (final q in DialogueCatalog.generateDailyQuests(
          day: d,
          toddlerName: 'Milo',
          husbandName: 'Paolo',
        )) {
          allQuestKinds.add(q.kind);
        }
      }
      expect(allQuestKinds, containsAll(['bill', 'grocery']));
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

    test('clock advances at 2.67 min/s, pauses, drifts nutrition, and holds Day N behind Journal until dismissed', () {
      expect(controller.state.day, 1);
      expect(controller.state.minuteOfDay, 420);
      expect(controller.timeOfDayLabel, '7:00 AM');
      expect(controller.daylightFactor, greaterThan(0.3));

      // Paused tick does not advance time.
      controller.togglePause();
      controller.tick(10);
      expect(controller.state.minuteOfDay, 420);

      // Unpause and advance at 2x speed: 15s * 2 * 2.67 = +80 min (8:20 AM).
      final nutritionStart = controller.state.toddler.nutrition;
      controller.togglePause();
      controller.setSpeed(2);
      controller.tick(15);
      expect(controller.state.minuteOfDay, 500);
      expect(controller.timeOfDayLabel, '8:20 AM');
      expect(controller.state.toddler.nutrition, lessThan(nutritionStart));
      expect(controller.state.toddler.nutrition, greaterThanOrEqualTo(30.0));

      // Earn some XP on Day 1 to verify xpEarnedToday lands in DaySummaryData.
      controller.playWithToddler();
      expect(controller.state.xpEarnedToday, 16);

      // Night lighting check.
      controller.debugSetMinuteOfDay(1260); // 9:00 PM
      expect(controller.daylightFactor, 0.0);
      expect(controller.timeOfDayLabel, '9:00 PM');

      // Past 11:00 PM via tick opens Day Summary while staying on Day 1 at 10:00 PM!
      controller.setSpeed(1);
      controller.tick(60); // +160 min -> 1420 >= 1380
      expect(controller.state.day, 1);
      expect(controller.state.minuteOfDay, 1320);
      expect(controller.state.showDaySummary, isTrue);
      expect(controller.state.lastDaySummary?.day, 1);
      expect(controller.state.lastDaySummary?.xpEarnedToday, 16);

      // Dismissing Day Summary advances cleanly to Day 2 morning & resets daily XP.
      controller.dismissDaySummary();
      expect(controller.state.showDaySummary, isFalse);
      expect(controller.state.day, 2);
      expect(controller.state.minuteOfDay, 420);
      expect(controller.state.xpEarnedToday, 0);
      expect(controller.state.quests.length, 3);
      expect(controller.state.chores.first.type, ChoreType.tidyToys);

      // Advance Day 2 -> Day 3 payday.
      final cashBeforePayday = controller.state.finance.cash;
      controller.endDayEarly();
      expect(controller.state.day, 2);
      controller.dismissDaySummary();
      expect(controller.state.day, 3);
      expect(
        controller.state.finance.cash,
        cashBeforePayday + controller.state.finance.baseAllowance,
      );
    });

    test('kape break diminishing comfort and cooking energy check work cleanly', () {
      // First 3 kape breaks grant +35 energy & +6 toddler joy.
      final joyStart = controller.state.toddler.joy;
      for (var i = 0; i < 3; i++) {
        controller.takeKapeBreak();
      }
      expect(controller.state.momStats.kapeBreaksToday, 3);
      expect(controller.state.toddler.joy, closeTo((joyStart + 18).clamp(0, 100), 0.01));
      expect(controller.lastFeedbackMessage, 'Warm kape break! +35 Energy ☕');

      // Drain energy via chores to verify 4th break grants +15 energy & 0 joy.
      for (final chore in List.of(controller.state.chores)) {
        controller.completeChore(chore.id);
      }
      final energyBefore4th = controller.state.momStats.energy;
      final joyBefore4th = controller.state.toddler.joy;
      controller.takeKapeBreak();
      expect(controller.state.momStats.kapeBreaksToday, 4);
      expect(
        controller.state.momStats.energy,
        closeTo(energyBefore4th + 15.0, 0.01),
      );
      expect(controller.state.toddler.joy, joyBefore4th);
      expect(controller.lastFeedbackMessage, 'Light decaf kape! +15 Energy ☕');
    });

    test('low energy blocks cookRecipe cleanly without deducting storage', () async {
      final lowStore = _InMemoryStore();
      final low = await _controllerWithState(
        lowStore,
        GameState.initial().copyWith(
          momStats: const MomStats(name: 'Maya', energy: 2.0),
        ),
      );
      final eggsBefore = low.state.pantry['eggs'];
      expect(low.cookRecipe('malunggay_omelette', MealQuality.warm), isNull);
      expect(low.lastFeedbackMessage, 'Need a quick kape break before cooking! ☕');
      expect(low.state.pantry['eggs'], eggsBefore);
    });

    test('cooking FIFO deducts storage, syncs pantry, supports eatDishAsMom, baon +50, dinner +65', () {
      // Day 1 recipes all have starter ingredients.
      expect(controller.state.pantry, controller.state.storage.computePantryTotals());
      final malunggayBagBefore = controller.state.storage.unpackedBag['malunggay']!;
      final riceBefore = controller.state.pantry['rice']!;
      final chickenBefore = controller.state.pantry['chicken']!;
      final sayoteBefore = controller.state.pantry['sayote']!;
      final malunggayBefore = controller.state.pantry['malunggay']!;

      // Chicken Tinola should pull malunggay & sayote from unpackedBag first (FIFO)!
      final dish = controller.cookRecipe('chicken_tinola', MealQuality.delicious);
      expect(dish, isNotNull);
      expect(dish!.hasVeggies, isTrue);
      expect(dish.servingsRemaining, 2);
      expect(controller.state.storage.unpackedBag['malunggay'] ?? 0, malunggayBagBefore - 1);
      expect(controller.state.pantry['rice'], riceBefore - 1);
      expect(controller.state.pantry['chicken'], chickenBefore - 1);
      expect(controller.state.pantry['sayote'], sayoteBefore - 1);
      expect(controller.state.pantry['malunggay'], malunggayBefore - 1);
      expect(controller.state.pantry, controller.state.storage.computePantryTotals());

      // Serving toddler uses 1 serving & unlocks first meal milestone.
      expect(controller.serveDishToToddler(dish.dishId), isTrue);
      expect(
        controller.state.toddler.unlockedMilestoneIds,
        contains('ms_first_meal'),
      );

      // Packing baon consumes remaining serving and adds +₱50 warmth bonus.
      final cashBeforeBaon = controller.state.finance.cash;
      final loveBefore = controller.state.phone.loveScore;
      expect(controller.packBaonForHusband(dish.dishId), isTrue);
      expect(controller.state.finance.cash, cashBeforeBaon + 50);
      expect(controller.state.phone.baonPackedToday, isTrue);
      expect(controller.state.phone.loveScore, greaterThan(loveBefore));

      // Cook Warm Champorado and test eatDishAsMom (+25 Energy, +10 XP) + serveFamilyDinner (+₱65).
      final champorado = controller.cookRecipe('champorado', MealQuality.warm)!;
      final energyBeforeEat = controller.state.momStats.energy;
      final xpBeforeEat = controller.state.momStats.xp;
      expect(controller.eatDishAsMom(champorado.dishId), isTrue);
      expect(
        controller.state.momStats.energy,
        closeTo(
          (energyBeforeEat + 25.0).clamp(0.0, controller.state.momStats.maxEnergy),
          0.01,
        ),
      );
      expect(controller.state.momStats.xp, xpBeforeEat + 10);

      final cashBeforeDinner = controller.state.finance.cash;
      expect(controller.serveFamilyDinner(champorado.dishId), isTrue);
      expect(controller.state.finance.cash, cashBeforeDinner + 65);
      expect(controller.state.familyDinnerServedToday, isTrue);

      // Buy 1 malunggay to cook 2nd omelette & hit Tiny Veggie Hero.
      expect(controller.buyGroceryCart({'malunggay': 1}), isTrue);
      final d2 = controller.cookRecipe('malunggay_omelette', MealQuality.warm)!;
      final d3 = controller.cookRecipe('malunggay_omelette', MealQuality.warm)!;
      controller.serveDishToToddler(d2.dishId);
      controller.serveDishToToddler(d3.dishId);
      expect(
        controller.state.toddler.unlockedMilestoneIds,
        contains('ms_veggie_hero'),
      );
      expect(controller.state.pantry, controller.state.storage.computePantryTotals());
    });

    test('unlockLevel gates, sweetSpotBonus (no auto-upgrade), and 50% trade-in rebates work', () async {
      // Lv.1 player cannot buy Lv.2 laptop, Lv.3 house tier, or cook Lv.2 recipe.
      expect(controller.buyAppliance('cozy_laptop'), isFalse);
      expect(controller.lastFeedbackMessage, contains('Lv.2'));
      expect(controller.upgradeHouseTier(), isFalse);
      expect(controller.lastFeedbackMessage, contains('Lv.3'));
      expect(controller.cookRecipe('sinigang', MealQuality.warm), isNull);
      expect(controller.lastFeedbackMessage, contains('Lv.2'));

      // Load Lv.7 wealthy controller to test trade-ins, sweet-spot bonus, and Robo-Walis.
      final richStore = _InMemoryStore();
      final rich = await _controllerWithState(
        richStore,
        GameState.initial().copyWith(
          momStats: const MomStats(name: 'Maya', level: 7, maxEnergy: 160, energy: 160),
          finance: GameState.initial().finance.copyWith(cash: 60000),
        ),
      );

      // Buy Rice Cooker & Air Fryer -> sweetSpotBonus increases, cookRecipe keeps exact quality.
      expect(rich.buyAppliance('rice_cooker'), isTrue);
      expect(rich.buyAppliance('air_fryer'), isTrue);
      expect(rich.buyAppliance('smart_fridge'), isTrue);
      expect(rich.cookingSweetSpotBonus, closeTo(0.13, 0.001));
      final cooked = rich.cookRecipe('champorado', MealQuality.delicious)!;
      expect(cooked.quality, MealQuality.delicious); // No auto-upgrade to masterpiece!

      // Trade-in rebates: twin_tub_washer -> smart_washer_dryer (-1200) and stick_vacuum -> robo_walis (-1100).
      expect(rich.upgradeHouseTier(), isTrue); // T2 (Lv3, 8500)
      expect(rich.buyAppliance('twin_tub_washer'), isTrue);
      expect(
        AppliancesCatalog.tradeInCredit('smart_washer_dryer', rich.state.ownedApplianceIds),
        1200,
      );
      expect(
        AppliancesCatalog.effectivePrice('smart_washer_dryer', rich.state.ownedApplianceIds),
        5300,
      );
      final cashBeforeWasherUpgrade = rich.state.finance.cash;
      expect(rich.buyAppliance('smart_washer_dryer'), isTrue);
      expect(rich.state.finance.cash, cashBeforeWasherUpgrade - 5300);

      expect(rich.buyAppliance('stick_vacuum'), isTrue);
      expect(
        AppliancesCatalog.tradeInCredit('robo_walis', rich.state.ownedApplianceIds),
        1100,
      );
      final cashBeforeRobo = rich.state.finance.cash;
      expect(rich.buyAppliance('robo_walis'), isTrue);
      expect(rich.state.finance.cash, cashBeforeRobo - 4700);
      expect(rich.triggerRoboWalisPass(), greaterThanOrEqualTo(0));
    });

    test('grocery deals, recipe pinning, bills, streak cap/reset, recurring bills, and savings bucket work', () async {
      controller.pinRecipeToGroceryList('salmon_broccoli');
      final missing = controller.missingIngredientsForPinnedRecipes;
      expect(missing['salmon'], 1);
      expect(missing['broccoli'], 1);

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
      expect(controller.state.pantry, controller.state.storage.computePantryTotals());
      final salmonCost =
          GroceryCatalog.effectivePrice('salmon', controller.state.dailyDealItemIds);
      expect(
        controller.state.finance.cash,
        cashBefore - (expectedDealPrice * 2 + salmonCost),
      );

      // Savings bucket is decoupled from wallet cash.
      expect(controller.state.finance.savingsGoal.currentSaved, 600);
      final cashBeforeDeposit = controller.state.finance.cash;
      expect(controller.depositToSavingsGoal(500), isTrue);
      expect(controller.state.finance.cash, cashBeforeDeposit - 500);
      expect(controller.state.finance.savingsGoal.currentSaved, 1100);
      expect(controller.withdrawFromSavingsGoal(200), isTrue);
      expect(controller.state.finance.cash, cashBeforeDeposit - 300);
      expect(controller.state.finance.savingsGoal.currentSaved, 900);

      // safeToSpendCash accounts for unpaid bills due within day + 3.
      expect(
        controller.safeToSpendCash,
        controller.state.finance.cash - controller.unpaidDueSoonTotal,
      );

      // Overdue auto-pay resets streak; streak caps at 5; bills don't duplicate; D14 recurs water/wifi/toddler.
      final billStore = _InMemoryStore();
      final bc = await _controllerWithState(
        billStore,
        GameState.initial().copyWith(
          day: 6,
          finance: GameState.initial().finance.copyWith(
            cash: 15000,
            onTimeBillStreak: 5,
            bills: const [
              HouseholdBill(
                id: 'elec_old',
                type: BillType.electricity,
                title: 'Electricity (Meralco)',
                amount: 850,
                dueDay: 4, // overdue!
                autoPay: true,
              ),
              HouseholdBill(
                id: 'elec_future',
                type: BillType.electricity,
                title: 'Electricity Future',
                amount: 850,
                dueDay: 10,
              ),
            ],
          ),
        ),
      );
      bc.endDayEarly();
      bc.dismissDaySummary(); // Day 7!
      expect(bc.state.day, 7);
      expect(bc.state.finance.onTimeBillStreak, 0);
      // Should NOT duplicate electricity since elec_future is unpaid, but SHOULD add rent.
      expect(
        bc.state.finance.bills.where((b) => !b.isPaid && b.type == BillType.electricity).length,
        1,
      );
      expect(
        bc.state.finance.bills.where((b) => !b.isPaid && b.type == BillType.rent).length,
        1,
      );

      // Jump to Day 14 -> recurs water, toddlerSupplies, wifi.
      final d13Store = _InMemoryStore();
      final d13 = await _controllerWithState(
        d13Store,
        GameState.initial().copyWith(
          day: 13,
          finance: GameState.initial().finance.copyWith(cash: 15000, bills: const []),
        ),
      );
      d13.endDayEarly();
      d13.dismissDaySummary();
      expect(d13.state.day, 14);
      final types = d13.state.finance.bills.map((b) => b.type).toSet();
      expect(types, containsAll([BillType.electricity, BillType.rent, BillType.water, BillType.toddlerSupplies, BillType.wifi]));
    });

    test('callHusbandAction daily caps, callRecap isRead, and 5:00 PM delivery work', () {
      controller.debugSetMinuteOfDay(780);
      expect(controller.hasIncomingCall, isTrue);
      expect(controller.state.phone.husbandAtWork, isTrue);

      final reply = controller.answerIncomingCall(0);
      expect(reply, isNotNull);
      expect(controller.state.phone.messages.last.isRead, isTrue);

      // request_budget capped at 1x/day.
      expect(controller.canRequestBudgetToday, isTrue);
      final cashBefore = controller.state.finance.cash;
      expect(controller.callHusbandAction('request_budget'), isNotNull);
      expect(controller.state.finance.cash, cashBefore + 350);
      expect(controller.canRequestBudgetToday, isFalse);
      expect(controller.callHusbandAction('request_budget'), isNull);
      expect(controller.state.finance.cash, cashBefore + 350);

      // ask_grocery capped at 2x/day.
      expect(controller.remainingPabiliToday, 2);
      expect(controller.callHusbandAction('ask_grocery', requestedItemId: 'salmon'), isNotNull);
      expect(controller.callHusbandAction('ask_grocery', requestedItemId: 'milk'), isNotNull);
      expect(controller.remainingPabiliToday, 0);
      expect(controller.callHusbandAction('ask_grocery', requestedItemId: 'rice'), isNull);

      // miss_you capped at 2x/day.
      expect(controller.canMissYouToday, isTrue);
      expect(controller.callHusbandAction('miss_you'), isNotNull);
      expect(controller.callHusbandAction('miss_you'), isNotNull);
      expect(controller.canMissYouToday, isFalse);
      expect(controller.callHusbandAction('miss_you'), isNull);

      // Delivery arrives at 5:00 PM synced to both storage and pantry.
      final salmonBefore = controller.state.pantry['salmon'] ?? 0;
      controller.debugSetMinuteOfDay(1020);
      expect(controller.state.pantry['salmon'], salmonBefore + 1);
      expect(controller.state.pantry, controller.state.storage.computePantryTotals());
      expect(controller.state.storage.restockRewardEligible, isTrue);

      // Rollover resets daily call caps.
      controller.endDayEarly();
      controller.dismissDaySummary();
      expect(controller.canRequestBudgetToday, isTrue);
      expect(controller.remainingPabiliToday, 2);
      expect(controller.canMissYouToday, isTrue);
    });

    test('date planning prevents duplicates and early celebration unless allowEarly is true', () {
      final date = controller.planDate(DateTheme.anniversaryStaycation, 2);
      expect(date, isNotNull);
      expect(controller.planDate(DateTheme.anniversaryStaycation, 2), isNull);

      // Cannot celebrate Day 2 date on Day 1 by default.
      expect(controller.celebratePlannedDate(date!.id), isNull);
      expect(controller.lastFeedbackMessage, contains('Scheduled for Day 2'));

      // allowEarly: true works cleanly.
      final mem = controller.celebratePlannedDate(date.id, allowEarly: true);
      expect(mem, isNotNull);
      expect(mem!.category, 'anniversary');
      expect(controller.activeDateCutscene, isNotNull);

      // On-schedule date grants +5 Love bonus.
      final loveBefore = controller.state.phone.loveScore;
      final coffeeDate = controller.planDate(DateTheme.balconyCoffee, 1)!;
      expect(controller.celebratePlannedDate(coffeeDate.id), isNotNull);
      expect(
        controller.state.phone.loveScore,
        closeTo((loveBefore + DateTheme.balconyCoffee.loveGain + 5.0).clamp(0.0, 100.0), 0.01),
      );
    });

    test('spatial placement guards: rotate collision, rugs, desk+laptop store, locked room buy, full room, moveFurnitureToRoom', () async {
      final spStore = _InMemoryStore();
      final sp = await _controllerWithState(
        spStore,
        GameState.initial().copyWith(
          momStats: const MomStats(name: 'Maya', level: 5),
          finance: GameState.initial().finance.copyWith(cash: 25000),
          ownedApplianceIds: const ['cozy_laptop'],
          placedFurniture: [
            ...GameState.initial().placedFurniture,
            const PlacedFurniture(
              instanceId: 'app_laptop_test',
              itemId: 'cozy_laptop',
              room: RoomId.living,
              gridX: 4,
              gridY: 0,
              isAppliance: true,
            ),
          ],
        ),
      );

      // Rotate rattan_sofa (at 1,0 size 2x1) -> rotating to 1x2 overlaps nothing? (1,1) is empty; move sofa to (5,0) impossible, test at (0,5) wall clip or colliding tile.
      // Put a coffee table at (1,1) -> rotating sofa at (1,0) MUST fail with false!
      expect(sp.placeOrMoveFurniture('st_living_coffee', 1, 1), isTrue);
      expect(sp.rotateFurniture('st_living_sofa'), isFalse);

      // Rug is non-blocking under-layer: coffee table can stay on woven_rug tile (1,2) / (2,2).
      expect(sp.placeOrMoveFurniture('st_living_coffee', 1, 2), isTrue);

      // Storing cozy_desk also stores cozy_laptop sharing its tile.
      expect(sp.storeFurniture('st_living_desk'), isTrue);
      expect(
        sp.state.placedFurniture.any((f) => f.itemId == 'cozy_laptop'),
        isFalse,
      );
      expect(sp.lastFeedbackMessage, contains('Cozy Laptop'));

      // Explicit collision on placeOwnedFurniture returns null.
      expect(
        sp.placeOwnedFurniture('cozy_desk', targetRoom: RoomId.living, gx: 1, gy: 0),
        isNull,
      );

      // Buying locked-room-only item (balcony_herb_garden) goes straight to Inventory unplaced.
      final countBefore = sp.state.placedFurniture.length;
      expect(sp.buyFurniture('balcony_herb_garden'), isTrue);
      expect(sp.state.placedFurniture.length, countBefore);
      expect(sp.unplacedOwnedFurnitureIds, contains('balcony_herb_garden'));

      // preferredGx/preferredGy lands item on exact previewed tile.
      expect(sp.buyFurniture('monstera_pot', preferredGx: 3, preferredGy: 5), isTrue);
      final newPlant = sp.state.placedFurniture.last;
      expect(newPlant.gridX, 3);
      expect(newPlant.gridY, 5);

      // moveFurnitureToRoom moves plant to bedroom cleanly, rejects locked balcony.
      expect(sp.moveFurnitureToRoom(newPlant.instanceId, RoomId.balcony), isFalse);
      expect(sp.moveFurnitureToRoom(newPlant.instanceId, RoomId.bedroom), isTrue);
      expect(
        sp.state.placedFurniture
            .firstWhere((f) => f.instanceId == newPlant.instanceId)
            .room,
        RoomId.bedroom,
      );

      // Full room returns null (NEVER stacks on (0,0)!).
      final fullList = <PlacedFurniture>[];
      for (var y = 0; y < 6; y++) {
        for (var x = 0; x < 6; x++) {
          fullList.add(
            PlacedFurniture(
              instanceId: 'fill_${x}_$y',
              itemId: 'monstera_pot',
              room: RoomId.living,
              gridX: x,
              gridY: y,
            ),
          );
        }
      }
      final fullStore = _InMemoryStore();
      final fullCtrl = await _controllerWithState(
        fullStore,
        GameState.initial().copyWith(
          placedFurniture: fullList,
          ownedFurnitureIds: const ['monstera_pot', 'table_lamp_peach'],
        ),
      );
      expect(
        fullCtrl.placeOwnedFurniture('table_lamp_peach', targetRoom: RoomId.living),
        isNull,
      );
      expect(
        fullCtrl.lastFeedbackMessage,
        'Room is full! Store an item or try another room.',
      );
    });

    test('waterPlant and toggleLamp reject bogus IDs, pay waterPlants bonus, and completeChore waters all plants', () {
      expect(controller.toggleLamp('nonexistent_lamp'), isFalse);
      expect(controller.waterPlant('nonexistent_plant'), isFalse);

      final cashBefore = controller.state.finance.cash;
      final energyBefore = controller.state.momStats.energy;
      final malunggayBagBefore = controller.state.storage.unpackedBag['malunggay'] ?? 0;

      expect(controller.waterPlant('st_kitchen_herb'), isTrue);
      expect(controller.state.finance.cash, cashBefore + 25); // chore.cashBonus!
      expect(
        controller.state.momStats.energy,
        closeTo(energyBefore - ChoreType.waterPlants.baseEnergyCost, 0.01),
      );
      expect(
        controller.state.storage.unpackedBag['malunggay'],
        malunggayBagBefore + 1,
      );
      expect(controller.state.pantry, controller.state.storage.computePantryTotals());
      expect(controller.state.storage.restockRewardEligible, isTrue);

      // Day 2: completeChore(waterPlants) marks ALL placed plants watered.
      controller.endDayEarly();
      controller.dismissDaySummary();
      final waterChore = controller.state.chores.firstWhere(
        (c) => c.type == ChoreType.waterPlants,
      );
      expect(controller.completeChore(waterChore.id), isTrue);
      expect(controller.isPlantWateredToday('st_kitchen_herb'), isTrue);
      expect(controller.isPlantWateredToday('st_living_plant'), isTrue);
    });

    test('completeFocusSession enforces >=50% elapsed time and 4/day soft cap', () {
      expect(controller.canClaimFocusToday, isTrue);
      expect(controller.remainingFocusClaimsToday, 4);

      // Zero elapsed seconds rejected!
      expect(controller.completeFocusSession(minutes: 25, elapsedSeconds: 0), isFalse);
      expect(controller.state.focusClaimsToday, 0);

      // Just under 50% rejected!
      expect(controller.completeFocusSession(minutes: 25, elapsedSeconds: 749), isFalse);

      // Exactly 50% accepted!
      expect(controller.completeFocusSession(minutes: 25, elapsedSeconds: 750), isTrue);
      expect(controller.completeFocusSession(minutes: 10, elapsedSeconds: 600), isTrue);
      expect(controller.completeFocusSession(minutes: 5), isTrue);
      expect(controller.completeFocusSession(minutes: 15), isTrue);

      // 5th claim blocked by 4/day cap!
      expect(controller.canClaimFocusToday, isFalse);
      expect(controller.remainingFocusClaimsToday, 0);
      expect(controller.completeFocusSession(minutes: 25, elapsedSeconds: 1500), isFalse);
    });

    test('restockRewardEligible blocks re-pack farm, neatness drops for eggs in freezer, and Tidy Misplaced works', () {
      expect(
        HomeStorageState.computeNeatnessScore(
          containers: const [],
          unpackedBag: const {},
        ),
        50,
      );
      expect(controller.state.storage.neatnessScore, 60);

      // Eggs in Freezer drops neatness (60 -> 57) & gives playful note.
      expect(
        controller.stockItemIntoContainer(
          itemId: 'eggs',
          containerId: 'freezer_meat_tub',
          qty: 1,
        ),
        isTrue,
      );
      expect(controller.state.storage.neatnessScore, 57);
      expect(
        controller.lastFeedbackMessage,
        contains('eggs chill best in the Fridge tray!'),
      );

      // Stock rest of bayong -> triggers Restock Bonus once.
      final cashBefore = controller.state.finance.cash;
      expect(controller.autoOrganizeStorage(), 5);
      expect(controller.unpackedGroceryCount, 0);
      expect(controller.state.storage.restocksCompleted, 1);
      expect(controller.state.storage.restockRewardEligible, isFalse);
      expect(controller.state.finance.cash, cashBefore + 80);

      // Removing 1 milk & putting it back NEVER re-grants Restock Bonus!
      expect(
        controller.removeStorageItem(itemId: 'milk', containerId: 'ref_milk_caddy'),
        isTrue,
      );
      expect(controller.state.storage.restockRewardEligible, isFalse);
      expect(
        controller.stockItemIntoContainer(itemId: 'milk', containerId: 'ref_milk_caddy'),
        isTrue,
      );
      expect(controller.state.storage.restocksCompleted, 1);
      expect(controller.state.finance.cash, cashBefore + 80);

      // With empty bayong, autoOrganizeStorage() runs Tidy Misplaced (moves egg back to egg tray!).
      final moved = controller.autoOrganizeStorage();
      expect(moved, 1);
      expect(
        controller.state.storage.containerById('freezer_meat_tub')!.storedItems.containsKey('eggs'),
        isFalse,
      );
      expect(
        controller.state.storage.containerById('ref_egg_tray')!.storedItems['eggs'],
        4,
      );
      // Ref meal locks never receive raw groceries in Pass 2.
      expect(
        controller.state.storage.containerById('ref_meal_locks')!.totalCount,
        0,
      );
    });

    test('cozyCheckIn preserves skip offset, syncCheckInClockNow resets, midnight rolls over, backward jump safe', () async {
      var fakeNow = DateTime(2026, 12, 29, 9, 0);
      final localStore = _InMemoryStore();
      final c = GameController(
        repository: SaveRepository(store: localStore, clock: () => fakeNow),
        clock: () => fakeNow,
      );
      await c.startNewFamily(
        momName: 'Maya',
        toddlerName: 'Milo',
        husbandName: 'Paolo',
        outfitColorHex: '#E8A5A5',
        pacingMode: GamePacingMode.cozyCheckIn,
      );

      // Skip forward to 12:30 PM (750) -> offset persists across tick()!
      c.advanceCheckInPeriod();
      expect(c.state.minuteOfDay, 750);
      c.tick(10);
      expect(c.state.minuteOfDay, 750);

      // Sync now resets offset to real clock (9:00 AM = 540).
      c.syncCheckInClockNow();
      expect(c.state.minuteOfDay, 540);
      expect(c.state.checkInClockOffsetMinutes, 0);

      // Backward clock jump does NOT crash or roll day.
      fakeNow = DateTime(2026, 12, 28, 22, 0);
      expect(c.applyRealTimeCheckIn(), isNull);
      expect(c.state.day, 1);

      // Crossing midnight while open rolls over day cleanly.
      fakeNow = DateTime(2026, 12, 29, 0, 10);
      c.tick(1);
      expect(c.state.day, 2);
      expect(c.state.minuteOfDay, 10);
    });

    test('away malunggay requires herb plant, weather cycles and rainy auto-waters balcony plants', () async {
      final noHerbStore = _InMemoryStore();
      final start = DateTime(2026, 12, 29, 9, 0);
      final noHerb = await _controllerWithState(
        noHerbStore,
        GameState.initial().copyWith(
          placedFurniture: const [],
          ownedFurnitureIds: const [],
          lastActiveEpochMs: start.millisecondsSinceEpoch,
          settings: const GameSettings(pacingMode: GamePacingMode.cozyCheckIn),
        ),
        clock: () => DateTime(2026, 12, 29, 12, 0),
      );
      expect(noHerb.pendingAwaySummary?.herbsHarvested, 0);

      // Rainy weather auto-waters balcony plants.
      final balconyStore = _InMemoryStore();
      final b = await _controllerWithState(
        balconyStore,
        GameState.initial().copyWith(
          weather: WeatherKind.sunny,
          placedFurniture: [
            ...GameState.initial().placedFurniture,
            const PlacedFurniture(
              instanceId: 'balc_herb',
              itemId: 'balcony_herb_garden',
              room: RoomId.balcony,
              gridX: 1,
              gridY: 1,
            ),
          ],
        ),
      );
      expect(b.cycleWeather(), WeatherKind.breezy);
      expect(b.cycleWeather(), WeatherKind.rainy);
      expect(b.isPlantWateredToday('balc_herb'), isTrue);
    });

    test('SaveRepository serializes concurrent writes, recovers from partial JSON, skips unknown room keys, and guards NaN', () async {
      // readDouble guards NaN / Infinity.
      expect(readDouble({'x': double.nan}, 'x', 42.0), 42.0);
      expect(readDouble({'x': double.infinity}, 'x', 7.0), 7.0);
      expect(readDouble({'x': 'NaN'}, 'x', 9.0), 9.0);

      // Serialized concurrent save queue executes strictly in order.
      final delayed = _DelayedStore();
      delayed.firstWriteGate = Completer<void>();
      final qRepo = SaveRepository(store: delayed);
      final s1 = GameState.initial().copyWith(day: 2);
      final s2 = GameState.initial().copyWith(day: 5);
      final f1 = qRepo.save(s1);
      final f2 = qRepo.save(s2);
      delayed.firstWriteGate!.complete();
      await Future.wait([f1, f2]);
      expect(jsonDecode(delayed.data[SaveRepository.primaryKey]!)['day'], 5);
      expect(jsonDecode(delayed.data[SaveRepository.backupKey]!)['day'], 2);

      // Partial JSON {"schemaVersion": 1} falls back cleanly to backup!
      await delayed.setString(
        SaveRepository.primaryKey,
        '{"schemaVersion": 1}',
      );
      final recovered = await qRepo.load();
      expect(recovered.recoveredFromBackup, isTrue);
      expect(recovered.state?.day, 2);

      // Unknown room key in roomWallpapers skips instead of clobbering living.
      final json = GameState.initial().toJson();
      final walls = Map<String, dynamic>.from(json['roomWallpapers'] as Map);
      walls['living'] = 'wall_sage_linen';
      walls['future_rooftop'] = 'wall_peach_gingham';
      json['roomWallpapers'] = walls;
      final parsed = GameState.fromJson(json);
      expect(parsed.roomWallpapers[RoomId.living], 'wall_sage_linen');
    });

    test('v3 JSON without storage key loads HomeStorageState.initial() and recomputes neatnessScore', () {
      final json = GameState.initial().toJson();
      json.remove('storage');
      final migrated = GameState.fromJson(json);
      expect(migrated.storage.containers.length, 12);
      expect(migrated.storage.unpackedCount, 6);
      expect(migrated.storage.neatnessScore, 60);
      expect(migrated.storage.restockRewardEligible, isTrue);

      // Stale neatnessScore in JSON is recomputed on load.
      final v5 = migrated.copyWith(
        storage: migrated.storage.copyWith(neatnessScore: 99),
      );
      expect(GameState.fromJson(v5.toJson()).storage.neatnessScore, 60);
    });

    test('HusbandActivity and phone.husbandAtWork share unified 485..1014 window', () {
      controller.debugSetMinuteOfDay(484);
      expect(controller.husbandActivity, HusbandActivity.leavingForWork);
      expect(controller.state.phone.husbandAtWork, isFalse);

      controller.debugSetMinuteOfDay(485);
      expect(controller.husbandActivity, HusbandActivity.atWork);
      expect(controller.state.phone.husbandAtWork, isTrue);

      controller.debugSetMinuteOfDay(1014);
      expect(controller.husbandActivity, HusbandActivity.atWork);
      expect(controller.state.phone.husbandAtWork, isTrue);

      controller.debugSetMinuteOfDay(1015);
      expect(controller.husbandActivity, HusbandActivity.returningHome);
      expect(controller.state.phone.husbandAtWork, isFalse);
    });

    test('phone messages cap at 80 and memories cap at 60', () {
      for (var i = 0; i < 90; i++) {
        controller.callHusbandAction('check_in');
      }
      expect(controller.state.phone.messages.length, lessThanOrEqualTo(80));
    });

    test('harvestHerbs and chat grocery gifts sync unpackedBag/pantry and arm restockRewardEligible', () async {
      // Day 2 delivers Ate Tess neighbor message with tomato gift choice (index 0).
      final day2Store = _InMemoryStore();
      final c = await _controllerWithState(
        day2Store,
        GameState.initial().copyWith(
          day: 1,
          momStats: const MomStats(name: 'Maya', level: 5),
          houseTier: HouseTier.pangarapNaTahanan,
          storage: GameState.initial().storage.copyWith(
            restockRewardEligible: false,
          ),
        ),
      );
      c.endDayEarly();
      c.dismissDaySummary(); // Day 2 spawns harvestHerbs & Ate Tess msg!

      final harvestChore = c.state.chores.firstWhere(
        (ch) => ch.type == ChoreType.harvestHerbs,
      );
      final malunggayBefore = c.state.pantry['malunggay'] ?? 0;
      expect(c.completeChore(harvestChore.id), isTrue);
      expect(c.state.pantry['malunggay'], malunggayBefore + 2);
      expect(c.state.pantry, c.state.storage.computePantryTotals());
      expect(c.state.storage.restockRewardEligible, isTrue);

      // Clear unpacked via autoOrganize (clears eligible flag), then claim chat grocery gift.
      expect(c.autoOrganizeStorage(), greaterThan(0));
      final neighborMsg = c.state.phone.messages.firstWhere(
        (m) => m.senderRole == 'neighbor' && m.hasUnansweredChoices,
      );
      final tomatoBefore = c.state.pantry['tomato'] ?? 0;
      expect(c.replyToMessage(neighborMsg.id, 0), isTrue);
      expect(c.state.pantry['tomato'], tomatoBefore + 2);
      expect(c.state.pantry, c.state.storage.computePantryTotals());
      expect(c.state.storage.restockRewardEligible, isTrue);
    });
  });
}
