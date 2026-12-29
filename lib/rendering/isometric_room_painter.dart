import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/furniture_painter.dart';
import 'package:tahanan_cozy_mom/rendering/iso_math.dart';
import 'package:tahanan_cozy_mom/rendering/item_sprite_registry.dart';
import 'package:tahanan_cozy_mom/rendering/lighting_overlay.dart';
import 'package:tahanan_cozy_mom/rendering/particle_system.dart';

/// Complete layered pastel isometric diorama painter for Tahanan.
class IsometricRoomPainter extends CustomPainter {
  IsometricRoomPainter({
    required this.state,
    required this.hasLaptop,
    required this.hasAutoClean,
    required this.daylightFactor,
    required this.timeSeconds,
    this.previewFurniture,
    this.previewSurface,
    this.buildMode = false,
    this.selectedFurnitureInstanceId,
    this.tapBursts = const [],
    this.isLampLit,
    this.wateredPlantIds = const {},
    this.momGridOverride,
    this.momPose = CharacterPose.idle,
    this.momFacingLeft = false,
    this.momBubble,
    this.toddlerGridOverride,
    this.toddlerPose = ToddlerPose.playingBlocks,
    this.toddlerFacingLeft = false,
    this.husbandGridOverride,
    this.husbandVisible,
    this.husbandPose = CharacterPose.idle,
    this.husbandFacingLeft = false,
    this.husbandBubble,
    this.husbandCarryingBag = false,
    Listenable? repaint,
  }) : super(
          repaint: repaint == null
              ? ItemSpriteRegistry.instance
              : Listenable.merge([repaint, ItemSpriteRegistry.instance]),
        );

  final GameState state;
  final bool hasLaptop;
  final bool hasAutoClean;
  final double daylightFactor;
  final double timeSeconds;
  final FurnitureCatalogItem? previewFurniture;
  final SurfaceStyle? previewSurface;
  final bool buildMode;
  final String? selectedFurnitureInstanceId;
  final List<TapBurst> tapBursts;
  final bool Function(String instanceId)? isLampLit;
  final Set<String> wateredPlantIds;
  final (double, double)? momGridOverride;
  final CharacterPose momPose;
  final bool momFacingLeft;
  final String? momBubble;
  final (double, double)? toddlerGridOverride;
  final ToddlerPose toddlerPose;
  final bool toddlerFacingLeft;
  final (double, double)? husbandGridOverride;
  final bool? husbandVisible;
  final CharacterPose husbandPose;
  final bool husbandFacingLeft;
  final String? husbandBubble;
  final bool husbandCarryingBag;

  /// Screen hit rectangle covering the Living Room Front Door & "Tuloy Po" mat.
  static Rect frontDoorHitRect(IsoMath iso) {
    final s = iso.tileWidth / 54.0;
    final center = iso.gridToScreen(5.55, 4.62, z: 12 * s);
    return Rect.fromCenter(
      center: center,
      width: 62 * s,
      height: 52 * s,
    );
  }

  /// Resolves a nice non-overlapping preview spot inside [room] for [item].
  static (int, int) findPreviewSpot(GameState state, FurnitureCatalogItem item) {
    final roomItems = state.placedFurniture
        .where((p) => p.room == state.activeRoom)
        .toList();

    bool occupied(int gx, int gy, int w, int h) {
      if (gx < 0 || gy < 0 || gx + w > IsoMath.gridSize || gy + h > IsoMath.gridSize) {
        return true;
      }
      for (final p in roomItems) {
        final cat = p.isAppliance
            ? null
            : FurnitureCatalog.byId(p.itemId);
        final pw = cat == null
            ? 1
            : FurniturePainter.rotatedFootprint(cat.width, cat.height, p.rotationQuarterTurns).$1;
        final ph = cat == null
            ? 1
            : FurniturePainter.rotatedFootprint(cat.width, cat.height, p.rotationQuarterTurns).$2;
        final overlap = gx < p.gridX + pw &&
            gx + w > p.gridX &&
            gy < p.gridY + ph &&
            gy + h > p.gridY;
        if (overlap) return true;
      }
      return false;
    }

    // Prefer a visible center-front spot for delightful live previewing.
    final preferred = [
      (2, 2),
      (3, 2),
      (2, 3),
      (1, 3),
      (3, 3),
      (1, 4),
      (3, 1),
      (0, 2),
      (4, 2),
    ];
    for (final (px, py) in preferred) {
      if (!occupied(px, py, item.width, item.height)) return (px, py);
    }
    for (var y = 0; y <= IsoMath.gridSize - item.height; y++) {
      for (var x = 0; x <= IsoMath.gridSize - item.width; x++) {
        if (!occupied(x, y, item.width, item.height)) return (x, y);
      }
    }
    return (2, 2);
  }

  /// Cozy standing spot for Mom per room.
  static (double, double) momGridSpot(RoomId room) {
    switch (room) {
      case RoomId.living:
        return (1.6, 3.6);
      case RoomId.kitchen:
        return (1.5, 1.8);
      case RoomId.bedroom:
        return (2.5, 3.8);
      case RoomId.laundry:
        return (2.2, 2.8);
      case RoomId.nursery:
        return (2.0, 3.1);
      case RoomId.balcony:
        return (2.2, 2.6);
    }
  }

  /// Cozy standing spot for Husband (visible morning <= 8:30 AM & evening >= 6:30 PM).
  static (double, double) husbandGridSpot(RoomId room) {
    switch (room) {
      case RoomId.living:
        return (3.8, 3.2);
      case RoomId.kitchen:
        return (3.6, 2.2);
      case RoomId.bedroom:
        return (3.6, 3.2);
      case RoomId.laundry:
        return (3.6, 3.2);
      case RoomId.nursery:
        return (3.5, 3.0);
      case RoomId.balcony:
        return (3.5, 2.6);
    }
  }

  /// Smooth patrolling figure-8 path for Robo-Walis on open floor tiles.
  static (double, double) roboWalisGridSpot(double timeSeconds) {
    final t = timeSeconds * 0.48;
    return (
      2.6 + math.sin(t) * 1.45,
      3.5 + math.sin(t * 2.0) * 0.85,
    );
  }

  /// Active chores located inside the currently displayed room.
  static List<ActiveChore> choresInRoom(GameState state) {
    return state.chores
        .where((c) => !c.isCompleted && c.room == state.activeRoom)
        .toList();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final iso = IsoMath.fitRoom(size);
    final s = iso.tileWidth / 54.0;
    final room = state.activeRoom;
    final nightWarmth = state.settings.nightWarmth;

    // 1. Soft atmospheric backdrop behind the floating diorama
    final (bgTop, bgBot) = LightingOverlay.backdropColors(state.minuteOfDay, nightWarmth);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bgTop, bgBot],
        ).createShader(Offset.zero & size),
    );

    // 2. Soft floating diorama shadow beneath cutaway slab
    final slabShadow = iso.tileDiamond(-0.08, -0.04, width: 6.16, height: 6.16, z: -iso.floorThickness - 8 * s);
    canvas.drawPath(
      slabShadow,
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // Resolve active wallpaper & flooring (Live Preview overrides in-memory!)
    final activeWallId = state.roomWallpapers[room] ?? 'wall_warm_cream';
    final activeFloorId = state.roomFloorings[room] ?? 'floor_honey_wood';
    final wallStyle = (previewSurface != null && previewSurface!.kind == SurfaceKind.wallpaper)
        ? previewSurface!
        : (FurnitureCatalog.surfaceById(activeWallId) ?? FurnitureCatalog.wallpapers.first);
    final floorStyle = (previewSurface != null && previewSurface!.kind == SurfaceKind.flooring)
        ? previewSurface!
        : (FurnitureCatalog.surfaceById(activeFloorId) ?? FurnitureCatalog.floorings.first);

    // 3. Patterned walls + baseboards + ceiling cap beam
    _paintWalls(canvas, iso, wallStyle, room, s);

    // 4. Capiz shell window on left wall (or balcony breezy arch!)
    final lampAnchors = <LampAnchor>[];
    if (room == RoomId.balcony) {
      _paintBalconySkyView(canvas, iso, s);
    } else {
      _paintCapizWindow(canvas, iso, s);
    }

    // 5. Room-specific cozy built-in wall accents
    _paintRoomWallAccents(canvas, iso, room, s, lampAnchors);

    // 6. Cutaway floor slab thickness edges + patterned 6x6 isometric floor
    _paintFloorSlab(canvas, iso, floorStyle, s);

    // 7. Daytime golden sunlight beam pouring diagonally across the wooden floor
    final isMorningSun = state.minuteOfDay >= 360 && state.minuteOfDay < 630;
    if (daylightFactor > 0.22 || isMorningSun) {
      final beamStrength = isMorningSun
          ? 0.34
          : (daylightFactor * 0.24).clamp(0.0, 0.26);
      final rayStart = iso.gridToScreen(0, 2.5);
      final rayEnd = iso.gridToScreen(4.1, 3.8);
      final rayPath = Path()
        ..moveTo(iso.gridToScreen(0, 1.35).dx, iso.gridToScreen(0, 1.35).dy)
        ..lineTo(iso.gridToScreen(0, 3.85).dx, iso.gridToScreen(0, 3.85).dy)
        ..lineTo(iso.gridToScreen(4.2, 5.2).dx, iso.gridToScreen(4.2, 5.2).dy)
        ..lineTo(iso.gridToScreen(4.0, 2.1).dx, iso.gridToScreen(4.0, 2.1).dy)
        ..close();
      canvas.drawPath(
        rayPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFFFF3B8).withValues(alpha: beamStrength),
              const Color(0xFFFFE599).withValues(alpha: beamStrength * 0.45),
              const Color(0xFFFFE599).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromPoints(rayStart, rayEnd)),
      );
    }

    // 7b. '90s Filipino Front Door threshold + "Tuloy Po" welcome mat in Living Room
    if (room == RoomId.living) {
      _paintFrontDoor(canvas, iso, s);
    }

    // 8. Build Mode placement grid dots & gentle dashed borders
    if (buildMode) {
      _paintBuildGridDots(canvas, iso, s);
    }

    // 9. Gather depth-sorted renderables inside the active room
    final roomItems = state.placedFurniture
        .where((p) => p.room == room)
        .toList();

    final flatFloorItems = <PlacedFurniture>[];
    final wallItems = <PlacedFurniture>[];
    final uprightItems = <PlacedFurniture>[];
    bool roomHasPlacedLaptop = false;
    bool roomHasPlacedRoboWalis = false;

    for (final p in roomItems) {
      final isApp = p.isAppliance;
      final furn = isApp ? null : FurnitureCatalog.byId(p.itemId);
      final app = isApp ? AppliancesCatalog.byId(p.itemId) : null;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? 'decor';
      if (iconKey == 'cozy_laptop') roomHasPlacedLaptop = true;
      if (iconKey == 'robo_walis') roomHasPlacedRoboWalis = true;

      if (iconKey == 'rug' || iconKey == 'play_mat') {
        flatFloorItems.add(p);
      } else if (furn?.canPlaceOnWall == true || iconKey == 'fairy_lights' || iconKey == 'wall_frame') {
        wallItems.add(p);
      } else {
        uprightItems.add(p);
      }
    }

    bool resolveLampLit(String instanceId) {
      if (isLampLit != null) return isLampLit!(instanceId);
      return state.lampOverrides[instanceId] ?? (daylightFactor < 0.55);
    }

    bool resolvePlantWatered(String instanceId) {
      return wateredPlantIds.contains(instanceId) ||
          state.wateredPlantIdsToday.contains(instanceId);
    }

    // 9a. Flat rugs / play mats under everything else
    for (final p in flatFloorItems) {
      final furn = FurnitureCatalog.byId(p.itemId);
      FurniturePainter.paintItem(
        canvas,
        iso,
        iconKey: furn?.iconKey ?? 'rug',
        itemId: p.itemId,
        gx: p.gridX.toDouble(),
        gy: p.gridY.toDouble(),
        width: furn?.width ?? 1,
        height: furn?.height ?? 1,
        primary: CozyPalette.colorFromHex(furn?.primaryColorHex ?? '#E8D5BC'),
        accent: CozyPalette.colorFromHex(furn?.accentColorHex ?? '#C8A57E'),
        timeSeconds: timeSeconds,
        rotationQuarterTurns: p.rotationQuarterTurns,
        isSelected: buildMode && p.instanceId == selectedFurnitureInstanceId,
      );
    }

    // 9b. Wall-mounted frames & fairy lights
    for (final p in wallItems) {
      final furn = FurnitureCatalog.byId(p.itemId);
      final lit = resolveLampLit(p.instanceId);
      final anchor = FurniturePainter.paintItem(
        canvas,
        iso,
        iconKey: furn?.iconKey ?? 'wall_frame',
        itemId: p.itemId,
        gx: p.gridX.toDouble(),
        gy: p.gridY.toDouble(),
        width: furn?.width ?? 1,
        height: furn?.height ?? 1,
        primary: CozyPalette.colorFromHex(furn?.primaryColorHex ?? '#FAF3E7'),
        accent: CozyPalette.colorFromHex(furn?.accentColorHex ?? '#92B79E'),
        timeSeconds: timeSeconds,
        rotationQuarterTurns: p.rotationQuarterTurns,
        emitsWarmLight: furn?.emitsWarmLight ?? false,
        isLit: lit,
        isSelected: buildMode && p.instanceId == selectedFurnitureInstanceId,
      );
      if (anchor != null && lit) lampAnchors.add(anchor);
    }

    // 9c. Build unified depth-sorted draw queue (furniture + characters + chores + robo-walis)
    final drawQueue = <({double depth, VoidCallback draw})>[];

    for (final p in uprightItems) {
      final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
      final app = p.isAppliance ? AppliancesCatalog.byId(p.itemId) : null;
      final w = furn?.width ?? 1;
      final h = furn?.height ?? 1;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? 'decor';
      final (rw, rh) = FurniturePainter.rotatedFootprint(w, h, p.rotationQuarterTurns);
      final depth = IsoMath.depthKey(
        p.gridX + rw * 0.5,
        p.gridY + rh * 0.5,
      );
      final primaryHex = furn?.primaryColorHex ?? app?.primaryColorHex ?? '#E9D5C0';
      final accentHex = furn?.accentColorHex ?? app?.accentColorHex ?? '#C69C6D';
      final isDeskWithLaptop = iconKey == 'desk' &&
          p.itemId == 'cozy_desk' &&
          hasLaptop &&
          !roomHasPlacedLaptop;
      final isLamp = furn?.emitsWarmLight == true ||
          iconKey == 'floor_lamp' ||
          iconKey == 'table_lamp';
      final lit = isLamp ? resolveLampLit(p.instanceId) : true;
      final watered = resolvePlantWatered(p.instanceId);

      drawQueue.add((
        depth: depth,
        draw: () {
          final anchor = FurniturePainter.paintItem(
            canvas,
            iso,
            iconKey: iconKey,
            itemId: p.itemId,
            gx: p.gridX.toDouble(),
            gy: p.gridY.toDouble(),
            width: w,
            height: h,
            primary: CozyPalette.colorFromHex(primaryHex),
            accent: CozyPalette.colorFromHex(accentHex),
            timeSeconds: timeSeconds,
            rotationQuarterTurns: p.rotationQuarterTurns,
            emitsWarmLight: furn?.emitsWarmLight ?? false,
            hasLaptopOverlay: isDeskWithLaptop,
            isSelected: buildMode && p.instanceId == selectedFurnitureInstanceId,
            isLit: lit,
            isWatered: watered,
          );
          if (anchor != null && (!isLamp || lit)) {
            lampAnchors.add(anchor);
          }
        },
      ));
    }

    // Automatic patrolling Robo-Walis when owned!
    if (hasAutoClean && !roomHasPlacedRoboWalis && (room == RoomId.living || room == RoomId.kitchen)) {
      final (rx, ry) = roboWalisGridSpot(timeSeconds);
      drawQueue.add((
        depth: IsoMath.depthKey(rx, ry, bias: -0.05),
        draw: () {
          FurniturePainter.drawRoboWalisAt(
            canvas,
            iso.gridToScreen(rx, ry),
            iso.tileWidth,
            timeSeconds,
          );
        },
      ));
    }

    // Active chores inside this room
    for (final chore in choresInRoom(state)) {
      drawQueue.add((
        depth: IsoMath.depthKey(chore.gridX + 0.5, chore.gridY + 0.5, bias: 0.08),
        draw: () => _paintChoreToken(canvas, iso, chore, s),
      ));
    }

    // Mom character (smoothly animated by RoomActorController when provided)
    final (mx, my) = momGridOverride ?? momGridSpot(room);
    drawQueue.add((
      depth: IsoMath.depthKey(mx, my, bias: 0.15),
      draw: () {
        CharacterPainter.paintMom(
          canvas,
          iso.gridToScreen(mx, my),
          iso.tileWidth,
          timeSeconds,
          outfitColorHex: state.momStats.outfitColorHex,
          holdingMug: momPose == CharacterPose.idle &&
              (room == RoomId.balcony || state.minuteOfDay < 540),
          pose: momPose,
          facingLeft: momFacingLeft,
          speechBubble: buildMode ? null : momBubble,
        );
      },
    ));

    // Toddler character
    if (state.toddler.currentRoom == room) {
      final (tx, ty) = toddlerGridOverride ??
          (state.toddler.gridX + 0.5, state.toddler.gridY + 0.5);
      drawQueue.add((
        depth: IsoMath.depthKey(tx, ty, bias: 0.18),
        draw: () {
          CharacterPainter.paintToddler(
            canvas,
            iso.gridToScreen(tx, ty),
            iso.tileWidth,
            timeSeconds,
            isNapping: state.toddler.isNapping,
            moodBubble: state.toddler.moodBubble,
            showBubble: !buildMode,
            pose: state.toddler.isNapping ? ToddlerPose.napping : toddlerPose,
            facingLeft: toddlerFacingLeft,
          );
        },
      ));
    }

    // Husband character (8:00 AM–5:00 PM commute via RoomActorController or schedule helper)
    final showHusband =
        husbandVisible ?? CharacterPainter.isHusbandHome(state.minuteOfDay);
    if (showHusband) {
      final (hx, hy) = husbandGridOverride ?? husbandGridSpot(room);
      drawQueue.add((
        depth: IsoMath.depthKey(hx, hy, bias: 0.16),
        draw: () {
          CharacterPainter.paintHusband(
            canvas,
            iso.gridToScreen(hx, hy),
            iso.tileWidth,
            timeSeconds,
            minuteOfDay: state.minuteOfDay,
            pose: husbandPose,
            facingLeft: husbandFacingLeft,
            speechBubble: buildMode ? null : husbandBubble,
            carryingBag: husbandCarryingBag,
          );
        },
      ));
    }

    // Sort back-to-front and render!
    drawQueue.sort((a, b) => a.depth.compareTo(b.depth));
    for (final entry in drawQueue) {
      entry.draw();
    }

    // 10. Shimmering Live Preview Ghost for Decor Shop!
    if (previewFurniture != null) {
      final pf = previewFurniture!;
      final (px, py) = findPreviewSpot(state, pf);
      FurniturePainter.paintItem(
        canvas,
        iso,
        iconKey: pf.iconKey,
        itemId: pf.id,
        gx: px.toDouble(),
        gy: py.toDouble(),
        width: pf.width,
        height: pf.height,
        primary: CozyPalette.colorFromHex(pf.primaryColorHex),
        accent: CozyPalette.colorFromHex(pf.accentColorHex),
        timeSeconds: timeSeconds,
        isGhost: true,
      );
      _paintPreviewBadge(
        canvas,
        iso.footprintCenter(px.toDouble(), py.toDouble(), pf.width, pf.height, z: 54 * s),
        'Live Preview',
        s,
      );
    } else if (previewSurface != null) {
      _paintPreviewBadge(
        canvas,
        Offset(size.width * 0.5, math.max(24.0, iso.origin.dy - iso.wallHeight * 0.92)),
        'Preview: ${previewSurface!.name}',
        s,
      );
    }

    // 11. Warm golden sunset / evening amber lamp lighting overlay
    LightingOverlay.paintRoomLighting(
      canvas,
      size,
      minuteOfDay: state.minuteOfDay,
      daylightFactor: daylightFactor,
      nightWarmth: nightWarmth,
      timeSeconds: timeSeconds,
      lampAnchors: lampAnchors,
    );

    // 12. Floating dust motes (sunlit or glowing firefly amber at dusk)
    ParticleSystem.paintAmbientMotes(
      canvas,
      Offset.zero & size,
      timeSeconds,
      daylightFactor > 0.35 ? 0.55 : 0.72 * nightWarmth,
    );

    // 13. Transient tap burst particles
    if (tapBursts.isNotEmpty) {
      ParticleSystem.paintTapBursts(canvas, tapBursts, timeSeconds);
    }
  }

  void _paintWalls(
    Canvas canvas,
    IsoMath iso,
    SurfaceStyle style,
    RoomId room,
    double s,
  ) {
    final primary = CozyPalette.colorFromHex(style.primaryColorHex);
    final secondary = CozyPalette.colorFromHex(style.secondaryColorHex);
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.2 * s, alpha: 0.42);

    final topBack = iso.gridToScreen(0, 0);
    final leftCorner = iso.gridToScreen(0, IsoMath.gridSize.toDouble());
    final rightCorner = iso.gridToScreen(IsoMath.gridSize.toDouble(), 0);
    final h = iso.wallHeight;

    final leftWall = Path()
      ..moveTo(topBack.dx, topBack.dy - h)
      ..lineTo(leftCorner.dx, leftCorner.dy - h)
      ..lineTo(leftCorner.dx, leftCorner.dy)
      ..lineTo(topBack.dx, topBack.dy)
      ..close();

    final rightWall = Path()
      ..moveTo(topBack.dx, topBack.dy - h)
      ..lineTo(rightCorner.dx, rightCorner.dy - h)
      ..lineTo(rightCorner.dx, rightCorner.dy)
      ..lineTo(topBack.dx, topBack.dy)
      ..close();

    final leftFill = room == RoomId.balcony ? CozyPalette.creamWarm : primary;
    final rightFill = room == RoomId.balcony
        ? CozyPalette.darken(CozyPalette.creamWarm, 0.04)
        : CozyPalette.darken(primary, 0.04);

    canvas.drawPath(leftWall, Paint()..color = leftFill);
    canvas.drawPath(rightWall, Paint()..color = rightFill);

    // Pattern overlays clipped to walls
    canvas.save();
    canvas.clipPath(leftWall);
    _paintWallPattern(canvas, iso, style.patternKey, secondary, isLeft: true, s: s);
    canvas.restore();

    canvas.save();
    canvas.clipPath(rightWall);
    _paintWallPattern(canvas, iso, style.patternKey, CozyPalette.darken(secondary, 0.03), isLeft: false, s: s);
    canvas.restore();

    // Baseboards
    final bbH = 14 * s;
    final leftBaseboard = Path()
      ..moveTo(topBack.dx, topBack.dy - bbH)
      ..lineTo(leftCorner.dx, leftCorner.dy - bbH)
      ..lineTo(leftCorner.dx, leftCorner.dy)
      ..lineTo(topBack.dx, topBack.dy)
      ..close();
    final rightBaseboard = Path()
      ..moveTo(topBack.dx, topBack.dy - bbH)
      ..lineTo(rightCorner.dx, rightCorner.dy - bbH)
      ..lineTo(rightCorner.dx, rightCorner.dy)
      ..lineTo(topBack.dx, topBack.dy)
      ..close();
    canvas.drawPath(leftBaseboard, Paint()..color = CozyPalette.wallTrim);
    canvas.drawPath(rightBaseboard, Paint()..color = CozyPalette.darken(CozyPalette.wallTrim, 0.06));

    // Soft top wooden crown trim
    canvas.drawLine(
      Offset(topBack.dx, topBack.dy - h),
      Offset(leftCorner.dx, leftCorner.dy - h),
      Paint()
        ..color = CozyPalette.honeyWood
        ..strokeWidth = 4.2 * s
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(topBack.dx, topBack.dy - h),
      Offset(rightCorner.dx, rightCorner.dy - h),
      Paint()
        ..color = CozyPalette.darken(CozyPalette.honeyWood, 0.08)
        ..strokeWidth = 4.2 * s
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawPath(leftWall, outline);
    canvas.drawPath(rightWall, outline);
  }

  void _paintWallPattern(
    Canvas canvas,
    IsoMath iso,
    String patternKey,
    Color color, {
    required bool isLeft,
    required double s,
  }) {
    final p = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 1.6 * s;

    switch (patternKey) {
      case 'stripes':
        for (var i = 0; i < 12; i++) {
          final t = (i + 0.5) * 0.5;
          final base = isLeft ? iso.gridToScreen(0, t) : iso.gridToScreen(t, 0);
          canvas.drawLine(base, Offset(base.dx, base.dy - iso.wallHeight), p..strokeWidth = 7 * s);
        }
      case 'woven':
        for (var z = 12 * s; z < iso.wallHeight; z += 14 * s) {
          final a = iso.gridToScreen(0, 0, z: z);
          final b = isLeft ? iso.gridToScreen(0, 6, z: z) : iso.gridToScreen(6, 0, z: z);
          canvas.drawLine(a, b, p..strokeWidth = 1.2 * s);
        }
      case 'floral':
        final dot = Paint()..color = color.withValues(alpha: 0.85);
        for (var gx = 0.6; gx < 5.6; gx += 1.1) {
          for (var z = 24 * s; z < iso.wallHeight - 16 * s; z += 26 * s) {
            final c = isLeft ? iso.gridToScreen(0, gx, z: z) : iso.gridToScreen(gx, 0, z: z);
            canvas.drawCircle(c, 3.0 * s, dot);
            canvas.drawCircle(Offset(c.dx + 4 * s, c.dy + 2 * s), 1.6 * s, Paint()..color = CozyPalette.sageLight);
          }
        }
      case 'checker':
        final block = Paint()..color = color.withValues(alpha: 0.55);
        for (var i = 0; i < 6; i++) {
          for (var r = 0; r < 5; r++) {
            if ((i + r).isOdd) continue;
            final z0 = r * (iso.wallHeight / 5);
            final z1 = z0 + (iso.wallHeight / 5);
            final a = isLeft ? iso.gridToScreen(0, i.toDouble(), z: z0) : iso.gridToScreen(i.toDouble(), 0, z: z0);
            final b = isLeft ? iso.gridToScreen(0, i + 1.0, z: z0) : iso.gridToScreen(i + 1.0, 0, z: z0);
            final c = isLeft ? iso.gridToScreen(0, i + 1.0, z: z1) : iso.gridToScreen(i + 1.0, 0, z: z1);
            final d = isLeft ? iso.gridToScreen(0, i.toDouble(), z: z1) : iso.gridToScreen(i.toDouble(), 0, z: z1);
            canvas.drawPath(
              Path()
                ..moveTo(a.dx, a.dy)
                ..lineTo(b.dx, b.dy)
                ..lineTo(c.dx, c.dy)
                ..lineTo(d.dx, d.dy)
                ..close(),
              block,
            );
          }
        }
      default:
        break;
    }
  }

  void _paintCapizWindow(Canvas canvas, IsoMath iso, double s) {
    // Positioned beautifully along the left wall between gy=1.35..3.85
    final zBot = iso.wallHeight * 0.28;
    final zTop = iso.wallHeight * 0.78;
    final tl = iso.gridToScreen(0, 1.35, z: zTop);
    final tr = iso.gridToScreen(0, 3.85, z: zTop);
    final br = iso.gridToScreen(0, 3.85, z: zBot);
    final bl = iso.gridToScreen(0, 1.35, z: zBot);
    final winPath = Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();

    final (skyTop, skyBot) = LightingOverlay.windowSkyColors(state.minuteOfDay);
    canvas.save();
    canvas.clipPath(winPath);
    final bounds = winPath.getBounds();
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [skyTop, skyBot],
        ).createShader(bounds),
    );

    final isMorningSun = state.minuteOfDay >= 360 && state.minuteOfDay < 630;
    if (isMorningSun) {
      // Bright glowing golden morning sun with gentle rotating sunrays outside Capiz panes
      final sunProgress = ((state.minuteOfDay - 360) / 270.0).clamp(0.0, 1.0);
      final sunCenter = Offset(
        bounds.left + bounds.width * (0.28 + sunProgress * 0.42),
        bounds.top + bounds.height * (0.58 - math.sin(sunProgress * math.pi) * 0.24),
      );
      // Warm radial solar halo across the sky panes
      canvas.drawCircle(
        sunCenter,
        34 * s,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF7C2).withValues(alpha: 0.92),
              const Color(0xFFFFD86B).withValues(alpha: 0.45),
              const Color(0xFFFFD86B).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: sunCenter, radius: 34 * s)),
      );
      // Gentle rotating sunrays
      final rayPaint = Paint()
        ..color = const Color(0xFFFFEC99).withValues(alpha: 0.85)
        ..strokeWidth = 2.0 * s
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final angle = i * (math.pi / 4.0) + timeSeconds * 0.22;
        final innerR = 11.5 * s;
        final outerR = (17.5 + (i.isEven ? 3.5 : 0.0) + math.sin(timeSeconds * 2.5 + i) * 1.4) * s;
        canvas.drawLine(
          Offset(sunCenter.dx + math.cos(angle) * innerR, sunCenter.dy + math.sin(angle) * innerR),
          Offset(sunCenter.dx + math.cos(angle) * outerR, sunCenter.dy + math.sin(angle) * outerR),
          rayPaint,
        );
      }
      // Bright sun disc
      canvas.drawCircle(sunCenter, 9.5 * s, Paint()..color = const Color(0xFFFFF6BF));
      canvas.drawCircle(sunCenter, 7.2 * s, Paint()..color = const Color(0xFFFFFCE6));
    }

    if (daylightFactor > 0.25) {
      // Soft drifting morning cloud
      final cloudX = bounds.left + ((timeSeconds * 3.5) % (bounds.width + 24 * s)) - 10 * s;
      final cloudY = bounds.top + bounds.height * 0.36;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cloudX, cloudY), width: 22 * s, height: 10 * s),
        Paint()..color = Colors.white.withValues(alpha: 0.72),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cloudX + 8 * s, cloudY + 2 * s), width: 16 * s, height: 8 * s),
        Paint()..color = Colors.white.withValues(alpha: 0.65),
      );
    } else {
      // Gentle crescent moon & twinkling stars!
      final moonCenter = Offset(bounds.center.dx - 8 * s, bounds.top + bounds.height * 0.34);
      canvas.drawCircle(moonCenter, 6.5 * s, Paint()..color = const Color(0xFFFFF1C2));
      canvas.drawCircle(Offset(moonCenter.dx + 2.8 * s, moonCenter.dy - 1.2 * s), 5.6 * s, Paint()..color = skyTop);
      for (var i = 0; i < 4; i++) {
        final twinkle = 0.5 + math.sin(timeSeconds * 2.5 + i * 1.9) * 0.4;
        canvas.drawCircle(
          Offset(bounds.left + 12 * s + i * 12 * s, bounds.top + 14 * s + (i % 2) * 14 * s),
          1.4 * s,
          Paint()..color = Colors.white.withValues(alpha: twinkle),
        );
      }
    }

    // Subtle Filipino capiz lattice bars
    final gridPaint = Paint()
      ..color = CozyPalette.windowFrame.withValues(alpha: 0.48)
      ..strokeWidth = 1.0 * s;
    for (var i = 1; i <= 3; i++) {
      final f = i / 4.0;
      canvas.drawLine(
        Offset.lerp(tl, tr, f)!,
        Offset.lerp(bl, br, f)!,
        gridPaint,
      );
    }
    canvas.drawLine(Offset.lerp(tl, bl, 0.5)!, Offset.lerp(tr, br, 0.5)!, gridPaint);
    canvas.restore();

    // Wooden window frame
    canvas.drawPath(
      winPath,
      Paint()
        ..color = CozyPalette.windowFrame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * s
        ..strokeJoin = StrokeJoin.round,
    );

    // Sheer swaying cream curtains hugging both edges
    final breeze = math.sin(timeSeconds * 1.7) * 2.5 * s;
    final cLeft = Path()
      ..moveTo(tl.dx + 1 * s, tl.dy)
      ..lineTo(Offset.lerp(tl, tr, 0.20)!.dx, Offset.lerp(tl, tr, 0.20)!.dy)
      ..quadraticBezierTo(bl.dx + 10 * s + breeze, (tl.dy + bl.dy) * 0.5, bl.dx + 5 * s + breeze, bl.dy + 4 * s)
      ..lineTo(bl.dx - 1 * s, bl.dy + 3 * s)
      ..close();
    final cRight = Path()
      ..moveTo(tr.dx - 1 * s, tr.dy)
      ..lineTo(Offset.lerp(tl, tr, 0.80)!.dx, Offset.lerp(tl, tr, 0.80)!.dy)
      ..quadraticBezierTo(br.dx - 10 * s + breeze, (tr.dy + br.dy) * 0.5, br.dx - 5 * s + breeze, br.dy + 4 * s)
      ..lineTo(br.dx + 1 * s, br.dy + 3 * s)
      ..close();
    final curtainPaint = Paint()..color = CozyPalette.cream.withValues(alpha: 0.72);
    canvas.drawPath(cLeft, curtainPaint);
    canvas.drawPath(cRight, curtainPaint);
  }

  /// Paints a charming cutaway '90s Filipino louvered Front Door & "Tuloy Po"
  /// welcome mat right at the front-right living room entrance `(5.1, 4.7)`.
  void _paintFrontDoor(Canvas canvas, IsoMath iso, double s) {
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.1 * s, alpha: 0.58);

    // Woven terracotta/abaca welcome mat aligned cleanly inside threshold
    final mat = iso.tileDiamond(4.56, 4.16, width: 1.02, height: 0.98, z: 0.9);
    canvas.drawPath(mat, Paint()..color = const Color(0xFFCB8663));
    canvas.drawPath(mat, outline);
    final innerMat = iso.tileDiamond(4.66, 4.25, width: 0.82, height: 0.80, z: 1.0);
    canvas.drawPath(
      innerMat,
      Paint()
        ..color = CozyPalette.creamWarm.withValues(alpha: 0.86)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * s,
    );

    // Crisp "Tuloy Po" text angled gently with the mat, completely clear of jamb posts
    final matCenter = iso.gridToScreen(5.06, 4.64, z: 1.2);
    canvas.save();
    canvas.translate(matCenter.dx, matCenter.dy);
    canvas.rotate(-0.46);
    final tp = TextPainter(
      text: TextSpan(
        text: 'Tuloy Po',
        style: TextStyle(
          fontSize: (6.3 * s).clamp(5.8, 8.5),
          fontWeight: FontWeight.w800,
          color: CozyPalette.cream,
          letterSpacing: 0.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
    canvas.restore();

    // Cute pair of home tsinelas neatly tucked beside the doorway
    final slCenter = iso.gridToScreen(4.42, 4.98, z: 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: slCenter, width: 7.2 * s, height: 3.6 * s),
      Paint()..color = CozyPalette.sage,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(slCenter.dx + 4.8 * s, slCenter.dy + 2.6 * s), width: 7.2 * s, height: 3.6 * s),
      Paint()..color = CozyPalette.skyBlue,
    );

    // Low cutaway wooden exterior doorstep right along gx = 6.0
    final stepTop = iso.tileDiamond(5.96, 4.08, width: 0.34, height: 1.18, z: -1.0);
    canvas.drawPath(stepTop, Paint()..color = const Color(0xFFD6B592));
    canvas.drawPath(stepTop, outline);

    // Miniature louvered hardwood door panel resting open at threshold edge
    final jambBot = iso.gridToScreen(6.0, 4.08, z: 0);
    final jambTop = iso.gridToScreen(6.0, 4.08, z: 36 * s);
    final openEdgeBot = iso.gridToScreen(6.28, 3.82, z: 0);
    final openEdgeTop = iso.gridToScreen(6.28, 3.82, z: 36 * s);
    final doorPanel = Path()
      ..moveTo(jambBot.dx, jambBot.dy)
      ..lineTo(openEdgeBot.dx, openEdgeBot.dy)
      ..lineTo(openEdgeTop.dx, openEdgeTop.dy)
      ..lineTo(jambTop.dx, jambTop.dy)
      ..close();
    canvas.drawPath(doorPanel, Paint()..color = const Color(0xFFB3794E));
    canvas.drawPath(doorPanel, outline);
    // Louver slats on classic '90s Filipino door
    final slatP = CozyPalette.outlinePaint(strokeWidth: 0.85 * s, alpha: 0.55);
    for (var i = 1; i <= 5; i++) {
      final z = (5.0 + i * 5.0) * s;
      canvas.drawLine(
        iso.gridToScreen(6.03, 4.05, z: z),
        iso.gridToScreen(6.25, 3.85, z: z),
        slatP,
      );
    }
    // Brass doorknob
    canvas.drawCircle(
      iso.gridToScreen(6.22, 3.88, z: 16 * s),
      2.1 * s,
      Paint()..color = CozyPalette.goldStar,
    );
    // Front door jamb pillars (low front post stays clear of welcome mat)
    final frontJambBot = iso.gridToScreen(6.0, 5.26, z: 0);
    final frontJambTop = iso.gridToScreen(6.0, 5.26, z: 13 * s);
    final trimPaint = Paint()
      ..color = CozyPalette.windowFrame
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(jambBot, jambTop, trimPaint);
    canvas.drawLine(frontJambBot, frontJambTop, trimPaint);
    // Tiny warm porch lantern orb perched on back door jamb
    final porchBulb = Offset(jambTop.dx, jambTop.dy - 2 * s);
    canvas.drawCircle(
      porchBulb,
      3.5 * s,
      Paint()..color = daylightFactor < 0.55 ? CozyPalette.warmAmber : CozyPalette.cream,
    );
  }

  void _paintBalconySkyView(Canvas canvas, IsoMath iso, double s) {
    final zBot = iso.wallHeight * 0.18;
    final zTop = iso.wallHeight * 0.90;
    final (skyTop, skyBot) = LightingOverlay.windowSkyColors(state.minuteOfDay);

    for (final isLeft in [true, false]) {
      final a = isLeft ? iso.gridToScreen(0, 0.5, z: zTop) : iso.gridToScreen(0.5, 0, z: zTop);
      final b = isLeft ? iso.gridToScreen(0, 5.5, z: zTop) : iso.gridToScreen(5.5, 0, z: zTop);
      final c = isLeft ? iso.gridToScreen(0, 5.5, z: zBot) : iso.gridToScreen(5.5, 0, z: zBot);
      final d = isLeft ? iso.gridToScreen(0, 0.5, z: zBot) : iso.gridToScreen(0.5, 0, z: zBot);
      final opening = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..lineTo(d.dx, d.dy)
        ..close();
      final bounds = opening.getBounds();
      canvas.save();
      canvas.clipPath(opening);
      canvas.drawRect(
        bounds,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [skyTop, skyBot],
          ).createShader(bounds),
      );
      canvas.restore();
      canvas.drawPath(
        opening,
        Paint()
          ..color = CozyPalette.windowFrame
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * s,
      );
    }
  }

  void _paintRoomWallAccents(
    Canvas canvas,
    IsoMath iso,
    RoomId room,
    double s,
    List<LampAnchor> lampAnchors,
  ) {
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.0 * s, alpha: 0.45);
    if (room == RoomId.nursery) {
      // Adorable pastel pennant bunting along right wall
      final colors = [CozyPalette.peach, CozyPalette.sageLight, CozyPalette.blush, CozyPalette.butterYellow];
      for (var i = 0; i < 6; i++) {
        final p1 = iso.gridToScreen(0.5 + i * 0.8, 0.02, z: iso.wallHeight * 0.72);
        final p2 = iso.gridToScreen(0.5 + (i + 1) * 0.8, 0.02, z: iso.wallHeight * 0.70);
        final tip = Offset((p1.dx + p2.dx) * 0.5, (p1.dy + p2.dy) * 0.5 + 11 * s);
        final flag = Path()
          ..moveTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..lineTo(tip.dx, tip.dy)
          ..close();
        canvas.drawPath(flag, Paint()..color = colors[i % colors.length]);
        canvas.drawPath(flag, outline);
      }
    } else if (room == RoomId.living) {
      // Subtle floating shelf on right wall with tiny plant & warm frame
      final a = iso.gridToScreen(1.8, 0.02, z: iso.wallHeight * 0.52);
      final b = iso.gridToScreen(4.1, 0.02, z: iso.wallHeight * 0.52);
      canvas.drawLine(a, b, Paint()..color = CozyPalette.honeyWood..strokeWidth = 4.2 * s..strokeCap = StrokeCap.round);
      final jar = iso.gridToScreen(2.2, 0.02, z: iso.wallHeight * 0.58);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: jar, width: 8 * s, height: 10 * s), Radius.circular(2 * s)),
        Paint()..color = CozyPalette.sageLight,
      );
    } else if (room == RoomId.kitchen) {
      // Hanging wooden utensil rack on right wall
      final a = iso.gridToScreen(1.3, 0.02, z: iso.wallHeight * 0.56);
      final b = iso.gridToScreen(3.4, 0.02, z: iso.wallHeight * 0.56);
      canvas.drawLine(a, b, Paint()..color = CozyPalette.windowFrame..strokeWidth = 2.6 * s);
      for (var i = 0; i < 3; i++) {
        final h = Offset.lerp(a, b, 0.2 + i * 0.3)!;
        canvas.drawLine(h, Offset(h.dx, h.dy + 12 * s), outline);
        canvas.drawCircle(Offset(h.dx, h.dy + 13 * s), 3.0 * s, Paint()..color = i == 1 ? CozyPalette.peach : CozyPalette.honeyWood);
      }
    }
  }

  void _paintFloorSlab(
    Canvas canvas,
    IsoMath iso,
    SurfaceStyle floorStyle,
    double s,
  ) {
    final primary = CozyPalette.colorFromHex(floorStyle.primaryColorHex);
    final secondary = CozyPalette.colorFromHex(floorStyle.secondaryColorHex);
    final thickness = iso.floorThickness;

    // Cutaway slab front-left and front-right edges
    final pBottom = iso.gridToScreen(IsoMath.gridSize.toDouble(), IsoMath.gridSize.toDouble());
    final pLeft = iso.gridToScreen(0, IsoMath.gridSize.toDouble());
    final pRight = iso.gridToScreen(IsoMath.gridSize.toDouble(), 0);

    final leftSlab = Path()
      ..moveTo(pLeft.dx, pLeft.dy)
      ..lineTo(pBottom.dx, pBottom.dy)
      ..lineTo(pBottom.dx, pBottom.dy + thickness)
      ..lineTo(pLeft.dx, pLeft.dy + thickness)
      ..close();
    final rightSlab = Path()
      ..moveTo(pRight.dx, pRight.dy)
      ..lineTo(pBottom.dx, pBottom.dy)
      ..lineTo(pBottom.dx, pBottom.dy + thickness)
      ..lineTo(pRight.dx, pRight.dy + thickness)
      ..close();

    canvas.drawPath(leftSlab, Paint()..color = CozyPalette.darken(primary, 0.22));
    canvas.drawPath(rightSlab, Paint()..color = CozyPalette.darken(primary, 0.30));

    // Individual patterned 6x6 floor tiles
    for (var gy = 0; gy < IsoMath.gridSize; gy++) {
      for (var gx = 0; gx < IsoMath.gridSize; gx++) {
        final d = iso.tileDiamond(gx.toDouble(), gy.toDouble());
        Color tileColor;
        switch (floorStyle.patternKey) {
          case 'checker':
          case 'tiles':
            tileColor = (gx + gy).isEven ? primary : secondary;
          case 'terracotta':
            tileColor = (gx + gy).isEven ? primary : Color.lerp(primary, secondary, 0.55)!;
          case 'woven':
            tileColor = gy.isEven ? primary : Color.lerp(primary, secondary, 0.45)!;
          default: // wood_planks
            tileColor = gx.isEven ? primary : Color.lerp(primary, secondary, 0.35)!;
        }
        canvas.drawPath(d, Paint()..color = tileColor);
        canvas.drawPath(
          d,
          Paint()
            ..color = secondary.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85 * s,
        );
      }
    }

    // Crisp outer diorama outline
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.2 * s, alpha: 0.40);
    canvas.drawPath(leftSlab, outline);
    canvas.drawPath(rightSlab, outline);
  }

  void _paintBuildGridDots(Canvas canvas, IsoMath iso, double s) {
    final dotPaint = Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.28);
    for (var gy = 0; gy < IsoMath.gridSize; gy++) {
      for (var gx = 0; gx < IsoMath.gridSize; gx++) {
        final c = iso.tileCenter(gx.toDouble(), gy.toDouble(), z: 1.2);
        canvas.drawCircle(c, 2.2 * s, dotPaint);
      }
    }
  }

  void _paintChoreToken(Canvas canvas, IsoMath iso, ActiveChore chore, double s) {
    final bob = math.sin(timeSeconds * 3.8 + chore.gridX * 1.4) * 2.8 * s;
    final c = iso.tileCenter(chore.gridX.toDouble(), chore.gridY.toDouble(), z: 14 * s + bob);

    // Subtle soft amber halo on floor so chores are immediately tappable & unmistakable
    final floorC = iso.tileCenter(chore.gridX.toDouble(), chore.gridY.toDouble(), z: 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: floorC, width: 32 * s, height: 16 * s),
      Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28),
    );

    final badgeColor = switch (chore.type) {
      ChoreType.laundry => const Color(0xFFD6EEF8),
      ChoreType.sweepFloor => const Color(0xFFF6E7CC),
      ChoreType.tidyToys => const Color(0xFFFCE0DC),
      ChoreType.washDishes => const Color(0xFFE0F2EA),
      ChoreType.harvestHerbs => const Color(0xFFDDF1D9),
      ChoreType.waterPlants => const Color(0xFFD5EFFA),
    };
    final emoji = switch (chore.type) {
      ChoreType.laundry => '🫧',
      ChoreType.sweepFloor => '🧹',
      ChoreType.tidyToys => '🧸',
      ChoreType.washDishes => '🍽️',
      ChoreType.harvestHerbs => '🌿',
      ChoreType.waterPlants => '💧',
    };

    canvas.drawCircle(c, 13.5 * s, Paint()..color = badgeColor);
    canvas.drawCircle(
      c,
      13.5 * s,
      Paint()
        ..color = CozyPalette.terracotta.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: emoji,
        style: TextStyle(fontSize: (14 * s).clamp(11.0, 19.0)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx - tp.width * 0.5, c.dy - tp.height * 0.5));

    ParticleSystem.paintChoreSparkles(canvas, c, s * 0.85, timeSeconds);
  }

  void _paintPreviewBadge(Canvas canvas, Offset center, String text, double s) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: (10.5 * s).clamp(9.5, 13.0),
          fontWeight: FontWeight.w700,
          color: CozyPalette.cocoaInk,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: tp.width + 18, height: tp.height + 10),
      const Radius.circular(999),
    );
    canvas.drawRRect(rect, Paint()..color = CozyPalette.butterYellow.withValues(alpha: 0.96));
    canvas.drawRRect(
      rect,
      Paint()
        ..color = CozyPalette.sage
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5));
  }

  @override
  bool shouldRepaint(covariant IsometricRoomPainter oldDelegate) {
    return oldDelegate.state != state ||
        oldDelegate.hasLaptop != hasLaptop ||
        oldDelegate.hasAutoClean != hasAutoClean ||
        oldDelegate.previewFurniture != previewFurniture ||
        oldDelegate.previewSurface != previewSurface ||
        oldDelegate.buildMode != buildMode ||
        oldDelegate.selectedFurnitureInstanceId != selectedFurnitureInstanceId ||
        oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.daylightFactor != daylightFactor ||
        oldDelegate.tapBursts.length != tapBursts.length ||
        oldDelegate.momGridOverride != momGridOverride ||
        oldDelegate.momPose != momPose ||
        oldDelegate.momFacingLeft != momFacingLeft ||
        oldDelegate.momBubble != momBubble ||
        oldDelegate.toddlerGridOverride != toddlerGridOverride ||
        oldDelegate.toddlerPose != toddlerPose ||
        oldDelegate.husbandGridOverride != husbandGridOverride ||
        oldDelegate.husbandVisible != husbandVisible ||
        oldDelegate.husbandPose != husbandPose ||
        oldDelegate.husbandBubble != husbandBubble ||
        oldDelegate.wateredPlantIds.length != wateredPlantIds.length;
  }
}
