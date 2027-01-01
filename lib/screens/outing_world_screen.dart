import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/item_sprite_registry.dart';
import 'package:tahanan_cozy_mom/rendering/outing_world_painter.dart';
import 'package:tahanan_cozy_mom/screens/grocery_screen.dart';
import 'package:tahanan_cozy_mom/screens/travel_loading_screen.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/cozy_widgets.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

/// Playable 2D isometric walkable Palengke Market and Home & Appliance Showroom.
class OutingWorldScreen extends StatefulWidget {
  const OutingWorldScreen({
    super.key,
    required this.destination,
    required this.controller,
    required this.audio,
    this.onPreviewFurniture,
    this.onOpenFridgeRestock,
    this.enableTravelDelay = true,
  });

  final OutingDestination destination;
  final GameController controller;
  final CozyAudioService audio;
  final ValueChanged<FurnitureCatalogItem>? onPreviewFurniture;
  final VoidCallback? onOpenFridgeRestock;
  final bool enableTravelDelay;

  @override
  State<OutingWorldScreen> createState() => _OutingWorldScreenState();
}

class _OutingWorldScreenState extends State<OutingWorldScreen>
    with SingleTickerProviderStateMixin {
  late final List<OutingStation> _stations;
  late final List<OutingStation> _shopStations;
  late final Ticker _ticker;
  final ValueNotifier<int> _paintTick = ValueNotifier<int>(0);

  Duration _lastElapsed = Duration.zero;
  double _timeSeconds = 0.0;

  double _momX = 3.9;
  double _momY = 5.4;
  double _targetX = 3.9;
  double _targetY = 5.4;
  final List<(double, double)> _waypoints = [];
  bool _momFacingLeft = false;
  bool _momWalking = false;
  (double, double)? _targetTile;

  String? _activeStationId;
  String? _arrivedStationId;
  bool _pendingExit = false;
  bool _leaving = false;

  // Palengke basket state (persists while walking & syncs with GroceryScreen).
  final Map<String, int> _cart = {};
  String? _canvasToast;
  bool _canvasToastSuccess = true;
  Timer? _toastTimer;

  bool get _isPalengke =>
      widget.destination == OutingDestination.palengkeMarket;

  /// Explicit category mapping matching OutingWorldCatalog subtitles 1:1.
  static const Map<String, List<String>> _palengkeCategoryItems = {
    'fruit': ['mango', 'banana_saba', 'tomato', 'kalabasa'],
    'veggie': ['malunggay', 'sayote', 'kangkong', 'broccoli', 'spinach'],
    'fish': ['fish', 'salmon', 'shrimp', 'tuna'],
    'meat': ['chicken', 'pork', 'beef'],
    'racks': [
      'rice',
      'eggs',
      'oats',
      'cocoa',
      'pasta',
      'milk',
      'sampalok_mix',
      'detergent',
    ],
  };

  @override
  void initState() {
    super.initState();
    ItemSpriteRegistry.instance.ensurePreloaded();
    _stations = OutingWorldCatalog.stationsFor(widget.destination);
    _shopStations = _stations.where((s) => s.categoryKey != 'exit').toList();

    if (_shopStations.isNotEmpty) {
      final first = _shopStations.first;
      _activeStationId = first.id;
      _arrivedStationId = first.id;
      final stand = _standPointFor(first);
      _targetX = stand.$1;
      _targetY = stand.$2;
      _momX = (_targetX + 0.3).clamp(0.8, 7.0);
      _momY = (_targetY + 0.9).clamp(1.2, 7.2);
      _waypoints.add(stand);
    }

    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _ticker.dispose();
    _paintTick.dispose();
    super.dispose();
  }

  void _showCanvasToast(String msg, {bool success = true}) {
    _toastTimer?.cancel();
    setState(() {
      _canvasToast = msg;
      _canvasToastSuccess = success;
    });
    _toastTimer = Timer(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      setState(() => _canvasToast = null);
    });
  }

  (double, double) _standPointFor(OutingStation station) {
    final sx = station.gridX.clamp(0.6, 6.9);
    final sy = (station.gridY + 0.85).clamp(0.9, 6.9);
    return (sx, sy);
  }

  /// Checks whether a straight segment crosses any stall counter footprint.
  bool _segmentHitsAnyBooth(
    (double, double) a,
    (double, double) b,
    String? ignoreStationId,
  ) {
    const steps = 8;
    for (final st in _shopStations) {
      if (st.id == ignoreStationId) continue;
      final minX = st.gridX - 0.56;
      final maxX = st.gridX + 0.56;
      final minY = st.gridY - 0.42;
      final maxY = st.gridY + 0.42;
      for (var i = 1; i < steps; i++) {
        final t = i / steps;
        final px = a.$1 + (b.$1 - a.$1) * t;
        final py = a.$2 + (b.$2 - a.$2) * t;
        if (px >= minX && px <= maxX && py >= minY && py <= maxY) {
          return true;
        }
      }
    }
    return false;
  }

  /// Routes around booths along the central aisle corridor (x ≈ 3.65).
  List<(double, double)> _buildAislePath(
    (double, double) start,
    (double, double) end,
    String? targetStationId,
  ) {
    if (!_segmentHitsAnyBooth(start, end, targetStationId)) {
      return [end];
    }
    const aisleX = 3.65;
    final p1 = (aisleX, start.$2.clamp(1.6, 6.9));
    final p2 = (aisleX, end.$2.clamp(1.6, 6.9));
    return [
      if ((p1.$1 - start.$1).abs() > 0.25 || (p1.$2 - start.$2).abs() > 0.25)
        p1,
      if ((p2.$2 - p1.$2).abs() > 0.25) p2,
      end,
    ];
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastElapsed = elapsed;
    _timeSeconds += dt;

    if (_waypoints.isNotEmpty) {
      final wp = _waypoints.first;
      final dx = wp.$1 - _momX;
      final dy = wp.$2 - _momY;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist > 0.06) {
        const speed = 3.2;
        final step = math.min(dist, speed * dt);
        _momX += (dx / dist) * step;
        _momY += (dy / dist) * step;
        if (dx.abs() > 0.02) {
          _momFacingLeft = dx < 0;
        }
        _momWalking = true;
      } else {
        _momX = wp.$1;
        _momY = wp.$2;
        _waypoints.removeAt(0);
      }
    } else {
      _momWalking = false;
      _targetTile = null;
      if (_pendingExit && !_leaving) {
        _pendingExit = false;
        _confirmAndGoHome();
      }
    }

    // Switch bottom greeting only on near-arrival to the active station!
    if (_activeStationId != null && _arrivedStationId != _activeStationId) {
      final distToGoal = math.sqrt(
        math.pow(_targetX - _momX, 2) + math.pow(_targetY - _momY, 2),
      );
      if (distToGoal < 0.72) {
        setState(() => _arrivedStationId = _activeStationId);
      }
    }

    _paintTick.value = (_paintTick.value + 1) & 0x3fffffff;
  }

  void _walkToStation(OutingStation station) {
    widget.audio.playTap();
    final stand = _standPointFor(station);
    final path = _buildAislePath((_momX, _momY), stand, station.id);
    setState(() {
      _activeStationId = station.id;
      _targetX = stand.$1;
      _targetY = stand.$2;
      _targetTile = stand;
      _waypoints
        ..clear()
        ..addAll(path);
      _pendingExit = station.categoryKey == 'exit';
      final distNow = math.sqrt(
        math.pow(stand.$1 - _momX, 2) + math.pow(stand.$2 - _momY, 2),
      );
      if (distNow < 0.72) {
        _arrivedStationId = station.id;
      }
    });
  }

  void _handleCanvasTap(Offset localPos, Size size) {
    final hit =
        OutingWorldPainter.hitTestStation(localPos, size, widget.destination);
    if (hit != null) {
      _walkToStation(hit);
      return;
    }
    final grid = OutingWorldPainter.screenToGrid(localPos, size);
    if (grid != null) {
      widget.audio.playTap();
      final goal = (grid.$1.clamp(0.6, 7.2), grid.$2.clamp(0.8, 7.2));
      final path = _buildAislePath((_momX, _momY), goal, null);
      setState(() {
        _targetX = goal.$1;
        _targetY = goal.$2;
        _targetTile = goal;
        _waypoints
          ..clear()
          ..addAll(path);
        _pendingExit = false;
      });
    }
  }

  Future<void> _confirmAndGoHome() async {
    if (_leaving || !mounted) return;
    if (_isPalengke && _cartCount > 0) {
      final shouldLeave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: CozyPalette.cream,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Leave with items in basket?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
          content: Text(
            'You have $_cartCount item${_cartCount == 1 ? '' : 's'} in your basket. Leaving now will discard them.',
            style: const TextStyle(color: CozyPalette.cocoaInk),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep Shopping'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: CozyPalette.terracotta,
                foregroundColor: CozyPalette.cream,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Leave & Discard'),
            ),
          ],
        ),
      );
      if (shouldLeave != true || !mounted) return;
      setState(_cart.clear);
    }
    _goHomeNow();
  }

  void _goHomeNow() {
    if (_leaving || !mounted) return;
    _leaving = true;
    widget.audio.playTap();
    final nav = Navigator.of(context);
    if (!widget.enableTravelDelay) {
      if (nav.canPop()) nav.pop();
      return;
    }

    nav.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TravelLoadingScreen(
          destination: widget.destination,
          momOutfitColorHex: widget.controller.state.momStats.outfitColorHex,
          toddlerName: widget.controller.state.toddler.name,
          returningHome: true,
          enableAutoTimer: true,
        ),
      ),
    );
  }

  OutingStation? get _activeStation {
    final id = _activeStationId;
    if (id != null) {
      final found = _stations.where((s) => s.id == id).firstOrNull;
      if (found != null && found.categoryKey != 'exit') return found;
    }
    return _shopStations.firstOrNull;
  }

  OutingStation? get _arrivedStation {
    final id = _arrivedStationId;
    if (id != null) {
      final found = _stations.where((s) => s.id == id).firstOrNull;
      if (found != null && found.categoryKey != 'exit') return found;
    }
    return _activeStation;
  }

  String _chipLabelFor(OutingStation station) {
    return switch (station.id) {
      'fruit' => 'Fruits',
      'veggie' => 'Veggies',
      'fish' => 'Fish',
      'meat' => 'Meat',
      'racks' => 'Racks',
      'kitchen' => 'Kitchen',
      'laundry' => 'Laundry',
      'tech' => 'Tech/Laptop',
      'decor' => 'Decor',
      _ => station.title,
    };
  }

  int get _cartCount =>
      _cart.values.fold(0, (sum, qty) => sum + (qty > 0 ? qty : 0));

  int _cartTotal(List<String> deals) {
    var total = 0;
    _cart.forEach((id, qty) {
      if (qty > 0) {
        total += GroceryCatalog.effectivePrice(id, deals) * qty;
      }
    });
    return total;
  }

  Map<String, int> _neededFromList() {
    final needed =
        Map<String, int>.from(widget.controller.state.finance.groceryList);
    widget.controller.missingIngredientsForPinnedRecipes.forEach((id, qty) {
      final current = needed[id] ?? 0;
      if (qty > current) {
        needed[id] = qty;
      }
    });
    return needed;
  }

  List<GroceryItem> _groceriesForStation(OutingStation? station) {
    if (station == null) return GroceryCatalog.all;
    final key = switch (station.categoryKey) {
      'fruits' => 'fruit',
      'vegetables' => 'veggie',
      'pantry' => 'racks',
      _ => station.id,
    };
    final ids = _palengkeCategoryItems[station.id] ?? _palengkeCategoryItems[key];
    if (ids == null || ids.isEmpty) return GroceryCatalog.all;
    return [
      for (final id in ids)
        if (GroceryCatalog.byId(id) != null) GroceryCatalog.byId(id)!,
    ];
  }

  List<ApplianceItem> _appliancesForStation(OutingStation? station) {
    final key = station?.categoryKey ?? 'kitchen';
    return switch (key) {
      'kitchen' =>
        AppliancesCatalog.all.where((a) => a.room == RoomId.kitchen).toList(),
      'laundry' =>
        AppliancesCatalog.all.where((a) => a.room == RoomId.laundry).toList(),
      'tech' => AppliancesCatalog.all
          .where(
            (a) =>
                a.unlocksLaptop ||
                a.autoCleanEnabled ||
                a.id == 'stick_vacuum',
          )
          .toList(),
      _ => const [],
    };
  }

  List<FurnitureCatalogItem> _furnitureForStation(OutingStation? station) {
    final key = station?.categoryKey ?? 'decor';
    return switch (key) {
      'kitchen' =>
        FurnitureCatalog.all.where((f) => f.room == RoomId.kitchen).toList(),
      'laundry' =>
        FurnitureCatalog.all.where((f) => f.room == RoomId.laundry).toList(),
      'tech' => FurnitureCatalog.all
          .where(
            (f) =>
                f.id == 'cozy_desk' ||
                f.id == 'bookshelf_oak' ||
                f.id == 'table_lamp_peach',
          )
          .toList(),
      'decor' => FurnitureCatalog.all
          .where(
            (f) =>
                f.room == RoomId.living ||
                f.room == RoomId.bedroom ||
                f.room == RoomId.nursery ||
                f.room == RoomId.balcony,
          )
          .toList(),
      _ => FurnitureCatalog.all,
    };
  }

  void _updateCart(String itemId, int delta) {
    widget.audio.playTap();
    setState(() {
      final next = (_cart[itemId] ?? 0) + delta;
      if (next <= 0) {
        _cart.remove(itemId);
      } else {
        _cart[itemId] = next.clamp(0, 20);
      }
    });
  }

  void _buyBasketAndGoHome() {
    if (_cartCount == 0) return;
    final deals = widget.controller.state.dailyDealItemIds;
    final total = _cartTotal(deals);
    if (widget.controller.state.finance.cash < total) {
      widget.audio.playTap();
      _showCanvasToast(
        'Need ${formatPeso(total - widget.controller.state.finance.cash)} more!',
        success: false,
      );
      return;
    }
    final ok = widget.controller.buyGroceryCart(Map<String, int>.from(_cart));
    if (ok) {
      widget.audio.playCoin();
      setState(_cart.clear);
      _goHomeNow();
    } else {
      widget.audio.playTap();
    }
  }

  void _openFullList() {
    widget.audio.playTap();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GroceryScreen(
          controller: widget.controller,
          audio: widget.audio,
          initialCart: Map<String, int>.from(_cart),
          onCartChanged: (updated) {
            if (!mounted) return;
            setState(() {
              _cart
                ..clear()
                ..addAll(updated);
            });
          },
          onOpenFridgeRestock: widget.onOpenFridgeRestock == null
              ? null
              : () {
                  Navigator.of(context).pop();
                  widget.onOpenFridgeRestock?.call();
                },
        ),
      ),
    );
  }

  void _previewFurniture(FurnitureCatalogItem item) {
    widget.audio.playTap();
    final cb = widget.onPreviewFurniture;
    if (cb != null) {
      cb(item);
      return;
    }
    final c = widget.controller;
    if (c.state.activeRoom != item.room &&
        !item.fitsInRoom(c.state.activeRoom) &&
        c.unlockedRooms.contains(item.room)) {
      c.setActiveRoom(item.room);
    }
    c.setPreviewFurniture(item);
    _goHomeNow();
  }

  Widget _buildWorldCanvasStack(GameState state, OutingStation? active) {
    final arrived = _arrivedStation;
    final inTransit = _momWalking && _activeStationId != _arrivedStationId;
    final unpackedCount = state.storage.unpackedCount;

    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(
                constraints.maxWidth,
                constraints.maxHeight,
              );
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) => _handleCanvasTap(
                  details.localPosition,
                  size,
                ),
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _paintTick,
                    builder: (context, _) => CustomPaint(
                      painter: OutingWorldPainter(
                        destination: widget.destination,
                        momX: _momX,
                        momY: _momY,
                        momFacingLeft: _momFacingLeft,
                        momWalking: _momWalking,
                        momOutfitColorHex: state.momStats.outfitColorHex,
                        timeSeconds: _timeSeconds,
                        activeStationId: _activeStationId,
                        targetTile: _targetTile,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Scoped toast/unpack banner inside the left world canvas pane — NEVER overlaps right-pane Buy buttons!
        if (_canvasToast != null || (unpackedCount > 0 && _isPalengke))
          Positioned(
            left: 10,
            top: 8,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _canvasToast != null
                    ? Container(
                        key: ValueKey('ct_$_canvasToast'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _canvasToastSuccess
                              ? const Color(0xFF2F7D57)
                              : CozyPalette.terracotta,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: CozyPalette.cocoaInk.withValues(alpha: 0.16),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          _canvasToast!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cream,
                          ),
                        ),
                      )
                    : Material(
                        key: const ValueKey('unpack_ref_pill'),
                        color: CozyPalette.butterYellow.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                        elevation: 2,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: widget.onOpenFridgeRestock == null
                              ? null
                              : () {
                                  widget.audio.playTap();
                                  widget.onOpenFridgeRestock?.call();
                                },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.kitchen_rounded,
                                  size: 14,
                                  color: CozyPalette.cocoaInk,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Unpack groceries in Ref ($unpackedCount)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: CozyPalette.cocoaInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),

        // Bottom single vendor greeting pill (waits for near-arrival, zero duplicate!)
        if (arrived != null)
          Positioned(
            left: 10,
            right: 10,
            bottom: 6,
            child: IgnorePointer(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: CozyPalette.cardSurface.withValues(alpha: 0.93),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: (inTransit ? active?.accentColor : arrived.accentColor)
                              ?.withValues(alpha: 0.7) ??
                          CozyPalette.softBorder,
                    ),
                  ),
                  child: Text(
                    inTransit && active != null
                        ? 'Walking to ${active.title}...'
                        : '${arrived.vendorName}: "${arrived.greeting}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final station = _activeStation;
        final deals = state.dailyDealItemIds;
        final cartCount = _cartCount;
        final cartTotal = _cartTotal(deals);

        return PopScope(
          canPop: !_isPalengke || cartCount == 0 || _leaving,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) {
              _confirmAndGoHome();
            }
          },
          child: Scaffold(
            backgroundColor: _isPalengke
                ? const Color(0xFFFFF2DE)
                : const Color(0xFFF6EFE6),
            body: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 840) {
                    return Row(
                      children: [
                        Expanded(
                          flex: 58,
                          child: Column(
                            children: [
                              _buildTopBar(state, cartCount),
                              _buildStationChips(),
                              Expanded(
                                child: _buildWorldCanvasStack(state, station),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 400,
                          child: Container(
                            margin: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                            decoration: BoxDecoration(
                              color: CozyPalette.cream,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: CozyPalette.softBorder,
                                width: 1.4,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.10),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SafeArea(
                              top: false,
                              child: _isPalengke
                                  ? _buildPalengkePanel(
                                      state,
                                      station,
                                      deals,
                                      cartTotal,
                                    )
                                  : _buildAppliancePanel(state, station),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      _buildTopBar(state, cartCount),
                      _buildStationChips(),
                      Expanded(
                        flex: 50,
                        child: _buildWorldCanvasStack(state, station),
                      ),
                      Expanded(
                        flex: 50,
                        child: Container(
                          decoration: BoxDecoration(
                            color: CozyPalette.cream,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(24),
                            ),
                            border: const Border(
                              top: BorderSide(
                                color: CozyPalette.softBorder,
                                width: 1.4,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: CozyPalette.cocoaInk
                                    .withValues(alpha: 0.08),
                                blurRadius: 14,
                                offset: const Offset(0, -4),
                              ),
                            ],
                          ),
                          child: SafeArea(
                            top: false,
                            child: _isPalengke
                                ? _buildPalengkePanel(
                                    state,
                                    station,
                                    deals,
                                    cartTotal,
                                  )
                                : _buildAppliancePanel(state, station),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopBar(GameState state, int cartCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isPalengke ? 'Palengke & Market' : 'Home & Appliances',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
                Text(
                  'Tap a stall or floor tile to walk',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          CozyPillBadge(
            label: formatPeso(state.finance.cash),
            backgroundColor: CozyPalette.peach.withValues(alpha: 0.45),
            borderColor: CozyPalette.honeyWood.withValues(alpha: 0.55),
            fontSize: 11,
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          ),
          if (_isPalengke) ...[
            const SizedBox(width: 4),
            CozyPillBadge(
              label: '$cartCount',
              icon: Icons.shopping_basket_rounded,
              backgroundColor: cartCount > 0
                  ? CozyPalette.sageLight
                  : CozyPalette.cardSurface,
              borderColor: cartCount > 0
                  ? CozyPalette.sage
                  : CozyPalette.softBorder,
              fontSize: 11,
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            ),
          ],
          const SizedBox(width: 5),
          CozyPrimaryButton(
            label: 'Go Home',
            icon: Icons.home_rounded,
            compact: true,
            backgroundColor: CozyPalette.terracotta,
            onPressed: _confirmAndGoHome,
          ),
        ],
      ),
    );
  }

  Widget _buildStationChips() {
    return Container(
      height: 36,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _shopStations.length; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              () {
                final st = _shopStations[i];
                final selected = st.id == _activeStationId;
                return Material(
                  color: selected
                      ? CozyPalette.terracotta
                      : CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => _walkToStation(st),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected
                              ? CozyPalette.terracotta
                              : CozyPalette.softBorder,
                        ),
                      ),
                      child: Text(
                        _chipLabelFor(st),
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: selected
                              ? CozyPalette.cardSurface
                              : CozyPalette.cocoaInk,
                        ),
                      ),
                    ),
                  ),
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPalengkePanel(
    GameState state,
    OutingStation? station,
    List<String> deals,
    int cartTotal,
  ) {
    final items = _groceriesForStation(station);
    final needed = _neededFromList();
    final canAfford = cartTotal > 0 && state.finance.cash >= cartTotal;
    final shortfall = cartTotal - state.finance.cash;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station?.title ?? 'Market Stall',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    Text(
                      station?.subtitle ?? 'Fresh local picks',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _openFullList,
                icon: const Icon(Icons.list_alt_rounded, size: 15),
                label: const Text(
                  'Full List',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CozyPalette.cocoaInk,
                  side: const BorderSide(color: CozyPalette.softBorder),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final item = items[index];
              final isDeal = deals.contains(item.id);
              final onList = needed.containsKey(item.id);
              final price = GroceryCatalog.effectivePrice(item.id, deals);
              final have = state.pantry[item.id] ?? 0;
              final qty = _cart[item.id] ?? 0;
              final tint = CozyPalette.colorFromHex(item.colorHex);

              return CozyCard(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                borderRadius: 14,
                elevated: false,
                borderColor: qty > 0
                    ? CozyPalette.sage
                    : (isDeal
                        ? CozyPalette.warmAmber
                        : CozyPalette.softBorder),
                color: qty > 0
                    ? CozyPalette.mint.withValues(alpha: 0.22)
                    : CozyPalette.cardSurface,
                child: Row(
                  children: [
                    ItemArtwork(
                      itemId: item.id,
                      size: 40,
                      fallbackEmoji: item.emoji,
                      fallbackColor: tint,
                      backgroundColor: tint.withValues(alpha: 0.30),
                      borderRadius: 12,
                      padding: 3,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 4,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                formatPeso(price),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDeal
                                      ? CozyPalette.terracotta
                                      : CozyPalette.cocoaInk,
                                ),
                              ),
                              if (isDeal) ...[
                                Text(
                                  formatPeso(item.basePrice),
                                  style: TextStyle(
                                    fontSize: 10,
                                    decoration: TextDecoration.lineThrough,
                                    color: CozyPalette.cocoaInk
                                        .withValues(alpha: 0.5),
                                  ),
                                ),
                                CozyPillBadge(
                                  label: 'Suki -25%',
                                  backgroundColor: CozyPalette.warmAmber
                                      .withValues(alpha: 0.45),
                                  borderColor: CozyPalette.warmAmber,
                                  fontSize: 9.5,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                ),
                              ],
                              if (onList)
                                CozyPillBadge(
                                  label: 'On List',
                                  backgroundColor:
                                      CozyPalette.mint.withValues(alpha: 0.55),
                                  borderColor: CozyPalette.sage,
                                  fontSize: 9.5,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                ),
                              Text(
                                'Have $have',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _MiniQtyButton(
                          icon: Icons.remove_rounded,
                          semanticLabel: 'Remove ${item.name}',
                          onTap: qty > 0
                              ? () => _updateCart(item.id, -1)
                              : null,
                        ),
                        SizedBox(
                          width: 18,
                          child: Text(
                            '$qty',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        _MiniQtyButton(
                          icon: Icons.add_rounded,
                          semanticLabel: 'Add ${item.name}',
                          filled: true,
                          onTap: () => _updateCart(item.id, 1),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        // Sticky buy basket bar (disabled when cash < cartTotal!)
        Container(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          decoration: const BoxDecoration(
            color: CozyPalette.cardSurface,
            border: Border(
              top: BorderSide(color: CozyPalette.softBorder),
            ),
          ),
          child: CozyPrimaryButton(
            label: _cartCount == 0
                ? 'Basket empty — pick items above'
                : (canAfford
                    ? 'Buy Basket (${formatPeso(cartTotal)}) & Go Home'
                    : 'Need ${formatPeso(shortfall)} more (${formatPeso(cartTotal)})'),
            icon: Icons.shopping_bag_rounded,
            expanded: true,
            backgroundColor:
                canAfford ? CozyPalette.sage : CozyPalette.terracotta,
            onPressed: canAfford ? _buyBasketAndGoHome : null,
          ),
        ),
      ],
    );
  }

  Widget _buildAppliancePanel(GameState state, OutingStation? station) {
    final appliances = _appliancesForStation(station);
    final furniture = _furnitureForStation(station);
    final totalCount = appliances.length + furniture.length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      station?.title ?? 'Showroom Aisle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    Text(
                      station?.subtitle ?? 'Pick upgrades for Tahanan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
              ),
              CozyPillBadge(
                label: '$totalCount items',
                backgroundColor: CozyPalette.cardSurface,
                fontSize: 10.5,
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            itemCount: totalCount,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              if (index < appliances.length) {
                return _buildApplianceCard(state, appliances[index]);
              }
              return _buildFurnitureCard(
                state,
                furniture[index - appliances.length],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildApplianceCard(GameState state, ApplianceItem app) {
    final owned = state.ownedApplianceIds.contains(app.id);
    final effectivePrice =
        AppliancesCatalog.effectivePrice(app.id, state.ownedApplianceIds);
    final canAfford = state.finance.cash >= effectivePrice;
    final primary = CozyPalette.colorFromHex(app.primaryColorHex);
    final accent = CozyPalette.colorFromHex(app.accentColorHex);

    final perks = <String>[];
    if (app.energyDiscount > 0) {
      final pct = (app.energyDiscount * 100).round();
      perks.add(app.affectsCooking ? '-$pct% Cook' : '-$pct% Chore');
    }
    if (app.qualityBonus > 0) {
      perks.add('+${(app.qualityBonus * 100).round()}% Quality');
    }
    if (app.autoCleanEnabled) perks.add('Auto-Sweeps');
    if (app.unlocksLaptop) perks.add('Laptop Hub');

    return CozyCard(
      padding: const EdgeInsets.all(10),
      borderRadius: 14,
      elevated: false,
      borderColor: owned ? CozyPalette.sage : CozyPalette.softBorder,
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: accent, width: 1.3),
            ),
            child: ItemArtwork(
              itemId: app.id,
              size: 42,
              fallbackIcon: _iconForAppliance(app),
              fallbackColor: CozyPalette.cocoaInk.withValues(alpha: 0.8),
              backgroundColor: primary,
              borderRadius: 11,
              padding: 3,
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  app.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
                Text(
                  app.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 4,
                  runSpacing: 2,
                  children: [
                    for (final perk in perks)
                      CozyPillBadge(
                        label: perk,
                        backgroundColor:
                            CozyPalette.mint.withValues(alpha: 0.45),
                        borderColor: CozyPalette.sage,
                        fontSize: 9.5,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (owned)
            const CozyPillBadge(
              label: 'Owned',
              icon: Icons.check_circle_rounded,
              backgroundColor: CozyPalette.sageLight,
              borderColor: CozyPalette.sage,
              fontSize: 10,
            )
          else
            CozyPrimaryButton(
              label: 'Buy ${formatPeso(effectivePrice)}',
              compact: true,
              onPressed: canAfford
                  ? () {
                      final ok = widget.controller.buyAppliance(app.id);
                      if (ok) {
                        widget.audio.playSuccess();
                        _showCanvasToast(
                          widget.controller.lastFeedbackMessage ??
                              'Bought ${app.name}! ✨',
                        );
                      } else {
                        widget.audio.playTap();
                        _showCanvasToast(
                          widget.controller.lastFeedbackMessage ??
                              'Could not buy ${app.name}.',
                          success: false,
                        );
                      }
                    }
                  : null,
            ),
        ],
      ),
    );
  }

  Widget _buildFurnitureCard(GameState state, FurnitureCatalogItem item) {
    final ownedListCount =
        state.ownedFurnitureIds.where((id) => id == item.id).length;
    final placedCount = state.placedFurniture
        .where((p) => !p.isAppliance && p.itemId == item.id)
        .length;
    final ownedQty = math.max(ownedListCount, placedCount);
    final owned = ownedQty > 0;
    final canAfford = state.finance.cash >= item.price;
    final primary = CozyPalette.colorFromHex(item.primaryColorHex);
    final accent = CozyPalette.colorFromHex(item.accentColorHex);

    return CozyCard(
      padding: const EdgeInsets.all(10),
      borderRadius: 14,
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accent.withValues(alpha: 0.6)),
                ),
                child: ItemArtwork(
                  itemId: item.id,
                  size: 42,
                  fallbackIcon: iconForFurnitureCategory(item.category),
                  fallbackColor: CozyPalette.cocoaInk.withValues(alpha: 0.8),
                  backgroundColor: primary.withValues(alpha: 0.8),
                  borderRadius: 11,
                  padding: 3,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        if (owned)
                          CozyPillBadge(
                            label: 'Owned ×$ownedQty',
                            backgroundColor:
                                CozyPalette.mint.withValues(alpha: 0.5),
                            borderColor: CozyPalette.sage,
                            fontSize: 9.5,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      '${item.room.shortLabel} · +${item.warmthPoints} Warmth',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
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
              OutlinedButton.icon(
                onPressed: () => _previewFurniture(item),
                icon: const Icon(Icons.visibility_rounded, size: 14),
                label: const Text(
                  'Preview at Home',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CozyPalette.cocoaInk,
                  side: const BorderSide(color: CozyPalette.softBorder),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
              CozyPrimaryButton(
                label: owned
                    ? 'Buy Extra (×$ownedQty)'
                    : 'Buy ${formatPeso(item.price)}',
                compact: true,
                onPressed: canAfford
                    ? () {
                        final ok = widget.controller.buyFurniture(item.id);
                        if (ok) {
                          widget.audio.playCoin();
                          _showCanvasToast(
                            widget.controller.lastFeedbackMessage ??
                                'Bought ${item.name}! Sent to Tahanan ✨',
                          );
                        } else {
                          widget.audio.playTap();
                          _showCanvasToast(
                            widget.controller.lastFeedbackMessage ??
                                'Could not buy ${item.name}.',
                            success: false,
                          );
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
}

IconData _iconForAppliance(ApplianceItem app) {
  return switch (app.id) {
    'rice_cooker' => Icons.rice_bowl_rounded,
    'blender' => Icons.blender_rounded,
    'twin_tub_washer' => Icons.local_laundry_service_rounded,
    'stick_vacuum' => Icons.cleaning_services_rounded,
    'air_fryer' => Icons.microwave_rounded,
    'cozy_laptop' => Icons.laptop_mac_rounded,
    'dishwasher' => Icons.wash_rounded,
    'smart_fridge' => Icons.kitchen_rounded,
    'robo_walis' => Icons.smart_toy_rounded,
    'smart_washer_dryer' => Icons.dry_cleaning_rounded,
    _ => app.unlocksLaptop
        ? Icons.laptop_mac_rounded
        : (app.autoCleanEnabled
            ? Icons.smart_toy_rounded
            : Icons.kitchen_rounded),
  };
}

class _MiniQtyButton extends StatelessWidget {
  const _MiniQtyButton({
    required this.icon,
    required this.semanticLabel,
    this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      child: Tooltip(
        message: semanticLabel,
        child: InkResponse(
          radius: 22,
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: filled
                      ? (enabled
                          ? CozyPalette.terracotta
                          : CozyPalette.softBorder)
                      : CozyPalette.cream,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: filled && enabled
                        ? CozyPalette.terracotta
                        : CozyPalette.softBorder,
                  ),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: filled && enabled
                      ? CozyPalette.cardSurface
                      : CozyPalette.cocoaInk
                          .withValues(alpha: enabled ? 0.9 : 0.35),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
