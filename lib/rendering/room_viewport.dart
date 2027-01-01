import 'dart:math' as math;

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

enum _ItemAnimKind { place, rotate, water }

class _ItemAnim {
  const _ItemAnim({required this.spawnTime, required this.kind});
  final double spawnTime;
  final _ItemAnimKind kind;

  double get lifetime => switch (kind) {
        _ItemAnimKind.place => 0.42,
        _ItemAnimKind.rotate => 0.34,
        _ItemAnimKind.water => 0.56,
      };
}

/// Interactive animated isometric room centerpiece scaled smoothly for narrow
/// portrait phones (360-412px) as well as wider screens.
class RoomViewport extends StatefulWidget {
  const RoomViewport({
    super.key,
    required this.controller,
    this.buildMode = false,
    this.zenMode = false,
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
  final bool zenMode;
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
  final List<DustPuff> _dustPuffs = [];
  final List<SparkleTrail> _sparkleTrails = [];
  final Map<String, _ItemAnim> _itemAnims = {};

  Map<String, ({RoomId room, int gx, int gy, int rot})> _lastPlaced = {};
  Set<String> _lastWateredIds = {};
  Map<String, ({RoomId room, int gx, int gy, ChoreType type})> _lastOpenChores = {};
  double _lastRoboBuffer = 0.0;
  int _puffSeed = 0;
  Size _lastSize = const Size(360, 360);
  double _lastTickVal = 0.0;
  double _elapsedSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    ItemSpriteRegistry.instance.ensurePreloaded();
    _snapshotState(widget.controller.state);
    _actors.update(0.0, widget.controller, 0.0);
    _ticker = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..addListener(_onFrame);
    _ticker.repeat();
  }

  void _snapshotState(GameState state) {
    _lastPlaced = {
      for (final p in state.placedFurniture)
        p.instanceId: (
          room: p.room,
          gx: p.gridX,
          gy: p.gridY,
          rot: p.rotationQuarterTurns,
        ),
    };
    _lastWateredIds = state.wateredPlantIdsToday.toSet();
    _lastOpenChores = {
      for (final c in state.chores)
        if (!c.isCompleted)
          c.id: (room: c.room, gx: c.gridX, gy: c.gridY, type: c.type),
    };
    _lastRoboBuffer = state.roboWalisAutoCleanBuffer;
  }

  void _detectMicroAnims(GameState state) {
    final activeRoom = state.activeRoom;
    final nextPlaced = <String, ({RoomId room, int gx, int gy, int rot})>{};
    for (final p in state.placedFurniture) {
      nextPlaced[p.instanceId] = (
        room: p.room,
        gx: p.gridX,
        gy: p.gridY,
        rot: p.rotationQuarterTurns,
      );
      final prev = _lastPlaced[p.instanceId];
      if (p.room != activeRoom) continue;
      if (prev == null || prev.room != p.room || prev.gx != p.gridX || prev.gy != p.gridY) {
        _itemAnims[p.instanceId] = _ItemAnim(
          spawnTime: _elapsedSeconds,
          kind: _ItemAnimKind.place,
        );
        _dustPuffs.add(
          DustPuff(
            gridX: p.gridX + 0.5,
            gridY: p.gridY + 0.5,
            spawnTime: _elapsedSeconds,
            seed: _puffSeed++,
          ),
        );
      } else if (prev.rot != p.rotationQuarterTurns) {
        _itemAnims[p.instanceId] = _ItemAnim(
          spawnTime: _elapsedSeconds,
          kind: _ItemAnimKind.rotate,
        );
      }
    }
    _lastPlaced = nextPlaced;

    // Newly watered plants get a happy leaf-bounce!
    final nextWatered = state.wateredPlantIdsToday.toSet();
    for (final id in nextWatered) {
      if (!_lastWateredIds.contains(id)) {
        _itemAnims[id] = _ItemAnim(
          spawnTime: _elapsedSeconds,
          kind: _ItemAnimKind.water,
        );
      }
    }
    _lastWateredIds = nextWatered;

    // Detect Robo-Walis auto-clean completing a sweep/tidy chore -> sparkle trail!
    final nextOpenChores = <String, ({RoomId room, int gx, int gy, ChoreType type})>{};
    for (final c in state.chores) {
      if (!c.isCompleted) {
        nextOpenChores[c.id] = (room: c.room, gx: c.gridX, gy: c.gridY, type: c.type);
      }
    }
    final hasRobo = AppliancesCatalog.hasAutoClean(state.ownedApplianceIds);
    final roboJustFired = hasRobo &&
        _lastRoboBuffer > 0.5 &&
        state.roboWalisAutoCleanBuffer < _lastRoboBuffer;
    if (roboJustFired) {
      final (rx, ry) = IsometricRoomPainter.roboWalisGridSpot(_elapsedSeconds);
      for (final entry in _lastOpenChores.entries) {
        if (!nextOpenChores.containsKey(entry.key) &&
            entry.value.room == activeRoom &&
            (entry.value.type == ChoreType.sweepFloor ||
                entry.value.type == ChoreType.tidyToys)) {
          _sparkleTrails.add(
            SparkleTrail(
              fromGridX: rx,
              fromGridY: ry,
              toGridX: entry.value.gx + 0.5,
              toGridY: entry.value.gy + 0.5,
              spawnTime: _elapsedSeconds,
            ),
          );
        }
      }
    }
    _lastOpenChores = nextOpenChores;
    _lastRoboBuffer = state.roboWalisAutoCleanBuffer;
  }

  Map<String, ItemAnimTransform> _computeTransforms() {
    if (_itemAnims.isEmpty) return const {};
    final out = <String, ItemAnimTransform>{};
    final s = IsoMath.fitRoom(_lastSize).tileWidth / 54.0;
    for (final entry in _itemAnims.entries) {
      final anim = entry.value;
      final t = ((_elapsedSeconds - anim.spawnTime) / anim.lifetime).clamp(0.0, 1.0);
      final decay = 1.0 - t;
      switch (anim.kind) {
        case _ItemAnimKind.place:
          // Springy squash-and-stretch settle
          final w = math.cos(t * math.pi * 2.5) * 0.16 * decay * decay;
          out[entry.key] = ItemAnimTransform(
            scaleX: 1.0 + w,
            scaleY: 1.0 - w,
          );
        case _ItemAnimKind.rotate:
          final hop = math.sin(t * math.pi) * 9.5 * s;
          final landSquash = t > 0.72 ? math.sin(((t - 0.72) / 0.28) * math.pi) * 0.10 : 0.0;
          out[entry.key] = ItemAnimTransform(
            scaleX: 1.0 + landSquash,
            scaleY: 1.0 - landSquash,
            hopPx: hop,
          );
        case _ItemAnimKind.water:
          final bounce = math.sin(t * math.pi * 3.0) * 0.11 * decay;
          final tilt = math.sin(t * math.pi * 4.0) * 0.09 * decay;
          out[entry.key] = ItemAnimTransform(
            scaleX: 1.0 - bounce * 0.6,
            scaleY: 1.0 + bounce,
            tiltRad: tilt,
          );
      }
    }
    return out;
  }

  void _onFrame() {
    final v = _ticker.value;
    var delta = v - _lastTickVal;
    if (delta < 0) delta += 1.0;
    _lastTickVal = v;
    final dt = delta * 12.0;
    _elapsedSeconds += dt;

    _detectMicroAnims(widget.controller.state);
    _actors.update(dt, widget.controller, _elapsedSeconds);

    // Consume Paolo bag-drop heart bursts!
    final hearts = _actors.consumePendingHeartBursts();
    if (hearts.isNotEmpty) {
      final iso = IsoMath.fitRoom(_lastSize);
      final s = iso.tileWidth / 54.0;
      for (final (hx, hy) in hearts) {
        final pos = iso.gridToScreen(hx, hy, z: 36 * s);
        _emitBurst(pos, isHeart: true);
      }
    }

    if (_tapBursts.isNotEmpty) {
      _tapBursts.removeWhere((b) => !b.isAlive(_elapsedSeconds));
    }
    if (_dustPuffs.isNotEmpty) {
      _dustPuffs.removeWhere((p) => !p.isAlive(_elapsedSeconds));
    }
    if (_sparkleTrails.isNotEmpty) {
      _sparkleTrails.removeWhere((t) => !t.isAlive(_elapsedSeconds));
    }
    if (_itemAnims.isNotEmpty) {
      _itemAnims.removeWhere((_, a) => (_elapsedSeconds - a.spawnTime) >= a.lifetime);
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

  void _emitBurst(
    Offset pos, {
    bool isHeart = false,
    Color color = CozyPalette.goldStar,
  }) {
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

    // 1. Active chores (highest priority in normal play!)
    for (final chore in IsometricRoomPainter.choresInRoom(state)) {
      final choreCenter = iso.tileCenter(
        chore.gridX.toDouble(),
        chore.gridY.toDouble(),
        z: 14 * s,
      );
      if ((pos - choreCenter).distance <= 28.0 * s) {
        _emitBurst(choreCenter, color: CozyPalette.goldStar);
        widget.onTapChore?.call(chore);
        return;
      }
    }

    // 2. Toddler hit target (triggers joyful wave + heart burst!)
    if (state.toddler.currentRoom == state.activeRoom) {
      final tFoot = iso.gridToScreen(_actors.toddlerX, _actors.toddlerY);
      final tRect = Rect.fromCenter(
        center: Offset(tFoot.dx, tFoot.dy - 20 * s),
        width: 40 * s,
        height: 50 * s,
      );
      if (tRect.contains(pos)) {
        _actors.notifyToddlerTapped();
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

      if (_isPlantPlaced(hitPlaced, furn, iconKey) && widget.onTapPlant != null) {
        _emitBurst(pos, color: CozyPalette.skyBlue);
        widget.onTapPlant!.call(hitPlaced);
        return;
      }
      if (_isLampPlaced(furn, iconKey) && widget.onTapLamp != null) {
        _emitBurst(pos, color: CozyPalette.warmAmber);
        widget.onTapLamp!.call(hitPlaced);
        return;
      }
      if (iconKey == 'cozy_laptop' ||
          (iconKey == 'desk' && hitPlaced.itemId == 'cozy_desk')) {
        _emitBurst(pos, color: CozyPalette.peach);
        widget.onTapLaptop?.call();
        return;
      }
      if (iconKey == 'stove' && state.activeRoom == RoomId.kitchen) {
        _emitBurst(pos, color: CozyPalette.warmAmber);
        widget.onTapKitchenStove?.call();
        return;
      }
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

    // 9. Open floor tile tap (walks Mom smoothly via A* AND forwards callback!)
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

    final supportTiles = <(int, int), double>{};
    for (final p in roomItems) {
      final elev = FurniturePainter.surfaceElevationFor(p.itemId, s);
      if (elev <= 0) continue;
      final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
      final (rw, rh) = FurniturePainter.rotatedFootprint(
        furn?.width ?? 1,
        furn?.height ?? 1,
        p.rotationQuarterTurns,
      );
      for (var dx = 0; dx < rw; dx++) {
        for (var dy = 0; dy < rh; dy++) {
          supportTiles[(p.gridX + dx, p.gridY + dy)] = elev;
        }
      }
    }

    roomItems.sort((a, b) {
      final da = IsoMath.depthKey(
        a.gridX + 0.5,
        a.gridY + 0.5,
        bias: FurniturePainter.isSmallSurfaceItem(a.itemId) &&
                supportTiles.containsKey((a.gridX, a.gridY))
            ? 0.06
            : 0.0,
      );
      final db = IsoMath.depthKey(
        b.gridX + 0.5,
        b.gridY + 0.5,
        bias: FurniturePainter.isSmallSurfaceItem(b.itemId) &&
                supportTiles.containsKey((b.gridX, b.gridY))
            ? 0.06
            : 0.0,
      );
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
          (iconKey == 'floor_lamp' && !FurniturePainter.isSmallSurfaceItem(p.itemId));
      final elev = FurniturePainter.isSmallSurfaceItem(p.itemId)
          ? (supportTiles[(p.gridX, p.gridY)] ?? 0.0)
          : 0.0;

      final center = isWall
          ? iso.gridToScreen(
              p.gridX.clamp(0.4, 5.4).toDouble(),
              0.04,
              z: iso.wallHeight * 0.54,
            )
          : iso.footprintCenter(
              p.gridX.toDouble(),
              p.gridY.toDouble(),
              w,
              h,
              z: (isTall ? 26 : 14) * s + elev,
            );

      final isSmall = FurniturePainter.isSmallSurfaceItem(p.itemId);
      final hitW = (isSmall ? 0.68 : (w + h) * 0.48) * iso.tileWidth;
      final hitH = (isTall ? 58.0 : (isWall ? 34.0 : (isSmall ? 28.0 : 38.0))) * s;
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
        _lastSize = size;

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
                    zenMode: widget.zenMode,
                    weather: c.state.weather,
                    selectedFurnitureInstanceId:
                        widget.selectedFurnitureInstanceId,
                    tapBursts: _tapBursts,
                    dustPuffs: _dustPuffs,
                    sparkleTrails: _sparkleTrails,
                    itemTransforms: _computeTransforms(),
                    isLampLit: c.isLampLit,
                    wateredPlantIds: c.state.wateredPlantIdsToday.toSet(),
                    momGridOverride: (_actors.momX, _actors.momY),
                    momPose: _actors.momPose,
                    momFacingLeft: _actors.momFacingLeft,
                    momBubble: _actors.momBubble,
                    momSparkleEyes: _actors.momSparkleEyes,
                    toddlerGridOverride: (_actors.toddlerX, _actors.toddlerY),
                    toddlerPose: _actors.toddlerPose,
                    toddlerFacingLeft: _actors.toddlerFacingLeft,
                    toddlerBathing: _actors.toddlerBathing,
                    husbandGridOverride: (_actors.husbandX, _actors.husbandY),
                    husbandVisible: _actors.husbandVisible,
                    husbandPose: _actors.husbandPose,
                    husbandFacingLeft: _actors.husbandFacingLeft,
                    husbandBubble: _actors.husbandBubble,
                    husbandCarryingBag: _actors.husbandCarryingBag,
                    husbandWearingWorkOutfit: _actors.husbandWearingWorkOutfit,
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
