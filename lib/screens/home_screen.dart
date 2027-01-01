import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/isometric_room_painter.dart';
import 'package:tahanan_cozy_mom/rendering/room_viewport.dart';
import 'package:tahanan_cozy_mom/screens/chore_minigames.dart';
import 'package:tahanan_cozy_mom/screens/cooking_screen.dart';
import 'package:tahanan_cozy_mom/screens/day_summary_dialog.dart';
import 'package:tahanan_cozy_mom/screens/decor_shop_sheet.dart';
import 'package:tahanan_cozy_mom/screens/fridge_restock_screen.dart';
import 'package:tahanan_cozy_mom/screens/grocery_screen.dart';
import 'package:tahanan_cozy_mom/screens/laptop_screen.dart';
import 'package:tahanan_cozy_mom/screens/outing_world_screen.dart';
import 'package:tahanan_cozy_mom/screens/phone_screen.dart';
import 'package:tahanan_cozy_mom/screens/settings_dialog.dart';
import 'package:tahanan_cozy_mom/screens/travel_loading_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_focus_companion.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';

enum _DesktopPanel {
  companion,
  cook,
  chores,
  decor,
  toddler,
  laptop,
  phone,
  fridge,
}

/// Main interactive home hub hosting the Top HUD, Room Switcher, full-bleed
/// isometric [RoomViewport], floating context bars, and responsive action dock
/// (6-tab portrait on mobile, side-by-side split view with companion on desktop).
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.audio,
    this.onResetToTitle,
    this.enableTravelDelay = true,
  });

  static const double desktopBreakpoint = 840.0;

  final GameController controller;
  final CozyAudioService audio;
  final VoidCallback? onResetToTitle;
  final bool enableTravelDelay;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  Timer? _simTimer;
  Timer? _focusTickTimer;
  Timer? _toastTimer;
  Timer? _activityResetTimer;
  Timer? _candleDimTimer;
  late final AnimationController _pulseController;
  late final CozyFocusTimerController _focusTimer;
  final FocusNode _shortcutFocusNode = FocusNode();

  bool _buildMode = false;
  bool _isTraveling = false;
  bool _zenFocusMode = false;
  bool _dimmingToDaySummary = false;
  _DesktopPanel _desktopPanel = _DesktopPanel.companion;
  int _decorInitialTab = 0;
  int _previewRotation = 0;
  int _arrangeShakeTick = 0;
  ActiveChore? _activeInitialChore;
  double? _peekDrawerHeightFactor;
  String? _selectedFurnitureInstanceId;
  bool _showingDaySummary = false;
  bool _showingWelcomeBack = false;
  String? _visibleFeedback;
  String? _lastSeenFeedback;
  int _lastLevel = 1;
  bool _wasRinging = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _focusTimer = CozyFocusTimerController();

    _lastLevel = widget.controller.state.momStats.level;
    _wasRinging = widget.controller.hasIncomingCall;
    _lastSeenFeedback = widget.controller.lastFeedbackMessage;
    widget.controller.addListener(_onControllerChanged);

    _simTimer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      widget.controller.tick(0.5);
    });
    _focusTickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _focusTimer.tickOneSecond(onFinished: _handleFocusSessionFinished);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _checkReactivePrompts();
    });
  }

  @override
  void dispose() {
    _simTimer?.cancel();
    _focusTickTimer?.cancel();
    _toastTimer?.cancel();
    _activityResetTimer?.cancel();
    _candleDimTimer?.cancel();
    _pulseController.dispose();
    _focusTimer.dispose();
    _shortcutFocusNode.dispose();
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    _checkReactivePrompts();
  }

  void _checkReactivePrompts() {
    final c = widget.controller;

    // Level-up chime
    final currentLevel = c.state.momStats.level;
    if (currentLevel > _lastLevel) {
      _lastLevel = currentLevel;
      widget.audio.playLevelUp();
    } else if (currentLevel < _lastLevel) {
      _lastLevel = currentLevel;
    }

    // Incoming call chime
    final ringing = c.hasIncomingCall;
    if (ringing && !_wasRinging) {
      widget.audio.playPhoneRing();
    }
    _wasRinging = ringing;

    // Gentle floating feedback pill (never blocks bottom dock taps)
    final msg = c.lastFeedbackMessage;
    if (msg != null && msg != _lastSeenFeedback) {
      _lastSeenFeedback = msg;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _visibleFeedback = msg);
        _toastTimer?.cancel();
        _toastTimer = Timer(const Duration(milliseconds: 2800), () {
          if (!mounted) return;
          setState(() => _visibleFeedback = null);
          widget.controller.clearFeedback();
          _lastSeenFeedback = null;
        });
      });
    }

    // Automatic Welcome Back dialog (takes precedence over Day Summary)
    if (c.pendingAwaySummary != null && !_showingWelcomeBack) {
      _showingWelcomeBack = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          _showingWelcomeBack = false;
          return;
        }
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => WelcomeBackDialog(
            controller: widget.controller,
            audio: widget.audio,
          ),
        ).whenComplete(() {
          _showingWelcomeBack = false;
          if (mounted) _checkReactivePrompts();
        });
      });
    } else if (c.state.showDaySummary &&
        !_showingDaySummary &&
        c.pendingAwaySummary == null &&
        !_showingWelcomeBack) {
      _showingDaySummary = true;
      setState(() => _dimmingToDaySummary = true);
      _candleDimTimer?.cancel();
      _candleDimTimer = Timer(const Duration(milliseconds: 350), () {
        if (!mounted) {
          _showingDaySummary = false;
          return;
        }
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => DaySummaryDialog(
            controller: widget.controller,
            audio: widget.audio,
          ),
        ).whenComplete(() {
          _showingDaySummary = false;
          if (mounted) {
            setState(() => _dimmingToDaySummary = false);
          } else {
            _dimmingToDaySummary = false;
          }
        });
      });
    }
  }

  // --- Cozy Focus, Escape Shortcut & Desktop Panel Helpers ---

  bool get _isDesktopViewport =>
      MediaQuery.sizeOf(context).width >= HomeScreen.desktopBreakpoint;

  void _handleEscapeKey() {
    final c = widget.controller;
    if (c.previewFurniture != null || c.previewSurface != null) {
      widget.audio.playTap();
      setState(() => _previewRotation = 0);
      c.clearPreviews();
      return;
    }
    if (_buildMode) {
      widget.audio.playTap();
      setState(() {
        _buildMode = false;
        _selectedFurnitureInstanceId = null;
      });
      return;
    }
    if (_zenFocusMode) {
      _toggleZenFocusMode();
      return;
    }
    if (_isDesktopViewport && _desktopPanel != _DesktopPanel.companion) {
      widget.audio.playTap();
      _selectDesktopPanel(_DesktopPanel.companion);
    }
  }

  Future<void> _handleEndDayTapped() async {
    final c = widget.controller;
    if (c.state.minuteOfDay < 1080) {
      widget.audio.playTap();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: CozyPalette.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: CozyPalette.softBorder, width: 1.4),
          ),
          title: const Text(
            'End Day Early?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          content: Text(
            'It’s only ${c.timeOfDayLabel} — there’s still cozy daylight left! Rest for the night now?',
            style: const TextStyle(
              fontSize: 13,
              color: CozyPalette.cocoaInk,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Keep Playing',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: CozyPalette.slateText,
                ),
              ),
            ),
            CozyPrimaryButton(
              label: 'Rest Now',
              icon: Icons.bedtime_rounded,
              compact: true,
              backgroundColor: CozyPalette.lavenderNight,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    widget.audio.playHeart();
    c.endDayEarly();
  }

  void _handleFocusSessionFinished({int? elapsedSeconds}) {
    if (!mounted) return;
    final claimed = widget.controller.completeFocusSession(
      minutes: _focusTimer.selectedMinutes,
      elapsedSeconds: elapsedSeconds ?? _focusTimer.elapsedSeconds,
    );
    if (claimed) {
      widget.audio.playSuccess();
      _focusTimer.reset();
    } else {
      widget.audio.playTap();
    }
  }

  void _claimFocusSession() {
    if (!_focusTimer.canClaim || !widget.controller.canClaimFocusToday) {
      widget.audio.playTap();
      widget.controller.completeFocusSession(
        minutes: _focusTimer.selectedMinutes,
        elapsedSeconds: _focusTimer.elapsedSeconds,
      );
      return;
    }
    final elapsed = _focusTimer.elapsedSeconds;
    _focusTimer.completeNow(
      onFinished: () => _handleFocusSessionFinished(elapsedSeconds: elapsed),
    );
  }

  void _toggleZenFocusMode() {
    widget.audio.playTap();
    setState(() {
      _zenFocusMode = !_zenFocusMode;
    });
  }

  void _selectDesktopPanel(
    _DesktopPanel panel, {
    int? decorTab,
    ActiveChore? initialChore,
  }) {
    final c = widget.controller;
    _activityResetTimer?.cancel();
    if (_desktopPanel == _DesktopPanel.decor && panel != _DesktopPanel.decor) {
      c.clearPreviews();
      _previewRotation = 0;
    }
    setState(() {
      _desktopPanel = panel;
      if (decorTab != null) {
        _decorInitialTab = decorTab;
      }
      _activeInitialChore = initialChore;
    });

    switch (panel) {
      case _DesktopPanel.phone:
        if (c.unlockedRooms.contains(RoomId.living) &&
            c.state.activeRoom != RoomId.living) {
          c.setActiveRoom(RoomId.living);
        }
        c.setMomActivity(
          MomActivity.sittingCouchPhone,
          speechBubble: 'Browsing phone 📱',
        );
      case _DesktopPanel.laptop:
        if (c.unlockedRooms.contains(RoomId.living) &&
            c.state.activeRoom != RoomId.living) {
          c.setActiveRoom(RoomId.living);
        }
        c.setMomActivity(
          MomActivity.sittingDeskBudget,
          speechBubble: c.hasLaptop ? 'Budgeting 💻' : 'Taking notes 📝',
        );
      case _DesktopPanel.cook:
        if (c.unlockedRooms.contains(RoomId.kitchen) &&
            c.state.activeRoom != RoomId.kitchen) {
          c.setActiveRoom(RoomId.kitchen);
        }
        c.setMomActivity(
          MomActivity.cookingAtStove,
          speechBubble: 'Cooking something warm 🍲',
        );
      case _DesktopPanel.fridge:
        if (c.unlockedRooms.contains(RoomId.kitchen) &&
            c.state.activeRoom != RoomId.kitchen) {
          c.setActiveRoom(RoomId.kitchen);
        }
        if (c.momActivity == MomActivity.sittingCouchPhone ||
            c.momActivity == MomActivity.sittingDeskBudget ||
            c.momActivity == MomActivity.cookingAtStove) {
          c.setMomActivity(MomActivity.idle);
        }
      case _DesktopPanel.companion:
      case _DesktopPanel.chores:
      case _DesktopPanel.decor:
      case _DesktopPanel.toddler:
        if (c.momActivity == MomActivity.sittingCouchPhone ||
            c.momActivity == MomActivity.sittingDeskBudget ||
            c.momActivity == MomActivity.cookingAtStove) {
          c.setMomActivity(MomActivity.idle);
        }
    }
  }

  void _waterPlantWithAnimation(PlacedFurniture plant) {
    final c = widget.controller;
    c.setMomActivity(
      MomActivity.wateringPlants,
      speechBubble: 'Watering plants 💧',
      targetGrid: (
        plant.gridX.toDouble(),
        plant.gridY.toDouble(),
      ),
    );
    final watered = c.waterPlant(plant.instanceId);
    if (watered) {
      widget.audio.playHeart();
    } else {
      widget.audio.playTap();
    }
    _activityResetTimer?.cancel();
    _activityResetTimer = Timer(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      if (c.momActivity == MomActivity.wateringPlants) {
        c.setMomActivity(MomActivity.idle);
      }
    });
  }

  void _handleWaterPlantsShortcut() {
    final c = widget.controller;
    final state = c.state;
    final plants = state.placedFurniture.where((p) {
      final item = FurnitureCatalog.byId(p.itemId);
      return item?.category == FurnitureCategory.plant &&
          c.unlockedRooms.contains(p.room);
    }).toList();
    final unwatered = plants
        .where((p) => !c.isPlantWateredToday(p.instanceId))
        .toList();
    if (unwatered.isNotEmpty) {
      final target = unwatered
              .where((p) => p.room == state.activeRoom)
              .firstOrNull ??
          unwatered.first;
      if (state.activeRoom != target.room) {
        c.setActiveRoom(target.room);
      }
      _waterPlantWithAnimation(target);
      return;
    }
    final waterChore = state.chores
        .where((ch) => !ch.isCompleted && ch.type == ChoreType.waterPlants)
        .firstOrNull;
    _openChores(initialChore: waterChore);
  }

  // --- Navigation Helpers ---

  void _openCooking() {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.cook);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CookingScreen(
          controller: widget.controller,
          audio: widget.audio,
          onOpenGrocery: _openGrocery,
        ),
      ),
    );
  }

  void _openGrocery() {
    widget.audio.playTap();
    final nav = Navigator.of(context);
    nav.push(
      MaterialPageRoute<void>(
        builder: (routeContext) => GroceryScreen(
          controller: widget.controller,
          audio: widget.audio,
          onOpenFridgeRestock: () {
            if (Navigator.of(routeContext).canPop()) {
              Navigator.of(routeContext).pop();
            }
            if (mounted) _openFridgeRestock();
          },
        ),
      ),
    );
  }

  void _openFridgeRestock() {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.fridge);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: 0.92,
        child: FridgeRestockScreen(
          controller: widget.controller,
          audio: widget.audio,
          onClose: () => Navigator.of(sheetContext).pop(),
          onVisitPalengke: () {
            Navigator.of(sheetContext).pop();
            _travelToOuting(OutingDestination.palengkeMarket);
          },
        ),
      ),
    );
  }

  void _handlePlaceAndArrange(String instanceId, RoomId room) {
    final c = widget.controller;
    if (c.unlockedRooms.contains(room) && c.state.activeRoom != room) {
      c.setActiveRoom(room);
    }
    if (!mounted) return;
    setState(() {
      if (_isDesktopViewport && _desktopPanel == _DesktopPanel.decor) {
        _desktopPanel = _DesktopPanel.companion;
      }
      _buildMode = true;
      _selectedFurnitureInstanceId = instanceId;
    });
  }

  Future<void> _travelToOuting(OutingDestination dest) async {
    if (_isTraveling || !mounted) return;
    _isTraveling = true;
    widget.audio.playTap();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final c = widget.controller;
    _activityResetTimer?.cancel();
    c.setMomActivity(
      MomActivity.leavingHouse,
      speechBubble: dest == OutingDestination.palengkeMarket
          ? 'Off to the palengke! 🧺'
          : 'Visiting the showroom! 🏬',
    );

    if (widget.enableTravelDelay) {
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (!mounted) {
        _isTraveling = false;
        return;
      }
    }

    try {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (routeContext) => TravelLoadingScreen(
            destination: dest,
            momOutfitColorHex: c.state.momStats.outfitColorHex,
            enableAutoTimer: widget.enableTravelDelay,
            onComplete: () {
              if (!routeContext.mounted) return;
              Navigator.of(routeContext).pushReplacement(
                MaterialPageRoute<void>(
                  builder: (_) => OutingWorldScreen(
                    destination: dest,
                    controller: c,
                    audio: widget.audio,
                    enableTravelDelay: widget.enableTravelDelay,
                    onPreviewFurniture: _previewFromStore,
                    onOpenFridgeRestock: () {
                      final nav = Navigator.of(context);
                      nav.popUntil((route) => route.isFirst);
                      if (mounted) _openFridgeRestock();
                    },
                  ),
                ),
              );
            },
          ),
        ),
      );
      if (mounted && c.unpackedGroceryCount > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              c.unpackedGroceryCount <= 0 ||
              ModalRoute.of(context)?.isCurrent != true) {
            return;
          }
          final width = MediaQuery.sizeOf(context).width;
          final rightMargin = width >= HomeScreen.desktopBreakpoint
              ? (width * 0.34).clamp(320.0, 420.0) + 16.0
              : 12.0;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: const Text('Unpack groceries in Ref 🧊'),
                backgroundColor: CozyPalette.terracotta,
                behavior: SnackBarBehavior.floating,
                margin: EdgeInsets.fromLTRB(12, 0, rightMargin, 76),
                duration: const Duration(seconds: 4),
                action: SnackBarAction(
                  label: 'Open Ref',
                  textColor: CozyPalette.butterYellow,
                  onPressed: _openFridgeRestock,
                ),
              ),
            );
        });
      }
    } finally {
      _isTraveling = false;
      if (mounted && c.momActivity == MomActivity.leavingHouse) {
        c.setMomActivity(MomActivity.idle);
      }
    }
  }

  void _previewFromStore(FurnitureCatalogItem item) {
    final c = widget.controller;
    if (mounted) {
      final homeRoute = ModalRoute.of(context);
      Navigator.of(context).popUntil(
        (route) => route == homeRoute || route.isFirst,
      );
    }
    final unlocked = c.unlockedRooms;
    if (c.state.activeRoom != item.room &&
        !item.fitsInRoom(c.state.activeRoom) &&
        unlocked.contains(item.room)) {
      c.setActiveRoom(item.room);
    }
    if (mounted) setState(() => _previewRotation = 0);
    c.setPreviewFurniture(item);
    c.setMomActivity(MomActivity.idle);
  }

  void _openFrontDoorSheet() {
    widget.audio.playTap();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: CozyPalette.cream,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: CozyPalette.softBorder, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: CozyPalette.cocoaInk.withValues(alpha: 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Heading Outside?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 12),
              CozyPrimaryButton(
                label: 'Go to Palengke & Grocery 🧺',
                icon: Icons.shopping_basket_rounded,
                backgroundColor: CozyPalette.sage,
                expanded: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _travelToOuting(OutingDestination.palengkeMarket);
                },
              ),
              const SizedBox(height: 8),
              CozyPrimaryButton(
                label: 'Visit Appliance & Home Store 🏬',
                icon: Icons.storefront_rounded,
                backgroundColor: CozyPalette.terracotta,
                expanded: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _travelToOuting(OutingDestination.applianceStore);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _peekHeightFactorFor(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return h < 820 ? 0.58 : 0.54;
  }

  void _openLaptop() {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.laptop);
      return;
    }
    final c = widget.controller;
    _activityResetTimer?.cancel();
    if (c.unlockedRooms.contains(RoomId.living) &&
        c.state.activeRoom != RoomId.living) {
      c.setActiveRoom(RoomId.living);
    }
    final factor = _peekHeightFactorFor(context);
    setState(() => _peekDrawerHeightFactor = factor);
    c.setMomActivity(
      MomActivity.sittingDeskBudget,
      speechBubble: c.hasLaptop ? 'Budgeting 💻' : 'Taking notes 📝',
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.08),
      builder: (sheetContext) => FractionallySizedBox(
        heightFactor: factor,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: LaptopScreen(
            controller: c,
            audio: widget.audio,
            onOpenAppliancesShop: () {
              if (Navigator.of(sheetContext).canPop()) {
                Navigator.of(sheetContext).pop();
              }
              _openDecorShop(initialTab: 1);
            },
            onOpenGrocery: () {
              if (Navigator.of(sheetContext).canPop()) {
                Navigator.of(sheetContext).pop();
              }
              _travelToOuting(OutingDestination.palengkeMarket);
            },
          ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) {
        setState(() => _peekDrawerHeightFactor = null);
        if (c.momActivity == MomActivity.sittingDeskBudget) {
          c.setMomActivity(MomActivity.idle);
        }
      }
    });
  }

  void _openPhone() {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.phone);
      return;
    }
    final c = widget.controller;
    _activityResetTimer?.cancel();
    if (c.unlockedRooms.contains(RoomId.living) &&
        c.state.activeRoom != RoomId.living) {
      c.setActiveRoom(RoomId.living);
    }
    final factor = _peekHeightFactorFor(context);
    setState(() => _peekDrawerHeightFactor = factor);
    c.setMomActivity(
      MomActivity.sittingCouchPhone,
      speechBubble: 'Browsing phone 📱',
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.08),
      builder: (_) => FractionallySizedBox(
        heightFactor: factor,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: PhoneScreen(
            controller: c,
            audio: widget.audio,
          ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) {
        setState(() => _peekDrawerHeightFactor = null);
        if (c.momActivity == MomActivity.sittingCouchPhone) {
          c.setMomActivity(MomActivity.idle);
        }
      }
    });
  }

  void _openDecorShop({int initialTab = 0}) {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.decor, decorTab: initialTab);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.86,
        child: DecorShopSheet(
          controller: widget.controller,
          audio: widget.audio,
          initialTab: initialTab,
          onEnterBuildMode: () {
            if (!mounted) return;
            setState(() {
              _buildMode = true;
              _selectedFurnitureInstanceId = null;
            });
          },
          onVisitApplianceStore: () =>
              _travelToOuting(OutingDestination.applianceStore),
          onPlaceAndArrange: _handlePlaceAndArrange,
        ),
      ),
    );
  }

  void _openChores({ActiveChore? initialChore}) {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.chores, initialChore: initialChore);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.80,
        child: ChoresSheet(
          controller: widget.controller,
          audio: widget.audio,
          initialChore: initialChore,
        ),
      ),
    );
  }

  void _openToddlerCare() {
    widget.audio.playTap();
    if (_isDesktopViewport) {
      _selectDesktopPanel(_DesktopPanel.toddler);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.84,
        child: ToddlerCareSheet(
          controller: widget.controller,
          audio: widget.audio,
          onOpenCooking: _openCooking,
        ),
      ),
    );
  }

  void _openQuestsSheet() {
    widget.audio.playTap();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.62,
        child: _DailyQuestsSheet(
          controller: widget.controller,
          audio: widget.audio,
        ),
      ),
    );
  }

  void _openSettings() {
    widget.audio.playTap();
    showDialog<void>(
      context: context,
      builder: (_) => SettingsDialog(
        controller: widget.controller,
        audio: widget.audio,
        onResetToTitle: widget.onResetToTitle,
      ),
    );
  }

  String _selectedFurnitureName(GameState state) {
    final id = _selectedFurnitureInstanceId;
    if (id == null) return 'Tap an item, then a tile';
    final placed =
        state.placedFurniture.where((f) => f.instanceId == id).firstOrNull;
    if (placed == null) return 'Tap an item, then a tile';
    if (placed.isAppliance) {
      return AppliancesCatalog.byId(placed.itemId)?.name ?? 'Appliance';
    }
    return FurnitureCatalog.byId(placed.itemId)?.name ?? 'Furniture';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final state = c.state;
        final previewFurn = c.previewFurniture;
        final previewSurf = c.previewSurface;
        final hasPreview = previewFurn != null || previewSurf != null;
        final activeChoresCount =
            state.chores.where((ch) => !ch.isCompleted).length;
        final unclaimedQuestsCount = state.quests
            .where((q) => q.isCompleted && !q.isClaimed)
            .length;
        final hasPhoneAlert = c.unreadMessagesCount > 0 || c.hasIncomingCall;

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): _handleEscapeKey,
          },
          child: Focus(
            focusNode: _shortcutFocusNode,
            autofocus: true,
            child: Stack(
              children: [
                Scaffold(
                  backgroundColor: CozyPalette.cream,
                  body: SafeArea(
                    child: LayoutBuilder(
                      builder: (context, rootConstraints) {
                        if (_zenFocusMode) {
                          return _buildZenDeskMode(c, state);
                        }

                        final isDesktop = rootConstraints.maxWidth >=
                            HomeScreen.desktopBreakpoint;
                        if (isDesktop) {
                          final rightWidth = (rootConstraints.maxWidth * 0.34)
                              .clamp(320.0, 420.0);
                          return Row(
                            children: [
                              Expanded(
                                child: Column(
                                  children: [
                                    _buildTopHud(c, state, unclaimedQuestsCount),
                                    _buildRoomSwitcher(c, state),
                                    Expanded(
                                      child: _buildRoomStack(
                                        c: c,
                                        state: state,
                                        previewFurn: previewFurn,
                                        previewSurf: previewSurf,
                                        hasPreview: hasPreview,
                                        peekFactor: null,
                                        peekBottomInset: 0.0,
                                      ),
                                    ),
                                    _buildDesktopBottomDock(
                                      hasLaptop: c.hasLaptop,
                                      activeChoresCount: activeChoresCount,
                                      hasPhoneAlert: hasPhoneAlert,
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: rightWidth,
                                child: _buildDesktopRightPane(c, state),
                              ),
                            ],
                          );
                        }

                        return Column(
                          children: [
                            _buildTopHud(c, state, unclaimedQuestsCount),
                            _buildRoomSwitcher(c, state),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final screenH = MediaQuery.sizeOf(context).height;
                                  final bottomSafe =
                                      MediaQuery.paddingOf(context).bottom;
                                  const estimatedDockH = 60.0;
                                  final peekFactor = _peekDrawerHeightFactor;
                                  final peekBottomInset = peekFactor == null
                                      ? 0.0
                                      : (screenH * peekFactor -
                                              estimatedDockH -
                                              bottomSafe)
                                          .clamp(
                                            0.0,
                                            (constraints.maxHeight - 130.0)
                                                .clamp(0.0, constraints.maxHeight),
                                          );

                                  return _buildRoomStack(
                                    c: c,
                                    state: state,
                                    previewFurn: previewFurn,
                                    previewSurf: previewSurf,
                                    hasPreview: hasPreview,
                                    peekFactor: peekFactor,
                                    peekBottomInset: peekBottomInset,
                                  );
                                },
                              ),
                            ),
                            _buildBottomDock(
                              hasLaptop: c.hasLaptop,
                              activeChoresCount: activeChoresCount,
                              hasPhoneAlert: hasPhoneAlert,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                // Gentle 350ms warm candle-dim fade into Day Summary
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _dimmingToDaySummary ? 0.56 : 0.0,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeInOutCubic,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            radius: 1.05,
                            colors: [
                              Color(0x883C2618),
                              Color(0xDD1F1410),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildZenDeskMode(GameController c, GameState state) {
    return Stack(
      children: [
        Positioned.fill(
          child: RoomViewport(
            controller: c,
            buildMode: false,
            zenMode: true,
            onTapLaptop: _openLaptop,
            onTapToddler: _openToddlerCare,
            onTapChore: (chore) => _openChores(initialChore: chore),
            onTapKitchenStove: _openCooking,
            onTapPlant: _waterPlantWithAnimation,
            onTapLamp: (lamp) {
              c.toggleLamp(lamp.instanceId);
              widget.audio.playTap();
            },
            onTapFrontDoor: _openFrontDoorSheet,
            onTapFridge: _openFridgeRestock,
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          child: CozyPillBadge(
            label:
                'Day ${state.day} · ${c.timeOfDayLabel} · ${state.activeRoom.shortLabel}',
            icon: (state.minuteOfDay >= 1140 || state.minuteOfDay < 330)
                ? Icons.nights_stay_rounded
                : (state.minuteOfDay < 450 || state.minuteOfDay >= 1020)
                    ? Icons.wb_twilight_rounded
                    : Icons.wb_sunny_rounded,
            backgroundColor: CozyPalette.cardSurface.withValues(alpha: 0.9),
            borderColor: CozyPalette.softBorder,
            fontSize: 11.5,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
        ),
        if (_visibleFeedback != null)
          Positioned(
            top: 56,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _visibleFeedback!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: CozyPalette.cream,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 16,
          child: Center(
            child: ZenFocusOverlayBar(
              focusTimer: _focusTimer,
              audio: widget.audio,
              canClaimToday: c.canClaimFocusToday,
              onToggleRun: () {
                widget.audio.playTap();
                _focusTimer.toggleRunning();
              },
              onClaim: _claimFocusSession,
              onExitZen: _toggleZenFocusMode,
            ),
          ),
        ),
        if (c.activeDateCutscene != null)
          Positioned.fill(
            child: _DateCutsceneOverlay(
              script: c.activeDateCutscene!,
              onClose: () {
                widget.audio.playHeart();
                c.clearDateCutscene();
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRoomStack({
    required GameController c,
    required GameState state,
    required FurnitureCatalogItem? previewFurn,
    required SurfaceStyle? previewSurf,
    required bool hasPreview,
    required double? peekFactor,
    required double peekBottomInset,
  }) {
    final toastTop = (c.hasIncomingCall && state.activeRoom == RoomId.kitchen)
        ? 92.0
        : 52.0;

    return Stack(
      children: [
        // Full-bleed centerpiece isometric room (refits above peekable drawer on mobile)
        Positioned.fill(
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(bottom: peekBottomInset),
            child: RoomViewport(
              controller: c,
              buildMode: _buildMode,
              zenMode: false,
              selectedFurnitureInstanceId: _selectedFurnitureInstanceId,
              onSelectFurniture: (instanceId) {
                widget.audio.playTap();
                setState(() {
                  _selectedFurnitureInstanceId = instanceId;
                });
              },
              onTapLaptop: _openLaptop,
              onTapToddler: _openToddlerCare,
              onTapChore: (chore) => _openChores(initialChore: chore),
              onTapKitchenStove: _openCooking,
              onTapPlant: _waterPlantWithAnimation,
              onTapLamp: (lamp) {
                c.toggleLamp(lamp.instanceId);
                widget.audio.playTap();
              },
              onTapFrontDoor: _openFrontDoorSheet,
              onTapFridge: _openFridgeRestock,
              onTapTile: (gx, gy) {
                if (_buildMode && _selectedFurnitureInstanceId != null) {
                  final ok = c.placeOrMoveFurniture(
                    _selectedFurnitureInstanceId!,
                    gx,
                    gy,
                  );
                  if (ok) widget.audio.playWoodThud();
                }
              },
            ),
          ),
        ),

        // Toddler Quick-Status Pill (top-left; hidden while peeking so room stays clear)
        if (peekFactor == null)
          Positioned(
            top: 8,
            left: 10,
            child: _ToddlerQuickPill(
              toddler: state.toddler,
              onTap: _openToddlerCare,
            ),
          ),

        // Kitchen Quick "🧊 Ref" Restock Pill (top-right, drops below incoming call banner if ringing)
        if (state.activeRoom == RoomId.kitchen &&
            peekFactor == null &&
            !_buildMode &&
            !hasPreview)
          Positioned(
            top: c.hasIncomingCall ? 48 : 8,
            right: 10,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                CozyPillBadge(
                  label: '🧊 Ref',
                  backgroundColor: CozyPalette.cardSurface.withValues(alpha: 0.94),
                  borderColor: c.unpackedGroceryCount > 0
                      ? const Color(0xFF5D9BC1)
                      : CozyPalette.softBorder,
                  fontSize: 11.5,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  onTap: _openFridgeRestock,
                ),
                if (c.unpackedGroceryCount > 0)
                  Positioned(
                    right: -5,
                    top: -5,
                    child: AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        return Transform.translate(
                          offset: Offset(0, -2.5 * _pulseController.value),
                          child: child,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: CozyPalette.warmAmber,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: CozyPalette.cardSurface,
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          '${c.unpackedGroceryCount}',
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

        // Incoming Call Banner (top-right / pulsing)
        if (c.hasIncomingCall)
          Positioned(
            top: 8,
            right: 10,
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = 1.0 + _pulseController.value * 0.05;
                return Transform.scale(scale: scale, child: child);
              },
              child: CozyPillBadge(
                label: '${state.phone.husbandName} Calling!',
                icon: Icons.ring_volume_rounded,
                backgroundColor: CozyPalette.blush,
                foregroundColor: CozyPalette.cocoaInk,
                borderColor: CozyPalette.terracotta,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                fontSize: 11.5,
                onTap: _openPhone,
              ),
            ),
          ),

        // Gentle feedback toast pill (positioned clear of Kitchen Ref pill during incoming calls)
        if (_visibleFeedback != null)
          Positioned(
            top: toastTop,
            left: 16,
            right: 16,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _visibleFeedback!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: CozyPalette.cream,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Floating Live Preview Confirm Bar
        if (hasPreview)
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: _buildLivePreviewBar(
              c,
              state,
              previewFurn,
              previewSurf,
            ),
          )
        // Floating Arrange / Build Mode Bar
        else if (_buildMode)
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: _buildArrangeBar(c, state),
          ),

        // Date Night Cutscene Card Overlay
        if (c.activeDateCutscene != null)
          Positioned.fill(
            child: _DateCutsceneOverlay(
              script: c.activeDateCutscene!,
              onClose: () {
                widget.audio.playHeart();
                c.clearDateCutscene();
              },
            ),
          ),
      ],
    );
  }

  Widget _buildDesktopRightPane(GameController c, GameState state) {
    Widget content;
    String? headerTitle;
    IconData? headerIcon;

    switch (_desktopPanel) {
      case _DesktopPanel.companion:
        content = CozyDeskCompanionPanel(
          controller: c,
          audio: widget.audio,
          focusTimer: _focusTimer,
          onEnterZenMode: _toggleZenFocusMode,
          onCompleteFocus: _claimFocusSession,
          onOpenToddler: () => _selectDesktopPanel(_DesktopPanel.toddler),
          onWaterPlants: _handleWaterPlantsShortcut,
          onOpenPalengke: () =>
              _travelToOuting(OutingDestination.palengkeMarket),
          onOpenAppliances: () =>
              _travelToOuting(OutingDestination.applianceStore),
          onOpenFridgeRestock: _openFridgeRestock,
          onOpenQuests: _openQuestsSheet,
        );
      case _DesktopPanel.phone:
        headerTitle = 'Phone';
        headerIcon = Icons.smartphone_rounded;
        content = PhoneScreen(
          controller: c,
          audio: widget.audio,
          isDocked: true,
        );
      case _DesktopPanel.laptop:
        headerTitle = c.hasLaptop ? 'Laptop' : 'Budget Notebook';
        headerIcon =
            c.hasLaptop ? Icons.laptop_mac_rounded : Icons.menu_book_rounded;
        content = LaptopScreen(
          controller: c,
          audio: widget.audio,
          isDocked: true,
          onOpenAppliancesShop: () =>
              _selectDesktopPanel(_DesktopPanel.decor, decorTab: 1),
          onOpenGrocery: () =>
              _travelToOuting(OutingDestination.palengkeMarket),
        );
      case _DesktopPanel.cook:
        headerTitle = 'Cozy Kitchen';
        headerIcon = Icons.soup_kitchen_rounded;
        content = CookingScreen(
          controller: c,
          audio: widget.audio,
          isDocked: true,
          onOpenGrocery: () =>
              _travelToOuting(OutingDestination.palengkeMarket),
        );
      case _DesktopPanel.fridge:
        headerTitle = 'Fridge & Pantry';
        headerIcon = Icons.kitchen_rounded;
        content = FridgeRestockScreen(
          controller: c,
          audio: widget.audio,
          isDocked: true,
          onVisitPalengke: () =>
              _travelToOuting(OutingDestination.palengkeMarket),
        );
      case _DesktopPanel.decor:
        headerTitle = 'Decor & Upgrades';
        headerIcon = Icons.chair_rounded;
        content = DecorShopSheet(
          controller: c,
          audio: widget.audio,
          initialTab: _decorInitialTab,
          isDocked: true,
          onEnterBuildMode: () {
            if (!mounted) return;
            setState(() {
              _buildMode = true;
              _selectedFurnitureInstanceId = null;
            });
          },
          onVisitApplianceStore: () =>
              _travelToOuting(OutingDestination.applianceStore),
          onPlaceAndArrange: _handlePlaceAndArrange,
        );
      case _DesktopPanel.chores:
        headerTitle = 'Household Chores';
        headerIcon = Icons.cleaning_services_rounded;
        content = ChoresSheet(
          controller: c,
          audio: widget.audio,
          initialChore: _activeInitialChore,
          isDocked: true,
        );
      case _DesktopPanel.toddler:
        headerTitle = '${state.toddler.name} Care';
        headerIcon = Icons.child_friendly_rounded;
        content = ToddlerCareSheet(
          controller: c,
          audio: widget.audio,
          isDocked: true,
          onOpenCook: () => _selectDesktopPanel(_DesktopPanel.cook),
          onOpenCooking: () => _selectDesktopPanel(_DesktopPanel.cook),
        );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(0, 12, 12, 12),
      decoration: BoxDecoration(
        color: CozyPalette.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: CozyPalette.softBorder, width: 1.4),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.cocoaInk.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: headerTitle == null
          ? content
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                  decoration: const BoxDecoration(
                    color: CozyPalette.cardSurface,
                    border: Border(
                      bottom: BorderSide(
                        color: CozyPalette.softBorder,
                        width: 1.2,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(headerIcon, size: 17, color: CozyPalette.terracotta),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          headerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Back to Companion',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          widget.audio.playTap();
                          _selectDesktopPanel(_DesktopPanel.companion);
                        },
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 19,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  // Isolates child panels (e.g., DecorShopSheet live preview) so
                  // their internal Navigator.pop()/maybePop() never closes HomeScreen,
                  // while avoiding ModalBarrier/BlockSemantics & scopesRoute so
                  // left-pane and header controls stay visible in semantics.
                  child: Navigator(
                    key: ValueKey(
                      'desk_panel_${_desktopPanel.name}_${_desktopPanel == _DesktopPanel.decor ? _decorInitialTab : 0}',
                    ),
                    onGenerateRoute: (settings) => _DockedPanelRoute(
                      settings: settings,
                      builder: (_) => content,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildTopHud(
    GameController c,
    GameState state,
    int unclaimedQuestsCount,
  ) {
    final mom = state.momStats;
    final speedLabel = state.isPaused ? 'II' : '${state.speedMultiplier}x';
    final freeKapeLeft = (3 - mom.kapeBreaksToday).clamp(0, 3);
    final isCheckIn = c.isCozyCheckInMode;
    final isNarrow = MediaQuery.sizeOf(context).width < 380;
    final iconSize = isNarrow ? 34.0 : 38.0;
    final gap = isNarrow ? 2.0 : 3.0;
    final weatherPill = Tooltip(
      message: 'Weather: ${state.weather.label} (tap to cycle)',
      child: CozyPillBadge(
        label: state.weather.emoji,
        backgroundColor: CozyPalette.cardSurface,
        borderColor: CozyPalette.softBorder,
        fontSize: isNarrow ? 10.5 : 11.5,
        padding: EdgeInsets.symmetric(
          horizontal: isNarrow ? 5 : 7,
          vertical: isNarrow ? 4 : 6,
        ),
        onTap: () {
          widget.audio.playTap();
          c.cycleWeather();
        },
      ),
    );
    final row1Scroll = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.only(right: isNarrow ? 2 : 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CozyPillBadge(
            label: 'D${state.day} · ${c.timeOfDayLabel}',
            icon: (state.minuteOfDay >= 1140 || state.minuteOfDay < 330)
                ? Icons.nights_stay_rounded
                : (state.minuteOfDay < 450 || state.minuteOfDay >= 1020)
                    ? Icons.wb_twilight_rounded
                    : Icons.wb_sunny_rounded,
            backgroundColor: CozyPalette.cardSurface,
            fontSize: isNarrow ? 10.5 : 11,
            padding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 5 : 7,
              vertical: isNarrow ? 5 : 6,
            ),
          ),
          if (!isNarrow) ...[
            const SizedBox(width: 4),
            weatherPill,
          ],
          SizedBox(width: isNarrow ? gap : 4),
          if (isCheckIn)
            CozyPillBadge(
              label: state.isPaused ? 'Freeze' : 'Live',
              icon: state.isPaused
                  ? Icons.ac_unit_rounded
                  : Icons.fiber_manual_record_rounded,
              backgroundColor: state.isPaused
                  ? CozyPalette.skyBlue.withValues(alpha: 0.42)
                  : CozyPalette.sageLight,
              borderColor: state.isPaused
                  ? CozyPalette.dustyBlue
                  : CozyPalette.sage,
              fontSize: 10.5,
              padding: EdgeInsets.symmetric(
                horizontal: isNarrow ? 5 : 7,
                vertical: isNarrow ? 5 : 6,
              ),
              onTap: () {
                widget.audio.playTap();
                c.togglePause();
              },
            )
          else
            _HudIconButton(
              icon: state.isPaused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
              tooltip: state.isPaused ? 'Resume' : 'Pause',
              size: iconSize,
              onTap: () {
                widget.audio.playTap();
                c.togglePause();
              },
            ),
          SizedBox(width: gap),
          if (isCheckIn) ...[
            if (state.checkInClockOffsetMinutes != 0) ...[
              CozyPillBadge(
                label: 'Sync Now',
                icon: Icons.sync_rounded,
                backgroundColor: CozyPalette.skyBlue.withValues(alpha: 0.42),
                borderColor: CozyPalette.dustyBlue,
                fontSize: 10.5,
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrow ? 5 : 7,
                  vertical: isNarrow ? 5 : 6,
                ),
                onTap: () {
                  widget.audio.playTap();
                  c.syncCheckInClockNow();
                },
              ),
              SizedBox(width: gap),
            ],
            Tooltip(
              message: 'Skip to next part of day',
              child: CozyPillBadge(
                label: 'Next',
                icon: Icons.skip_next_rounded,
                backgroundColor: CozyPalette.sageLight,
                borderColor: CozyPalette.sage,
                fontSize: 10.5,
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrow ? 5 : 7,
                  vertical: isNarrow ? 5 : 6,
                ),
                onTap: () {
                  widget.audio.playTap();
                  c.advanceCheckInPeriod();
                },
              ),
            ),
          ] else
            CozyPillBadge(
              label: speedLabel,
              backgroundColor: state.speedMultiplier > 1 && !state.isPaused
                  ? CozyPalette.warmAmber.withValues(alpha: 0.38)
                  : CozyPalette.cardSurface,
              fontSize: isNarrow ? 10.5 : 11,
              padding: EdgeInsets.symmetric(
                horizontal: isNarrow ? 6 : 8,
                vertical: isNarrow ? 5 : 6,
              ),
              onTap: () {
                widget.audio.playTap();
                if (state.isPaused) {
                  c.togglePause();
                } else {
                  final next =
                      state.speedMultiplier >= 3 ? 1 : state.speedMultiplier + 1;
                  c.setSpeed(next);
                }
              },
            ),
          SizedBox(width: gap),
          _HudIconButton(
            icon: Icons.bedtime_rounded,
            tooltip: 'End Day',
            tint: CozyPalette.lavenderNight,
            size: iconSize,
            onTap: _handleEndDayTapped,
          ),
        ],
      ),
    );

    return Container(
      padding: EdgeInsets.fromLTRB(isNarrow ? 6 : 8, 6, isNarrow ? 6 : 8, 6),
      decoration: const BoxDecoration(
        color: CozyPalette.cream,
        border: Border(
          bottom: BorderSide(color: CozyPalette.softBorder, width: 1),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Day & Time + Weather (moved to Row 2 on < 380px) + Freeze/Pause + Speed (or Live/Next/Sync) + Sleep + Zen + Quests + Settings
          Row(
            children: [
              Expanded(
                child: isNarrow
                    ? row1Scroll
                    : _HomeRightEdgeFade(child: row1Scroll),
              ),
              SizedBox(width: gap),
              _HudIconButton(
                icon: _zenFocusMode
                    ? Icons.self_improvement_rounded
                    : Icons.headphones_rounded,
                tooltip: 'Zen Desk Mode',
                tint: CozyPalette.lavenderNight,
                size: iconSize,
                onTap: _toggleZenFocusMode,
              ),
              SizedBox(width: gap),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _HudIconButton(
                    icon: Icons.checklist_rounded,
                    tooltip: 'Daily Quests',
                    size: iconSize,
                    onTap: _openQuestsSheet,
                  ),
                  if (unclaimedQuestsCount > 0)
                    Positioned(
                      right: 1,
                      top: 1,
                      child: AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, child) {
                          final scale = 0.9 + _pulseController.value * 0.28;
                          return Transform.scale(scale: scale, child: child);
                        },
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: CozyPalette.terracotta,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: CozyPalette.cream,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(width: gap),
              _HudIconButton(
                icon: Icons.settings_rounded,
                tooltip: 'Settings',
                size: iconSize,
                onTap: _openSettings,
              ),
            ],
          ),
          const SizedBox(height: 5),

          // Row 2: Peso Balance + Mom Lv/XP + Capped Energy Bar + Weather (on < 380px) + Kape Break (X/3 free)
          Row(
            children: [
              CozyPillBadge(
                label: formatPeso(state.finance.cash),
                backgroundColor: CozyPalette.peach.withValues(alpha: 0.42),
                borderColor: CozyPalette.honeyWood.withValues(alpha: 0.45),
                fontSize: 11,
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrow ? 6 : 7,
                  vertical: 4,
                ),
              ),
              SizedBox(width: isNarrow ? 3 : 4),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isNarrow ? 5 : 6,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: CozyPalette.softBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Lv.${mom.level}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    const SizedBox(width: 3),
                    SizedBox(
                      width: 22,
                      child: CozyProgressBar(
                        value: mom.xpProgress,
                        color: CozyPalette.goldStar,
                        height: 6,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: isNarrow ? 3 : 4),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 13,
                          color: CozyPalette.warmAmber,
                        ),
                        Expanded(
                          child: CozyProgressBar(
                            value: mom.energyFraction,
                            color: mom.energyFraction < 0.25
                                ? CozyPalette.terracotta
                                : CozyPalette.sage,
                            height: 8,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${mom.energy.round()}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (isNarrow) ...[
                const SizedBox(width: 3),
                weatherPill,
              ],
              SizedBox(width: isNarrow ? 3 : 4),
              Tooltip(
                message: 'Kape Break ($freeKapeLeft/3 free)',
                child: CozyPillBadge(
                  label: isNarrow ? '$freeKapeLeft/3' : 'Kape $freeKapeLeft/3',
                  icon: Icons.coffee_rounded,
                  backgroundColor: freeKapeLeft > 0
                      ? CozyPalette.honeyWood.withValues(alpha: 0.25)
                      : CozyPalette.softBorder.withValues(alpha: 0.45),
                  borderColor: freeKapeLeft > 0
                      ? CozyPalette.honeyWood.withValues(alpha: 0.65)
                      : CozyPalette.softBorder,
                  fontSize: 10.5,
                  padding: EdgeInsets.symmetric(
                    horizontal: isNarrow ? 5 : 6,
                    vertical: 4,
                  ),
                  onTap: () {
                    widget.audio.playHeart();
                    c.takeKapeBreak();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRoomSwitcher(GameController c, GameState state) {
    final unlocked = c.unlockedRooms;

    return Container(
      height: 40,
      color: CozyPalette.cream,
      child: _HomeRightEdgeFade(
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(10, 4, 22, 4),
          itemCount: RoomId.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (context, index) {
            final room = RoomId.values[index];
            final isUnlocked = unlocked.contains(room);
            final isActive = state.activeRoom == room;

            return Material(
              color: isActive
                  ? CozyPalette.terracotta
                  : (isUnlocked
                      ? CozyPalette.cardSurface
                      : CozyPalette.cream),
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  if (isUnlocked) {
                    widget.audio.playTap();
                    setState(() {
                      _selectedFurnitureInstanceId = null;
                    });
                    c.setActiveRoom(room);
                  } else {
                    _openDecorShop(initialTab: 3);
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isActive
                          ? CozyPalette.terracotta
                          : CozyPalette.softBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isUnlocked) ...[
                        Icon(
                          Icons.lock_rounded,
                          size: 12,
                          color: CozyPalette.cocoaInk.withValues(alpha: 0.55),
                        ),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        room.shortLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: isActive
                              ? CozyPalette.cardSurface
                              : (isUnlocked
                                  ? CozyPalette.cocoaInk
                                  : CozyPalette.cocoaInk
                                      .withValues(alpha: 0.55)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLivePreviewBar(
    GameController c,
    GameState state,
    FurnitureCatalogItem? furn,
    SurfaceStyle? surf,
  ) {
    final name = furn?.name ?? surf?.name ?? 'Preview';
    final price = furn?.price ?? surf?.price ?? 0;
    final warmthDelta = furn?.warmthPoints ?? surf?.warmthPoints ?? 0;
    final canAfford = state.finance.cash >= price;
    final alreadyOwnedSurface =
        surf != null && state.ownedSurfaceIds.contains(surf.id);
    final spot = furn != null
        ? IsometricRoomPainter.findPreviewSpot(state, furn)
        : null;

    return CozyCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      borderColor: CozyPalette.terracotta,
      color: CozyPalette.cardSurface.withValues(alpha: 0.96),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.visibility_rounded,
                size: 17,
                color: CozyPalette.terracotta,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    Text(
                      furn != null && spot != null
                          ? 'Preview tile (${spot.$1},${spot.$2})${_previewRotation % 4 != 0 ? ' · ${_previewRotation * 90}°' : ''}'
                          : 'Live room preview',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              if (warmthDelta > 0)
                CozyPillBadge(
                  label: '+$warmthDelta Warmth',
                  icon: Icons.favorite_rounded,
                  backgroundColor: CozyPalette.peach.withValues(alpha: 0.35),
                  borderColor: CozyPalette.warmAmber.withValues(alpha: 0.65),
                  fontSize: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              if (furn != null)
                OutlinedButton.icon(
                  onPressed: () {
                    widget.audio.playTap();
                    setState(
                      () => _previewRotation = (_previewRotation + 1) % 4,
                    );
                  },
                  icon: const Icon(Icons.rotate_right_rounded, size: 15),
                  label: Text(
                    _previewRotation % 4 == 0
                        ? 'Rotate'
                        : '${_previewRotation * 90}°',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CozyPalette.cocoaInk,
                    side: const BorderSide(color: CozyPalette.softBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              TextButton(
                onPressed: () {
                  widget.audio.playTap();
                  setState(() => _previewRotation = 0);
                  c.clearPreviews();
                },
                style: TextButton.styleFrom(
                  foregroundColor: CozyPalette.cocoaInk,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 40),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
              CozyPrimaryButton(
                label:
                    alreadyOwnedSurface ? 'Apply' : 'Buy ${formatPeso(price)}',
                compact: true,
                onPressed: (alreadyOwnedSurface || canAfford)
                    ? () {
                        if (furn != null) {
                          final turns = _previewRotation % 4;
                          final beforeIds = c.state.placedFurniture
                              .map((f) => f.instanceId)
                              .toSet();
                          final ok = c.buyFurniture(
                            furn.id,
                            preferredGx: spot?.$1,
                            preferredGy: spot?.$2,
                          );
                          if (ok) {
                            widget.audio.playCoin();
                            widget.audio.playWoodThud();
                            if (turns > 0) {
                              final added = c.state.placedFurniture
                                  .where(
                                    (f) => !beforeIds.contains(f.instanceId),
                                  )
                                  .firstOrNull;
                              if (added != null) {
                                for (var i = 0; i < turns; i++) {
                                  if (!c.rotateFurniture(added.instanceId)) {
                                    break;
                                  }
                                }
                              }
                            }
                            setState(() => _previewRotation = 0);
                          }
                        } else {
                          final ok = c.buySurface(surf!.id);
                          if (ok) {
                            widget.audio.playCoin();
                          }
                        }
                      }
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openMoveRoomSheet(GameController c, PlacedFurniture placed) {
    final otherRooms = c.unlockedRooms
        .where((r) => r != placed.room)
        .toList();
    if (otherRooms.isEmpty) {
      widget.audio.playWoodThud();
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        top: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CozyPalette.cream,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: CozyPalette.softBorder, width: 1.4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Move to Room',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final room in otherRooms)
                    CozyPrimaryButton(
                      label: '${room.emoji} ${room.shortLabel}',
                      compact: true,
                      backgroundColor: CozyPalette.sage,
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        final moved = c.moveFurnitureToRoom(
                          placed.instanceId,
                          room,
                        );
                        if (moved) {
                          widget.audio.playWoodThud();
                          c.setActiveRoom(room);
                        } else {
                          widget.audio.playWoodThud();
                          setState(() => _arrangeShakeTick++);
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildArrangeBar(GameController c, GameState state) {
    final selectedId = _selectedFurnitureInstanceId;
    final selectedPlaced = selectedId == null
        ? null
        : state.placedFurniture
            .where((f) => f.instanceId == selectedId)
            .firstOrNull;
    final hasSelection = selectedPlaced != null;

    return TweenAnimationBuilder<double>(
      key: ValueKey('arrange_shake_$_arrangeShakeTick'),
      tween: Tween(begin: 0.0, end: _arrangeShakeTick == 0 ? 0.0 : 1.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      builder: (context, t, child) {
        final dx = _arrangeShakeTick == 0
            ? 0.0
            : (1.0 - t) * 7.0 * ((t * 16).round().isEven ? 1.0 : -1.0);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: CozyCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        borderColor: CozyPalette.sage,
        color: CozyPalette.cardSurface.withValues(alpha: 0.96),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _selectedFurnitureName(state),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: CozyPalette.cocoaInk,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: CozyPrimaryButton(
                    label: 'Rotate',
                    icon: Icons.rotate_right_rounded,
                    compact: true,
                    backgroundColor: CozyPalette.honeyWood,
                    onPressed: hasSelection
                        ? () {
                            final rotated = c.rotateFurniture(
                              selectedPlaced.instanceId,
                            );
                            if (rotated) {
                              widget.audio.playTap();
                            } else {
                              widget.audio.playWoodThud();
                              setState(() => _arrangeShakeTick++);
                            }
                          }
                        : null,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: CozyPrimaryButton(
                    label: 'Room',
                    icon: Icons.meeting_room_rounded,
                    compact: true,
                    backgroundColor: CozyPalette.skyBlue,
                    foregroundColor: CozyPalette.cocoaInk,
                    onPressed: hasSelection
                        ? () {
                            widget.audio.playTap();
                            _openMoveRoomSheet(c, selectedPlaced);
                          }
                        : null,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: CozyPrimaryButton(
                    label: 'Store',
                    icon: Icons.inventory_2_rounded,
                    compact: true,
                    backgroundColor: CozyPalette.peach,
                    foregroundColor: CozyPalette.cocoaInk,
                    onPressed: hasSelection
                        ? () {
                            widget.audio.playWoodThud();
                            c.storeFurniture(selectedPlaced.instanceId);
                            setState(() => _selectedFurnitureInstanceId = null);
                          }
                        : null,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: CozyPrimaryButton(
                    label: 'Done',
                    icon: Icons.check_rounded,
                    compact: true,
                    backgroundColor: CozyPalette.sage,
                    onPressed: () {
                      widget.audio.playTap();
                      setState(() {
                        _buildMode = false;
                        _selectedFurnitureInstanceId = null;
                      });
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopBottomDock({
    required bool hasLaptop,
    required int activeChoresCount,
    required bool hasPhoneAlert,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        border: const Border(
          top: BorderSide(color: CozyPalette.softBorder, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.cocoaInk.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          _DockItem(
            icon: Icons.home_rounded,
            label: 'Home',
            isActive: _desktopPanel == _DesktopPanel.companion,
            onTap: () {
              widget.audio.playTap();
              _selectDesktopPanel(_DesktopPanel.companion);
            },
          ),
          _DockItem(
            icon: Icons.soup_kitchen_rounded,
            label: 'Cook',
            isActive: _desktopPanel == _DesktopPanel.cook,
            onTap: _openCooking,
          ),
          _DockItem(
            icon: Icons.cleaning_services_rounded,
            label: 'Chores',
            showBadge: activeChoresCount > 0,
            badgeColor: CozyPalette.sage,
            isActive: _desktopPanel == _DesktopPanel.chores,
            onTap: () => _openChores(),
          ),
          _DockItem(
            icon: Icons.chair_rounded,
            label: 'Decor',
            isActive: _desktopPanel == _DesktopPanel.decor,
            onTap: () => _openDecorShop(initialTab: 0),
          ),
          _DockItem(
            icon: Icons.shopping_basket_rounded,
            label: 'Grocery',
            onTap: () => _travelToOuting(OutingDestination.palengkeMarket),
          ),
          _DockItem(
            icon: hasLaptop
                ? Icons.laptop_mac_rounded
                : Icons.menu_book_rounded,
            label: hasLaptop ? 'Laptop' : 'Notes',
            isActive: _desktopPanel == _DesktopPanel.laptop,
            onTap: _openLaptop,
          ),
          _DockItem(
            icon: Icons.smartphone_rounded,
            label: 'Phone',
            showBadge: hasPhoneAlert,
            badgeColor: const Color(0xFFE05252),
            isActive: _desktopPanel == _DesktopPanel.phone,
            onTap: _openPhone,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomDock({
    required bool hasLaptop,
    required int activeChoresCount,
    required bool hasPhoneAlert,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface,
        border: const Border(
          top: BorderSide(color: CozyPalette.softBorder, width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.cocoaInk.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          _DockItem(
            icon: Icons.soup_kitchen_rounded,
            label: 'Cook',
            onTap: _openCooking,
          ),
          _DockItem(
            icon: Icons.cleaning_services_rounded,
            label: 'Chores',
            showBadge: activeChoresCount > 0,
            badgeColor: CozyPalette.sage,
            onTap: () => _openChores(),
          ),
          _DockItem(
            icon: Icons.chair_rounded,
            label: 'Decor',
            onTap: () => _openDecorShop(initialTab: 0),
          ),
          _DockItem(
            icon: Icons.shopping_basket_rounded,
            label: 'Grocery',
            onTap: () => _travelToOuting(OutingDestination.palengkeMarket),
          ),
          _DockItem(
            icon: hasLaptop
                ? Icons.laptop_mac_rounded
                : Icons.menu_book_rounded,
            label: hasLaptop ? 'Laptop' : 'Notes',
            onTap: _openLaptop,
          ),
          _DockItem(
            icon: Icons.smartphone_rounded,
            label: 'Phone',
            showBadge: hasPhoneAlert,
            badgeColor: const Color(0xFFE05252),
            onTap: _openPhone,
          ),
        ],
      ),
    );
  }
}

class _HudIconButton extends StatelessWidget {
  const _HudIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.tint,
    this.size = 38.0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? tint;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: CozyPalette.cardSurface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: CozyPalette.softBorder),
            ),
            child: Icon(
              icon,
              size: size < 36 ? 16.5 : 18,
              color: tint ?? CozyPalette.cocoaInk,
            ),
          ),
        ),
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.showBadge = false,
    this.badgeColor = const Color(0xFFE05252),
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool showBadge;
  final Color badgeColor;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final fg = isActive ? CozyPalette.terracotta : CozyPalette.cocoaInk;
    return Expanded(
      child: Material(
        color: isActive
            ? CozyPalette.peach.withValues(alpha: 0.28)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(icon, size: 22, color: fg),
                    if (showBadge)
                      Positioned(
                        right: -4,
                        top: -3,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: badgeColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: CozyPalette.cardSurface,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ToddlerQuickPill extends StatelessWidget {
  const _ToddlerQuickPill({
    required this.toddler,
    required this.onTap,
  });

  final ToddlerState toddler;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CozyCard(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      borderRadius: 999,
      color: CozyPalette.cardSurface.withValues(alpha: 0.92),
      borderColor: CozyPalette.blush,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            toddler.isNapping ? '😴' : '👶',
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(width: 5),
          Text(
            '${toddler.name}  🥣${toddler.tummy.round()}%  😊${toddler.joy.round()}%',
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyQuestsSheet extends StatelessWidget {
  const _DailyQuestsSheet({
    required this.controller,
    required this.audio,
  });

  final GameController controller;
  final CozyAudioService audio;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final quests = controller.state.quests;
        return Material(
          color: CozyPalette.cream,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 6),
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CozyPalette.softBorder,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Cozy Daily Quests',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ),
                      CozyPillBadge(
                        label: 'Day ${controller.state.day}',
                        backgroundColor:
                            CozyPalette.peach.withValues(alpha: 0.4),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                    itemCount: quests.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final q = quests[index];
                      return CozyCard(
                        padding: const EdgeInsets.all(12),
                        borderColor: q.isClaimed
                            ? CozyPalette.sage.withValues(alpha: 0.5)
                            : (q.isCompleted
                                ? CozyPalette.warmAmber
                                : CozyPalette.softBorder),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    q.title,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: CozyPalette.cocoaInk,
                                    ),
                                  ),
                                ),
                                Text(
                                  '+${formatPeso(q.rewardCash)} · +${q.rewardXp} XP',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: CozyPalette.terracotta,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              q.description,
                              style: TextStyle(
                                fontSize: 11.5,
                                color:
                                    CozyPalette.cocoaInk.withValues(alpha: 0.72),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: CozyProgressBar(
                                    value: q.progress,
                                    color: q.isCompleted
                                        ? CozyPalette.goldStar
                                        : CozyPalette.sage,
                                    trailingText:
                                        '${q.currentCount}/${q.targetCount}',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                if (q.isClaimed)
                                  const CozyPillBadge(
                                    label: 'Claimed',
                                    icon: Icons.check_rounded,
                                    backgroundColor: CozyPalette.sageLight,
                                    fontSize: 10.5,
                                  )
                                else if (q.isCompleted)
                                  CozyPrimaryButton(
                                    label: 'Claim',
                                    compact: true,
                                    backgroundColor: CozyPalette.terracotta,
                                    onPressed: () {
                                      final ok = controller.claimQuest(q.id);
                                      if (ok) audio.playCoin();
                                    },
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
            ),
          ),
        );
      },
    );
  }
}

class _DateCutsceneOverlay extends StatelessWidget {
  const _DateCutsceneOverlay({
    required this.script,
    required this.onClose,
  });

  final DateCutsceneScript script;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: CozyPalette.cocoaInk.withValues(alpha: 0.45),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(18),
      child: SingleChildScrollView(
        child: CozyCard(
          padding: const EdgeInsets.all(18),
          borderRadius: 24,
          borderColor: CozyPalette.warmAmber,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                script.theme.emoji,
                style: const TextStyle(fontSize: 42),
              ),
              const SizedBox(height: 6),
              Text(
                script.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.terracotta,
                ),
              ),
              const SizedBox(height: 12),
              for (final line in script.lines) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    line,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              CozyPillBadge(
                label: 'Memory: ${script.memoryTitle}',
                icon: Icons.photo_camera_rounded,
                backgroundColor: CozyPalette.peach.withValues(alpha: 0.45),
                borderColor: CozyPalette.warmAmber,
              ),
              const SizedBox(height: 14),
              CozyPrimaryButton(
                label: 'Save Memory',
                icon: Icons.favorite_rounded,
                expanded: true,
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Non-modal route for docked desktop panels.
///
/// Isolates nested [Navigator] `pop()`/`maybePop()` calls (so `DecorShopSheet`
/// Live Preview stays open and never pops [HomeScreen]) without introducing a
/// [ModalBarrier]/[BlockSemantics] or `scopesRoute: true` wrapper that would
/// hide left-pane and header controls from the accessibility/semantics tree.
class _DockedPanelRoute extends OverlayRoute<void> {
  _DockedPanelRoute({
    required this.builder,
    super.settings,
  });

  final WidgetBuilder builder;

  @override
  Iterable<OverlayEntry> createOverlayEntries() {
    return [
      OverlayEntry(
        builder: builder,
        maintainState: true,
        canSizeOverlay: true,
      ),
    ];
  }
}

/// Subtle right-edge scroll fade hint for horizontal HUD and room-switcher strips.
class _HomeRightEdgeFade extends StatelessWidget {
  const _HomeRightEdgeFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Colors.white, Colors.white, Colors.transparent],
        stops: [0.0, 0.89, 1.0],
      ).createShader(bounds),
      child: child,
    );
  }
}

