import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';

class _FlyingIngredient {
  const _FlyingIngredient({
    required this.emoji,
    required this.color,
    required this.startPhase,
  });

  final String emoji;
  final Color color;
  final double startPhase;
}

enum _CookingFilter { all, readyNow, toddlerFav, husbandFav, dateSpecial }

extension on _CookingFilter {
  String get label {
    switch (this) {
      case _CookingFilter.all:
        return 'All (14)';
      case _CookingFilter.readyNow:
        return 'Ready';
      case _CookingFilter.toddlerFav:
        return 'Toddler ♥';
      case _CookingFilter.husbandFav:
        return 'Husband ♥';
      case _CookingFilter.dateSpecial:
        return 'Date';
    }
  }
}

enum _CookStage { prep, simmer, serve }

/// Recipe Book + 3-step Cozy Cooking Mini-Game (Prep -> Simmer & Stir -> Serve).
class CookingScreen extends StatefulWidget {
  const CookingScreen({
    super.key,
    required this.controller,
    required this.audio,
    this.onOpenGrocery,
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onOpenGrocery;

  @override
  State<CookingScreen> createState() => _CookingScreenState();
}

class _CookingScreenState extends State<CookingScreen>
    with SingleTickerProviderStateMixin {
  _CookingFilter _filter = _CookingFilter.all;
  Recipe? _activeRecipe;
  _CookStage _stage = _CookStage.prep;
  final Set<String> _tossedIngredients = {};
  final List<_FlyingIngredient> _flyingSlices = [];
  final List<MealQuality> _stirResults = [];
  CookedDish? _cookedDish;
  late final AnimationController _meterController;
  double _prevMeterVal = 0.0;
  double _sceneTime = 0.0;
  double _lastChopBurst = -10.0;
  double _lastStirBurst = -10.0;
  double _stirAngle = 0.0;
  String? _serveFeedback;

  @override
  void initState() {
    super.initState();
    _meterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )
      ..addListener(_onMeterTick)
      ..repeat(reverse: true);
  }

  void _onMeterTick() {
    final delta = (_meterController.value - _prevMeterVal).abs() * 2.2;
    _prevMeterVal = _meterController.value;
    if (delta > 0 && delta < 1.0) {
      _sceneTime += delta;
      final sinceStir = _sceneTime - _lastStirBurst;
      final boost = sinceStir >= 0 && sinceStir < 0.9 ? 6.5 : 1.1;
      _stirAngle += delta * boost;
      _flyingSlices.removeWhere((s) => (_sceneTime - s.startPhase) > 1.25);
    }
  }

  @override
  void dispose() {
    _meterController.removeListener(_onMeterTick);
    _meterController.dispose();
    super.dispose();
  }

  bool _hasAllIngredients(Recipe recipe, Map<String, int> pantry) {
    for (final entry in recipe.ingredients.entries) {
      if ((pantry[entry.key] ?? 0) < entry.value) return false;
    }
    return true;
  }

  bool _hasRequiredAppliance(Recipe recipe, List<String> ownedAppliances) {
    if (recipe.requiredApplianceId == null) return true;
    return ownedAppliances.contains(recipe.requiredApplianceId);
  }

  bool _canCookRecipe(Recipe recipe, GameState state) {
    return state.momStats.level >= recipe.unlockLevel &&
        _hasRequiredAppliance(recipe, state.ownedApplianceIds) &&
        _hasAllIngredients(recipe, state.pantry);
  }

  void _startCooking(Recipe recipe) {
    widget.audio.playTap();
    setState(() {
      _activeRecipe = recipe;
      _stage = _CookStage.prep;
      _tossedIngredients.clear();
      _flyingSlices.clear();
      _stirResults.clear();
      _cookedDish = null;
      _serveFeedback = null;
      _lastChopBurst = -10.0;
      _lastStirBurst = -10.0;
    });
  }

  void _exitMiniGame() {
    widget.audio.playTap();
    setState(() {
      _activeRecipe = null;
      _cookedDish = null;
      _flyingSlices.clear();
      _serveFeedback = null;
    });
  }

  void _tossIngredient(String itemId) {
    if (_tossedIngredients.contains(itemId)) return;
    widget.audio.playTap();
    final item = GroceryCatalog.byId(itemId);
    setState(() {
      _tossedIngredients.add(itemId);
      _lastChopBurst = _sceneTime;
      _flyingSlices.add(
        _FlyingIngredient(
          emoji: item?.emoji ?? '🥕',
          color: CozyPalette.colorFromHex(item?.colorHex ?? '#F0AE68'),
          startPhase: _sceneTime,
        ),
      );
    });
  }

  void _startSimmer() {
    widget.audio.playSimmer();
    setState(() {
      _stage = _CookStage.simmer;
      _lastStirBurst = _sceneTime;
    });
  }

  MealQuality _evaluateStir(double needle) {
    // Forgiving sweet spot — never burns!
    if (needle >= 0.34 && needle <= 0.66) return MealQuality.masterpiece;
    if (needle >= 0.16 && needle <= 0.84) return MealQuality.delicious;
    return MealQuality.warm;
  }

  MealQuality _overallQuality() {
    if (_stirResults.isEmpty) return MealQuality.delicious;
    var score = 0;
    for (final q in _stirResults) {
      switch (q) {
        case MealQuality.warm:
          score += 1;
        case MealQuality.delicious:
          score += 2;
        case MealQuality.masterpiece:
          score += 3;
      }
    }
    if (score >= 8) return MealQuality.masterpiece;
    if (score >= 5) return MealQuality.delicious;
    return MealQuality.warm;
  }

  void _tapStir() {
    final recipe = _activeRecipe;
    if (recipe == null || _stirResults.length >= 3) return;
    widget.audio.playSimmer();
    final quality = _evaluateStir(_meterController.value);
    setState(() {
      _stirResults.add(quality);
      _lastStirBurst = _sceneTime;
    });

    if (_stirResults.length >= 3) {
      final resolved = _overallQuality();
      final dish = widget.controller.cookRecipe(recipe.id, resolved);
      if (dish != null) {
        widget.audio.playSuccess();
        setState(() {
          _cookedDish = dish;
          _stage = _CookStage.serve;
        });
      } else {
        _exitMiniGame();
      }
    }
  }

  void _pinMissing(Recipe recipe) {
    widget.audio.playTap();
    widget.controller.pinRecipeToGroceryList(recipe.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added missing ingredients for ${recipe.name} to list!'),
        backgroundColor: CozyPalette.sage,
        behavior: SnackBarBehavior.floating,
        action: widget.onOpenGrocery == null
            ? null
            : SnackBarAction(
                label: 'Market',
                textColor: CozyPalette.cream,
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                  widget.onOpenGrocery?.call();
                },
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final active = _activeRecipe;

        return Scaffold(
          backgroundColor: CozyPalette.cream,
          appBar: AppBar(
            backgroundColor: CozyPalette.cream,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            titleSpacing: 4,
            leading: active != null
                ? IconButton(
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: CozyPalette.cocoaInk,
                    ),
                    onPressed: _exitMiniGame,
                  )
                : null,
            title: Text(
              active == null ? 'Cozy Kitchen' : active.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: CozyPalette.cocoaInk,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: CozyPillBadge(
                    label:
                        '${state.momStats.energy.round()}/${state.momStats.maxEnergy.round()}',
                    icon: Icons.bolt_rounded,
                    backgroundColor:
                        CozyPalette.warmAmber.withValues(alpha: 0.28),
                    borderColor: CozyPalette.warmAmber.withValues(alpha: 0.6),
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          body: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: active == null
                ? _buildRecipeBook(state)
                : _buildMiniGame(active, state),
          ),
        );
      },
    );
  }

  Widget _buildRecipeBook(GameState state) {
    final cookDiscount = AppliancesCatalog.totalCookingEnergyDiscount(
      state.ownedApplianceIds,
    );
    final cookBonus = AppliancesCatalog.totalCookingQualityBonus(
      state.ownedApplianceIds,
    );

    final recipes = RecipesCatalog.all.where((r) {
      switch (_filter) {
        case _CookingFilter.all:
          return true;
        case _CookingFilter.readyNow:
          return _canCookRecipe(r, state);
        case _CookingFilter.toddlerFav:
          return r.toddlerFavorite;
        case _CookingFilter.husbandFav:
          return r.husbandFavorite;
        case _CookingFilter.dateSpecial:
          return r.isDateSpecial;
      }
    }).toList();

    return Column(
      key: const ValueKey('recipe_book'),
      children: [
        // Appliance buff summary if any owned
        if (cookDiscount > 0 || cookBonus > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: CozyCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              color: CozyPalette.mint.withValues(alpha: 0.3),
              borderColor: CozyPalette.sage,
              elevated: false,
              child: Row(
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 16,
                    color: CozyPalette.sage,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Kitchen Helpers: -${(cookDiscount * 100).round()}% energy  ·  +${(cookBonus * 100).round()}% quality',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // Filter chips
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            itemCount: _CookingFilter.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final f = _CookingFilter.values[index];
              final selected = _filter == f;
              return ChoiceChip(
                label: Text(
                  f.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? CozyPalette.cardSurface
                        : CozyPalette.cocoaInk,
                  ),
                ),
                selected: selected,
                selectedColor: CozyPalette.terracotta,
                backgroundColor: CozyPalette.cardSurface,
                showCheckmark: false,
                visualDensity: VisualDensity.compact,
                onSelected: (_) {
                  widget.audio.playTap();
                  setState(() => _filter = f);
                },
              );
            },
          ),
        ),

        // Recipe cards
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 18),
            itemCount: recipes.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final recipe = recipes[index];
              final levelUnlocked = state.momStats.level >= recipe.unlockLevel;
              final hasApp =
                  _hasRequiredAppliance(recipe, state.ownedApplianceIds);
              final hasIngs = _hasAllIngredients(recipe, state.pantry);
              final canCook = levelUnlocked && hasApp && hasIngs;
              final pinned = state.finance.pinnedRecipeIds.contains(recipe.id);
              final effectiveCost =
                  (recipe.energyCost * (1.0 - cookDiscount)).round().clamp(2, 40);
              final tint = CozyPalette.colorFromHex(recipe.accentColorHex);
              final missingAny = !hasIngs;

              return CozyCard(
                padding: const EdgeInsets.all(12),
                borderColor: canCook
                    ? CozyPalette.sage.withValues(alpha: 0.7)
                    : CozyPalette.softBorder,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: tint.withValues(alpha: 0.8),
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.soup_kitchen_rounded,
                              color: CozyPalette.cocoaInk,
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      recipe.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: CozyPalette.cocoaInk,
                                      ),
                                    ),
                                  ),
                                  CozyPillBadge(
                                    label: 'Lv.${recipe.unlockLevel}',
                                    icon: levelUnlocked
                                        ? null
                                        : Icons.lock_rounded,
                                    backgroundColor: levelUnlocked
                                        ? CozyPalette.cream
                                        : CozyPalette.errorSoft
                                            .withValues(alpha: 0.25),
                                    fontSize: 10,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                recipe.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: [
                                  for (final tag in recipe.tags)
                                    NutritionTagChip(tag: tag, compact: true),
                                  CozyPillBadge(
                                    label: '${recipe.nutritionScore} pts',
                                    backgroundColor: CozyPalette.cream,
                                    fontSize: 10,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                  ),
                                  CozyPillBadge(
                                    label: '-$effectiveCost⚡',
                                    backgroundColor: CozyPalette.peach
                                        .withValues(alpha: 0.35),
                                    fontSize: 10,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // Favorites & required appliance badges
                    if (recipe.toddlerFavorite ||
                        recipe.husbandFavorite ||
                        recipe.isDateSpecial ||
                        !hasApp)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            if (recipe.toddlerFavorite)
                              CozyPillBadge(
                                label: '${state.toddler.name} Fav',
                                icon: Icons.favorite_rounded,
                                backgroundColor:
                                    CozyPalette.blush.withValues(alpha: 0.35),
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                            if (recipe.husbandFavorite)
                              CozyPillBadge(
                                label: '${state.phone.husbandName} Fav',
                                icon: Icons.favorite_border_rounded,
                                backgroundColor:
                                    CozyPalette.peach.withValues(alpha: 0.4),
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                            if (recipe.isDateSpecial)
                              CozyPillBadge(
                                label: 'Date Special',
                                icon: Icons.auto_awesome_rounded,
                                backgroundColor: CozyPalette.lavenderNight
                                    .withValues(alpha: 0.25),
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                            if (!hasApp && recipe.requiredApplianceId != null)
                              CozyPillBadge(
                                label:
                                    'Needs ${AppliancesCatalog.byId(recipe.requiredApplianceId!)?.name ?? recipe.requiredApplianceId}',
                                icon: Icons.kitchen_rounded,
                                backgroundColor: CozyPalette.errorSoft
                                    .withValues(alpha: 0.22),
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                          ],
                        ),
                      ),

                    // Ingredient check chips
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        for (final entry in recipe.ingredients.entries)
                          () {
                            final item = GroceryCatalog.byId(entry.key);
                            final have = state.pantry[entry.key] ?? 0;
                            final ok = have >= entry.value;
                            final label = ok
                                ? '✓ ${item?.name ?? entry.key} ($have/${entry.value})'
                                : 'Need ${entry.value - have} ${item?.name ?? entry.key}';
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: ok
                                    ? CozyPalette.mint.withValues(alpha: 0.35)
                                    : CozyPalette.errorSoft
                                        .withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: ok
                                      ? CozyPalette.sage.withValues(alpha: 0.7)
                                      : CozyPalette.terracotta
                                          .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: ok
                                      ? CozyPalette.cocoaInk
                                      : CozyPalette.terracotta,
                                ),
                              ),
                            );
                          }(),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Action row
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (missingAny)
                          OutlinedButton.icon(
                            onPressed: () => _pinMissing(recipe),
                            icon: Icon(
                              pinned
                                  ? Icons.playlist_add_check_rounded
                                  : Icons.playlist_add_rounded,
                              size: 15,
                            ),
                            label: Text(
                              pinned ? 'On List' : 'Add Missing to List',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: CozyPalette.cocoaInk,
                              side: const BorderSide(
                                color: CozyPalette.softBorder,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 34),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        CozyPrimaryButton(
                          label: !levelUnlocked
                              ? 'Unlock Lv.${recipe.unlockLevel}'
                              : (!hasApp
                                  ? 'Need Appliance'
                                  : (hasIngs ? 'Cook!' : 'Missing Items')),
                          icon: canCook
                              ? Icons.local_fire_department_rounded
                              : Icons.lock_outline_rounded,
                          compact: true,
                          onPressed:
                              canCook ? () => _startCooking(recipe) : null,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMiniGame(Recipe recipe, GameState state) {
    final stepIdx = _stage.index;

    return SingleChildScrollView(
      key: ValueKey('minigame_${recipe.id}_${_stage.name}'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 3-step pill header
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: i <= stepIdx
                          ? CozyPalette.terracotta
                          : CozyPalette.cardSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: i <= stepIdx
                            ? CozyPalette.terracotta
                            : CozyPalette.softBorder,
                      ),
                    ),
                    child: Text(
                      const ['1. Prep', '2. Simmer', '3. Serve'][i],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: i <= stepIdx
                            ? CozyPalette.cardSurface
                            : CozyPalette.cocoaInk.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),

          if (_stage == _CookStage.prep) _buildPrepStep(recipe, state),
          if (_stage == _CookStage.simmer) _buildSimmerStep(recipe, state),
          if (_stage == _CookStage.serve) _buildServeStep(recipe, state),
        ],
      ),
    );
  }

  Widget _buildPrepStep(Recipe recipe, GameState state) {
    final ingredientIds = recipe.ingredients.keys.toList();
    final allTossed = _tossedIngredients.length >= ingredientIds.length;

    return CozyCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          const Text(
            'Toss each ingredient into the pot!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${_tossedIngredients.length}/${ingredientIds.length} prepped',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: CozyPalette.sage,
            ),
          ),
          const SizedBox(height: 12),

          // Animated kitchen prep stage: Mom + chopping board + flying slices + palayok
          AnimatedBuilder(
            animation: _meterController,
            builder: (context, _) => _AnimatedKitchenStage(
              stage: _CookStage.prep,
              recipe: recipe,
              momOutfitColorHex: state.momStats.outfitColorHex,
              timeSeconds: _sceneTime,
              stirAngle: _stirAngle,
              sinceChopBurst: _sceneTime - _lastChopBurst,
              sinceStirBurst: _sceneTime - _lastStirBurst,
              tossedCount: _tossedIngredients.length,
              totalCount: ingredientIds.length,
              flyingSlices: List.unmodifiable(_flyingSlices),
            ),
          ),
          const SizedBox(height: 14),

          // Ingredient chips to toss
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final id in ingredientIds)
                () {
                  final item = GroceryCatalog.byId(id);
                  final qty = recipe.ingredients[id] ?? 1;
                  final tossed = _tossedIngredients.contains(id);
                  return ActionChip(
                    avatar: Text(
                      tossed ? '✓' : (item?.emoji ?? '🧺'),
                      style: const TextStyle(fontSize: 15),
                    ),
                    label: Text(
                      '$qty× ${item?.name ?? id}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        decoration: tossed ? TextDecoration.lineThrough : null,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    backgroundColor: tossed
                        ? CozyPalette.mint.withValues(alpha: 0.55)
                        : CozyPalette.cream,
                    side: BorderSide(
                      color: tossed
                          ? CozyPalette.sage
                          : CozyPalette.terracotta.withValues(alpha: 0.5),
                    ),
                    onPressed: tossed ? null : () => _tossIngredient(id),
                  );
                }(),
            ],
          ),
          const SizedBox(height: 16),
          CozyPrimaryButton(
            label: allTossed ? 'Start Simmering' : 'Tap all ingredients first',
            icon: Icons.local_fire_department_rounded,
            expanded: true,
            onPressed: allTossed ? _startSimmer : null,
          ),
        ],
      ),
    );
  }

  Widget _buildSimmerStep(Recipe recipe, GameState state) {
    final stirCount = _stirResults.length;

    return CozyCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          const Text(
            'Simmer & Stir Gently',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap Stir inside the golden glow — cozy kitchens never burn!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 12),

          // Animated simmering clay pot + flickering flame + circular sandok ladle
          AnimatedBuilder(
            animation: _meterController,
            builder: (context, _) => _AnimatedKitchenStage(
              stage: _CookStage.simmer,
              recipe: recipe,
              momOutfitColorHex: state.momStats.outfitColorHex,
              timeSeconds: _sceneTime,
              stirAngle: _stirAngle,
              sinceChopBurst: _sceneTime - _lastChopBurst,
              sinceStirBurst: _sceneTime - _lastStirBurst,
              tossedCount: _tossedIngredients.length,
              totalCount: recipe.ingredients.length,
              flyingSlices: const [],
              stirCount: stirCount,
            ),
          ),
          const SizedBox(height: 14),

          // Gentle oscillating warmth meter
          AnimatedBuilder(
            animation: _meterController,
            builder: (context, _) {
              final val = _meterController.value;
              return LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final needleLeft = (val * (width - 14)).clamp(0.0, width - 14);
                  return Column(
                    children: [
                      SizedBox(
                        height: 30,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            // Full bar (Warm base)
                            Container(
                              height: 18,
                              width: width,
                              decoration: BoxDecoration(
                                color: CozyPalette.peach.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: CozyPalette.softBorder,
                                ),
                              ),
                            ),
                            // Delicious zone (0.16..0.84)
                            Positioned(
                              left: width * 0.16,
                              width: width * 0.68,
                              child: Container(
                                height: 18,
                                decoration: BoxDecoration(
                                  color:
                                      CozyPalette.sage.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            // Masterpiece sweet spot (0.34..0.66)
                            Positioned(
                              left: width * 0.34,
                              width: width * 0.32,
                              child: Container(
                                height: 18,
                                decoration: BoxDecoration(
                                  color: CozyPalette.goldStar,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            // Moving wooden spoon needle
                            Positioned(
                              left: needleLeft,
                              child: Container(
                                width: 14,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: CozyPalette.cocoaInk,
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(
                                    color: CozyPalette.cream,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Warm',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              '✨ Masterpiece ✨',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.terracotta,
                              ),
                            ),
                          ),
                          Text(
                            'Warm',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
          const SizedBox(height: 12),

          // Recorded stirs
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < 3; i++)
                CozyPillBadge(
                  label: i < _stirResults.length
                      ? _stirResults[i].label
                      : 'Stir ${i + 1}',
                  backgroundColor: i < _stirResults.length
                      ? (_stirResults[i] == MealQuality.masterpiece
                          ? CozyPalette.goldStar.withValues(alpha: 0.6)
                          : CozyPalette.mint.withValues(alpha: 0.55))
                      : CozyPalette.cream,
                  fontSize: 10.5,
                ),
            ],
          ),
          const SizedBox(height: 14),

          CozyPrimaryButton(
            label: 'Stir! ($stirCount/3)',
            icon: Icons.soup_kitchen_rounded,
            backgroundColor: CozyPalette.terracotta,
            expanded: true,
            onPressed: _tapStir,
          ),
        ],
      ),
    );
  }

  Widget _buildServeStep(Recipe recipe, GameState state) {
    final dishSnapshot = _cookedDish;
    if (dishSnapshot == null) {
      return const SizedBox.shrink();
    }

    final liveDish = state.cookedDishes
        .where((d) => d.dishId == dishSnapshot.dishId)
        .firstOrNull;
    final servingsLeft = liveDish?.servingsRemaining ?? 0;

    final qualityTitle = switch (dishSnapshot.quality) {
      MealQuality.warm => 'Warm & Comforting!',
      MealQuality.delicious => 'Delicious Home Cooking!',
      MealQuality.masterpiece => "Nanay's Masterpiece!",
    };

    return CozyCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _meterController,
            builder: (context, _) => _AnimatedKitchenStage(
              stage: _CookStage.serve,
              recipe: recipe,
              momOutfitColorHex: state.momStats.outfitColorHex,
              timeSeconds: _sceneTime,
              stirAngle: _stirAngle,
              sinceChopBurst: 10,
              sinceStirBurst: 10,
              tossedCount: recipe.ingredients.length,
              totalCount: recipe.ingredients.length,
              flyingSlices: const [],
              stirCount: 3,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            qualityTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: CozyPalette.terracotta,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            dishSnapshot.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final tag in dishSnapshot.tags)
                NutritionTagChip(tag: tag, compact: true),
              CozyPillBadge(
                label: 'Nutrition ${dishSnapshot.nutritionScore}',
                backgroundColor: CozyPalette.mint.withValues(alpha: 0.45),
                fontSize: 10.5,
              ),
              CozyPillBadge(
                label: 'Servings left: $servingsLeft',
                backgroundColor: CozyPalette.peach.withValues(alpha: 0.4),
                fontSize: 10.5,
              ),
            ],
          ),
          if (_serveFeedback != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: CozyPalette.mint.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _serveFeedback!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: CozyPalette.cocoaInk,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),

          CozyPrimaryButton(
            label: 'Feed ${state.toddler.name}',
            icon: Icons.child_care_rounded,
            backgroundColor: CozyPalette.sage,
            expanded: true,
            onPressed: servingsLeft > 0
                ? () {
                    final ok = widget.controller
                        .serveDishToToddler(dishSnapshot.dishId);
                    if (ok) {
                      widget.audio.playHeart();
                      setState(() {
                        _serveFeedback =
                            'Served warm ${dishSnapshot.name} to ${state.toddler.name}!';
                      });
                    }
                  }
                : null,
          ),
          const SizedBox(height: 8),
          CozyPrimaryButton(
            label: "Pack ${state.phone.husbandName}'s Baon",
            icon: Icons.lunch_dining_rounded,
            backgroundColor: CozyPalette.terracotta,
            expanded: true,
            onPressed: servingsLeft > 0
                ? () {
                    final ok = widget.controller
                        .packBaonForHusband(dishSnapshot.dishId);
                    if (ok) {
                      widget.audio.playHeart();
                      setState(() {
                        _serveFeedback =
                            'Packed loving baon for ${state.phone.husbandName}!';
                      });
                    }
                  }
                : null,
          ),
          const SizedBox(height: 8),
          CozyPrimaryButton(
            label: servingsLeft > 0 ? 'Save in Fridge' : 'Back to Kitchen',
            icon: Icons.kitchen_rounded,
            backgroundColor: CozyPalette.honeyWood,
            expanded: true,
            onPressed: _exitMiniGame,
          ),
        ],
      ),
    );
  }
}

/// Compact illustrated kitchen stage for Prep, Simmer, and Serve cooking steps.
class _AnimatedKitchenStage extends StatelessWidget {
  const _AnimatedKitchenStage({
    required this.stage,
    required this.recipe,
    required this.momOutfitColorHex,
    required this.timeSeconds,
    required this.stirAngle,
    required this.sinceChopBurst,
    required this.sinceStirBurst,
    required this.tossedCount,
    required this.totalCount,
    required this.flyingSlices,
    this.stirCount = 0,
  });

  final _CookStage stage;
  final Recipe recipe;
  final String momOutfitColorHex;
  final double timeSeconds;
  final double stirAngle;
  final double sinceChopBurst;
  final double sinceStirBurst;
  final int tossedCount;
  final int totalCount;
  final List<_FlyingIngredient> flyingSlices;
  final int stirCount;

  @override
  Widget build(BuildContext context) {
    final stageHeight = stage == _CookStage.serve ? 132.0 : 150.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        height: stageHeight,
        width: double.infinity,
        decoration: BoxDecoration(
          border: Border.all(color: CozyPalette.softBorder, width: 1.4),
          borderRadius: BorderRadius.circular(18),
        ),
        child: CustomPaint(
          painter: _KitchenStagePainter(
            stage: stage,
            dishAccent: CozyPalette.colorFromHex(recipe.accentColorHex),
            momOutfitColorHex: momOutfitColorHex,
            timeSeconds: timeSeconds,
            stirAngle: stirAngle,
            sinceChopBurst: sinceChopBurst,
            sinceStirBurst: sinceStirBurst,
            tossedCount: tossedCount,
            totalCount: totalCount,
            flyingSlices: flyingSlices,
            stirCount: stirCount,
          ),
        ),
      ),
    );
  }
}

class _KitchenStagePainter extends CustomPainter {
  _KitchenStagePainter({
    required this.stage,
    required this.dishAccent,
    required this.momOutfitColorHex,
    required this.timeSeconds,
    required this.stirAngle,
    required this.sinceChopBurst,
    required this.sinceStirBurst,
    required this.tossedCount,
    required this.totalCount,
    required this.flyingSlices,
    required this.stirCount,
  });

  final _CookStage stage;
  final Color dishAccent;
  final String momOutfitColorHex;
  final double timeSeconds;
  final double stirAngle;
  final double sinceChopBurst;
  final double sinceStirBurst;
  final int tossedCount;
  final int totalCount;
  final List<_FlyingIngredient> flyingSlices;
  final int stirCount;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final counterY = h * 0.70;

    // 1. Pastel tiled kitchen wall backdrop
    final wallRect = Rect.fromLTWH(0, 0, w, counterY);
    final wallGrad = LinearGradient(
      colors: [
        const Color(0xFFFFF6E8),
        stage == _CookStage.simmer
            ? const Color(0xFFFFE9D2)
            : const Color(0xFFFBEEDC),
      ],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
    canvas.drawRect(wallRect, Paint()..shader = wallGrad.createShader(wallRect));

    // Soft backsplash grid tiles
    final tilePaint = Paint()
      ..color = CozyPalette.softBorder.withValues(alpha: 0.48)
      ..strokeWidth = 1.0;
    const tileStep = 24.0;
    for (var y = counterY - tileStep; y > h * 0.25; y -= tileStep) {
      canvas.drawLine(Offset(0, y), Offset(w, y), tilePaint);
    }
    for (var x = tileStep; x < w; x += tileStep) {
      canvas.drawLine(Offset(x, h * 0.28), Offset(x, counterY), tilePaint);
    }

    // Little sunny window frame at upper-right
    final winRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w - 78, 12, 58, 42),
      const Radius.circular(8),
    );
    canvas.drawRRect(winRect, Paint()..color = CozyPalette.capizGlow);
    canvas.drawRRect(
      winRect,
      Paint()
        ..color = CozyPalette.windowFrame.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawLine(
      Offset(w - 49, 12),
      Offset(w - 49, 54),
      Paint()
        ..color = CozyPalette.windowFrame.withValues(alpha: 0.4)
        ..strokeWidth = 1.2,
    );

    // 2. Chibi Mom standing behind the kitchen counter
    final momFoot = Offset(w * 0.20, counterY + 20);
    final bubble = switch (stage) {
      _CookStage.prep =>
        tossedCount >= totalCount ? 'Ready! ✨' : 'Chop, chop!',
      _CookStage.simmer => stirCount > 0 ? 'Smells so good!' : 'Simmer...',
      _CookStage.serve => 'Kain na! 💛',
    };
    CharacterPainter.paintMom(
      canvas,
      momFoot,
      78,
      timeSeconds,
      outfitColorHex: momOutfitColorHex,
      pose: stage == _CookStage.serve
          ? CharacterPose.waving
          : CharacterPose.cooking,
    );
    // Draw speech bubble lifted ~12px clear of Mom's hair bun.
    _paintElevatedBubble(canvas, Offset(momFoot.dx, 18), bubble);

    // 3. Fully opaque honey-wood kitchen counter surface & front lip
    canvas.drawRect(
      Rect.fromLTWH(0, counterY, w, h - counterY),
      Paint()..color = CozyPalette.honeyWood,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, counterY, w, 7),
      Paint()..color = CozyPalette.lighten(CozyPalette.honeyWood, 0.12),
    );
    canvas.drawLine(
      Offset(0, counterY),
      Offset(w, counterY),
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.28)
        ..strokeWidth = 1.2,
    );

    if (stage == _CookStage.prep) {
      _paintPrepProps(canvas, w, h, counterY);
    } else if (stage == _CookStage.simmer) {
      _paintSimmerProps(canvas, w, h, counterY);
    } else {
      _paintServeProps(canvas, w, h, counterY);
    }
  }

  void _paintPrepProps(Canvas canvas, double w, double h, double counterY) {
    // Wooden chopping board on left-center of counter
    final boardCenter = Offset(w * 0.48, counterY + 18);
    final boardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: boardCenter, width: 70, height: 18),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      boardRect,
      Paint()..color = const Color(0xFFE7C89E),
    );
    canvas.drawRRect(
      boardRect,
      CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.42),
    );

    // Fresh veggie slices on board
    final sliceColors = [
      CozyPalette.leafGreen,
      CozyPalette.warmAmber,
      CozyPalette.terracotta,
    ];
    for (var i = 0; i < 3; i++) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(boardCenter.dx - 16 + i * 11, boardCenter.dy - 1),
          width: 10,
          height: 6,
        ),
        Paint()..color = sliceColors[i],
      );
    }

    // Animated slicing knife chopping over board
    final chopSpeed = sinceChopBurst >= 0 && sinceChopBurst < 0.7 ? 18.0 : 5.0;
    final chopAngle = math.sin(timeSeconds * chopSpeed) * 0.28 - 0.12;
    canvas.save();
    canvas.translate(boardCenter.dx + 22, boardCenter.dy - 12);
    canvas.rotate(chopAngle);
    // Handle
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, -4, 18, 7),
        const Radius.circular(3),
      ),
      Paint()..color = CozyPalette.cocoaInk,
    );
    // Blade
    final blade = Path()
      ..moveTo(0, -3)
      ..lineTo(-26, -3)
      ..lineTo(-22, 7)
      ..lineTo(0, 6)
      ..close();
    canvas.drawPath(blade, Paint()..color = const Color(0xFFEFF4F7));
    canvas.drawPath(
      blade,
      CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.45),
    );
    canvas.restore();

    // Clay palayok pot on right
    final potCenter = Offset(w * 0.78, counterY + 8);
    _paintSteam(canvas, potCenter.translate(0, -24), 3, 1.0);
    _paintPalayok(canvas, potCenter, showBroth: tossedCount > 0);

    // Flying parabolic ingredient slices + splash ripples on landing
    for (final slice in flyingSlices) {
      final t = ((timeSeconds - slice.startPhase) / 0.65).clamp(0.0, 1.0);
      if (t < 1.0) {
        final x = boardCenter.dx + (potCenter.dx - boardCenter.dx) * t;
        final baseY =
            boardCenter.dy - 8 + (potCenter.dy - 12 - (boardCenter.dy - 8)) * t;
        final arcY = baseY - math.sin(t * math.pi) * 58;
        canvas.drawCircle(
          Offset(x, arcY),
          8.5,
          Paint()..color = slice.color.withValues(alpha: 0.95),
        );
        canvas.drawCircle(
          Offset(x, arcY),
          8.5,
          CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.35),
        );
      } else {
        final rippleT = ((timeSeconds - slice.startPhase - 0.65) / 0.55)
            .clamp(0.0, 1.0);
        final r = 8.0 + rippleT * 24.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: potCenter.translate(0, -14),
            width: r * 1.9,
            height: r * 0.65,
          ),
          Paint()
            ..color = CozyPalette.skyBlue.withValues(alpha: 0.7 * (1 - rippleT))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
      }
    }
  }

  void _paintSimmerProps(Canvas canvas, double w, double h, double counterY) {
    final potCenter = Offset(w * 0.64, counterY + 2);

    // Warm burner base + flickering cozy stove flames
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(potCenter.dx, counterY + 20),
          width: 96,
          height: 12,
        ),
        const Radius.circular(5),
      ),
      Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.75),
    );
    for (var i = -2; i <= 2; i++) {
      final flicker = math.sin(timeSeconds * 11.0 + i * 1.7) * 3.0;
      final fx = potCenter.dx + i * 14.0;
      final flame = Path()
        ..moveTo(fx - 5, counterY + 14)
        ..quadraticBezierTo(fx, counterY + 1 + flicker, fx + 5, counterY + 14)
        ..close();
      canvas.drawPath(
        flame,
        Paint()..color = i.isEven ? CozyPalette.warmAmber : CozyPalette.terracotta,
      );
    }

    // Rising steam curls
    _paintSteam(canvas, potCenter.translate(0, -28), 4, 1.25);

    // Palayok clay pot with simmering broth & floating veggie dots
    _paintPalayok(canvas, potCenter, showBroth: true, bubbling: true);

    // Wooden sandok ladle stirring in smooth circular orbits
    final orbitX = math.cos(stirAngle) * 18.0;
    final orbitY = math.sin(stirAngle) * 5.0;
    final tip = Offset(potCenter.dx + orbitX, potCenter.dy - 14 + orbitY);
    final handleTop = Offset(potCenter.dx + orbitX * 0.45 + 22, potCenter.dy - 64);

    canvas.drawLine(
      tip,
      handleTop,
      Paint()
        ..color = const Color(0xFFB58052)
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawOval(
      Rect.fromCenter(center: tip, width: 16, height: 9),
      Paint()..color = const Color(0xFF9E6B40),
    );

    // Golden sparkle burst on recent stir tap
    if (sinceStirBurst >= 0 && sinceStirBurst < 0.8) {
      final p = (sinceStirBurst / 0.8).clamp(0.0, 1.0);
      for (var i = 0; i < 4; i++) {
        final ang = i * (math.pi / 2) + p * 1.4;
        final sr = 18.0 + p * 26.0;
        _paintSparkle(
          canvas,
          potCenter.translate(math.cos(ang) * sr, -24 + math.sin(ang) * sr * 0.55),
          6.5 * (1 - p * 0.5),
          CozyPalette.goldStar.withValues(alpha: 1 - p),
        );
      }
    }
  }

  void _paintServeProps(Canvas canvas, double w, double h, double counterY) {
    final plateCenter = Offset(w * 0.64, counterY + 6);

    // Golden aura behind dish
    canvas.drawCircle(
      plateCenter.translate(0, -14),
      44,
      Paint()
        ..shader = RadialGradient(
          colors: [
            CozyPalette.goldStar.withValues(alpha: 0.35),
            CozyPalette.goldStar.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCircle(center: plateCenter.translate(0, -14), radius: 44),
        ),
    );

    // Ceramic serving plate & steaming Filipino dish
    canvas.drawOval(
      Rect.fromCenter(center: plateCenter, width: 92, height: 24),
      Paint()..color = CozyPalette.cardSurface,
    );
    canvas.drawOval(
      Rect.fromCenter(center: plateCenter, width: 92, height: 24),
      CozyPalette.outlinePaint(strokeWidth: 1.4, alpha: 0.45),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: plateCenter.translate(0, -5),
        width: 68,
        height: 18,
      ),
      Paint()..color = dishAccent.withValues(alpha: 0.9),
    );
    // Herb garnishes
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        plateCenter.translate(-14 + i * 9.0, -7 + (i.isEven ? -2 : 2)),
        3.2,
        Paint()..color = CozyPalette.leafGreen,
      );
    }

    _paintSteam(canvas, plateCenter.translate(0, -18), 3, 0.9);

    // Twinkling golden sparkles around the plated dish
    for (var i = 0; i < 5; i++) {
      final pulse = 0.55 + 0.45 * math.sin(timeSeconds * 4.5 + i * 1.4);
      final ang = i * (2 * math.pi / 5) + timeSeconds * 0.4;
      final pt = plateCenter.translate(
        math.cos(ang) * 46,
        -22 + math.sin(ang) * 20,
      );
      _paintSparkle(
        canvas,
        pt,
        6.5 * pulse,
        CozyPalette.goldStar.withValues(alpha: 0.9),
      );
    }
  }

  void _paintPalayok(
    Canvas canvas,
    Offset center, {
    required bool showBroth,
    bool bubbling = false,
  }) {
    // Clay pot shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: center.translate(0, 14),
        width: 82,
        height: 16,
      ),
      Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.14),
    );
    // Pot belly
    final potRect = Rect.fromCenter(
      center: center.translate(0, -2),
      width: 78,
      height: 36,
    );
    canvas.drawOval(potRect, Paint()..color = const Color(0xFFCC7858));
    canvas.drawOval(
      potRect,
      CozyPalette.outlinePaint(strokeWidth: 1.4, alpha: 0.45),
    );
    // Pot handles
    canvas.drawOval(
      Rect.fromCenter(center: center.translate(-42, -6), width: 14, height: 8),
      Paint()..color = const Color(0xFFB56448),
    );
    canvas.drawOval(
      Rect.fromCenter(center: center.translate(42, -6), width: 14, height: 8),
      Paint()..color = const Color(0xFFB56448),
    );
    // Rim
    final rimRect = Rect.fromCenter(
      center: center.translate(0, -14),
      width: 68,
      height: 18,
    );
    canvas.drawOval(rimRect, Paint()..color = const Color(0xFF9C4F38));
    canvas.drawOval(
      rimRect,
      CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45),
    );

    if (showBroth) {
      canvas.drawOval(
        Rect.fromCenter(
          center: center.translate(0, -14),
          width: 58,
          height: 13,
        ),
        Paint()..color = dishAccent.withValues(alpha: 0.92),
      );
      if (bubbling) {
        for (var i = 0; i < 5; i++) {
          final bt = (timeSeconds * 1.8 + i * 0.42) % 1.0;
          final bx = center.dx - 18 + i * 9.0;
          final by = center.dy - 14 - math.sin(bt * math.pi) * 6.0;
          canvas.drawCircle(
            Offset(bx, by),
            2.2 + (1 - bt) * 2.0,
            Paint()..color = CozyPalette.cream.withValues(alpha: 0.8),
          );
        }
      }
    }
  }

  void _paintSteam(Canvas canvas, Offset origin, int count, double scale) {
    final paint = Paint()
      ..color = CozyPalette.cardSurface.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * scale
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < count; i++) {
      final phase = (timeSeconds * 0.9 + i * 0.37) % 1.0;
      final sx = origin.dx + (i - (count - 1) / 2) * 16.0;
      final sy = origin.dy - phase * 30.0 * scale;
      final sway = math.sin(timeSeconds * 3.5 + i * 1.5) * 4.5;
      final p = Path()
        ..moveTo(sx, sy + 12)
        ..quadraticBezierTo(sx + sway, sy + 4, sx - sway * 0.6, sy - 6);
      canvas.drawPath(
        p,
        paint..color = CozyPalette.cardSurface.withValues(alpha: 0.8 * (1 - phase)),
      );
    }
  }

  void _paintSparkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy - r * 0.18, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + r * 0.18, c.dy + r * 0.18, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy + r * 0.18, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - r * 0.18, c.dy - r * 0.18, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  void _paintElevatedBubble(Canvas canvas, Offset center, String text) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: CozyPalette.cocoaInk,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          height: 1.05,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final bw = tp.width + 16;
    final bh = tp.height + 10;
    final left = (center.dx - bw / 2).clamp(8.0, 260.0);
    final top = (center.dy - bh / 2).clamp(4.0, 40.0);
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, bw, bh),
      const Radius.circular(999),
    );

    canvas.drawRRect(
      rect.shift(const Offset(0, 1.5)),
      Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.12),
    );
    canvas.drawRRect(
      rect,
      Paint()..color = CozyPalette.cardSurface,
    );
    canvas.drawRRect(
      rect,
      CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.48),
    );
    // Tiny tail pointing toward Mom's bun
    final tailX = center.dx.clamp(left + 10, left + bw - 10);
    final tail = Path()
      ..moveTo(tailX - 4, top + bh - 0.5)
      ..lineTo(tailX, top + bh + 5.0)
      ..lineTo(tailX + 4, top + bh - 0.5)
      ..close();
    canvas.drawPath(tail, Paint()..color = CozyPalette.cardSurface);
    canvas.drawPath(
      Path()
        ..moveTo(tailX - 4, top + bh - 0.5)
        ..lineTo(tailX, top + bh + 5.0)
        ..lineTo(tailX + 4, top + bh - 0.5),
      CozyPalette.outlinePaint(strokeWidth: 1.0, alpha: 0.45),
    );

    tp.paint(canvas, Offset(left + 8, top + 5));
  }

  @override
  bool shouldRepaint(covariant _KitchenStagePainter oldDelegate) =>
      oldDelegate.timeSeconds != timeSeconds ||
      oldDelegate.stage != stage ||
      oldDelegate.stirAngle != stirAngle ||
      oldDelegate.tossedCount != tossedCount ||
      oldDelegate.flyingSlices.length != flyingSlices.length ||
      oldDelegate.stirCount != stirCount;
}
