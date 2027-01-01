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

/// Transient squash/stretch, rotation hop, or leaf-bounce transform for a placed item.
class ItemAnimTransform {
  const ItemAnimTransform({
    this.scaleX = 1.0,
    this.scaleY = 1.0,
    this.hopPx = 0.0,
    this.tiltRad = 0.0,
  });

  final double scaleX;
  final double scaleY;
  final double hopPx;
  final double tiltRad;
}

/// Complete layered pastel isometric diorama painter for Tahanan v5.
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
    this.zenMode = false,
    this.weather,
    this.selectedFurnitureInstanceId,
    this.tapBursts = const [],
    this.dustPuffs = const [],
    this.sparkleTrails = const [],
    this.itemTransforms = const {},
    this.isLampLit,
    this.wateredPlantIds = const {},
    this.momGridOverride,
    this.momPose = CharacterPose.idle,
    this.momFacingLeft = false,
    this.momBubble,
    this.momSparkleEyes = false,
    this.toddlerGridOverride,
    this.toddlerPose = ToddlerPose.playingBlocks,
    this.toddlerFacingLeft = false,
    this.toddlerBathing = false,
    this.husbandGridOverride,
    this.husbandVisible,
    this.husbandPose = CharacterPose.idle,
    this.husbandFacingLeft = false,
    this.husbandBubble,
    this.husbandCarryingBag = false,
    this.husbandWearingWorkOutfit,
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
  final bool zenMode;
  final WeatherKind? weather;
  final String? selectedFurnitureInstanceId;
  final List<TapBurst> tapBursts;
  final List<DustPuff> dustPuffs;
  final List<SparkleTrail> sparkleTrails;
  final Map<String, ItemAnimTransform> itemTransforms;
  final bool Function(String instanceId)? isLampLit;
  final Set<String> wateredPlantIds;
  final (double, double)? momGridOverride;
  final CharacterPose momPose;
  final bool momFacingLeft;
  final String? momBubble;
  final bool momSparkleEyes;
  final (double, double)? toddlerGridOverride;
  final ToddlerPose toddlerPose;
  final bool toddlerFacingLeft;
  final bool toddlerBathing;
  final (double, double)? husbandGridOverride;
  final bool? husbandVisible;
  final CharacterPose husbandPose;
  final bool husbandFacingLeft;
  final String? husbandBubble;
  final bool husbandCarryingBag;
  final bool? husbandWearingWorkOutfit;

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
        final cat = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
        final (pw, ph) = cat == null
            ? (1, 1)
            : FurniturePainter.rotatedFootprint(cat.width, cat.height, p.rotationQuarterTurns);
        final overlap = gx < p.gridX + pw &&
            gx + w > p.gridX &&
            gy < p.gridY + ph &&
            gy + h > p.gridY;
        if (overlap) return true;
      }
      return false;
    }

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
  /// Kitchen nudged forward-left of `dining_table_wood` (2..3,3) for a clear silhouette!
  static (double, double) momGridSpot(RoomId room) {
    switch (room) {
      case RoomId.living:
        return (1.6, 3.6);
      case RoomId.kitchen:
        return (1.35, 4.25);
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

  /// Cozy standing spot for Husband per room.
  static (double, double) husbandGridSpot(RoomId room) {
    switch (room) {
      case RoomId.living:
        return (3.8, 3.2);
      case RoomId.kitchen:
        return (4.55, 2.55);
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

  WeatherKind get _effectiveWeather =>
      state.settings.weatherEnabled ? (weather ?? state.weather) : WeatherKind.sunny;

  double get _weatherDim {
    switch (_effectiveWeather) {
      case WeatherKind.rainy:
        return 1.0;
      case WeatherKind.breezy:
        return 0.22;
      case WeatherKind.sunny:
        return 0.0;
    }
  }

  double get _breezeMultiplier {
    switch (_effectiveWeather) {
      case WeatherKind.rainy:
        return 2.55;
      case WeatherKind.breezy:
        return 2.0;
      case WeatherKind.sunny:
        return 1.0;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final iso = IsoMath.fitRoom(size);
    final s = iso.tileWidth / 54.0;
    final room = state.activeRoom;
    final nightWarmth = state.settings.nightWarmth;
    final weatherDim = _weatherDim;
    final breezeMult = _breezeMultiplier;
    final isRainy = _effectiveWeather == WeatherKind.rainy;

    // 1. Continuous atmospheric backdrop behind the floating diorama
    final (bgTop, bgBot) = LightingOverlay.backdropColors(
      state.minuteOfDay,
      nightWarmth,
      weatherDim: weatherDim,
    );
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
    final slabShadow = iso.tileDiamond(
      -0.08,
      -0.04,
      width: 6.16,
      height: 6.16,
      z: -iso.floorThickness - 8 * s,
    );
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

    // Gather room furniture early so wall accents know what player-placed wallItems cover them
    final roomItems = state.placedFurniture
        .where((p) => p.room == room)
        .toList();

    final flatFloorItems = <PlacedFurniture>[];
    final wallItems = <PlacedFurniture>[];
    final uprightItems = <PlacedFurniture>[];
    final pendantItems = <PlacedFurniture>[];
    bool roomHasPlacedLaptop = false;
    bool roomHasPlacedRoboWalis = false;
    int? livingSofaRot;

    for (final p in roomItems) {
      final isApp = p.isAppliance;
      final furn = isApp ? null : FurnitureCatalog.byId(p.itemId);
      final app = isApp ? AppliancesCatalog.byId(p.itemId) : null;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? 'decor';
      if (iconKey == 'cozy_laptop') roomHasPlacedLaptop = true;
      if (iconKey == 'robo_walis') roomHasPlacedRoboWalis = true;
      if (p.itemId == 'rattan_sofa' && room == RoomId.living) {
        livingSofaRot = p.rotationQuarterTurns;
      }

      if (p.itemId == 'pendant_glow_lamp') {
        pendantItems.add(p);
      } else if (iconKey == 'rug' || iconKey == 'play_mat') {
        flatFloorItems.add(p);
      } else if (furn?.canPlaceOnWall == true || iconKey == 'fairy_lights' || iconKey == 'wall_frame') {
        wallItems.add(p);
      } else {
        uprightItems.add(p);
      }
    }

    // Build tight room-scoped clip path for lighting saveLayer
    final roomClipPath = _buildRoomClipPath(iso);

    // 3. Patterned walls + baseboards + ceiling cap beam
    _paintWalls(canvas, iso, wallStyle, room, s);

    // 4. Capiz shell window on left wall (or balcony sky parity arch!)
    final lampAnchors = <LampAnchor>[];
    if (room == RoomId.balcony) {
      _paintBalconySkyView(canvas, iso, s, isRainy: isRainy);
    } else {
      _paintCapizWindow(canvas, iso, s, isRainy: isRainy, breezeMult: breezeMult);
    }

    // 5. Built-in wall accents clear of default tall furniture & hidden behind player wallItems
    _paintRoomWallAccents(canvas, iso, room, s, wallItems);

    // 6. Cutaway floor slab thickness edges + patterned 6x6 isometric floor
    _paintFloorSlab(canvas, iso, floorStyle, s);

    // 6b. Balcony rain puddle ripples on wet floor during tropical rainstorms
    if (room == RoomId.balcony && isRainy) {
      ParticleSystem.paintBalconyRipples(
        canvas,
        [
          iso.gridToScreen(1.4, 2.2),
          iso.gridToScreen(3.8, 1.8),
          iso.gridToScreen(2.8, 4.1),
          iso.gridToScreen(4.6, 3.6),
        ],
        timeSeconds,
        s,
      );
    }

    // 7. Smooth sweeping floor sunbeam polygon across morning -> noon -> golden afternoon
    final dawn = LightingOverlay.dawnRamp(state.minuteOfDay);
    final dusk = LightingOverlay.duskRamp(state.minuteOfDay);
    final sunVis = (dawn * (1.0 - dusk) * (isRainy ? 0.20 : 1.0)).clamp(0.0, 1.0);
    final sunProgress = ((state.minuteOfDay - 360) / 720.0).clamp(0.0, 1.0);
    if (sunVis > 0.04) {
      final reach = 2.9 + math.sin(sunProgress * math.pi - math.pi * 0.15).abs() * 1.45;
      final shiftY = (sunProgress - 0.5) * 1.25;
      final beamAlpha = (sunVis * (0.20 + (1.0 - (sunProgress - 0.5).abs() * 1.2) * 0.12))
          .clamp(0.0, 0.32);
      final beamStart = iso.gridToScreen(0, 1.55);
      final beamEnd = iso.gridToScreen(reach, 3.9 + shiftY);
      final goldenMix = LightingOverlay.goldenHourFactor(state.minuteOfDay);
      final rayNearColor = Color.lerp(
        const Color(0xFFFFF5C2),
        const Color(0xFFFFD38B),
        goldenMix * 0.72,
      )!;
      final rayPath = Path()
        ..moveTo(iso.gridToScreen(0, 1.35).dx, iso.gridToScreen(0, 1.35).dy)
        ..lineTo(iso.gridToScreen(0, 3.85).dx, iso.gridToScreen(0, 3.85).dy)
        ..lineTo(iso.gridToScreen(reach, (4.3 + shiftY).clamp(2.5, 5.95)).dx, iso.gridToScreen(reach, (4.3 + shiftY).clamp(2.5, 5.95)).dy)
        ..lineTo(iso.gridToScreen(reach - 0.2, (1.6 + shiftY).clamp(0.4, 3.6)).dx, iso.gridToScreen(reach - 0.2, (1.6 + shiftY).clamp(0.4, 3.6)).dy)
        ..close();
      canvas.drawPath(
        rayPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              rayNearColor.withValues(alpha: beamAlpha),
              const Color(0xFFFFE599).withValues(alpha: beamAlpha * 0.45),
              const Color(0xFFFFE599).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromPoints(beamStart, beamEnd)),
      );
    }

    // 7b. '90s Filipino Front Door threshold + "Tuloy Po" welcome mat + porch bulb lamp anchor
    if (room == RoomId.living) {
      final porchBulb = _paintFrontDoor(canvas, iso, s);
      if (daylightFactor < 0.55 || LightingOverlay.nightRamp(state.minuteOfDay) > 0.35) {
        lampAnchors.add(
          LampAnchor(
            position: porchBulb,
            radius: iso.tileWidth * 1.48,
            color: CozyPalette.warmAmber,
            strength: 0.78,
          ),
        );
      }
    }

    // 8. Build Mode placement grid dots
    if (buildMode) {
      _paintBuildGridDots(canvas, iso, s);
    }

    bool resolveLampLit(String instanceId) {
      if (isLampLit != null) return isLampLit!(instanceId);
      return state.lampOverrides[instanceId] ?? (daylightFactor < 0.55 || isRainy);
    }

    bool resolvePlantWatered(String instanceId) {
      return wateredPlantIds.contains(instanceId) ||
          state.wateredPlantIdsToday.contains(instanceId);
    }

    // Collect lit lamp positions in the room so night shadows lean softly away from nearest lit lamp
    final litLampScreenPositions = <Offset>[
      for (final a in lampAnchors) a.position,
      for (final p in roomItems)
        if (() {
          final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
          final iconKey = furn?.iconKey ?? '';
          final isLamp = furn?.emitsWarmLight == true ||
              iconKey == 'floor_lamp' ||
              iconKey == 'table_lamp' ||
              iconKey == 'fairy_lights';
          return isLamp && resolveLampLit(p.instanceId);
        }())
          iso.gridToScreen(p.gridX + 0.5, p.gridY + 0.5, z: 24 * s),
    ];

    final dayShadowOffset = Offset(
      (1.4 + sunProgress * 2.4) * s * sunVis,
      (0.5 + (1.0 - sunProgress) * 0.8) * s * sunVis,
    );

    Offset shadowOffsetFor(Offset pos) {
      if (sunVis > 0.25 || litLampScreenPositions.isEmpty) {
        return dayShadowOffset;
      }
      var nearest = litLampScreenPositions.first;
      var bestDist2 = (pos - nearest).distanceSquared;
      for (var i = 1; i < litLampScreenPositions.length; i++) {
        final d2 = (pos - litLampScreenPositions[i]).distanceSquared;
        if (d2 < bestDist2) {
          bestDist2 = d2;
          nearest = litLampScreenPositions[i];
        }
      }
      final away = pos - nearest;
      final d = away.distance;
      if (d < 1.0) return dayShadowOffset;
      final mag = (3.4 * s * (1.0 - sunVis)).clamp(0.0, 4.0 * s);
      final nightOff = Offset((away.dx / d) * mag, (away.dy / d) * mag * 0.45);
      return Offset.lerp(nightOff, dayShadowOffset, sunVis)!;
    }

    // Precompute support surface tiles for tabletop lamps & countertop appliances
    final supportTileElevation = <(int, int), double>{};
    for (final p in uprightItems) {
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
          supportTileElevation[(p.gridX + dx, p.gridY + dy)] = elev;
        }
      }
    }

    // 9a. Flat rugs / play mats under everything else (align starter woven_rug axis with rattan_sofa)
    for (final p in flatFloorItems) {
      final furn = FurnitureCatalog.byId(p.itemId);
      final effectiveRot = (p.instanceId == 'st_living_rug' &&
              p.rotationQuarterTurns == 0 &&
              livingSofaRot != null)
          ? livingSofaRot
          : p.rotationQuarterTurns;
      final anim = itemTransforms[p.instanceId];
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
        rotationQuarterTurns: effectiveRot,
        scaleX: anim?.scaleX ?? 1.0,
        scaleY: anim?.scaleY ?? 1.0,
        hopOffsetPx: anim?.hopPx ?? 0.0,
        tiltRadians: anim?.tiltRad ?? 0.0,
        isSelected: buildMode && p.instanceId == selectedFurnitureInstanceId,
      );
    }

    // 9b. Wall-mounted frames & fairy lights
    for (final p in wallItems) {
      final furn = FurnitureCatalog.byId(p.itemId);
      final lit = resolveLampLit(p.instanceId);
      final anim = itemTransforms[p.instanceId];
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
        scaleX: anim?.scaleX ?? 1.0,
        scaleY: anim?.scaleY ?? 1.0,
        hopOffsetPx: anim?.hopPx ?? 0.0,
        tiltRadians: anim?.tiltRad ?? 0.0,
        isSelected: buildMode && p.instanceId == selectedFurnitureInstanceId,
      );
      if (anchor != null && lit) lampAnchors.add(anchor);
    }

    // Collect speech bubbles for the post-drawQueue overlay pass!
    final speechBubbles = <SpeechBubbleSpec>[];

    // 9c. Build unified depth-sorted draw queue (upright furniture + characters + chores + robo-walis)
    final drawQueue = <({double depth, VoidCallback draw})>[];

    for (final p in uprightItems) {
      final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
      final app = p.isAppliance ? AppliancesCatalog.byId(p.itemId) : null;
      final w = furn?.width ?? 1;
      final h = furn?.height ?? 1;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? 'decor';
      final (rw, rh) = FurniturePainter.rotatedFootprint(w, h, p.rotationQuarterTurns);
      final elev = FurniturePainter.isSmallSurfaceItem(p.itemId)
          ? (supportTileElevation[(p.gridX, p.gridY)] ?? 0.0)
          : 0.0;
      final depth = IsoMath.depthKey(
        p.gridX + rw * 0.5,
        p.gridY + rh * 0.5,
        bias: elev > 0 ? 0.06 : 0.0,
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
      final anim = itemTransforms[p.instanceId];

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
            surfaceElevationPx: elev,
            shadowOffset: elev > 0
                ? Offset.zero
                : shadowOffsetFor(iso.gridToScreen(p.gridX + rw * 0.5, p.gridY + rh * 0.5)),
            scaleX: anim?.scaleX ?? 1.0,
            scaleY: anim?.scaleY ?? 1.0,
            hopOffsetPx: anim?.hopPx ?? 0.0,
            tiltRadians: anim?.tiltRad ?? 0.0,
            breezeMultiplier: breezeMult,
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

    // Active chore/water action bubbles (hidden during buildMode, gently faded in zenMode!)
    if (!buildMode) {
      for (final chore in choresInRoom(state)) {
        drawQueue.add((
          depth: IsoMath.depthKey(chore.gridX + 0.5, chore.gridY + 0.5, bias: 0.08),
          draw: () => _paintChoreToken(
            canvas,
            iso,
            chore,
            s,
            alpha: zenMode ? 0.30 : 1.0,
          ),
        ));
      }
    }

    // Mom character
    final (mx, my) = momGridOverride ?? momGridSpot(room);
    final momFoot = iso.gridToScreen(mx, my);
    drawQueue.add((
      depth: IsoMath.depthKey(mx, my, bias: 0.15),
      draw: () {
        CharacterPainter.paintMom(
          canvas,
          momFoot,
          iso.tileWidth,
          timeSeconds,
          outfitColorHex: state.momStats.outfitColorHex,
          holdingMug: momPose == CharacterPose.idle &&
              (room == RoomId.balcony || state.minuteOfDay < 540),
          pose: momPose,
          facingLeft: momFacingLeft,
          showBubble: false,
          energy: state.momStats.energy,
          sparkleEyes: momSparkleEyes,
          shadowOffset: shadowOffsetFor(momFoot),
        );
      },
    ));
    if (!buildMode && momBubble != null && momBubble!.trim().isNotEmpty) {
      final bob = math.sin(timeSeconds * 2.4) * 1.15 * s;
      final seatDrop = (momPose == CharacterPose.sittingCouchPhone ||
              momPose == CharacterPose.sittingDeskBudget ||
              momPose == CharacterPose.tidyingToys)
          ? 5.8 * s
          : 0.0;
      speechBubbles.add(
        SpeechBubbleSpec(
          anchor: Offset(momFoot.dx, momFoot.dy - 61.5 * s - bob + seatDrop),
          text: momBubble!.trim(),
          maxGraphemes: 26,
          priority: 3,
        ),
      );
    }

    // Toddler character
    if (state.toddler.currentRoom == room) {
      final (tx, ty) = toddlerGridOverride ??
          (state.toddler.gridX + 0.5, state.toddler.gridY + 0.5);
      final tFoot = iso.gridToScreen(tx, ty);
      final tPose = state.toddler.isNapping ? ToddlerPose.napping : toddlerPose;
      drawQueue.add((
        depth: IsoMath.depthKey(tx, ty, bias: 0.18),
        draw: () {
          CharacterPainter.paintToddler(
            canvas,
            tFoot,
            iso.tileWidth,
            timeSeconds,
            isNapping: state.toddler.isNapping,
            moodBubble: state.toddler.moodBubble,
            showBubble: false,
            pose: tPose,
            facingLeft: toddlerFacingLeft,
            isBathing: toddlerBathing,
            shadowOffset: shadowOffsetFor(tFoot),
          );
        },
      ));
      if (!buildMode &&
          !state.toddler.isNapping &&
          state.toddler.moodBubble.trim().isNotEmpty) {
        final bob = math.sin(timeSeconds * 2.5) * 1.6 * s;
        speechBubbles.add(
          SpeechBubbleSpec(
            anchor: Offset(tFoot.dx, tFoot.dy - 47.0 * s + bob),
            text: state.toddler.moodBubble.trim(),
            maxGraphemes: 16,
            priority: 1,
          ),
        );
      }
    }

    // Husband character
    final showHusband =
        husbandVisible ?? CharacterPainter.isHusbandHome(state.minuteOfDay);
    if (showHusband) {
      final (hx, hy) = husbandGridOverride ?? husbandGridSpot(room);
      final hFoot = iso.gridToScreen(hx, hy);
      drawQueue.add((
        depth: IsoMath.depthKey(hx, hy, bias: 0.16),
        draw: () {
          CharacterPainter.paintHusband(
            canvas,
            hFoot,
            iso.tileWidth,
            timeSeconds,
            minuteOfDay: state.minuteOfDay,
            pose: husbandPose,
            facingLeft: husbandFacingLeft,
            showBubble: false,
            carryingBag: husbandCarryingBag,
            wearingWorkOutfit: husbandWearingWorkOutfit,
            shadowOffset: shadowOffsetFor(hFoot),
          );
        },
      ));
      if (!buildMode && husbandBubble != null && husbandBubble!.trim().isNotEmpty) {
        final bob = math.sin(timeSeconds * 2.1 + 1.0) * 1.05 * s;
        speechBubbles.add(
          SpeechBubbleSpec(
            anchor: Offset(hFoot.dx, hFoot.dy - 64.5 * s - bob),
            text: husbandBubble!.trim(),
            maxGraphemes: 26,
            priority: 2,
          ),
        );
      }
    }

    // Sort back-to-front and render!
    drawQueue.sort((a, b) => a.depth.compareTo(b.depth));
    for (final entry in drawQueue) {
      entry.draw();
    }

    // 9d. Dedicated ceiling overlay pass for pendant_glow_lamp (drawn AFTER furniture & characters!)
    for (final p in pendantItems) {
      final furn = FurnitureCatalog.byId(p.itemId);
      final lit = resolveLampLit(p.instanceId);
      final anchor = FurniturePainter.paintPendantOverlay(
        canvas,
        iso,
        gx: p.gridX.toDouble(),
        gy: p.gridY.toDouble(),
        primary: CozyPalette.colorFromHex(furn?.primaryColorHex ?? '#FBE2B4'),
        accent: CozyPalette.colorFromHex(furn?.accentColorHex ?? '#C99660'),
        timeSeconds: timeSeconds,
        isLit: lit,
        isSelected: buildMode && p.instanceId == selectedFurnitureInstanceId,
        rotationQuarterTurns: p.rotationQuarterTurns,
        breezeMultiplier: breezeMult,
      );
      if (anchor != null && lit) lampAnchors.add(anchor);
    }

    // 10. Placement dust puffs & Robo-Walis sparkle trails
    if (dustPuffs.isNotEmpty) {
      ParticleSystem.paintDustPuffs(
        canvas,
        dustPuffs,
        (gx, gy) => iso.gridToScreen(gx, gy),
        s,
        timeSeconds,
      );
    }
    if (sparkleTrails.isNotEmpty) {
      ParticleSystem.paintSparkleTrails(
        canvas,
        sparkleTrails,
        (gx, gy) => iso.gridToScreen(gx, gy),
        s,
        timeSeconds,
      );
    }

    // 10b. Shimmering Live Preview Ghost for Decor Shop!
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

    // 11. Smooth room-scoped golden sunset / overcast / twilight amber lamp lighting
    LightingOverlay.paintRoomLighting(
      canvas,
      size,
      minuteOfDay: state.minuteOfDay,
      daylightFactor: daylightFactor,
      nightWarmth: nightWarmth,
      timeSeconds: timeSeconds,
      lampAnchors: lampAnchors,
      roomClipPath: roomClipPath,
      weatherDim: weatherDim,
    );

    // 12. Edge-faded sunlit dust motes & organic Lissajous dusk fireflies
    if (sunVis > 0.15) {
      ParticleSystem.paintAmbientMotes(
        canvas,
        roomClipPath.getBounds(),
        timeSeconds,
        sunVis * 0.62,
      );
    }
    final nightVis = LightingOverlay.nightRamp(state.minuteOfDay);
    if (nightVis > 0.15) {
      ParticleSystem.paintFireflies(
        canvas,
        roomClipPath.getBounds(),
        timeSeconds,
        nightVis * nightWarmth * 0.85,
      );
    }

    // 13. Post-drawQueue Speech Bubble Overlay Pass (never occluded, overlap-free, viewport-clamped!)
    if (speechBubbles.isNotEmpty) {
      _paintSpeechBubbleOverlay(
        canvas,
        size,
        speechBubbles,
        s,
        alpha: zenMode ? 0.28 : 1.0,
      );
    }

    // 14. Transient tap burst particles
    if (tapBursts.isNotEmpty) {
      ParticleSystem.paintTapBursts(canvas, tapBursts, timeSeconds);
    }
  }

  Path _buildRoomClipPath(IsoMath iso) {
    final topBackTop = iso.gridToScreen(0, 0, z: iso.wallHeight);
    final leftWallTop = iso.gridToScreen(0, IsoMath.gridSize.toDouble(), z: iso.wallHeight);
    final rightWallTop = iso.gridToScreen(IsoMath.gridSize.toDouble(), 0, z: iso.wallHeight);
    final pLeftSlab = iso.gridToScreen(0, IsoMath.gridSize.toDouble(), z: -iso.floorThickness);
    final pBotSlab = iso.gridToScreen(
      IsoMath.gridSize.toDouble(),
      IsoMath.gridSize.toDouble(),
      z: -iso.floorThickness,
    );
    final pRightSlab = iso.gridToScreen(IsoMath.gridSize.toDouble(), 0, z: -iso.floorThickness);
    return Path()
      ..moveTo(topBackTop.dx, topBackTop.dy)
      ..lineTo(rightWallTop.dx, rightWallTop.dy)
      ..lineTo(pRightSlab.dx, pRightSlab.dy)
      ..lineTo(pBotSlab.dx, pBotSlab.dy)
      ..lineTo(pLeftSlab.dx, pLeftSlab.dy)
      ..lineTo(leftWallTop.dx, leftWallTop.dy)
      ..close();
  }

  void _paintSpeechBubbleOverlay(
    Canvas canvas,
    Size size,
    List<SpeechBubbleSpec> specs,
    double s, {
    required double alpha,
  }) {
    const pad = 8.0;
    final gap = 5.0 * s;

    // Sort highest priority first (Mom -> Paolo -> Milo), then place without overlaps.
    final sorted = List<SpeechBubbleSpec>.from(specs)
      ..sort((a, b) => b.priority.compareTo(a.priority));

    final placed = <Rect>[];
    for (final spec in sorted) {
      final layout = CharacterPainter.layoutSpeechBubble(
        spec.text,
        s,
        maxGraphemes: spec.maxGraphemes,
      );
      final halfW = layout.width * 0.5;
      final halfH = layout.height * 0.5;
      final cx = spec.anchor.dx.clamp(
        pad + halfW,
        math.max(pad + halfW, size.width - pad - halfW),
      ).toDouble();
      var cy = spec.anchor.dy.clamp(
        pad + halfH,
        math.max(pad + halfH, size.height - pad - halfH - 4 * s),
      ).toDouble();

      Rect candidate() => Rect.fromCenter(
            center: Offset(cx, cy),
            width: layout.width,
            height: layout.height,
          );

      // Nudge upward if overlapping any already-placed bubble (or downward if pinned to top).
      for (var attempt = 0; attempt < 4; attempt++) {
        final rect = candidate();
        final hit = placed.cast<Rect?>().firstWhere(
              (r) => r != null && r.inflate(gap * 0.5).overlaps(rect),
              orElse: () => null,
            );
        if (hit == null) break;
        final tryUp = hit.top - gap - halfH;
        if (tryUp >= pad + halfH) {
          cy = tryUp;
        } else {
          cy = (hit.bottom + gap + halfH).clamp(
            pad + halfH,
            math.max(pad + halfH, size.height - pad - halfH),
          ).toDouble();
        }
      }

      final finalRect = candidate();
      placed.add(finalRect);
      CharacterPainter.drawSpeechBubble(
        canvas,
        spec.text,
        finalRect.center,
        s,
        maxGraphemes: spec.maxGraphemes,
        alpha: alpha,
        tailTipX: spec.anchor.dx,
      );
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

    canvas.save();
    canvas.clipPath(leftWall);
    _paintWallPattern(canvas, iso, style.patternKey, secondary, isLeft: true, s: s);
    canvas.restore();

    canvas.save();
    canvas.clipPath(rightWall);
    _paintWallPattern(
      canvas,
      iso,
      style.patternKey,
      CozyPalette.darken(secondary, 0.03),
      isLeft: false,
      s: s,
    );
    canvas.restore();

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
            canvas.drawCircle(
              Offset(c.dx + 4 * s, c.dy + 2 * s),
              1.6 * s,
              Paint()..color = CozyPalette.sageLight,
            );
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

  /// Shared sky contents (sun + rotating rays, multi-puff clouds tinted at golden
  /// hour, dstOut crescent moon, twinkling stars, and tropical rainstorm streaks).
  void _paintSkyDetails(
    Canvas canvas,
    Rect bounds,
    double s, {
    required bool isRainy,
    required bool withGlassDroplets,
    int cloudCount = 2,
    int starCount = 5,
  }) {
    final (skyTop, skyBot) = LightingOverlay.windowSkyColors(state.minuteOfDay);
    final dawn = LightingOverlay.dawnRamp(state.minuteOfDay);
    final dusk = LightingOverlay.duskRamp(state.minuteOfDay);
    final dayVis = (dawn * (1.0 - dusk)).clamp(0.0, 1.0);
    final nightVis = LightingOverlay.nightRamp(state.minuteOfDay);
    final golden = LightingOverlay.goldenHourFactor(state.minuteOfDay);

    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            isRainy ? Color.lerp(skyTop, const Color(0xFF6B7B94), 0.55)! : skyTop,
            isRainy ? Color.lerp(skyBot, const Color(0xFF9AA8BC), 0.45)! : skyBot,
          ],
        ).createShader(bounds),
    );

    // Smooth sun sweeping gracefully across sky during daylight hours
    final sunAlpha = (dayVis * (isRainy ? 0.18 : 1.0)).clamp(0.0, 1.0);
    if (sunAlpha > 0.04) {
      final sunProgress = ((state.minuteOfDay - 360) / 720.0).clamp(0.0, 1.0);
      final sunCenter = Offset(
        bounds.left + bounds.width * (0.20 + sunProgress * 0.60),
        bounds.top + bounds.height * (0.58 - math.sin(sunProgress * math.pi) * 0.30),
      );
      canvas.drawCircle(
        sunCenter,
        34 * s,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFF7C2).withValues(alpha: 0.90 * sunAlpha),
              const Color(0xFFFFD86B).withValues(alpha: 0.42 * sunAlpha),
              const Color(0xFFFFD86B).withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: sunCenter, radius: 34 * s)),
      );
      final rayPaint = Paint()
        ..color = const Color(0xFFFFEC99).withValues(alpha: 0.80 * sunAlpha)
        ..strokeWidth = 2.0 * s
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final angle = i * (math.pi / 4.0) + timeSeconds * 0.22;
        final innerR = 11.2 * s;
        final outerR = (17.0 + (i.isEven ? 3.5 : 0.0) + math.sin(timeSeconds * 2.5 + i) * 1.4) * s;
        canvas.drawLine(
          Offset(sunCenter.dx + math.cos(angle) * innerR, sunCenter.dy + math.sin(angle) * innerR),
          Offset(sunCenter.dx + math.cos(angle) * outerR, sunCenter.dy + math.sin(angle) * outerR),
          rayPaint,
        );
      }
      canvas.drawCircle(
        sunCenter,
        9.4 * s,
        Paint()..color = const Color(0xFFFFF6BF).withValues(alpha: sunAlpha),
      );
      canvas.drawCircle(
        sunCenter,
        7.0 * s,
        Paint()..color = const Color(0xFFFFFCE6).withValues(alpha: sunAlpha),
      );
    }

    // True dstOut crescent moon & twinkling stars at dusk/night!
    final moonAlpha = (nightVis * (isRainy ? 0.28 : 1.0)).clamp(0.0, 1.0);
    if (moonAlpha > 0.05) {
      final moonCenter = Offset(
        bounds.left + bounds.width * 0.34,
        bounds.top + bounds.height * 0.32,
      );
      final moonRect = Rect.fromCircle(center: moonCenter, radius: 9.0 * s);
      canvas.saveLayer(
        moonRect,
        Paint()..color = Colors.white.withValues(alpha: moonAlpha),
      );
      canvas.drawCircle(moonCenter, 6.8 * s, Paint()..color = const Color(0xFFFFF2C6));
      canvas.drawCircle(
        Offset(moonCenter.dx + 2.9 * s, moonCenter.dy - 1.3 * s),
        5.8 * s,
        Paint()..blendMode = BlendMode.dstOut,
      );
      canvas.restore();

      for (var i = 0; i < starCount; i++) {
        final twinkle = 0.42 + math.sin(timeSeconds * 2.6 + i * 1.9) * 0.44;
        final starPos = Offset(
          bounds.left + bounds.width * (0.14 + (i * 0.72 / math.max(1, starCount - 1))),
          bounds.top + bounds.height * (0.18 + (i % 3) * 0.16),
        );
        canvas.drawCircle(
          starPos,
          (i.isEven ? 1.5 : 1.1) * s,
          Paint()..color = const Color(0xFFFFFBE6).withValues(alpha: twinkle * moonAlpha),
        );
      }
    }

    // Multi-puff clouds (tinted soft peach at dawn/dusk, slate-cream when rainy!)
    final cloudBaseTint = isRainy
        ? const Color(0xFFC5CFDF)
        : Color.lerp(Colors.white, CozyPalette.peach, golden * 0.68)!;
    final cloudAlpha = isRainy
        ? 0.80
        : (dayVis > 0.15 ? 0.76 : 0.28 * (1.0 - nightVis * 0.4));
    ParticleSystem.paintClouds(
      canvas,
      bounds,
      timeSeconds,
      tint: cloudBaseTint,
      alpha: cloudAlpha,
      scale: s,
      count: cloudCount,
      speedMultiplier: isRainy ? 1.85 : 1.0,
    );

    // Tropical rainstorm streaks & sliding capiz droplets
    if (isRainy) {
      ParticleSystem.paintRainInClip(
        canvas,
        bounds,
        timeSeconds,
        s,
        withGlassDroplets: withGlassDroplets,
        streakCount: withGlassDroplets ? 16 : 22,
      );
    }
  }

  void _paintCapizWindow(
    Canvas canvas,
    IsoMath iso,
    double s, {
    required bool isRainy,
    required double breezeMult,
  }) {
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

    canvas.save();
    canvas.clipPath(winPath);
    final bounds = winPath.getBounds();
    _paintSkyDetails(
      canvas,
      bounds,
      s,
      isRainy: isRainy,
      withGlassDroplets: true,
      cloudCount: 2,
      starCount: 4,
    );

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

    canvas.drawPath(
      winPath,
      Paint()
        ..color = CozyPalette.windowFrame
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2 * s
        ..strokeJoin = StrokeJoin.round,
    );

    // Sheer swaying cream curtains responding strongly to breezy/rainy weather!
    final breeze = math.sin(timeSeconds * (1.7 + (breezeMult - 1.0) * 1.1)) *
        2.5 *
        breezeMult *
        s;
    final flutter = breezeMult > 1.2
        ? math.cos(timeSeconds * 4.2) * 1.6 * s
        : 0.0;
    final cLeft = Path()
      ..moveTo(tl.dx + 1 * s, tl.dy)
      ..lineTo(Offset.lerp(tl, tr, 0.20)!.dx, Offset.lerp(tl, tr, 0.20)!.dy)
      ..quadraticBezierTo(
        bl.dx + 10 * s + breeze,
        (tl.dy + bl.dy) * 0.5,
        bl.dx + 5 * s + breeze + flutter,
        bl.dy + 4 * s,
      )
      ..lineTo(bl.dx - 1 * s, bl.dy + 3 * s)
      ..close();
    final cRight = Path()
      ..moveTo(tr.dx - 1 * s, tr.dy)
      ..lineTo(Offset.lerp(tl, tr, 0.80)!.dx, Offset.lerp(tl, tr, 0.80)!.dy)
      ..quadraticBezierTo(
        br.dx - 10 * s + breeze,
        (tr.dy + br.dy) * 0.5,
        br.dx - 5 * s + breeze - flutter,
        br.dy + 4 * s,
      )
      ..lineTo(br.dx + 1 * s, br.dy + 3 * s)
      ..close();
    final curtainPaint = Paint()..color = CozyPalette.cream.withValues(alpha: 0.72);
    canvas.drawPath(cLeft, curtainPaint);
    canvas.drawPath(cRight, curtainPaint);
  }

  /// Paints the '90s Filipino Front Door & returns the `porchBulb` screen position
  /// so callers can register it as a night [LampAnchor]!
  Offset _paintFrontDoor(Canvas canvas, IsoMath iso, double s) {
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.1 * s, alpha: 0.58);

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

    final slCenter = iso.gridToScreen(4.42, 4.98, z: 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: slCenter, width: 7.2 * s, height: 3.6 * s),
      Paint()..color = CozyPalette.sage,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(slCenter.dx + 4.8 * s, slCenter.dy + 2.6 * s),
        width: 7.2 * s,
        height: 3.6 * s,
      ),
      Paint()..color = CozyPalette.skyBlue,
    );

    final stepTop = iso.tileDiamond(5.96, 4.08, width: 0.34, height: 1.18, z: -1.0);
    canvas.drawPath(stepTop, Paint()..color = const Color(0xFFD6B592));
    canvas.drawPath(stepTop, outline);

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
    final slatP = CozyPalette.outlinePaint(strokeWidth: 0.85 * s, alpha: 0.55);
    for (var i = 1; i <= 5; i++) {
      final z = (5.0 + i * 5.0) * s;
      canvas.drawLine(
        iso.gridToScreen(6.03, 4.05, z: z),
        iso.gridToScreen(6.25, 3.85, z: z),
        slatP,
      );
    }
    canvas.drawCircle(
      iso.gridToScreen(6.22, 3.88, z: 16 * s),
      2.1 * s,
      Paint()..color = CozyPalette.goldStar,
    );
    final frontJambBot = iso.gridToScreen(6.0, 5.26, z: 0);
    final frontJambTop = iso.gridToScreen(6.0, 5.26, z: 13 * s);
    final trimPaint = Paint()
      ..color = CozyPalette.windowFrame
      ..strokeWidth = 3.2 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(jambBot, jambTop, trimPaint);
    canvas.drawLine(frontJambBot, frontJambTop, trimPaint);

    final porchBulb = Offset(jambTop.dx, jambTop.dy - 2 * s);
    final lit = daylightFactor < 0.55 || LightingOverlay.nightRamp(state.minuteOfDay) > 0.35;
    if (lit) {
      canvas.drawCircle(
        porchBulb,
        10.0 * s,
        Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.32),
      );
    }
    canvas.drawCircle(
      porchBulb,
      3.5 * s,
      Paint()..color = lit ? CozyPalette.warmAmber : CozyPalette.cream,
    );
    return porchBulb;
  }

  /// Balcony openings with full sky parity (sun, clouds, dstOut crescent moon, stars, rain).
  void _paintBalconySkyView(
    Canvas canvas,
    IsoMath iso,
    double s, {
    required bool isRainy,
  }) {
    final zBot = iso.wallHeight * 0.18;
    final zTop = iso.wallHeight * 0.90;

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
      _paintSkyDetails(
        canvas,
        bounds,
        s,
        isRainy: isRainy,
        withGlassDroplets: false,
        cloudCount: isLeft ? 2 : 3,
        starCount: 6,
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
    List<PlacedFurniture> wallItems,
  ) {
    bool isCoveredByWallItem(double minGx, double maxGx) {
      for (final p in wallItems) {
        final furn = FurnitureCatalog.byId(p.itemId);
        final span = (furn?.iconKey == 'fairy_lights') ? 2.0 : 1.0;
        final wMin = p.gridX.toDouble() - 0.15;
        final wMax = p.gridX + span + 0.15;
        if (wMin < maxGx && wMax > minGx) return true;
      }
      return false;
    }

    final outline = CozyPalette.outlinePaint(strokeWidth: 1.0 * s, alpha: 0.45);
    if (room == RoomId.nursery) {
      if (isCoveredByWallItem(0.5, 5.3)) return;
      final colors = [
        CozyPalette.peach,
        CozyPalette.sageLight,
        CozyPalette.blush,
        CozyPalette.butterYellow,
      ];
      for (var i = 0; i < 6; i++) {
        final p1 = iso.gridToScreen(0.5 + i * 0.8, 0.02, z: iso.wallHeight * 0.80);
        final p2 = iso.gridToScreen(0.5 + (i + 1) * 0.8, 0.02, z: iso.wallHeight * 0.78);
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
      // Positioned high and right so rattan_sofa's tall backrest never clips it,
      // while staying clear of warm_floor_lamp (0,0), cozy_desk (4,0), and monstera_pot (5,0).
      if (isCoveredByWallItem(2.5, 4.2)) return;
      final a = iso.gridToScreen(2.55, 0.02, z: iso.wallHeight * 0.82);
      final b = iso.gridToScreen(4.15, 0.02, z: iso.wallHeight * 0.82);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = CozyPalette.honeyWood
          ..strokeWidth = 4.2 * s
          ..strokeCap = StrokeCap.round,
      );
      final jar = iso.gridToScreen(2.95, 0.02, z: iso.wallHeight * 0.885);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: jar, width: 8 * s, height: 10 * s),
          Radius.circular(2 * s),
        ),
        Paint()..color = CozyPalette.sageLight,
      );
      final frame = iso.gridToScreen(3.70, 0.02, z: iso.wallHeight * 0.89);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: frame, width: 9 * s, height: 11 * s),
          Radius.circular(1.8 * s),
        ),
        Paint()..color = CozyPalette.cream,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: frame, width: 9 * s, height: 11 * s),
          Radius.circular(1.8 * s),
        ),
        outline,
      );
    } else if (room == RoomId.kitchen) {
      // Clear of classic_fridge (0,0) and pendant_glow_lamp (4,0)
      if (isCoveredByWallItem(1.25, 3.1)) return;
      final a = iso.gridToScreen(1.3, 0.02, z: iso.wallHeight * 0.67);
      final b = iso.gridToScreen(3.05, 0.02, z: iso.wallHeight * 0.67);
      canvas.drawLine(a, b, Paint()..color = CozyPalette.windowFrame..strokeWidth = 2.6 * s);
      for (var i = 0; i < 3; i++) {
        final h = Offset.lerp(a, b, 0.2 + i * 0.3)!;
        canvas.drawLine(h, Offset(h.dx, h.dy + 12 * s), outline);
        canvas.drawCircle(
          Offset(h.dx, h.dy + 13 * s),
          3.0 * s,
          Paint()..color = i == 1 ? CozyPalette.peach : CozyPalette.honeyWood,
        );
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
          default:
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

  void _paintChoreToken(
    Canvas canvas,
    IsoMath iso,
    ActiveChore chore,
    double s, {
    double alpha = 1.0,
  }) {
    final bob = math.sin(timeSeconds * 3.8 + chore.gridX * 1.4) * 2.8 * s;
    final c = iso.tileCenter(chore.gridX.toDouble(), chore.gridY.toDouble(), z: 14 * s + bob);
    final floorC = iso.tileCenter(chore.gridX.toDouble(), chore.gridY.toDouble(), z: 1.0);

    canvas.drawOval(
      Rect.fromCenter(center: floorC, width: 32 * s, height: 16 * s),
      Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28 * alpha),
    );

    final badgeColor = switch (chore.type) {
      ChoreType.laundry => const Color(0xFFD6EEF8),
      ChoreType.sweepFloor => const Color(0xFFF6E7CC),
      ChoreType.tidyToys => const Color(0xFFFCE0DC),
      ChoreType.washDishes => const Color(0xFFE0F2EA),
      ChoreType.harvestHerbs => const Color(0xFFDDF1D9),
      ChoreType.waterPlants => const Color(0xFFD5EFFA),
    };

    canvas.drawCircle(c, 13.5 * s, Paint()..color = badgeColor.withValues(alpha: alpha));
    canvas.drawCircle(
      c,
      13.5 * s,
      Paint()
        ..color = CozyPalette.terracotta.withValues(alpha: 0.65 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s,
    );

    // Crisp vector icons — eliminates emoji tofu glyphs completely!
    final iconOutline = CozyPalette.outlinePaint(strokeWidth: 1.1 * s, alpha: 0.68 * alpha);
    switch (chore.type) {
      case ChoreType.waterPlants:
        ParticleSystem.paintWaterDropletIcon(canvas, c, 14.5 * s, alpha: alpha);
      case ChoreType.laundry:
        for (final (ox, oy, r) in const [(-3.8, 2.2, 4.2), (3.4, 2.8, 3.6), (0.6, -3.5, 3.8)]) {
          final bc = Offset(c.dx + ox * s, c.dy + oy * s);
          canvas.drawCircle(bc, r * s, Paint()..color = Colors.white.withValues(alpha: 0.85 * alpha));
          canvas.drawCircle(bc, r * s, iconOutline);
          canvas.drawCircle(
            bc.translate(-r * 0.3 * s, -r * 0.3 * s),
            r * 0.25 * s,
            Paint()..color = CozyPalette.skyBlue.withValues(alpha: 0.9 * alpha),
          );
        }
      case ChoreType.sweepFloor:
        canvas.drawLine(
          Offset(c.dx - 4 * s, c.dy - 6.5 * s),
          Offset(c.dx + 1.5 * s, c.dy + 1.0 * s),
          Paint()
            ..color = CozyPalette.honeyWood.withValues(alpha: alpha)
            ..strokeWidth = 2.0 * s
            ..strokeCap = StrokeCap.round,
        );
        final fan = Path()
          ..moveTo(c.dx - 0.5 * s, c.dy + 0.5 * s)
          ..lineTo(c.dx + 4.0 * s, c.dy - 1.5 * s)
          ..lineTo(c.dx + 7.2 * s, c.dy + 5.8 * s)
          ..quadraticBezierTo(c.dx + 1.5 * s, c.dy + 8.0 * s, c.dx - 1.8 * s, c.dy + 6.0 * s)
          ..close();
        canvas.drawPath(fan, Paint()..color = CozyPalette.warmAmber.withValues(alpha: alpha));
        canvas.drawPath(fan, iconOutline);
      case ChoreType.tidyToys:
        final b1 = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(c.dx - 3.6 * s, c.dy + 3.0 * s), width: 6.4 * s, height: 6.4 * s),
          Radius.circular(1.2 * s),
        );
        final b2 = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(c.dx + 3.4 * s, c.dy + 3.0 * s), width: 6.4 * s, height: 6.4 * s),
          Radius.circular(1.2 * s),
        );
        final b3 = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(c.dx, c.dy - 3.2 * s), width: 6.4 * s, height: 6.4 * s),
          Radius.circular(1.2 * s),
        );
        canvas.drawRRect(b1, Paint()..color = CozyPalette.terracotta.withValues(alpha: alpha));
        canvas.drawRRect(b2, Paint()..color = CozyPalette.skyBlue.withValues(alpha: alpha));
        canvas.drawRRect(b3, Paint()..color = CozyPalette.goldStar.withValues(alpha: alpha));
        canvas.drawRRect(b1, iconOutline);
        canvas.drawRRect(b2, iconOutline);
        canvas.drawRRect(b3, iconOutline);
      case ChoreType.washDishes:
        canvas.drawCircle(c, 6.4 * s, Paint()..color = CozyPalette.cream.withValues(alpha: alpha));
        canvas.drawCircle(c, 6.4 * s, iconOutline);
        canvas.drawCircle(c, 4.0 * s, iconOutline);
        ParticleSystem.paintSparkle(
          canvas,
          Offset(c.dx + 5.2 * s, c.dy - 5.2 * s),
          3.0 * s,
          CozyPalette.goldStar.withValues(alpha: alpha),
        );
      case ChoreType.harvestHerbs:
        final stem = Path()
          ..moveTo(c.dx - 4.0 * s, c.dy + 5.5 * s)
          ..quadraticBezierTo(c.dx - 0.5 * s, c.dy, c.dx + 3.8 * s, c.dy - 5.0 * s);
        canvas.drawPath(stem, iconOutline);
        for (final (ox, oy, a) in const [(-2.5, 1.5, -0.7), (2.2, 0.2, 0.65), (1.0, -3.5, -0.4)]) {
          canvas.save();
          canvas.translate(c.dx + ox * s, c.dy + oy * s);
          canvas.rotate(a);
          canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 6.2 * s, height: 3.4 * s),
            Paint()..color = CozyPalette.leafGreen.withValues(alpha: alpha),
          );
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 6.2 * s, height: 3.4 * s), iconOutline);
          canvas.restore();
        }
    }

    ParticleSystem.paintChoreSparkles(
      canvas,
      c,
      s * 0.85,
      timeSeconds,
      alphaMultiplier: alpha,
    );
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
        oldDelegate.zenMode != zenMode ||
        oldDelegate.weather != weather ||
        oldDelegate.selectedFurnitureInstanceId != selectedFurnitureInstanceId ||
        oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.daylightFactor != daylightFactor ||
        oldDelegate.tapBursts.length != tapBursts.length ||
        oldDelegate.dustPuffs.length != dustPuffs.length ||
        oldDelegate.sparkleTrails.length != sparkleTrails.length ||
        oldDelegate.itemTransforms.length != itemTransforms.length ||
        oldDelegate.isLampLit != isLampLit ||
        oldDelegate.momGridOverride != momGridOverride ||
        oldDelegate.momPose != momPose ||
        oldDelegate.momFacingLeft != momFacingLeft ||
        oldDelegate.momBubble != momBubble ||
        oldDelegate.momSparkleEyes != momSparkleEyes ||
        oldDelegate.toddlerGridOverride != toddlerGridOverride ||
        oldDelegate.toddlerPose != toddlerPose ||
        oldDelegate.toddlerFacingLeft != toddlerFacingLeft ||
        oldDelegate.toddlerBathing != toddlerBathing ||
        oldDelegate.husbandGridOverride != husbandGridOverride ||
        oldDelegate.husbandVisible != husbandVisible ||
        oldDelegate.husbandPose != husbandPose ||
        oldDelegate.husbandFacingLeft != husbandFacingLeft ||
        oldDelegate.husbandBubble != husbandBubble ||
        oldDelegate.husbandCarryingBag != husbandCarryingBag ||
        oldDelegate.husbandWearingWorkOutfit != husbandWearingWorkOutfit ||
        oldDelegate.wateredPlantIds.length != wateredPlantIds.length ||
        !oldDelegate.wateredPlantIds.containsAll(wateredPlantIds);
  }
}
