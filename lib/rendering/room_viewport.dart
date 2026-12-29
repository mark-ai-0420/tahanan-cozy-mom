import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/furniture_painter.dart';
import 'package:tahanan_cozy_mom/rendering/iso_math.dart';
import 'package:tahanan_cozy_mom/rendering/isometric_room_painter.dart';
import 'package:tahanan_cozy_mom/rendering/item_sprite_registry.dart';
import 'package:tahanan_cozy_mom/rendering/particle_system.dart';
import 'package:tahanan_cozy_mom/rendering/room_actor_controller.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

/// Interactive animated isometric room centerpiece scaled smoothly for narrow
/// portrait phones (360-412px) as well as wider screens.
class RoomViewport extends StatefulWidget {
  const RoomViewport({
    super.key,
    required this.controller,
    this.buildMode = false,
    this.selectedFurnitureInstanceId,
    this.onSelectFurniture,
    this.onTapLaptop,
    this.onTapToddler,
    this.onTapChore,
    this.onTapKitchenStove,
    this.onTapTile,
    this.onTapPlant,
    this.onTapLamp,
    this.onTapFrontDoor,
    this.onTapFridge,
  });

  final GameController controller;
  final bool buildMode;
  final String? selectedFurnitureInstanceId;
  final ValueChanged<String?>? onSelectFurniture;
  final VoidCallback? onTapLaptop;
  final VoidCallback? onTapToddler;
  final ValueChanged<ActiveChore>? onTapChore;
  final VoidCallback? onTapKitchenStove;
  final void Function(int gx, int gy)? onTapTile;
  final ValueChanged<PlacedFurniture>? onTapPlant;
  final ValueChanged<PlacedFurniture>? onTapLamp;
  final VoidCallback? onTapFrontDoor;
  final VoidCallback? onTapFridge;

  @override
  State<RoomViewport> createState() => _RoomViewportState();
}

class _RoomViewportState extends State<RoomViewport>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ticker;
  final ValueNotifier<double> _timeNotifier = ValueNotifier<double>(0.0);
  final RoomActorController _actors = RoomActorController();
  final List<TapBurst> _tapBursts = [];
  double _lastTickVal = 0.0;
  double _elapsedSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    ItemSpriteRegistry.instance.ensurePreloaded();
    _actors.update(0.0, widget.controller, 0.0);
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_onFrame);
    _ticker.repeat();
  }

  void _onFrame() {
    final v = _ticker.value;
    var delta = v - _lastTickVal;
    if (delta < 0) delta += 1.0;
    _lastTickVal = v;
    final dt = delta * 12.0;
    _elapsedSeconds += dt;

    _actors.update(dt, widget.controller, _elapsedSeconds);

    if (_tapBursts.isNotEmpty) {
      _tapBursts.removeWhere((b) => !b.isAlive(_elapsedSeconds));
    }
    _timeNotifier.value = _elapsedSeconds;
  }

  @override
  void dispose() {
    _ticker.removeListener(_onFrame);
    _ticker.dispose();
    _timeNotifier.dispose();
    super.dispose();
  }

  void _emitBurst(Offset pos, {bool isHeart = false, Color color = CozyPalette.goldStar}) {
    _tapBursts.add(
      TapBurst(
        origin: pos,
        spawnTime: _elapsedSeconds,
        isHeart: isHeart,
        color: color,
      ),
    );
  }

  bool _isPlantPlaced(PlacedFurniture p, FurnitureCatalogItem? furn, String iconKey) {
    return furn?.category == FurnitureCategory.plant ||
        iconKey.startsWith('plant') ||
        iconKey == 'herb_garden' ||
        p.itemId == 'malunggay_pot' ||
        p.itemId == 'balcony_herb_garden' ||
        p.itemId == 'monstera_pot' ||
        p.itemId == 'kalamansi_pot';
  }

  bool _isLampPlaced(FurnitureCatalogItem? furn, String iconKey) {
    return furn?.emitsWarmLight == true ||
        iconKey == 'floor_lamp' ||
        iconKey == 'table_lamp' ||
        iconKey == 'fairy_lights';
  }

  void _handleTapUp(TapUpDetails details, Size size) {
    final pos = details.localPosition;
    final iso = IsoMath.fitRoom(size);
    final controller = widget.controller;
    final state = controller.state;
    final s = iso.tileWidth / 54.0;

    // 0. Build Mode: tap-to-select furniture OR tap tile to move selected piece.
    if (widget.buildMode) {
      final hitInstanceId = _hitTestFurnitureInstance(pos, iso, state);
      if (hitInstanceId != null &&
          hitInstanceId != widget.selectedFurnitureInstanceId) {
        _emitBurst(pos, color: CozyPalette.warmAmber);
        widget.onSelectFurniture?.call(hitInstanceId);
        return;
      }

      final tile = iso.screenToGrid(pos);
      if (tile != null) {
        _emitBurst(pos, color: CozyPalette.mint);
        widget.onTapTile?.call(tile.$1, tile.$2);
        return;
      }
      widget.onSelectFurniture?.call(null);
      return;
    }

    // 1. Active chores (highest priority in normal play so tapping sparkles feels effortless!)
    for (final chore in IsometricRoomPainter.choresInRoom(state)) {
      final choreCenter = iso.tileCenter(chore.gridX.toDouble(), chore.gridY.toDouble(), z: 14 * s);
      if ((pos - choreCenter).distance <= 28.0 * s) {
        _emitBurst(choreCenter, color: CozyPalette.goldStar);
        widget.onTapChore?.call(chore);
        return;
      }
    }

    // 2. Toddler hit target (uses live animated actor coordinates!)
    if (state.toddler.currentRoom == state.activeRoom) {
      final tFoot = iso.gridToScreen(_actors.toddlerX, _actors.toddlerY);
      final tRect = Rect.fromCenter(
        center: Offset(tFoot.dx, tFoot.dy - 20 * s),
        width: 40 * s,
        height: 50 * s,
      );
      if (tRect.contains(pos)) {
        _emitBurst(Offset(tFoot.dx, tFoot.dy - 26 * s), isHeart: true);
        widget.onTapToddler?.call();
        return;
      }
    }

    // 3–7. Interactive furniture taps: Plant -> Lamp -> Laptop/Desk -> Kitchen Stove -> Fridge
    final hitPlaced = _hitTestFurnitureObject(pos, iso, state);
    if (hitPlaced != null) {
      final furn = hitPlaced.isAppliance ? null : FurnitureCatalog.byId(hitPlaced.itemId);
      final app = hitPlaced.isAppliance ? AppliancesCatalog.byId(hitPlaced.itemId) : null;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? '';

      // 3. Potted plant
      if (_isPlantPlaced(hitPlaced, furn, iconKey) && widget.onTapPlant != null) {
        _emitBurst(pos, color: CozyPalette.skyBlue);
        widget.onTapPlant!.call(hitPlaced);
        return;
      }
      // 4. Lamp
      if (_isLampPlaced(furn, iconKey) && widget.onTapLamp != null) {
        _emitBurst(pos, color: CozyPalette.warmAmber);
        widget.onTapLamp!.call(hitPlaced);
        return;
      }
      // 5. Laptop / Desk
      if (iconKey == 'cozy_laptop' ||
          (iconKey == 'desk' && hitPlaced.itemId == 'cozy_desk')) {
        _emitBurst(pos, color: CozyPalette.peach);
        widget.onTapLaptop?.call();
        return;
      }
      // 6. Kitchen Stove
      if (iconKey == 'stove' && state.activeRoom == RoomId.kitchen) {
        _emitBurst(pos, color: CozyPalette.warmAmber);
        widget.onTapKitchenStove?.call();
        return;
      }
      // 7. Classic / Smart Fridge
      if ((hitPlaced.itemId == 'classic_fridge' ||
              hitPlaced.itemId == 'smart_fridge' ||
              iconKey == 'fridge' ||
              iconKey == 'smart_fridge') &&
          widget.onTapFridge != null) {
        _emitBurst(pos, color: CozyPalette.skyBlue);
        widget.onTapFridge!.call();
        return;
      }
    }

    // 8. Front Door in Living Room
    if (state.activeRoom == RoomId.living &&
        IsometricRoomPainter.frontDoorHitRect(iso).contains(pos)) {
      _emitBurst(pos, color: CozyPalette.peach);
      widget.onTapFrontDoor?.call();
      return;
    }

    // 9. Open floor tile tap (walks Mom smoothly over AND forwards callback!)
    final tile = iso.screenToGrid(pos);
    if (tile != null) {
      _actors.walkMomTo(tile.$1 + 0.5, tile.$2 + 0.5);
      _emitBurst(pos, color: CozyPalette.cream);
      widget.onTapTile?.call(tile.$1, tile.$2);
    }
  }

  String? _hitTestFurnitureInstance(Offset pos, IsoMath iso, GameState state) {
    return _hitTestFurnitureObject(pos, iso, state)?.instanceId;
  }

  PlacedFurniture? _hitTestFurnitureObject(
    Offset pos,
    IsoMath iso,
    GameState state,
  ) {
    final s = iso.tileWidth / 54.0;
    final roomItems = state.placedFurniture
        .where((p) => p.room == state.activeRoom)
        .toList();

    // Sort front-to-back so overlapping front items win taps naturally.
    roomItems.sort((a, b) {
      final da = IsoMath.depthKey(a.gridX + 0.5, a.gridY + 0.5);
      final db = IsoMath.depthKey(b.gridX + 0.5, b.gridY + 0.5);
      return db.compareTo(da);
    });

    for (final p in roomItems) {
      final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
      final app = p.isAppliance ? AppliancesCatalog.byId(p.itemId) : null;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? '';
      final (w, h) = FurniturePainter.rotatedFootprint(
        furn?.width ?? 1,
        furn?.height ?? 1,
        p.rotationQuarterTurns,
      );

      final isWall = furn?.canPlaceOnWall == true ||
          iconKey == 'fairy_lights' ||
          iconKey == 'wall_frame';
      final isTall = iconKey == 'fridge' ||
          iconKey == 'wardrobe' ||
          iconKey == 'bookshelf' ||
          iconKey == 'floor_lamp';

      final center = isWall
          ? iso.gridToScreen(p.gridX.clamp(0.4, 5.4).toDouble(), 0.04, z: iso.wallHeight * 0.54)
          : iso.footprintCenter(p.gridX.toDouble(), p.gridY.toDouble(), w, h, z: (isTall ? 26 : 14) * s);

      final hitW = ((w + h) * 0.48) * iso.tileWidth;
      final hitH = (isTall ? 58.0 : (isWall ? 34.0 : 38.0)) * s;
      final hitRect = Rect.fromCenter(center: center, width: hitW, height: hitH);
      if (hitRect.contains(pos)) {
        return p;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0,
          constraints.maxHeight.isFinite ? constraints.maxHeight : 360.0,
        );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTapUp(details, size),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              widget.controller,
              _timeNotifier,
              ItemSpriteRegistry.instance,
            ]),
            builder: (context, _) {
              final c = widget.controller;
              return RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  painter: IsometricRoomPainter(
                    state: c.state,
                    hasLaptop: c.hasLaptop,
                    hasAutoClean: AppliancesCatalog.hasAutoClean(
                      c.state.ownedApplianceIds,
                    ),
                    daylightFactor: c.daylightFactor,
                    timeSeconds: _timeNotifier.value,
                    previewFurniture: c.previewFurniture,
                    previewSurface: c.previewSurface,
                    buildMode: widget.buildMode,
                    selectedFurnitureInstanceId:
                        widget.selectedFurnitureInstanceId,
                    tapBursts: _tapBursts,
                    isLampLit: c.isLampLit,
                    wateredPlantIds: c.state.wateredPlantIdsToday.toSet(),
                    momGridOverride: (_actors.momX, _actors.momY),
                    momPose: _actors.momPose,
                    momFacingLeft: _actors.momFacingLeft,
                    momBubble: _actors.momBubble,
                    toddlerGridOverride: (_actors.toddlerX, _actors.toddlerY),
                    toddlerPose: _actors.toddlerPose,
                    toddlerFacingLeft: _actors.toddlerFacingLeft,
                    husbandGridOverride: (_actors.husbandX, _actors.husbandY),
                    husbandVisible: _actors.husbandVisible,
                    husbandPose: _actors.husbandPose,
                    husbandFacingLeft: _actors.husbandFacingLeft,
                    husbandBubble: _actors.husbandBubble,
                    husbandCarryingBag: _actors.husbandCarryingBag,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
