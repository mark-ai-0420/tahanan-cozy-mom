import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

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
  String labelFor(int allCount) {
    switch (this) {
      case _CookingFilter.all:
        return 'All ($allCount)';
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

bool _isPorridgeOrSoupRecipe(Recipe recipe) {
  return switch (recipe.id) {
    'champorado' ||
    'arroz_caldo' ||
    'oatmeal_saba' ||
    'kalabasa_soup' ||
    'sinigang' ||
    'chicken_tinola' ||
    'nilagang_baka' =>
      true,
    _ => false,
  };
}

/// Recipe Book + 3-step Cozy Cooking Mini-Game (Prep -> Simmer & Stir -> Serve).
class CookingScreen extends StatefulWidget {
  const CookingScreen({
    super.key,
    required this.controller,
    required this.audio,
    this.onOpenGrocery,
    this.isDocked = false,
  });

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onOpenGrocery;
  final bool isDocked;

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
  double _serveEnteredAt = -10.0;
  double _stirAngle = 0.0;
  String? _serveFeedback;

  // Scroll fade hint on filter chips so "Date" never clips silently at 360px.
  final ScrollController _filterScroll = ScrollController();
  bool _showFilterRightFade = false;

  @override
  void initState() {
    super.initState();
    _meterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )
      ..addListener(_onMeterTick)
      ..repeat(reverse: true);
    _filterScroll.addListener(_updateFilterFade);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFilterFade());
  }

  void _updateFilterFade() {
    if (!mounted || !_filterScroll.hasClients) return;
    final pos = _filterScroll.position;
    final hasMore = pos.maxScrollExtent > 4 && pos.pixels < pos.maxScrollExtent - 4;
    if (hasMore != _showFilterRightFade) {
      setState(() => _showFilterRightFade = hasMore);
    }
  }

  void _onMeterTick() {
    final durSec = (_meterController.duration?.inMilliseconds ?? 2200) / 1000.0;
    final delta = (_meterController.value - _prevMeterVal).abs() * durSec;
    _prevMeterVal = _meterController.value;
    if (delta > 0 && delta < 1.0) {
      _sceneTime += delta;
      final sinceStir = _sceneTime - _lastStirBurst;
      final boost = sinceStir >= 0 && sinceStir < 0.9 ? 6.5 : 1.1;
      _stirAngle += delta * boost;
      _flyingSlices.removeWhere((s) => (_sceneTime - s.startPhase) > 1.25);
    }
  }

  Duration _durationForRecipe(Recipe recipe) {
    final speedFactor = (1.0 -
            (recipe.unlockLevel - 1) * 0.14 -
            ((recipe.cookTimeSeconds - 5).clamp(0, 10) * 0.025))
        .clamp(0.56, 1.0);
    final ms = (2400 * speedFactor).round().clamp(1180, 2500);
    return Duration(milliseconds: ms);
  }

  (double, double) _sweetSpotRange() {
    final bonus = widget.controller.cookingSweetSpotBonus.clamp(0.0, 0.14);
    final halfWidth = (0.16 + bonus * 0.5).clamp(0.16, 0.23);
    final minVal = (0.5 - halfWidth).clamp(0.18, 0.34);
    final maxVal = (0.5 + halfWidth).clamp(0.66, 0.82);
    return (minVal, maxVal);
  }

  @override
  void dispose() {
    _meterController.removeListener(_onMeterTick);
    _meterController.dispose();
    _filterScroll.removeListener(_updateFilterFade);
    _filterScroll.dispose();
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

  int _effectiveEnergyCost(Recipe recipe, List<String> ownedAppliances) {
    final cookDiscount =
        AppliancesCatalog.totalCookingEnergyDiscount(ownedAppliances);
    return (recipe.energyCost * (1.0 - cookDiscount)).round().clamp(2, 40);
  }

  bool _canCookRecipe(Recipe recipe, GameState state) {
    return state.momStats.level >= recipe.unlockLevel &&
        _hasRequiredAppliance(recipe, state.ownedApplianceIds) &&
        _hasAllIngredients(recipe, state.pantry);
  }

  void _showSnack(String message, {Color? bg}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: bg ?? CozyPalette.terracotta,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 2400),
        ),
      );
  }

  void _startCooking(Recipe recipe) {
    final state = widget.controller.state;
    final cost = _effectiveEnergyCost(recipe, state.ownedApplianceIds);
    if (state.momStats.energy < cost) {
      widget.audio.playTap();
      _showSnack(
        'Need $cost⚡ for ${recipe.name} — take a quick kape break first! ☕',
        bg: CozyPalette.honeyWood,
      );
      return;
    }

    widget.audio.playTap();
    final nextDur = _durationForRecipe(recipe);
    if (_meterController.duration != nextDur) {
      _meterController.duration = nextDur;
      _meterController.repeat(reverse: true);
    }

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
      _serveEnteredAt = -10.0;
    });
  }

  void _exitMiniGame() {
    widget.audio.playTap();
    setState(() {
      _activeRecipe = null;
      _cookedDish = null;
      _flyingSlices.clear();
      _serveFeedback = null;
      _serveEnteredAt = -10.0;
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
    final (sweetMin, sweetMax) = _sweetSpotRange();
    if (needle >= sweetMin && needle <= sweetMax) {
      return MealQuality.masterpiece;
    }
    if (needle >= 0.14 && needle <= 0.86) return MealQuality.delicious;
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
          _serveEnteredAt = _sceneTime;
        });
      } else {
        final errMsg = widget.controller.lastFeedbackMessage ??
            'Could not finish ${recipe.name} — check ingredients & energy.';
        _showSnack(errMsg, bg: CozyPalette.terracotta);
        _exitMiniGame();
      }
    }
  }

  void _pinMissing(Recipe recipe) {
    widget.audio.playTap();
    widget.controller.pinRecipeToGroceryList(recipe.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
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
        final body = AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: active == null
              ? _buildRecipeBook(state)
              : _buildMiniGame(active, state),
        );

        // When docked inside HomeScreen's side panel, avoid duplicating the
        // outer "Cozy Kitchen" header bar!
        if (widget.isDocked) {
          return Material(
            color: CozyPalette.cream,
            child: Column(
              children: [
                if (active != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 6, 10, 2),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: CozyPalette.cocoaInk,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          onPressed: _exitMiniGame,
                        ),
                        Expanded(
                          child: Text(
                            active.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: CozyPalette.cocoaInk,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        CozyPillBadge(
                          label:
                              '${state.momStats.energy.round()}/${state.momStats.maxEnergy.round()}',
                          icon: Icons.bolt_rounded,
                          backgroundColor:
                              CozyPalette.warmAmber.withValues(alpha: 0.28),
                          borderColor:
                              CozyPalette.warmAmber.withValues(alpha: 0.6),
                          fontSize: 11,
                        ),
                      ],
                    ),
                  ),
                Expanded(child: body),
              ],
            ),
          );
        }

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
          body: body,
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
    final sweetBonusPct = (widget.controller.cookingSweetSpotBonus * 100).round();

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

    WidgetsBinding.instance.addPostFrameCallback((_) => _updateFilterFade());

    return Column(
      key: const ValueKey('recipe_book'),
      children: [
        if (widget.isDocked)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
            child: Row(
              children: [
                Text(
                  '${RecipesCatalog.all.length} recipes',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.68),
                  ),
                ),
                const Spacer(),
                CozyPillBadge(
                  label:
                      '${state.momStats.energy.round()}/${state.momStats.maxEnergy.round()}',
                  icon: Icons.bolt_rounded,
                  backgroundColor: CozyPalette.warmAmber.withValues(alpha: 0.28),
                  borderColor: CozyPalette.warmAmber.withValues(alpha: 0.6),
                  fontSize: 11,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                ),
              ],
            ),
          ),

        // Appliance buff summary if any owned
        if (cookDiscount > 0 || cookBonus > 0 || sweetBonusPct > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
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
                      [
                        if (cookDiscount > 0)
                          '-${(cookDiscount * 100).round()}% energy',
                        if (cookBonus > 0)
                          '+${(cookBonus * 100).round()}% quality',
                        if (sweetBonusPct > 0)
                          '+$sweetBonusPct% sweet spot',
                      ].join('  ·  '),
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

        // Filter chips with right-edge scroll fade so "Date" never clips silently.
        SizedBox(
          height: 44,
          child: Stack(
            children: [
              ListView.separated(
                controller: _filterScroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 4, 28, 4),
                itemCount: _CookingFilter.values.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (context, index) {
                  final f = _CookingFilter.values[index];
                  final selected = _filter == f;
                  return ChoiceChip(
                    label: Text(
                      f.labelFor(RecipesCatalog.all.length),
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
              if (_showFilterRightFade)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 30,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            CozyPalette.cream.withValues(alpha: 0.0),
                            CozyPalette.cream,
                          ],
                        ),
                      ),
                      alignment: Alignment.centerRight,
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                ),
            ],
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
                  _effectiveEnergyCost(recipe, state.ownedApplianceIds);
              final lowEnergy = state.momStats.energy < effectiveCost;
              final tint = CozyPalette.colorFromHex(recipe.accentColorHex);
              final missingAny = !hasIngs;

              return CozyCard(
                padding: const EdgeInsets.all(12),
                borderColor: canCook && !lowEnergy
                    ? CozyPalette.sage.withValues(alpha: 0.7)
                    : (!levelUnlocked
                        ? CozyPalette.errorSoft.withValues(alpha: 0.4)
                        : CozyPalette.softBorder),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: tint.withValues(alpha: 0.8),
                            ),
                          ),
                          child: RecipeArtwork(
                            recipeId: recipe.id,
                            size: 46,
                            fallbackColor: CozyPalette.cocoaInk,
                            backgroundColor: tint.withValues(alpha: 0.35),
                            borderRadius: 13,
                            padding: 4,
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
                                    borderColor: levelUnlocked
                                        ? CozyPalette.softBorder
                                        : CozyPalette.terracotta
                                            .withValues(alpha: 0.5),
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
                                    backgroundColor: lowEnergy
                                        ? CozyPalette.errorSoft
                                            .withValues(alpha: 0.35)
                                        : CozyPalette.peach
                                            .withValues(alpha: 0.35),
                                    borderColor: lowEnergy
                                        ? CozyPalette.terracotta
                                        : CozyPalette.softBorder,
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
                    // Favorites, level/energy warnings & required appliance badges
                    if (recipe.toddlerFavorite ||
                        recipe.husbandFavorite ||
                        recipe.isDateSpecial ||
                        !hasApp ||
                        !levelUnlocked ||
                        (canCook && lowEnergy))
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
                                backgroundColor: const Color(0xFFEEE8FA),
                                borderColor: const Color(0xFFC5B4E3),
                                fontSize: 10,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                              ),
                            if (!levelUnlocked)
                              CozyPillBadge(
                                label: 'Unlocks at Mom Lv.${recipe.unlockLevel}',
                                icon: Icons.lock_rounded,
                                backgroundColor: CozyPalette.errorSoft
                                    .withValues(alpha: 0.22),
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
                            if (canCook && lowEnergy)
                              CozyPillBadge(
                                label: 'Low energy — need $effectiveCost⚡',
                                icon: Icons.coffee_rounded,
                                backgroundColor: CozyPalette.butterYellow,
                                borderColor: CozyPalette.warmAmber,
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

                    // Action row (>= 40px Cook! target)
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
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
                              size: 16,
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
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 40),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ElevatedButton.icon(
                          onPressed:
                              canCook ? () => _startCooking(recipe) : null,
                          icon: Icon(
                            canCook
                                ? Icons.local_fire_department_rounded
                                : Icons.lock_outline_rounded,
                            size: 17,
                          ),
                          label: Text(
                            !levelUnlocked
                                ? 'Unlock Lv.${recipe.unlockLevel}'
                                : (!hasApp
                                    ? 'Need Appliance'
                                    : (hasIngs ? 'Cook!' : 'Missing Items')),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: lowEnergy
                                ? CozyPalette.honeyWood
                                : CozyPalette.terracotta,
                            foregroundColor: CozyPalette.cardSurface,
                            disabledBackgroundColor: CozyPalette.softBorder,
                            disabledForegroundColor:
                                CozyPalette.cocoaInk.withValues(alpha: 0.5),
                            elevation: canCook ? 1.5 : 0,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13),
                            ),
                          ),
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

          // Dish-aware animated kitchen prep stage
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
    final (sweetMin, sweetMax) = _sweetSpotRange();
    final bonusPct = (widget.controller.cookingSweetSpotBonus * 100).round();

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
            bonusPct > 0
                ? 'Kitchen helpers widened your golden glow (+$bonusPct%)!'
                : 'Tap Stir inside the golden glow — cozy kitchens never burn!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 12),

          // Dish-aware simmering stage with hit-stop squash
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

          // Oscillating warmth meter with appliance-widened sweet spot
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
                            // Delicious zone (0.14..0.86)
                            Positioned(
                              left: width * 0.14,
                              width: width * 0.72,
                              child: Container(
                                height: 18,
                                decoration: BoxDecoration(
                                  color:
                                      CozyPalette.sage.withValues(alpha: 0.55),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            // Widened Masterpiece sweet spot
                            Positioned(
                              left: width * sweetMin,
                              width: width * (sweetMax - sweetMin),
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
    final isDinnerWindow = state.minuteOfDay >= 1020 && state.minuteOfDay <= 1320;
    final nextDate = state.phone.plannedDates
        .where((d) => !d.isCelebrated)
        .firstOrNull;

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
              dishQuality: dishSnapshot.quality,
              serveReveal: ((_sceneTime - _serveEnteredAt) / 0.95).clamp(0.0, 1.0),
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
                        _serveFeedback = widget.controller.lastFeedbackMessage ??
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
                        _serveFeedback = widget.controller.lastFeedbackMessage ??
                            'Packed loving baon for ${state.phone.husbandName}!';
                      });
                    }
                  }
                : null,
          ),
          const SizedBox(height: 8),
          CozyPrimaryButton(
            label: isDinnerWindow
                ? 'Serve Family Dinner'
                : 'Serve Family Dinner (5–10 PM)',
            icon: Icons.dinner_dining_rounded,
            backgroundColor: const Color(0xFFB27B3B),
            expanded: true,
            onPressed: servingsLeft > 0 && isDinnerWindow
                ? () {
                    final ok = widget.controller
                        .serveFamilyDinner(dishSnapshot.dishId);
                    if (ok) {
                      widget.audio.playHeart();
                      setState(() {
                        _serveFeedback = widget.controller.lastFeedbackMessage ??
                            'Warm family dinner together!';
                      });
                    }
                  }
                : null,
          ),
          const SizedBox(height: 8),
          CozyPrimaryButton(
            label: 'Eat (Mom +25 ⚡)',
            icon: Icons.bolt_rounded,
            backgroundColor: const Color(0xFF4A8BB0),
            expanded: true,
            onPressed: servingsLeft > 0
                ? () {
                    final ok =
                        widget.controller.eatDishAsMom(dishSnapshot.dishId);
                    if (ok) {
                      widget.audio.playSuccess();
                      setState(() {
                        _serveFeedback = widget.controller.lastFeedbackMessage ??
                            'Yum! +25 Mom Energy & +10 XP!';
                      });
                    }
                  }
                : null,
          ),
          if (dishSnapshot.isDateSpecial) ...[
            const SizedBox(height: 8),
            CozyPrimaryButton(
              label: nextDate != null
                  ? 'Serve for Date Night 💕'
                  : 'Serve for Date Night (Plan in Phone)',
              icon: Icons.favorite_rounded,
              backgroundColor: const Color(0xFF9C7EB8),
              expanded: true,
              onPressed: servingsLeft > 0
                  ? () {
                      if (nextDate == null) {
                        widget.audio.playTap();
                        setState(() {
                          _serveFeedback =
                              'Plan a Date Night in Phone → Date Planner to celebrate with ${dishSnapshot.name}! 💕';
                        });
                        return;
                      }
                      final mem = widget.controller.celebratePlannedDate(
                        nextDate.id,
                        allowEarly: true,
                      );
                      if (mem != null) {
                        widget.audio.playHeart();
                        setState(() {
                          _serveFeedback =
                              widget.controller.lastFeedbackMessage ??
                                  'Romantic Date Night memory unlocked! 💕';
                        });
                      } else if (widget.controller.lastFeedbackMessage != null) {
                        setState(() {
                          _serveFeedback = widget.controller.lastFeedbackMessage;
                        });
                      }
                    }
                  : null,
            ),
          ],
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
    this.dishQuality,
    this.serveReveal = 1.0,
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
  final MealQuality? dishQuality;
  final double serveReveal;

  @override
  Widget build(BuildContext context) {
    final stageHeight = stage == _CookStage.serve ? 136.0 : 150.0;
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
            recipeId: recipe.id,
            requiredApplianceId: recipe.requiredApplianceId,
            useStirringPrep: _isPorridgeOrSoupRecipe(recipe),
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
            dishQuality: dishQuality,
            serveReveal: serveReveal,
          ),
        ),
      ),
    );
  }
}

class _KitchenStagePainter extends CustomPainter {
  _KitchenStagePainter({
    required this.stage,
    required this.recipeId,
    required this.requiredApplianceId,
    required this.useStirringPrep,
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
    required this.dishQuality,
    required this.serveReveal,
  });

  final _CookStage stage;
  final String recipeId;
  final String? requiredApplianceId;
  final bool useStirringPrep;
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
  final MealQuality? dishQuality;
  final double serveReveal;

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
      _CookStage.prep => tossedCount >= totalCount
          ? 'Ready! ✨'
          : (requiredApplianceId == 'blender'
              ? 'Blend smooth!'
              : (requiredApplianceId == 'air_fryer'
                  ? 'Crisp & warm!'
                  : (useStirringPrep ? 'Swirl & stir!' : 'Chop, chop!'))),
      _CookStage.simmer => stirCount > 0 ? 'Smells so good!' : 'Simmer...',
      _CookStage.serve =>
        dishQuality == MealQuality.masterpiece ? 'Sarap! 💛' : 'Kain na! 💛',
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
    _paintElevatedBubble(canvas, w, Offset(momFoot.dx, 18), bubble);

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
    final sourceCenter = Offset(w * 0.48, counterY + 14);
    final potCenter = Offset(w * 0.78, counterY + 8);

    if (requiredApplianceId == 'blender') {
      // Blender cup swirling pastel fruit waves
      final base = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: sourceCenter.translate(0, 6),
          width: 44,
          height: 16,
        ),
        const Radius.circular(6),
      );
      canvas.drawRRect(base, Paint()..color = CozyPalette.cardSurface);
      canvas.drawRRect(
        base,
        CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45),
      );
      final cup = Path()
        ..moveTo(sourceCenter.dx - 16, sourceCenter.dy - 2)
        ..lineTo(sourceCenter.dx - 20, sourceCenter.dy - 36)
        ..lineTo(sourceCenter.dx + 20, sourceCenter.dy - 36)
        ..lineTo(sourceCenter.dx + 16, sourceCenter.dy - 2)
        ..close();
      canvas.drawPath(cup, Paint()..color = dishAccent.withValues(alpha: 0.78));
      canvas.drawPath(
        cup,
        CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45),
      );
      // Swirling wave inside blender
      final wave = Path();
      for (var i = 0; i <= 12; i++) {
        final t = i / 12.0;
        final wx = sourceCenter.dx - 16 + t * 32;
        final wy = sourceCenter.dy -
            22 +
            math.sin(timeSeconds * 8.0 + t * math.pi * 2) * 3.5;
        if (i == 0) {
          wave.moveTo(wx, wy);
        } else {
          wave.lineTo(wx, wy);
        }
      }
      canvas.drawPath(
        wave,
        Paint()
          ..color = CozyPalette.cream.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      _paintPalayok(canvas, potCenter, showBroth: tossedCount > 0);
    } else if (requiredApplianceId == 'air_fryer') {
      // Compact pastel air-fryer basket glowing warm inside
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: sourceCenter.translate(0, -14),
          width: 48,
          height: 46,
        ),
        const Radius.circular(12),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0xFFF3E2DC));
      canvas.drawRRect(
        body,
        CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: sourceCenter.translate(0, -2),
            width: 34,
            height: 20,
          ),
          const Radius.circular(6),
        ),
        Paint()
          ..color = CozyPalette.warmAmber.withValues(
            alpha: 0.35 + math.sin(timeSeconds * 5.0) * 0.15,
          ),
      );
      _paintSteam(canvas, potCenter.translate(0, -24), 3, 0.95);
      _paintPalayok(canvas, potCenter, showBroth: tossedCount > 0);
    } else if (useStirringPrep) {
      // Dish-aware palayok stirring waves for champorado, soups & porridge!
      final waveCenter = sourceCenter.translate(0, -2);
      canvas.drawOval(
        Rect.fromCenter(center: waveCenter, width: 58, height: 18),
        Paint()..color = const Color(0xFFF3EBDF),
      );
      canvas.drawOval(
        Rect.fromCenter(center: waveCenter, width: 58, height: 18),
        CozyPalette.outlinePaint(strokeWidth: 1.1, alpha: 0.42),
      );
      canvas.drawOval(
        Rect.fromCenter(center: waveCenter, width: 46, height: 12),
        Paint()..color = dishAccent.withValues(alpha: 0.85),
      );
      final ripplePhase = (timeSeconds * 1.4) % 1.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: waveCenter,
          width: 14 + ripplePhase * 30,
          height: 4 + ripplePhase * 8,
        ),
        Paint()
          ..color = CozyPalette.cream.withValues(alpha: 0.8 * (1 - ripplePhase))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      // Gentle swirling wooden spoon
      final sx = math.cos(timeSeconds * 4.5) * 10;
      final sy = math.sin(timeSeconds * 4.5) * 2.5;
      canvas.drawLine(
        Offset(waveCenter.dx + sx, waveCenter.dy + sy),
        Offset(waveCenter.dx + sx * 0.4 + 14, waveCenter.dy - 34),
        Paint()
          ..color = const Color(0xFFB58052)
          ..strokeWidth = 4.5
          ..strokeCap = StrokeCap.round,
      );
      _paintSteam(canvas, potCenter.translate(0, -24), 3, 1.0);
      _paintPalayok(canvas, potCenter, showBroth: tossedCount > 0);
    } else {
      // Classic wooden chopping board for sautés, omelettes & pasta
      final boardCenter = sourceCenter.translate(0, 4);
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
      final sliceColors = [
        CozyPalette.leafGreen,
        CozyPalette.warmAmber,
        dishAccent,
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
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, -4, 18, 7),
          const Radius.circular(3),
        ),
        Paint()..color = CozyPalette.cocoaInk,
      );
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

      _paintSteam(canvas, potCenter.translate(0, -24), 3, 1.0);
      _paintPalayok(canvas, potCenter, showBroth: tossedCount > 0);
    }

    // Rotating parabolic flying ingredient emojis + dish-matched splash ripples
    for (final slice in flyingSlices) {
      final t = ((timeSeconds - slice.startPhase) / 0.65).clamp(0.0, 1.0);
      if (t < 1.0) {
        final x = sourceCenter.dx + (potCenter.dx - sourceCenter.dx) * t;
        final baseY =
            sourceCenter.dy - 8 + (potCenter.dy - 12 - (sourceCenter.dy - 8)) * t;
        final arcY = baseY - math.sin(t * math.pi) * 58;
        final tp = TextPainter(
          text: TextSpan(
            text: slice.emoji,
            style: const TextStyle(fontSize: 18),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.save();
        canvas.translate(x, arcY);
        canvas.rotate(t * math.pi * 2.2);
        tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
        canvas.restore();
      } else {
        final rippleT = ((timeSeconds - slice.startPhase - 0.65) / 0.55)
            .clamp(0.0, 1.0);
        final r = 8.0 + rippleT * 26.0;
        canvas.drawOval(
          Rect.fromCenter(
            center: potCenter.translate(0, -14),
            width: r * 1.9,
            height: r * 0.65,
          ),
          Paint()
            ..color = dishAccent.withValues(alpha: 0.85 * (1 - rippleT))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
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

    // Palayok hit-stop squash on stir tap!
    final squashAmt = (sinceStirBurst >= 0 && sinceStirBurst < 0.24)
        ? math.sin((sinceStirBurst / 0.24) * math.pi)
        : 0.0;
    canvas.save();
    canvas.translate(potCenter.dx, potCenter.dy + 12);
    canvas.scale(1.0 + squashAmt * 0.07, 1.0 - squashAmt * 0.06);
    canvas.translate(-potCenter.dx, -(potCenter.dy + 12));
    _paintPalayok(canvas, potCenter, showBroth: true, bubbling: true);
    canvas.restore();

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
    final reveal = serveReveal.clamp(0.0, 1.0);
    final easedReveal = Curves.easeOutCubic.transform(reveal);

    // Golden aura behind dish
    canvas.drawCircle(
      plateCenter.translate(0, -14),
      44 + (1 - easedReveal) * 14,
      Paint()
        ..shader = RadialGradient(
          colors: [
            CozyPalette.goldStar.withValues(alpha: 0.35 + (1 - easedReveal) * 0.25),
            CozyPalette.goldStar.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCircle(center: plateCenter.translate(0, -14), radius: 58),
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
      Paint()..color = dishAccent.withValues(alpha: 0.92),
    );
    // Herb garnishes
    for (var i = 0; i < 4; i++) {
      canvas.drawCircle(
        plateCenter.translate(-14 + i * 9.0, -7 + (i.isEven ? -2 : 2)),
        3.2,
        Paint()..color = CozyPalette.leafGreen,
      );
    }

    _paintSteam(canvas, plateCenter.translate(0, -18), 3, 0.9 + (1 - easedReveal) * 0.5);

    // Golden lid-lift reveal animation for the first ~0.95s on Serve!
    if (reveal < 1.0) {
      final lidAlpha = (1.0 - easedReveal).clamp(0.0, 1.0);
      final lidY = plateCenter.dy - 14 - easedReveal * 52.0;
      canvas.save();
      canvas.translate(plateCenter.dx, lidY);
      canvas.rotate(-easedReveal * 0.22);
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(0, 2), width: 78, height: 42),
        math.pi,
        math.pi,
        true,
        Paint()..color = CozyPalette.goldStar.withValues(alpha: 0.9 * lidAlpha),
      );
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(0, 2), width: 78, height: 42),
        math.pi,
        math.pi,
        true,
        CozyPalette.outlinePaint(strokeWidth: 1.3, alpha: 0.45 * lidAlpha),
      );
      canvas.drawCircle(
        const Offset(0, -21),
        5.5,
        Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.95 * lidAlpha),
      );
      canvas.restore();
    }

    // Floating aroma hearts when Masterpiece!
    if (dishQuality == MealQuality.masterpiece) {
      for (var i = 0; i < 3; i++) {
        final phase = (timeSeconds * 0.75 + i * 0.34) % 1.0;
        final hx = plateCenter.dx - 22 + i * 22 + math.sin(timeSeconds * 3 + i) * 4;
        final hy = plateCenter.dy - 24 - phase * 42;
        _paintHeart(
          canvas,
          Offset(hx, hy),
          6.0 + (1 - phase) * 2.0,
          CozyPalette.roseHeart.withValues(alpha: (1 - phase) * 0.9),
        );
      }
    }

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

  void _paintHeart(Canvas canvas, Offset c, double s, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy + s * 0.45)
      ..cubicTo(
        c.dx - s * 1.1,
        c.dy - s * 0.2,
        c.dx - s * 0.65,
        c.dy - s * 1.05,
        c.dx,
        c.dy - s * 0.35,
      )
      ..cubicTo(
        c.dx + s * 0.65,
        c.dy - s * 1.05,
        c.dx + s * 1.1,
        c.dy - s * 0.2,
        c.dx,
        c.dy + s * 0.45,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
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

  void _paintElevatedBubble(
    Canvas canvas,
    double w,
    Offset center,
    String text,
  ) {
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
    final maxLeft = math.max(8.0, w - bw - 8.0);
    final left = (center.dx - bw / 2).clamp(8.0, maxLeft);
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
      oldDelegate.recipeId != recipeId ||
      oldDelegate.requiredApplianceId != requiredApplianceId ||
      oldDelegate.useStirringPrep != useStirringPrep ||
      oldDelegate.dishAccent != dishAccent ||
      oldDelegate.momOutfitColorHex != momOutfitColorHex ||
      oldDelegate.stirAngle != stirAngle ||
      oldDelegate.tossedCount != tossedCount ||
      oldDelegate.flyingSlices.length != flyingSlices.length ||
      oldDelegate.stirCount != stirCount ||
      oldDelegate.dishQuality != dishQuality ||
      oldDelegate.serveReveal != serveReveal;
}
