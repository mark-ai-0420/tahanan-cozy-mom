import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/iso_math.dart';
import 'package:tahanan_cozy_mom/rendering/item_sprite_registry.dart';
import 'package:tahanan_cozy_mom/rendering/lighting_overlay.dart';
import 'package:tahanan_cozy_mom/rendering/particle_system.dart';

/// Rich pastel isometric watercolor sprite renderer (with crisp vector
/// fallbacks) for every furniture piece and appliance in the catalogs.
abstract final class FurniturePainter {
  static const Set<String> _tallOneByOneItemIds = {
    'classic_fridge',
    'smart_fridge',
    'bamboo_wardrobe',
    'warm_floor_lamp',
    'bookshelf_oak',
  };

  static const Set<String> _smallTabletopAndCounterIds = {
    'table_lamp_peach',
    'bedside_amber_lamp',
    'nursery_cloud_lamp',
    'laundry_glow_lamp',
    'rice_cooker',
    'blender',
    'air_fryer',
  };

  /// True for tabletop lamps and countertop appliances that scale at ~0.56 tileW
  /// and auto-elevate onto desks, nightstands, or prep counters.
  static bool isSmallSurfaceItem(String itemId) =>
      _smallTabletopAndCounterIds.contains(itemId);

  /// Surface top height in pixels for items that support tabletop elevation.
  static double surfaceElevationFor(String itemId, double s) {
    switch (itemId) {
      case 'cozy_desk':
        return 21.5 * s;
      case 'nightstand_rattan':
        return 17.5 * s;
      case 'prep_counter':
        return 23.0 * s;
      default:
        return 0.0;
    }
  }

  /// Returns `(drawW, drawH)` honoring 90-degree rotation quarter turns.
  static (int, int) rotatedFootprint(int w, int h, int quarterTurns) {
    return (quarterTurns % 2 == 1) ? (h, w) : (w, h);
  }

  /// Paints a placed furniture piece or appliance and returns any warm
  /// [LampAnchor] emitted by it (for evening golden-amber lighting pools).
  static LampAnchor? paintItem(
    Canvas canvas,
    IsoMath iso, {
    required String iconKey,
    required String itemId,
    required double gx,
    required double gy,
    required int width,
    required int height,
    required Color primary,
    required Color accent,
    required double timeSeconds,
    int rotationQuarterTurns = 0,
    bool emitsWarmLight = false,
    bool hasLaptopOverlay = false,
    bool isSelected = false,
    bool isGhost = false,
    bool isLit = true,
    bool isWatered = false,
    double surfaceElevationPx = 0.0,
    Offset shadowOffset = Offset.zero,
    double scaleX = 1.0,
    double scaleY = 1.0,
    double hopOffsetPx = 0.0,
    double tiltRadians = 0.0,
    double breezeMultiplier = 1.0,
    ui.Image? spriteOverride,
  }) {
    final (w, h) = rotatedFootprint(width, height, rotationQuarterTurns);
    final s = iso.tileWidth / 54.0;
    final center = iso.footprintCenter(gx, gy, w, h);

    if (itemId == 'pendant_glow_lamp' && !isGhost) {
      return paintPendantOverlay(
        canvas,
        iso,
        gx: gx,
        gy: gy,
        primary: primary,
        accent: accent,
        timeSeconds: timeSeconds,
        isLit: isLit,
        isSelected: isSelected,
        rotationQuarterTurns: rotationQuarterTurns,
        breezeMultiplier: breezeMultiplier,
        spriteOverride: spriteOverride,
      );
    }

    if (isSelected && !isGhost) {
      final diamond = iso.tileDiamond(
        gx - 0.04,
        gy - 0.04,
        width: w + 0.08,
        height: h + 0.08,
        z: 1.0,
      );
      canvas.drawPath(
        diamond,
        Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28),
      );
      canvas.drawPath(
        diamond,
        Paint()
          ..color = CozyPalette.terracotta.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s,
      );
    }

    if (isGhost) {
      final pulse = 0.62 + math.sin(timeSeconds * 4.5) * 0.16;
      final bounds = _ghostLayerBounds(iso, iconKey, itemId, w, h, gx, gy, center, s);
      canvas.saveLayer(
        bounds,
        Paint()..color = Colors.white.withValues(alpha: pulse),
      );
      if (iconKey != 'wall_frame' && iconKey != 'fairy_lights') {
        final d = iso.tileDiamond(gx, gy, width: w.toDouble(), height: h.toDouble(), z: 1.5);
        canvas.drawPath(
          d,
          Paint()..color = CozyPalette.mint.withValues(alpha: 0.36),
        );
        canvas.drawPath(
          d,
          Paint()
            ..color = CozyPalette.sage.withValues(alpha: 0.92)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0 * s,
        );
      }
    }

    final hasTransform = scaleX != 1.0 ||
        scaleY != 1.0 ||
        hopOffsetPx != 0.0 ||
        tiltRadians != 0.0;
    final pivot = Offset(center.dx, center.dy + iso.tileHeight * 0.18 - surfaceElevationPx);
    if (hasTransform) {
      canvas.save();
      canvas.translate(pivot.dx, pivot.dy - hopOffsetPx);
      if (tiltRadians != 0.0) canvas.rotate(tiltRadians);
      canvas.scale(scaleX, scaleY);
      canvas.translate(-pivot.dx, -pivot.dy);
    }

    LampAnchor? anchor;
    final sprite = spriteOverride ?? ItemSpriteRegistry.instance.get(itemId);
    if (sprite != null) {
      anchor = _paintItemSprite(
        canvas,
        iso,
        sprite: sprite,
        iconKey: iconKey,
        itemId: itemId,
        gx: gx,
        gy: gy,
        w: w,
        h: h,
        center: center,
        s: s,
        timeSeconds: timeSeconds,
        rotationQuarterTurns: rotationQuarterTurns,
        emitsWarmLight: emitsWarmLight,
        hasLaptopOverlay: hasLaptopOverlay,
        isLit: isLit,
        isWatered: isWatered,
        surfaceElevationPx: surfaceElevationPx,
        shadowOffset: shadowOffset,
      );
      if (hasTransform) canvas.restore();
      if (isGhost) canvas.restore();
      return isGhost ? null : anchor;
    }

    final outline = CozyPalette.outlinePaint(strokeWidth: 1.15 * s, alpha: 0.46);
    if (surfaceElevationPx != 0.0) {
      canvas.save();
      canvas.translate(0, -surfaceElevationPx);
    }

    switch (iconKey) {
      case 'sofa':
        _drawSofa(canvas, iso, gx, gy, w, h, primary, accent, s, outline);
      case 'rattan_chair':
        _drawRattanChair(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'coffee_table':
        if (itemId == 'prep_counter') {
          _drawPrepCounter(canvas, iso, gx, gy, primary, accent, s, outline);
        } else {
          _drawCoffeeTable(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        }
      case 'desk':
        if (itemId == 'cottage_vanity') {
          _drawVanity(canvas, iso, gx, gy, primary, accent, s, outline);
        } else {
          _drawDesk(
            canvas,
            iso,
            gx,
            gy,
            primary,
            accent,
            s,
            outline,
            timeSeconds,
            withLaptop: hasLaptopOverlay,
          );
          if (hasLaptopOverlay) {
            anchor = LampAnchor(
              position: iso.tileCenter(gx, gy, z: 28 * s),
              radius: iso.tileWidth * 1.65,
              color: const Color(0xFFFFE5B9),
              strength: 0.65,
            );
          }
        }
      case 'floor_lamp':
        anchor = _drawFloorLamp(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds, isLit: isLit);
      case 'table_lamp':
        if (itemId == 'pendant_glow_lamp') {
          anchor = _drawPendantLamp(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds, isLit: isLit);
        } else {
          anchor = _drawTableLamp(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds, isLit: isLit);
        }
      case 'plant_monstera':
        _drawMonstera(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        if (isWatered) _drawWateredSheen(canvas, iso.tileCenter(gx, gy, z: 28 * s), s, timeSeconds);
      case 'plant_malunggay':
        _drawMalunggay(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        if (isWatered) _drawWateredSheen(canvas, iso.tileCenter(gx, gy, z: 28 * s), s, timeSeconds);
      case 'plant_kalamansi':
        _drawKalamansi(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        if (isWatered) _drawWateredSheen(canvas, iso.tileCenter(gx, gy, z: 28 * s), s, timeSeconds);
      case 'herb_garden':
        _drawHerbGarden(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        if (isWatered) _drawWateredSheen(canvas, iso.tileCenter(gx, gy, z: 22 * s), s, timeSeconds);
      case 'rug':
        _drawRug(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'play_mat':
        _drawPlayMat(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'bookshelf':
        _drawBookshelf(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'fridge':
        _drawFridge(canvas, iso, gx, gy, primary, accent, s, outline, itemId == 'smart_fridge');
      case 'stove':
        _drawStove(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        anchor = LampAnchor(
          position: iso.tileCenter(gx, gy, z: 24 * s),
          radius: iso.tileWidth * 1.5,
          color: const Color(0xFFFFC57C),
          strength: 0.55,
        );
      case 'dining_table':
        _drawDiningTable(canvas, iso, gx, gy, w, h, primary, accent, s, outline);
      case 'bed':
        _drawBed(canvas, iso, gx, gy, w, h, primary, accent, s, outline);
      case 'nightstand':
        _drawNightstand(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'wardrobe':
        _drawWardrobe(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'wash_basin':
        _drawWashBasin(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
      case 'toy_box':
        _drawToyBox(canvas, iso, gx, gy, primary, accent, s, outline, isHamper: itemId == 'laundry_hamper_rattan');
      case 'crib':
        _drawCrib(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'patio_table':
        _drawPatioTable(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
      case 'hammock_chair':
        _drawHammockChair(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
      case 'rice_cooker':
        _drawRiceCooker(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
      case 'blender':
        _drawBlender(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'air_fryer':
        _drawAirFryer(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'twin_tub_washer':
        _drawTwinTubWasher(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
      case 'smart_washer':
        _drawSmartWasher(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
      case 'stick_vacuum':
        _drawStickVacuum(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'dishwasher':
        _drawDishwasher(canvas, iso, gx, gy, primary, accent, s, outline);
      case 'cozy_laptop':
        _drawLaptopStandalone(canvas, iso, gx, gy, primary, accent, s, outline, timeSeconds);
        anchor = LampAnchor(
          position: iso.tileCenter(gx, gy, z: 22 * s),
          radius: iso.tileWidth * 1.5,
          color: const Color(0xFFFFE5B9),
          strength: 0.65,
        );
      case 'robo_walis':
        drawRoboWalisAt(canvas, center, iso.tileWidth, timeSeconds, primary: primary, accent: accent);
      case 'fairy_lights':
        anchor = _drawWallFairyLights(canvas, iso, gx, gy, s, timeSeconds, isLit: isLit);
      case 'wall_frame':
        _drawWallFrame(canvas, iso, gx, gy, primary, accent, s, outline);
      default:
        _drawFallbackBox(canvas, iso, gx, gy, w, h, primary, accent, s, outline);
    }

    if (surfaceElevationPx != 0.0) {
      canvas.restore();
      if (anchor != null) {
        anchor = LampAnchor(
          position: anchor.position.translate(0, -surfaceElevationPx),
          radius: anchor.radius,
          color: anchor.color,
          strength: anchor.strength,
        );
      }
    }

    if (emitsWarmLight && isLit && anchor == null) {
      anchor = LampAnchor(
        position: iso.footprintCenter(gx, gy, w, h, z: 32 * s + surfaceElevationPx),
        radius: iso.tileWidth * 2.3,
        color: CozyPalette.warmAmber,
        strength: 0.9,
      );
    }

    if (hasTransform) canvas.restore();
    if (isGhost) canvas.restore();
    return isGhost ? null : anchor;
  }

  static Rect _ghostLayerBounds(
    IsoMath iso,
    String iconKey,
    String itemId,
    int w,
    int h,
    double gx,
    double gy,
    Offset center,
    double s,
  ) {
    if (iconKey == 'rug' || iconKey == 'play_mat') {
      final span = (w + h).toDouble();
      return Rect.fromCenter(
        center: center,
        width: iso.tileWidth * span * 0.95,
        height: iso.tileHeight * span * 0.95 + 12 * s,
      );
    }
    if (iconKey == 'wall_frame' || iconKey == 'fairy_lights') {
      final wallZ = iconKey == 'fairy_lights'
          ? iso.wallHeight * 0.68
          : iso.wallHeight * 0.54;
      final wallC = iso.gridToScreen(
        (gx + w * 0.5).clamp(0.55, 5.25).toDouble(),
        0.04,
        z: wallZ,
      );
      return Rect.fromCenter(
        center: wallC,
        width: iso.tileWidth * (iconKey == 'fairy_lights' ? 2.2 : 1.2),
        height: iso.tileWidth * 1.4,
      );
    }
    if (isSmallSurfaceItem(itemId)) {
      return Rect.fromCenter(
        center: Offset(center.dx, center.dy - iso.tileHeight * 0.55),
        width: iso.tileWidth * 1.15,
        height: iso.tileWidth * 1.25,
      );
    }
    if (_tallOneByOneItemIds.contains(itemId)) {
      return Rect.fromCenter(
        center: Offset(center.dx, center.dy - iso.tileHeight * 1.15),
        width: iso.tileWidth * 1.55,
        height: iso.tileWidth * 2.25,
      );
    }
    final maxDim = math.max(w, h).toDouble();
    final minDim = math.min(w, h).toDouble();
    final widthTiles = (maxDim >= 2 && minDim >= 2)
        ? 2.4
        : (maxDim >= 2 ? 2.0 : 1.45);
    final heightTiles = (maxDim >= 2 && minDim >= 2)
        ? 2.35
        : (maxDim >= 2 ? 1.95 : 1.65);
    return Rect.fromCenter(
      center: Offset(center.dx, center.dy - iso.tileHeight * 0.85),
      width: iso.tileWidth * widthTiles,
      height: iso.tileWidth * heightTiles,
    );
  }

  /// Dedicated ceiling overlay pass rendering `pendant_glow_lamp` suspended
  /// from a brass ceiling canopy with slow pendulum breeze sway and a synced
  /// floor light pool underneath!
  static LampAnchor? paintPendantOverlay(
    Canvas canvas,
    IsoMath iso, {
    required double gx,
    required double gy,
    required Color primary,
    required Color accent,
    required double timeSeconds,
    required bool isLit,
    bool isSelected = false,
    int rotationQuarterTurns = 0,
    double breezeMultiplier = 1.0,
    ui.Image? spriteOverride,
  }) {
    final s = iso.tileWidth / 54.0;
    final floorC = iso.tileCenter(gx, gy);
    final canopyY = math.min(
      floorC.dy - 92 * s,
      iso.origin.dy - iso.wallHeight * 0.84,
    );
    final canopy = Offset(floorC.dx, canopyY);
    final swayAngle =
        math.sin(timeSeconds * 1.15 + gx * 0.7) * 0.052 * breezeMultiplier;
    final dropLen = (floorC.dy - 48 * s - canopy.dy).clamp(32.0 * s, 118.0 * s);

    if (isSelected) {
      final diamond = iso.tileDiamond(gx - 0.04, gy - 0.04, width: 1.08, height: 1.08, z: 1.0);
      canvas.drawPath(diamond, Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.25));
      canvas.drawPath(
        diamond,
        Paint()
          ..color = CozyPalette.terracotta.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s,
      );
    }

    // Subtle synced floor light pool shifting with the pendulum sway
    if (isLit) {
      final poolShiftX = math.sin(swayAngle) * 26.0 * s;
      final poolCenter = Offset(floorC.dx + poolShiftX, floorC.dy + 1.0 * s);
      final pulse = 0.94 + math.sin(timeSeconds * 2.1) * 0.06;
      canvas.drawOval(
        Rect.fromCenter(
          center: poolCenter,
          width: iso.tileWidth * 1.45 * pulse,
          height: iso.tileHeight * 1.15 * pulse,
        ),
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFE599).withValues(alpha: 0.22),
              const Color(0xFFFFCA68).withValues(alpha: 0.08),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(
            Rect.fromCenter(
              center: poolCenter,
              width: iso.tileWidth * 1.45 * pulse,
              height: iso.tileHeight * 1.15 * pulse,
            ),
          ),
      );
    }

    final sprite = spriteOverride ?? ItemSpriteRegistry.instance.get('pendant_glow_lamp');
    final dimFilter = !isLit
        ? ColorFilter.mode(
            CozyPalette.lavenderNight.withValues(alpha: 0.24),
            BlendMode.srcATop,
          )
        : null;

    // Brass ceiling canopy disc anchored above the lamp
    canvas.drawOval(
      Rect.fromCenter(center: canopy.translate(0, 1.2 * s), width: 13.0 * s, height: 5.5 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );
    canvas.drawOval(
      Rect.fromCenter(center: canopy, width: 12.0 * s, height: 5.0 * s),
      Paint()
        ..shader = LinearGradient(
          colors: [const Color(0xFFE8CA8A), const Color(0xFFB5894A)],
        ).createShader(Rect.fromCenter(center: canopy, width: 12.0 * s, height: 5.0 * s)),
    );
    canvas.drawOval(
      Rect.fromCenter(center: canopy, width: 12.0 * s, height: 5.0 * s),
      CozyPalette.outlinePaint(strokeWidth: 0.9 * s, alpha: 0.55),
    );

    canvas.save();
    canvas.translate(canopy.dx, canopy.dy);
    canvas.rotate(swayAngle);

    // Dynamic woven cord from canopy down to pendant top
    final cordPaint = Paint()
      ..color = const Color(0xFF7B5A3C).withValues(alpha: 0.78)
      ..strokeWidth = 1.6 * s
      ..strokeCap = StrokeCap.round;

    final double localBulbY;
    if (sprite != null) {
      final targetW = iso.tileWidth * 0.90;
      final aspect = sprite.width > 0 ? sprite.height / sprite.width : 1.0;
      final targetH = targetW * aspect;
      final dst = Rect.fromLTWH(
        -targetW * 0.5,
        dropLen - targetH * 0.76,
        targetW,
        targetH,
      );
      canvas.drawLine(Offset.zero, Offset(0, dst.top + 3.0 * s), cordPaint);
      localBulbY = dst.bottom - targetH * 0.12;
      if (isLit) {
        final glow = 0.88 + math.sin(timeSeconds * 2.1) * 0.08;
        canvas.drawCircle(
          Offset(0, localBulbY),
          17.5 * s,
          Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.30 * glow),
        );
      }
      _drawSpriteImage(
        canvas,
        sprite,
        dst,
        flipX: rotationQuarterTurns % 2 == 1,
        flipAxisX: 0.0,
        colorFilter: dimFilter,
      );
    } else {
      final outline = CozyPalette.outlinePaint(strokeWidth: 1.15 * s, alpha: 0.5);
      localBulbY = dropLen;
      canvas.drawLine(Offset.zero, Offset(0, localBulbY - 7 * s), cordPaint);
      if (isLit) {
        canvas.drawCircle(
          Offset(0, localBulbY),
          16 * s,
          Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28),
        );
      }
      final shadeColor = isLit ? primary : CozyPalette.darken(const Color(0xFFEAE1D5), 0.14);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, localBulbY), width: 18 * s, height: 15 * s),
        Paint()..color = shadeColor,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, localBulbY), width: 18 * s, height: 15 * s),
        outline,
      );
    }
    canvas.restore();

    if (!isLit) return null;
    // Transform local (0, localBulbY) into world coordinates matching rotate(swayAngle)
    final worldBulb = Offset(
      canopy.dx - math.sin(swayAngle) * localBulbY,
      canopy.dy + math.cos(swayAngle) * localBulbY,
    );
    return LampAnchor(
      position: worldBulb,
      radius: iso.tileWidth * 2.6,
      color: const Color(0xFFFFCF76),
      strength: 0.95,
    );
  }

  static void _drawSpriteImage(
    Canvas canvas,
    ui.Image image,
    Rect dst, {
    bool flipX = false,
    double flipAxisX = 0.0,
    ColorFilter? colorFilter,
  }) {
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final paint = Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.medium
      ..colorFilter = colorFilter;

    if (flipX) {
      canvas.save();
      canvas.translate(flipAxisX, 0);
      canvas.scale(-1, 1);
      canvas.translate(-flipAxisX, 0);
      canvas.drawImageRect(image, src, dst, paint);
      canvas.restore();
    } else {
      canvas.drawImageRect(image, src, dst, paint);
    }
  }

  static Rect _bottomAnchoredRect(
    ui.Image image,
    double targetWidth,
    Offset bottomCenter,
  ) {
    final aspect = image.width > 0 ? image.height / image.width : 1.0;
    final targetHeight = targetWidth * aspect;
    return Rect.fromLTWH(
      bottomCenter.dx - targetWidth * 0.5,
      bottomCenter.dy - targetHeight,
      targetWidth,
      targetHeight,
    );
  }

  static LampAnchor? _paintItemSprite(
    Canvas canvas,
    IsoMath iso, {
    required ui.Image sprite,
    required String iconKey,
    required String itemId,
    required double gx,
    required double gy,
    required int w,
    required int h,
    required Offset center,
    required double s,
    required double timeSeconds,
    required int rotationQuarterTurns,
    required bool emitsWarmLight,
    required bool hasLaptopOverlay,
    required bool isLit,
    required bool isWatered,
    required double surfaceElevationPx,
    required Offset shadowOffset,
  }) {
    final flipX = rotationQuarterTurns % 2 == 1;
    final isLamp = emitsWarmLight ||
        iconKey == 'floor_lamp' ||
        iconKey == 'table_lamp' ||
        iconKey == 'fairy_lights';
    final dimFilter = (isLamp && !isLit)
        ? ColorFilter.mode(
            CozyPalette.lavenderNight.withValues(alpha: 0.24),
            BlendMode.srcATop,
          )
        : null;

    // 1. Flat rugs & play mats: preserve 2:1 isometric aspect inside square canvases.
    if (iconKey == 'rug' || iconKey == 'play_mat') {
      final span = w + h;
      final factor = iconKey == 'rug' ? 0.72 : 0.64;
      final targetW = iso.tileWidth * span * factor;
      final aspect = sprite.width > 0 ? sprite.height / sprite.width : 1.0;
      final targetH = targetW * aspect;
      final dst = Rect.fromCenter(center: center, width: targetW, height: targetH);
      _drawSpriteImage(canvas, sprite, dst, flipX: flipX, flipAxisX: center.dx);
      return null;
    }

    // 2. Wall-mounted frames & fairy lights anchored along the back wall.
    if (iconKey == 'wall_frame' || iconKey == 'fairy_lights') {
      final wallZ = iconKey == 'fairy_lights'
          ? iso.wallHeight * 0.68
          : iso.wallHeight * 0.54;
      final wallCenter = iso.gridToScreen(
        (gx + w * 0.5).clamp(0.55, 5.25).toDouble(),
        0.04,
        z: wallZ,
      );
      if (iconKey == 'fairy_lights') {
        final targetW = iso.tileWidth * 1.9;
        final aspect = sprite.width > 0 ? sprite.height / sprite.width : 1.0;
        final dst = Rect.fromCenter(
          center: wallCenter,
          width: targetW,
          height: targetW * aspect,
        );
        _drawSpriteImage(
          canvas,
          sprite,
          dst,
          flipX: flipX,
          flipAxisX: wallCenter.dx,
          colorFilter: dimFilter,
        );
        if (isLit) {
          for (var i = 0; i < 6; i++) {
            final t = i / 5.0;
            final bx = dst.left + dst.width * (0.12 + t * 0.76);
            final sag = math.sin(t * math.pi) * dst.height * 0.18;
            final by = dst.top + dst.height * 0.34 + sag;
            final tw = 0.75 + math.sin(timeSeconds * 3.2 + i * 1.3) * 0.25;
            canvas.drawCircle(
              Offset(bx, by),
              6.5 * s * tw,
              Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28 * tw),
            );
            canvas.drawCircle(
              Offset(bx, by),
              2.2 * s,
              Paint()..color = CozyPalette.capizGlow.withValues(alpha: 0.92),
            );
          }
          return LampAnchor(
            position: wallCenter,
            radius: iso.tileWidth * 2.4,
            color: CozyPalette.warmAmber,
            strength: 0.85,
          );
        }
        return null;
      }

      final targetW = iso.tileWidth * 0.92;
      final aspect = sprite.width > 0 ? sprite.height / sprite.width : 1.0;
      final dst = Rect.fromCenter(
        center: wallCenter,
        width: targetW,
        height: targetW * aspect,
      );
      _drawSpriteImage(canvas, sprite, dst, flipX: flipX, flipAxisX: wallCenter.dx);
      return null;
    }

    // 3. Upright furniture, plants, tabletop lamps & appliances using category scale tiers.
    final maxDim = math.max(w, h);
    final minDim = math.min(w, h);
    final double targetW;
    if (isSmallSurfaceItem(itemId)) {
      targetW = iso.tileWidth * 0.56;
    } else if (maxDim >= 2 && minDim >= 2) {
      targetW = iso.tileWidth * 1.95;
    } else if (maxDim >= 2) {
      targetW = iso.tileWidth * 1.55;
    } else if (_tallOneByOneItemIds.contains(itemId)) {
      targetW = iso.tileWidth * 1.18;
    } else {
      targetW = iso.tileWidth * 1.05;
    }

    // Standalone laptop sits on a cozy desk surface if the desk sprite exists.
    if (iconKey == 'cozy_laptop') {
      final deskSprite = ItemSpriteRegistry.instance.get('cozy_desk');
      if (deskSprite != null) {
        final deskAnchor = Offset(center.dx, center.dy + iso.tileHeight * 0.18);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(
              center.dx + shadowOffset.dx,
              center.dy + iso.tileHeight * 0.05 + shadowOffset.dy,
            ),
            width: iso.tileWidth * 0.82,
            height: iso.tileHeight * 0.62,
          ),
          Paint()..color = CozyPalette.shadowSoft,
        );
        final deskDst = _bottomAnchoredRect(deskSprite, iso.tileWidth * 1.05, deskAnchor);
        _drawSpriteImage(canvas, deskSprite, deskDst, flipX: flipX, flipAxisX: center.dx);
        final laptopAnchor = Offset(center.dx, center.dy - 21 * s);
        final laptopDst = _bottomAnchoredRect(sprite, iso.tileWidth * 0.56, laptopAnchor);
        final screenCenter = Offset(laptopDst.center.dx, laptopDst.top + laptopDst.height * 0.36);
        canvas.drawCircle(
          screenCenter,
          12 * s,
          Paint()..color = const Color(0xFFFFE5B9).withValues(alpha: 0.24),
        );
        _drawSpriteImage(canvas, sprite, laptopDst, flipX: flipX, flipAxisX: center.dx);
        return LampAnchor(
          position: screenCenter,
          radius: iso.tileWidth * 1.55,
          color: const Color(0xFFFFE5B9),
          strength: 0.65,
        );
      }
    }

    // Contact shadow: tight micro-shadow when elevated on tabletop, directional grounded shadow on floor.
    if (surfaceElevationPx > 0.0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy - surfaceElevationPx + 3.0 * s),
          width: targetW * 0.72,
          height: iso.tileHeight * 0.28,
        ),
        Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.16),
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            center.dx + shadowOffset.dx,
            center.dy + iso.tileHeight * 0.05 + shadowOffset.dy,
          ),
          width: targetW * 0.72,
          height: iso.tileHeight * (0.48 + (maxDim - 1) * 0.32),
        ),
        Paint()..color = CozyPalette.shadowSoft,
      );
    }

    final bottomAnchor = Offset(
      center.dx,
      center.dy + iso.tileHeight * 0.18 - surfaceElevationPx,
    );
    final dst = _bottomAnchoredRect(sprite, targetW, bottomAnchor);

    // Subtle warm halo behind lit lamps before drawing sprite.
    Offset? lampShadeCenter;
    if (isLamp && isLit) {
      lampShadeCenter = Offset(
        dst.center.dx,
        dst.top + dst.height * (iconKey == 'floor_lamp' ? 0.22 : 0.34),
      );
      final glow = 0.88 + math.sin(timeSeconds * 2.1) * 0.08;
      canvas.drawCircle(
        lampShadeCenter,
        (iconKey == 'floor_lamp' ? 19 : 13.5) * s,
        Paint()..color = _lampTintFor(itemId).withValues(alpha: 0.28 * glow),
      );
    }

    _drawSpriteImage(
      canvas,
      sprite,
      dst,
      flipX: flipX,
      flipAxisX: center.dx,
      colorFilter: dimFilter,
    );

    LampAnchor? anchor;
    if (isLamp && isLit) {
      anchor = LampAnchor(
        position: lampShadeCenter ??
            Offset(dst.center.dx, dst.top + dst.height * 0.28),
        radius: iso.tileWidth * (iconKey == 'floor_lamp' && !isSmallSurfaceItem(itemId) ? 2.7 : 2.15),
        color: _lampTintFor(itemId),
        strength: iconKey == 'floor_lamp' && !isSmallSurfaceItem(itemId) ? 1.0 : 0.88,
      );
    } else if (iconKey == 'stove') {
      ParticleSystem.paintSteam(
        canvas,
        Offset(dst.center.dx - 2 * s, dst.top + dst.height * 0.24),
        s * 0.70,
        timeSeconds,
        count: 3,
      );
      anchor = LampAnchor(
        position: iso.tileCenter(gx, gy, z: 24 * s),
        radius: iso.tileWidth * 1.5,
        color: const Color(0xFFFFC57C),
        strength: 0.55,
      );
    } else if (hasLaptopOverlay && itemId == 'cozy_desk') {
      final laptopSprite = ItemSpriteRegistry.instance.get('cozy_laptop');
      final laptopBase = Offset(center.dx, center.dy - 21 * s);
      if (laptopSprite != null) {
        final laptopDst = _bottomAnchoredRect(
          laptopSprite,
          iso.tileWidth * 0.56,
          laptopBase,
        );
        _drawSpriteImage(canvas, laptopSprite, laptopDst);
      } else {
        _drawMiniLaptopOnSurface(
          canvas,
          iso.tileCenter(gx, gy, z: 26 * s),
          s,
          CozyPalette.outlinePaint(strokeWidth: 1.15 * s, alpha: 0.46),
          timeSeconds,
        );
      }
      anchor = LampAnchor(
        position: iso.tileCenter(gx, gy, z: 28 * s),
        radius: iso.tileWidth * 1.65,
        color: const Color(0xFFFFE5B9),
        strength: 0.65,
      );
    }

    if (iconKey == 'rice_cooker' || iconKey == 'coffee_table' || iconKey == 'patio_table') {
      ParticleSystem.paintSteam(
        canvas,
        Offset(dst.center.dx, dst.top + dst.height * 0.16),
        s * 0.46,
        timeSeconds,
        count: 2,
      );
    }

    if (isWatered) {
      _drawWateredSheen(
        canvas,
        Offset(dst.center.dx, dst.top + dst.height * 0.36),
        s,
        timeSeconds,
        plantBounds: dst,
      );
    }

    return anchor;
  }

  static Color _lampTintFor(String itemId) {
    switch (itemId) {
      case 'table_lamp_peach':
        return const Color(0xFFFFC7A2);
      case 'nursery_cloud_lamp':
        return const Color(0xFFFFE8B5);
      case 'bedside_amber_lamp':
        return const Color(0xFFFFC478);
      case 'laundry_glow_lamp':
        return const Color(0xFFFFE0B2);
      default:
        return CozyPalette.warmAmber;
    }
  }

  /// Standalone helper so Robo-Walis can patrol gently across open floor tiles.
  static void drawRoboWalisAt(
    Canvas canvas,
    Offset center,
    double tileW,
    double timeSeconds, {
    Color primary = const Color(0xFFF7EFE5),
    Color accent = const Color(0xFFD9A773),
    ui.Image? spriteOverride,
  }) {
    final s = tileW / 54.0;
    // Gentle patrolling clean-floor sparkle wake
    final wakeAlpha = (0.32 + math.sin(timeSeconds * 4.2) * 0.18).clamp(0.15, 0.55);
    ParticleSystem.paintSparkle(
      canvas,
      Offset(center.dx - 11 * s, center.dy + 3 * s),
      2.6 * s,
      CozyPalette.mint.withValues(alpha: wakeAlpha),
    );
    final sprite = spriteOverride ?? ItemSpriteRegistry.instance.get('robo_walis');
    if (sprite != null) {
      final bob = math.sin(timeSeconds * 7.5) * 0.9 * s;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + 2.5 * s),
          width: 24 * s,
          height: 11 * s,
        ),
        Paint()..color = CozyPalette.shadowSoft,
      );
      final dst = _bottomAnchoredRect(
        sprite,
        tileW * 0.62,
        Offset(center.dx, center.dy + 6 * s + bob),
      );
      _drawSpriteImage(canvas, sprite, dst);
      return;
    }

    final outline = CozyPalette.outlinePaint(strokeWidth: 1.1 * s, alpha: 0.5);
    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Soft shadow
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, 2.5 * s), width: 22 * s, height: 11 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );

    // Tiny broom whiskers sweeping
    final whisk = math.sin(timeSeconds * 8.0) * 1.4 * s;
    final wPaint = CozyPalette.outlinePaint(strokeWidth: 1.2 * s, alpha: 0.65);
    canvas.drawLine(Offset(-8 * s, 2 * s), Offset(-12 * s, 4 * s + whisk), wPaint);
    canvas.drawLine(Offset(8 * s, 2 * s), Offset(12 * s, 4 * s - whisk), wPaint);

    // Disc side body
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, -1 * s), width: 20 * s, height: 10 * s),
      Paint()..color = CozyPalette.darken(primary, 0.14),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, -1 * s), width: 20 * s, height: 10 * s),
      outline,
    );

    // Disc top lid
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, -3.5 * s), width: 20 * s, height: 9.5 * s),
      Paint()..color = primary,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, -3.5 * s), width: 20 * s, height: 9.5 * s),
      outline,
    );

    // Accent rattan-gold center ring
    canvas.drawOval(
      Rect.fromCenter(center: Offset(0, -3.5 * s), width: 10 * s, height: 4.8 * s),
      Paint()..color = accent,
    );

    // Tiny happy glowing LED eyes
    final glow = 0.7 + math.sin(timeSeconds * 3.0) * 0.3;
    canvas.drawCircle(
      Offset(-2.5 * s, -3.5 * s),
      1.1 * s,
      Paint()..color = CozyPalette.mint.withValues(alpha: glow),
    );
    canvas.drawCircle(
      Offset(2.5 * s, -3.5 * s),
      1.1 * s,
      Paint()..color = CozyPalette.mint.withValues(alpha: glow),
    );

    canvas.restore();
  }

  /// Helper for box drawing with consistent top-light/left-mid/right-shade faces.
  static void _drawBox(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    double w,
    double h,
    double zBase,
    double zHeight,
    Color baseColor,
    Paint outline, {
    Color? topColor,
    Color? leftColor,
    Color? rightColor,
  }) {
    final top = iso.boxTop(gx, gy, w, h, zBase, zHeight);
    final left = iso.boxLeftFace(gx, gy, w, h, zBase, zHeight);
    final right = iso.boxRightFace(gx, gy, w, h, zBase, zHeight);

    canvas.drawPath(left, Paint()..color = leftColor ?? CozyPalette.darken(baseColor, 0.08));
    canvas.drawPath(left, outline);
    canvas.drawPath(right, Paint()..color = rightColor ?? CozyPalette.darken(baseColor, 0.16));
    canvas.drawPath(right, outline);
    canvas.drawPath(top, Paint()..color = topColor ?? CozyPalette.lighten(baseColor, 0.06));
    canvas.drawPath(top, outline);
  }

  static void _drawShadowDiamond(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    double w,
    double h,
  ) {
    canvas.drawPath(
      iso.tileDiamond(gx + 0.06, gy + 0.08, width: w - 0.06, height: h - 0.06, z: 0.4),
      Paint()..color = CozyPalette.shadowSoft,
    );
  }

  static void _drawSofa(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    int w,
    int h,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx, gy, w.toDouble(), h.toDouble());
    // Wooden legs base
    _drawBox(canvas, iso, gx + 0.06, gy + 0.08, w - 0.12, h - 0.16, 0, 4 * s, accent, outline);
    // Seat cushion
    _drawBox(canvas, iso, gx + 0.05, gy + 0.08, w - 0.10, h - 0.16, 4 * s, 10 * s, primary, outline);
    // Backrest (aligned along back edge depending on orientation)
    if (w >= h) {
      _drawBox(canvas, iso, gx + 0.05, gy + 0.05, w - 0.10, 0.28, 13 * s, 15 * s, primary, outline);
      // Armrests
      _drawBox(canvas, iso, gx + 0.04, gy + 0.12, 0.18, h - 0.20, 12 * s, 8 * s, accent, outline);
      _drawBox(canvas, iso, gx + w - 0.22, gy + 0.12, 0.18, h - 0.20, 12 * s, 8 * s, accent, outline);
      // Throw pillows
      final p1 = iso.gridToScreen(gx + 0.45, gy + 0.42, z: 19 * s);
      final p2 = iso.gridToScreen(gx + w - 0.45, gy + 0.42, z: 19 * s);
      _drawPillow(canvas, p1, 6.2 * s, CozyPalette.blush, outline);
      _drawPillow(canvas, p2, 6.2 * s, CozyPalette.sageLight, outline);
    } else {
      _drawBox(canvas, iso, gx + 0.05, gy + 0.05, 0.28, h - 0.10, 13 * s, 15 * s, primary, outline);
      _drawBox(canvas, iso, gx + 0.12, gy + 0.04, w - 0.20, 0.18, 12 * s, 8 * s, accent, outline);
      _drawBox(canvas, iso, gx + 0.12, gy + h - 0.22, w - 0.20, 0.18, 12 * s, 8 * s, accent, outline);
      final p1 = iso.gridToScreen(gx + 0.42, gy + 0.55, z: 19 * s);
      final p2 = iso.gridToScreen(gx + 0.42, gy + h - 0.55, z: 19 * s);
      _drawPillow(canvas, p1, 6.2 * s, CozyPalette.blush, outline);
      _drawPillow(canvas, p2, 6.2 * s, CozyPalette.sageLight, outline);
    }
  }

  static void _drawPillow(Canvas canvas, Offset c, double r, Color color, Paint outline) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: r * 1.65, height: r * 1.35),
      Radius.circular(r * 0.45),
    );
    canvas.drawRRect(rect, Paint()..color = color);
    canvas.drawRRect(rect, outline);
  }

  static void _drawRattanChair(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.1, gy + 0.1, 0.8, 0.8);
    _drawBox(canvas, iso, gx + 0.18, gy + 0.18, 0.64, 0.64, 0, 5 * s, accent, outline);
    _drawBox(canvas, iso, gx + 0.16, gy + 0.16, 0.68, 0.68, 5 * s, 9 * s, primary, outline);
    _drawBox(canvas, iso, gx + 0.14, gy + 0.12, 0.72, 0.22, 13 * s, 14 * s, accent, outline);
    _drawPillow(canvas, iso.tileCenter(gx, gy, z: 17 * s), 5.2 * s, CozyPalette.cream, outline);
  }

  static void _drawCoffeeTable(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.12, gy + 0.12, 0.76, 0.76);
    // Tiny legs
    final legCenters = [
      iso.gridToScreen(gx + 0.2, gy + 0.2),
      iso.gridToScreen(gx + 0.8, gy + 0.2),
      iso.gridToScreen(gx + 0.2, gy + 0.8),
      iso.gridToScreen(gx + 0.8, gy + 0.8),
    ];
    for (final lc in legCenters) {
      canvas.drawLine(lc, Offset(lc.dx, lc.dy - 10 * s), outline..strokeWidth = 2.0 * s);
    }
    outline.strokeWidth = 1.15 * s;
    _drawBox(canvas, iso, gx + 0.12, gy + 0.12, 0.76, 0.76, 10 * s, 4 * s, primary, outline);
    // Steaming ceramic teacup sitting on top!
    final cup = iso.tileCenter(gx, gy, z: 17 * s);
    final cupRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: cup, width: 8 * s, height: 6.5 * s),
      Radius.circular(2.0 * s),
    );
    canvas.drawRRect(cupRect, Paint()..color = CozyPalette.cream);
    canvas.drawRRect(cupRect, outline);
    ParticleSystem.paintSteam(canvas, Offset(cup.dx, cup.dy - 3 * s), s * 0.55, timeSeconds, count: 2);
  }

  static void _drawPrepCounter(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.04, 0.92, 0.92);
    _drawBox(canvas, iso, gx + 0.05, gy + 0.05, 0.90, 0.88, 0, 22 * s, CozyPalette.cream, outline);
    _drawBox(canvas, iso, gx + 0.02, gy + 0.02, 0.96, 0.94, 22 * s, 4.5 * s, primary, outline);
    // Wooden chopping board + cute kalamansi & tomato dots
    _drawBox(canvas, iso, gx + 0.22, gy + 0.26, 0.44, 0.36, 26.5 * s, 1.8 * s, accent, outline);
    final tPos = iso.gridToScreen(gx + 0.72, gy + 0.34, z: 28 * s);
    canvas.drawCircle(tPos, 2.8 * s, Paint()..color = const Color(0xFFE67D6D));
    canvas.drawCircle(Offset(tPos.dx - 5 * s, tPos.dy + 3 * s), 2.1 * s, Paint()..color = const Color(0xFF8BC17D));
  }

  static void _drawDesk(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds, {
    bool withLaptop = false,
  }) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.06, 0.92, 0.88);
    // Desk pedestal legs
    _drawBox(canvas, iso, gx + 0.08, gy + 0.14, 0.20, 0.70, 0, 21 * s, accent, outline);
    _drawBox(canvas, iso, gx + 0.72, gy + 0.14, 0.20, 0.70, 0, 21 * s, accent, outline);
    // Tabletop
    _drawBox(canvas, iso, gx + 0.02, gy + 0.08, 0.96, 0.82, 21 * s, 4.5 * s, primary, outline);

    if (withLaptop) {
      _drawMiniLaptopOnSurface(canvas, iso.tileCenter(gx, gy, z: 26 * s), s, outline, timeSeconds);
    } else {
      // Cute notebook + pencil cup
      _drawBox(canvas, iso, gx + 0.28, gy + 0.30, 0.38, 0.30, 25.5 * s, 1.8 * s, CozyPalette.blush, outline);
      final cup = iso.gridToScreen(gx + 0.78, gy + 0.32, z: 29 * s);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: cup, width: 5 * s, height: 6.5 * s),
          Radius.circular(1.2 * s),
        ),
        Paint()..color = CozyPalette.sageLight,
      );
    }
  }

  static void _drawMiniLaptopOnSurface(
    Canvas canvas,
    Offset center,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    // Base keyboard plate
    final base = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(center.dx, center.dy + 1 * s), width: 20 * s, height: 7 * s),
      Radius.circular(1.8 * s),
    );
    canvas.drawRRect(base, Paint()..color = const Color(0xFFF3DDD6));
    canvas.drawRRect(base, outline);

    // Open tilted pastel laptop lid glowing warmly
    final screen = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(center.dx, center.dy - 8.5 * s), width: 19 * s, height: 13 * s),
      Radius.circular(2.2 * s),
    );
    canvas.drawRRect(screen, Paint()..color = const Color(0xFFE7BFC2));
    canvas.drawRRect(screen, outline);

    final glow = 0.85 + math.sin(timeSeconds * 3.0) * 0.12;
    final lcd = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(center.dx, center.dy - 8.5 * s), width: 15.5 * s, height: 9.8 * s),
      Radius.circular(1.2 * s),
    );
    canvas.drawRRect(
      lcd,
      Paint()..color = const Color(0xFFFFF4DE).withValues(alpha: glow),
    );
    // Tiny mini UI bars on screen
    canvas.drawLine(
      Offset(center.dx - 5.5 * s, center.dy - 10.5 * s),
      Offset(center.dx + 4.5 * s, center.dy - 10.5 * s),
      Paint()
        ..color = CozyPalette.sage
        ..strokeWidth = 1.6 * s,
    );
    canvas.drawLine(
      Offset(center.dx - 5.5 * s, center.dy - 7.5 * s),
      Offset(center.dx + 2.0 * s, center.dy - 7.5 * s),
      Paint()
        ..color = CozyPalette.peach
        ..strokeWidth = 1.6 * s,
    );
  }

  static void _drawVanity(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawDesk(canvas, iso, gx, gy, primary, accent, s, outline, 0);
    final mirrorCenter = iso.tileCenter(gx, gy, z: 38 * s);
    canvas.drawOval(
      Rect.fromCenter(center: mirrorCenter, width: 18 * s, height: 22 * s),
      Paint()..color = accent,
    );
    canvas.drawOval(
      Rect.fromCenter(center: mirrorCenter, width: 18 * s, height: 22 * s),
      outline,
    );
    canvas.drawOval(
      Rect.fromCenter(center: mirrorCenter, width: 13.5 * s, height: 17.5 * s),
      Paint()..color = const Color(0xFFEAF6FA),
    );
  }

  static LampAnchor? _drawFloorLamp(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds, {
    bool isLit = true,
  }) {
    final base = iso.tileCenter(gx, gy);
    canvas.drawOval(
      Rect.fromCenter(center: base, width: 18 * s, height: 9 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx, base.dy - 1 * s), width: 14 * s, height: 7 * s),
      Paint()..color = accent,
    );
    canvas.drawLine(
      Offset(base.dx, base.dy - 2 * s),
      Offset(base.dx, base.dy - 44 * s),
      CozyPalette.outlinePaint(strokeWidth: 2.6 * s, alpha: 0.72),
    );

    final shadeCenter = Offset(base.dx, base.dy - 47 * s);
    if (isLit) {
      final glow = 0.88 + math.sin(timeSeconds * 2.1) * 0.08;
      // Soft luminous halo behind shade
      canvas.drawCircle(
        shadeCenter,
        18 * s,
        Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28 * glow),
      );
    }
    final shadeColor = isLit ? primary : CozyPalette.darken(const Color(0xFFEAE1D5), 0.14);
    final shade = Path()
      ..moveTo(shadeCenter.dx - 8 * s, shadeCenter.dy - 8 * s)
      ..lineTo(shadeCenter.dx + 8 * s, shadeCenter.dy - 8 * s)
      ..lineTo(shadeCenter.dx + 12 * s, shadeCenter.dy + 7 * s)
      ..lineTo(shadeCenter.dx - 12 * s, shadeCenter.dy + 7 * s)
      ..close();
    canvas.drawPath(shade, Paint()..color = shadeColor);
    canvas.drawPath(shade, outline);

    if (!isLit) return null;
    return LampAnchor(
      position: shadeCenter,
      radius: iso.tileWidth * 2.7,
      color: CozyPalette.warmAmber,
      strength: 1.0,
    );
  }

  static LampAnchor? _drawTableLamp(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds, {
    bool isLit = true,
  }) {
    final base = iso.tileCenter(gx, gy);
    canvas.drawOval(
      Rect.fromCenter(center: base, width: 15 * s, height: 7.5 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );
    // Ceramic round base
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx, base.dy - 6 * s), width: 12 * s, height: 11 * s),
      Paint()..color = accent,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx, base.dy - 6 * s), width: 12 * s, height: 11 * s),
      outline,
    );
    final shadeCenter = Offset(base.dx, base.dy - 17 * s);
    if (isLit) {
      canvas.drawCircle(
        shadeCenter,
        14 * s,
        Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.25),
      );
    }
    final shadeColor = isLit ? primary : CozyPalette.darken(const Color(0xFFEAE1D5), 0.14);
    final shade = Path()
      ..moveTo(shadeCenter.dx - 6.5 * s, shadeCenter.dy - 6 * s)
      ..lineTo(shadeCenter.dx + 6.5 * s, shadeCenter.dy - 6 * s)
      ..lineTo(shadeCenter.dx + 10 * s, shadeCenter.dy + 5.5 * s)
      ..lineTo(shadeCenter.dx - 10 * s, shadeCenter.dy + 5.5 * s)
      ..close();
    canvas.drawPath(shade, Paint()..color = shadeColor);
    canvas.drawPath(shade, outline);

    if (!isLit) return null;
    return LampAnchor(
      position: shadeCenter,
      radius: iso.tileWidth * 2.25,
      color: CozyPalette.warmAmber,
      strength: 0.9,
    );
  }

  static LampAnchor? _drawPendantLamp(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds, {
    bool isLit = true,
  }) {
    final floorC = iso.tileCenter(gx, gy);
    final sway = math.sin(timeSeconds * 1.4) * 2.0 * s;
    final bulb = Offset(floorC.dx + sway, floorC.dy - 58 * s);
    canvas.drawLine(
      Offset(floorC.dx, floorC.dy - 88 * s),
      Offset(bulb.dx, bulb.dy - 7 * s),
      CozyPalette.outlinePaint(strokeWidth: 1.4 * s, alpha: 0.5),
    );
    if (isLit) {
      canvas.drawCircle(
        bulb,
        16 * s,
        Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.28),
      );
    }
    final shadeColor = isLit ? primary : CozyPalette.darken(const Color(0xFFEAE1D5), 0.14);
    canvas.drawOval(
      Rect.fromCenter(center: bulb, width: 18 * s, height: 15 * s),
      Paint()..color = shadeColor,
    );
    canvas.drawOval(
      Rect.fromCenter(center: bulb, width: 18 * s, height: 15 * s),
      outline,
    );
    if (!isLit) return null;
    return LampAnchor(
      position: bulb,
      radius: iso.tileWidth * 2.6,
      color: CozyPalette.warmAmber,
      strength: 0.95,
    );
  }

  static void _drawPot(
    Canvas canvas,
    Offset base,
    double s,
    Color potColor,
    Paint outline,
  ) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx, base.dy + 1 * s), width: 18 * s, height: 9 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );
    final pot = Path()
      ..moveTo(base.dx - 7.5 * s, base.dy - 12 * s)
      ..lineTo(base.dx + 7.5 * s, base.dy - 12 * s)
      ..lineTo(base.dx + 5.8 * s, base.dy)
      ..quadraticBezierTo(base.dx, base.dy + 2.5 * s, base.dx - 5.8 * s, base.dy)
      ..close();
    canvas.drawPath(pot, Paint()..color = potColor);
    canvas.drawPath(pot, outline);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx, base.dy - 12 * s), width: 15.5 * s, height: 5.5 * s),
      Paint()..color = CozyPalette.darken(potColor, 0.18),
    );
  }

  static void _drawMonstera(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final base = iso.tileCenter(gx, gy);
    final sway = math.sin(timeSeconds * 1.6 + gx) * 1.8 * s;
    _drawPot(canvas, base, s, accent, outline);
    final leaves = [
      (Offset(-10 * s + sway, -24 * s), -0.45, 11 * s),
      (Offset(9 * s + sway * 0.8, -26 * s), 0.48, 11.5 * s),
      (Offset(0 + sway * 1.1, -33 * s), 0.05, 12.5 * s),
    ];
    for (final (off, angle, r) in leaves) {
      canvas.drawLine(
        Offset(base.dx, base.dy - 12 * s),
        base + off,
        CozyPalette.outlinePaint(strokeWidth: 1.6 * s, alpha: 0.65),
      );
      canvas.save();
      canvas.translate(base.dx + off.dx, base.dy + off.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 1.15, height: r * 1.35),
        Paint()..color = primary,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 1.15, height: r * 1.35),
        outline,
      );
      canvas.restore();
    }
  }

  static void _drawMalunggay(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final base = iso.tileCenter(gx, gy);
    final sway = math.sin(timeSeconds * 2.0 + gy) * 1.6 * s;
    _drawPot(canvas, base, s * 0.92, accent, outline);
    // Feathery malunggay sprig clusters
    final stem = Path()
      ..moveTo(base.dx, base.dy - 11 * s)
      ..quadraticBezierTo(base.dx + sway, base.dy - 24 * s, base.dx + sway * 1.2, base.dy - 36 * s);
    canvas.drawPath(stem, CozyPalette.outlinePaint(strokeWidth: 1.6 * s, alpha: 0.7));
    for (var i = 0; i < 6; i++) {
      final y = -16 * s - i * 3.4 * s;
      final spread = (7 - i * 0.7) * s;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(base.dx - spread + sway * 0.7, base.dy + y), width: 6.5 * s, height: 3.4 * s),
        Paint()..color = primary,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(base.dx + spread + sway * 0.7, base.dy + y), width: 6.5 * s, height: 3.4 * s),
        Paint()..color = CozyPalette.lighten(primary, 0.06),
      );
    }
    canvas.drawCircle(
      Offset(base.dx + sway * 1.2, base.dy - 36 * s),
      3.5 * s,
      Paint()..color = primary,
    );
  }

  static void _drawKalamansi(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final base = iso.tileCenter(gx, gy);
    final sway = math.sin(timeSeconds * 1.7) * 1.3 * s;
    _drawPot(canvas, base, s, CozyPalette.terracotta, outline);
    canvas.drawLine(
      Offset(base.dx, base.dy - 11 * s),
      Offset(base.dx, base.dy - 27 * s),
      CozyPalette.outlinePaint(strokeWidth: 2.5 * s, alpha: 0.7),
    );
    // Lush round canopy
    final c = Offset(base.dx + sway, base.dy - 30 * s);
    canvas.drawCircle(Offset(c.dx - 7 * s, c.dy + 3 * s), 8 * s, Paint()..color = primary);
    canvas.drawCircle(Offset(c.dx + 7 * s, c.dy + 3 * s), 8 * s, Paint()..color = primary);
    canvas.drawCircle(Offset(c.dx, c.dy - 4 * s), 9.5 * s, Paint()..color = CozyPalette.lighten(primary, 0.06));
    // Bright golden kalamansi fruits
    for (final off in [Offset(-5 * s, 2 * s), Offset(5 * s, 0), Offset(-1 * s, -6 * s)]) {
      canvas.drawCircle(c + off, 2.5 * s, Paint()..color = accent);
      canvas.drawCircle(c + off, 2.5 * s, outline);
    }
  }

  static void _drawHerbGarden(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.05, gy + 0.1, 0.9, 0.8);
    _drawBox(canvas, iso, gx + 0.08, gy + 0.14, 0.84, 0.72, 0, 14 * s, accent, outline);
    // Soil top
    canvas.drawPath(
      iso.tileDiamond(gx + 0.14, gy + 0.20, width: 0.72, height: 0.60, z: 14.2 * s),
      Paint()..color = const Color(0xFF8C6952),
    );
    for (var i = 0; i < 4; i++) {
      final p = iso.gridToScreen(gx + 0.28 + (i % 2) * 0.34, gy + 0.34 + (i ~/ 2) * 0.26, z: 18 * s);
      final bob = math.sin(timeSeconds * 2.2 + i) * 1.1 * s;
      canvas.drawCircle(Offset(p.dx + bob, p.dy), 5.5 * s, Paint()..color = primary);
      canvas.drawCircle(Offset(p.dx + bob, p.dy - 2 * s), 3.6 * s, Paint()..color = CozyPalette.lighten(primary, 0.08));
    }
  }

  static void _drawRug(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    final outer = iso.tileDiamond(gx - 0.18, gy - 0.18, width: 1.36, height: 1.36, z: 0.8);
    final inner = iso.tileDiamond(gx - 0.04, gy - 0.04, width: 1.08, height: 1.08, z: 0.9);
    canvas.drawPath(outer, Paint()..color = primary);
    canvas.drawPath(outer, outline);
    canvas.drawPath(inner, Paint()..color = accent.withValues(alpha: 0.45));
    canvas.drawPath(
      inner,
      Paint()
        ..color = accent.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s,
    );
  }

  static void _drawPlayMat(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    final mat = iso.tileDiamond(gx - 0.08, gy - 0.08, width: 1.16, height: 1.16, z: 1.0);
    canvas.drawPath(mat, Paint()..color = primary);
    canvas.drawPath(mat, outline);
    // Cute pastel inner circle & two tiny blocks
    final c = iso.tileCenter(gx, gy, z: 1.2);
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 28 * s, height: 14 * s),
      Paint()..color = accent.withValues(alpha: 0.35),
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(c.dx - 5 * s, c.dy - 2 * s), width: 6 * s, height: 6 * s),
      Paint()..color = CozyPalette.goldStar,
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset(c.dx + 4 * s, c.dy), width: 6 * s, height: 6 * s),
      Paint()..color = CozyPalette.blush,
    );
  }

  static void _drawBookshelf(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.06, gy + 0.06, 0.88, 0.65);
    _drawBox(canvas, iso, gx + 0.08, gy + 0.08, 0.84, 0.42, 0, 46 * s, primary, outline);
    // Little colorful book spines on left front face
    final shelfColors = [CozyPalette.blush, accent, CozyPalette.skyBlue, CozyPalette.peach];
    for (var row = 0; row < 3; row++) {
      final z = 8 * s + row * 12 * s;
      for (var b = 0; b < 4; b++) {
        final p = iso.gridToScreen(gx + 0.16 + b * 0.17, gy + 0.50, z: z);
        canvas.drawRect(
          Rect.fromLTWH(p.dx, p.dy - 8 * s, 5.2 * s, 8.2 * s),
          Paint()..color = shelfColors[(row + b) % shelfColors.length],
        );
      }
    }
  }

  static void _drawFridge(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    bool isSmart,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.05, gy + 0.05, 0.90, 0.86);
    _drawBox(canvas, iso, gx + 0.08, gy + 0.08, 0.84, 0.78, 0, 52 * s, primary, outline);
    // Freezer divider seam & handles on left face
    final dl = iso.gridToScreen(gx + 0.08, gy + 0.86, z: 34 * s);
    final dr = iso.gridToScreen(gx + 0.92, gy + 0.86, z: 34 * s);
    canvas.drawLine(dl, dr, outline);
    final h1 = iso.gridToScreen(gx + 0.76, gy + 0.86, z: 42 * s);
    final h2 = iso.gridToScreen(gx + 0.76, gy + 0.86, z: 22 * s);
    canvas.drawLine(h1, Offset(h1.dx, h1.dy - 6 * s), outline..strokeWidth = 2.0 * s);
    canvas.drawLine(h2, Offset(h2.dx, h2.dy - 9 * s), outline);
    outline.strokeWidth = 1.15 * s;
    if (isSmart) {
      final screen = iso.gridToScreen(gx + 0.36, gy + 0.86, z: 24 * s);
      canvas.drawRect(
        Rect.fromCenter(center: screen, width: 8 * s, height: 11 * s),
        Paint()..color = accent.withValues(alpha: 0.7),
      );
    }
  }

  static void _drawStove(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.04, 0.92, 0.90);
    _drawBox(canvas, iso, gx + 0.06, gy + 0.06, 0.88, 0.84, 0, 26 * s, primary, outline);
    // Oven glass door on front-left face
    final oc = iso.gridToScreen(gx + 0.5, gy + 0.90, z: 11 * s);
    final door = RRect.fromRectAndRadius(
      Rect.fromCenter(center: oc, width: 17 * s, height: 11 * s),
      Radius.circular(2.0 * s),
    );
    canvas.drawRRect(door, Paint()..color = accent.withValues(alpha: 0.55));
    canvas.drawRRect(door, outline);
    // Burners on top
    final b1 = iso.gridToScreen(gx + 0.34, gy + 0.38, z: 26.5 * s);
    final b2 = iso.gridToScreen(gx + 0.68, gy + 0.52, z: 26.5 * s);
    canvas.drawOval(Rect.fromCenter(center: b1, width: 10 * s, height: 5 * s), Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.6));
    canvas.drawOval(Rect.fromCenter(center: b2, width: 9 * s, height: 4.5 * s), Paint()..color = CozyPalette.cocoaInk.withValues(alpha: 0.5));
    // Simmering soup pot + rising steam!
    final potC = Offset(b1.dx, b1.dy - 4.5 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: potC, width: 12.5 * s, height: 9 * s),
        Radius.circular(2.8 * s),
      ),
      Paint()..color = accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: potC, width: 12.5 * s, height: 9 * s),
        Radius.circular(2.8 * s),
      ),
      outline,
    );
    ParticleSystem.paintSteam(canvas, Offset(potC.dx, potC.dy - 5 * s), s * 0.72, timeSeconds, count: 3);
  }

  static void _drawDiningTable(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    int w,
    int h,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.08, gy + 0.08, w - 0.16, h - 0.16);
    final legs = [
      iso.gridToScreen(gx + 0.16, gy + 0.16),
      iso.gridToScreen(gx + w - 0.16, gy + 0.16),
      iso.gridToScreen(gx + 0.16, gy + h - 0.16),
      iso.gridToScreen(gx + w - 0.16, gy + h - 0.16),
    ];
    for (final lc in legs) {
      canvas.drawLine(lc, Offset(lc.dx, lc.dy - 19 * s), outline..strokeWidth = 2.4 * s);
    }
    outline.strokeWidth = 1.15 * s;
    _drawBox(canvas, iso, gx + 0.04, gy + 0.04, w - 0.08, h - 0.08, 19 * s, 5 * s, primary, outline);
    // Woven placemats & warm bowls
    final p1 = iso.gridToScreen(gx + w * 0.30, gy + h * 0.5, z: 24.5 * s);
    final p2 = iso.gridToScreen(gx + w * 0.70, gy + h * 0.5, z: 24.5 * s);
    for (final p in [p1, p2]) {
      canvas.drawOval(Rect.fromCenter(center: p, width: 13 * s, height: 6.5 * s), Paint()..color = CozyPalette.cream);
      canvas.drawOval(Rect.fromCenter(center: Offset(p.dx, p.dy - 1.5 * s), width: 7 * s, height: 3.8 * s), Paint()..color = CozyPalette.sageLight);
    }
    final vase = iso.footprintCenter(gx, gy, w, h, z: 29 * s);
    canvas.drawCircle(vase, 4.0 * s, Paint()..color = CozyPalette.blush);
  }

  static void _drawBed(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    int w,
    int h,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.04, w - 0.08, h - 0.08);
    // Wooden frame
    _drawBox(canvas, iso, gx + 0.04, gy + 0.04, w - 0.08, h - 0.08, 0, 8 * s, CozyPalette.honeyWood, outline);
    // Mattress / cream linen
    _drawBox(canvas, iso, gx + 0.07, gy + 0.07, w - 0.14, h - 0.14, 8 * s, 10 * s, CozyPalette.cream, outline);
    // Quilted pastel blanket covering front 65%
    _drawBox(canvas, iso, gx + 0.06, gy + h * 0.36, w - 0.12, h * 0.58, 9 * s, 10 * s, primary, outline);
    // Headboard
    _drawBox(canvas, iso, gx + 0.04, gy + 0.04, w - 0.08, 0.16, 17 * s, 20 * s, accent, outline);
    // Two fluffy pillows
    _drawPillow(canvas, iso.gridToScreen(gx + w * 0.32, gy + 0.42, z: 21 * s), 7.8 * s, CozyPalette.creamWarm, outline);
    _drawPillow(canvas, iso.gridToScreen(gx + w * 0.68, gy + 0.42, z: 21 * s), 7.8 * s, CozyPalette.blush, outline);
  }

  static void _drawNightstand(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.14, gy + 0.14, 0.72, 0.72);
    _drawBox(canvas, iso, gx + 0.18, gy + 0.18, 0.64, 0.64, 0, 18 * s, primary, outline);
    final knob = iso.gridToScreen(gx + 0.50, gy + 0.82, z: 11 * s);
    canvas.drawCircle(knob, 2.0 * s, Paint()..color = accent);
  }

  static void _drawWardrobe(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.06, gy + 0.06, 0.88, 0.68);
    _drawBox(canvas, iso, gx + 0.08, gy + 0.08, 0.84, 0.56, 0, 52 * s, primary, outline);
    final midTop = iso.gridToScreen(gx + 0.50, gy + 0.64, z: 50 * s);
    final midBot = iso.gridToScreen(gx + 0.50, gy + 0.64, z: 2 * s);
    canvas.drawLine(midTop, midBot, outline);
    canvas.drawCircle(iso.gridToScreen(gx + 0.42, gy + 0.64, z: 26 * s), 1.8 * s, Paint()..color = accent);
    canvas.drawCircle(iso.gridToScreen(gx + 0.58, gy + 0.64, z: 26 * s), 1.8 * s, Paint()..color = accent);
  }

  static void _drawWashBasin(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final c = iso.tileCenter(gx, gy);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, c.dy + 2 * s), width: 32 * s, height: 16 * s),
      Paint()..color = CozyPalette.shadowSoft,
    );
    // Palanggana tub
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 2 * s), width: 30 * s, height: 15 * s),
      Paint()..color = accent,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 9 * s), width: 32 * s, height: 15 * s),
      Paint()..color = primary,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 9 * s), width: 32 * s, height: 15 * s),
      outline,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 9 * s), width: 24 * s, height: 10.5 * s),
      Paint()..color = const Color(0xFFCDEEF8),
    );
    ParticleSystem.paintSoapBubbles(canvas, Offset(c.dx, c.dy - 12 * s), s * 0.65, timeSeconds, count: 4);
  }

  static void _drawToyBox(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline, {
    bool isHamper = false,
  }) {
    _drawShadowDiamond(canvas, iso, gx + 0.12, gy + 0.12, 0.76, 0.76);
    _drawBox(
      canvas,
      iso,
      gx + 0.14,
      gy + 0.16,
      0.72,
      0.66,
      0,
      (isHamper ? 24 : 18) * s,
      primary,
      outline,
    );
    if (!isHamper) {
      // Cute toy blocks peeking over the lid!
      final p1 = iso.gridToScreen(gx + 0.36, gy + 0.42, z: 21 * s);
      canvas.drawRect(Rect.fromCenter(center: p1, width: 7 * s, height: 7 * s), Paint()..color = CozyPalette.goldStar);
      canvas.drawCircle(Offset(p1.dx + 8 * s, p1.dy + 1 * s), 4 * s, Paint()..color = accent);
    }
  }

  static void _drawCrib(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.08, 0.92, 0.84);
    _drawBox(canvas, iso, gx + 0.08, gy + 0.12, 0.84, 0.76, 0, 8 * s, CozyPalette.cream, outline);
    // Mattress blanket
    _drawBox(canvas, iso, gx + 0.12, gy + 0.16, 0.76, 0.68, 8 * s, 5 * s, CozyPalette.skyBlue.withValues(alpha: 0.65), outline);
    // Slatted crib rails on front-left & front-right
    final topL = iso.gridToScreen(gx + 0.08, gy + 0.88, z: 28 * s);
    final topM = iso.gridToScreen(gx + 0.92, gy + 0.88, z: 28 * s);
    final topR = iso.gridToScreen(gx + 0.92, gy + 0.12, z: 28 * s);
    canvas.drawLine(topL, topM, CozyPalette.outlinePaint(strokeWidth: 2.2 * s, alpha: 0.72));
    canvas.drawLine(topM, topR, CozyPalette.outlinePaint(strokeWidth: 2.2 * s, alpha: 0.72));
    for (var i = 0; i <= 4; i++) {
      final f = i / 4.0;
      final b = iso.gridToScreen(gx + 0.08 + f * 0.84, gy + 0.88, z: 8 * s);
      canvas.drawLine(b, Offset(b.dx, b.dy - 20 * s), outline);
      final b2 = iso.gridToScreen(gx + 0.92, gy + 0.12 + f * 0.76, z: 8 * s);
      canvas.drawLine(b2, Offset(b2.dx, b2.dy - 20 * s), outline);
    }
  }

  static void _drawPatioTable(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final c = iso.tileCenter(gx, gy);
    canvas.drawOval(Rect.fromCenter(center: c, width: 28 * s, height: 14 * s), Paint()..color = CozyPalette.shadowSoft);
    canvas.drawLine(c, Offset(c.dx, c.dy - 20 * s), CozyPalette.outlinePaint(strokeWidth: 2.4 * s, alpha: 0.7));
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx, c.dy - 20 * s), width: 32 * s, height: 16 * s), Paint()..color = primary);
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx, c.dy - 20 * s), width: 32 * s, height: 16 * s), outline);
    // Two cups of kapeng barako steaming in the breeze
    for (final dx in [-6.5 * s, 6.5 * s]) {
      final mug = Offset(c.dx + dx, c.dy - 23 * s);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: mug, width: 6.5 * s, height: 6 * s), Radius.circular(1.4 * s)),
        Paint()..color = CozyPalette.cream,
      );
      ParticleSystem.paintSteam(canvas, Offset(mug.dx, mug.dy - 3 * s), s * 0.45, timeSeconds + dx, count: 2);
    }
  }

  static void _drawHammockChair(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final base = iso.tileCenter(gx, gy);
    final sway = math.sin(timeSeconds * 1.5) * 2.8 * s;
    canvas.drawOval(Rect.fromCenter(center: base, width: 26 * s, height: 12 * s), Paint()..color = CozyPalette.shadowSoft);
    // Curved stand arc
    final arc = Path()
      ..moveTo(base.dx - 10 * s, base.dy)
      ..quadraticBezierTo(base.dx - 18 * s, base.dy - 36 * s, base.dx, base.dy - 48 * s);
    canvas.drawPath(arc, CozyPalette.outlinePaint(strokeWidth: 2.6 * s, alpha: 0.72));
    // Hanging rope & woven egg nest
    canvas.drawLine(Offset(base.dx, base.dy - 48 * s), Offset(base.dx + sway, base.dy - 36 * s), outline);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx + sway, base.dy - 22 * s), width: 24 * s, height: 28 * s),
      Paint()..color = accent,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx + sway, base.dy - 22 * s), width: 24 * s, height: 28 * s),
      outline,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(base.dx + sway, base.dy - 20 * s), width: 17 * s, height: 20 * s),
      Paint()..color = primary,
    );
  }

  static void _drawRiceCooker(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    final c = iso.tileCenter(gx, gy);
    canvas.drawOval(Rect.fromCenter(center: c, width: 22 * s, height: 11 * s), Paint()..color = CozyPalette.shadowSoft);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy - 10 * s), width: 20 * s, height: 17 * s), Radius.circular(6 * s)),
      Paint()..color = primary,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy - 10 * s), width: 20 * s, height: 17 * s), Radius.circular(6 * s)),
      outline,
    );
    canvas.drawCircle(Offset(c.dx, c.dy - 8 * s), 2.2 * s, Paint()..color = accent);
    ParticleSystem.paintSteam(canvas, Offset(c.dx, c.dy - 20 * s), s * 0.55, timeSeconds, count: 2);
  }

  static void _drawBlender(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    final c = iso.tileCenter(gx, gy);
    canvas.drawOval(Rect.fromCenter(center: c, width: 18 * s, height: 9 * s), Paint()..color = CozyPalette.shadowSoft);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy - 6 * s), width: 14 * s, height: 10 * s), Radius.circular(3 * s)),
      Paint()..color = accent,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy - 18 * s), width: 12 * s, height: 16 * s), Radius.circular(3 * s)),
      Paint()..color = primary.withValues(alpha: 0.85),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy - 18 * s), width: 12 * s, height: 16 * s), Radius.circular(3 * s)),
      outline,
    );
  }

  static void _drawAirFryer(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    final c = iso.tileCenter(gx, gy);
    canvas.drawOval(Rect.fromCenter(center: c, width: 22 * s, height: 11 * s), Paint()..color = CozyPalette.shadowSoft);
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 13 * s), width: 20 * s, height: 22 * s),
      Radius.circular(7 * s),
    );
    canvas.drawRRect(body, Paint()..color = primary);
    canvas.drawRRect(body, outline);
    canvas.drawCircle(Offset(c.dx, c.dy - 18 * s), 3.2 * s, Paint()..color = accent);
    canvas.drawLine(Offset(c.dx - 5 * s, c.dy - 9 * s), Offset(c.dx + 5 * s, c.dy - 9 * s), outline);
  }

  static void _drawTwinTubWasher(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.08, 0.92, 0.80);
    _drawBox(canvas, iso, gx + 0.06, gy + 0.12, 0.88, 0.72, 0, 28 * s, primary, outline);
    final l1 = iso.gridToScreen(gx + 0.32, gy + 0.48, z: 28.5 * s);
    final l2 = iso.gridToScreen(gx + 0.72, gy + 0.48, z: 28.5 * s);
    canvas.drawOval(Rect.fromCenter(center: l1, width: 12 * s, height: 6 * s), Paint()..color = accent);
    canvas.drawOval(Rect.fromCenter(center: l2, width: 10 * s, height: 5 * s), Paint()..color = CozyPalette.dustyBlue);
    ParticleSystem.paintSoapBubbles(canvas, Offset(l1.dx, l1.dy - 3 * s), s * 0.55, timeSeconds, count: 3);
  }

  static void _drawSmartWasher(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.06, 0.92, 0.84);
    _drawBox(canvas, iso, gx + 0.06, gy + 0.08, 0.88, 0.80, 0, 34 * s, primary, outline);
    // Spinning front-load porthole drum
    final drum = iso.gridToScreen(gx + 0.50, gy + 0.88, z: 16 * s);
    canvas.drawCircle(drum, 9.5 * s, Paint()..color = accent);
    canvas.drawCircle(drum, 9.5 * s, outline);
    canvas.drawCircle(drum, 7.2 * s, Paint()..color = const Color(0xFFBFE4F0));
    canvas.save();
    canvas.translate(drum.dx, drum.dy);
    canvas.rotate(timeSeconds * 3.8);
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: 5.0 * s),
      0,
      math.pi * 1.15,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s,
    );
    canvas.restore();
    ParticleSystem.paintSoapBubbles(canvas, Offset(drum.dx, drum.dy - 14 * s), s * 0.5, timeSeconds, count: 3);
  }

  static void _drawStickVacuum(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    final c = iso.tileCenter(gx, gy);
    canvas.drawOval(Rect.fromCenter(center: c, width: 16 * s, height: 8 * s), Paint()..color = CozyPalette.shadowSoft);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx, c.dy - 2 * s), width: 14 * s, height: 5 * s), Radius.circular(2 * s)),
      Paint()..color = accent,
    );
    canvas.drawLine(Offset(c.dx, c.dy - 4 * s), Offset(c.dx + 3 * s, c.dy - 36 * s), CozyPalette.outlinePaint(strokeWidth: 3.0 * s, alpha: 0.72));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx + 2 * s, c.dy - 28 * s), width: 8 * s, height: 11 * s), Radius.circular(3 * s)),
      Paint()..color = primary,
    );
  }

  static void _drawDishwasher(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.04, gy + 0.06, 0.92, 0.84);
    _drawBox(canvas, iso, gx + 0.06, gy + 0.08, 0.88, 0.80, 0, 26 * s, primary, outline);
    final panel = iso.gridToScreen(gx + 0.5, gy + 0.88, z: 22 * s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: panel, width: 16 * s, height: 4.5 * s), Radius.circular(1.5 * s)),
      Paint()..color = accent,
    );
  }

  static void _drawLaptopStandalone(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
    double timeSeconds,
  ) {
    _drawDesk(canvas, iso, gx, gy, CozyPalette.honeyWood, CozyPalette.darken(CozyPalette.honeyWood, 0.1), s, outline, timeSeconds, withLaptop: true);
  }

  static LampAnchor? _drawWallFairyLights(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    double s,
    double timeSeconds, {
    bool isLit = true,
  }) {
    final pStart = iso.gridToScreen(gx.clamp(0, 4.5), 0.08, z: iso.wallHeight * 0.72);
    final pEnd = iso.gridToScreen((gx + 1.8).clamp(1.2, 5.8), 0.08, z: iso.wallHeight * 0.66);
    final path = Path()
      ..moveTo(pStart.dx, pStart.dy)
      ..quadraticBezierTo((pStart.dx + pEnd.dx) * 0.5, (pStart.dy + pEnd.dy) * 0.5 + 14 * s, pEnd.dx, pEnd.dy);
    canvas.drawPath(path, CozyPalette.outlinePaint(strokeWidth: 1.0 * s, alpha: 0.45));
    for (var i = 0; i <= 5; i++) {
      final t = i / 5.0;
      final x = pStart.dx + (pEnd.dx - pStart.dx) * t;
      final y = (1 - t) * (1 - t) * pStart.dy +
          2 * (1 - t) * t * ((pStart.dy + pEnd.dy) * 0.5 + 14 * s) +
          t * t * pEnd.dy;
      if (isLit) {
        final tw = 0.75 + math.sin(timeSeconds * 3.2 + i * 1.3) * 0.25;
        canvas.drawCircle(Offset(x, y), 7 * s * tw, Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.30 * tw));
        canvas.drawCircle(Offset(x, y), 2.8 * s, Paint()..color = CozyPalette.capizGlow);
      } else {
        canvas.drawCircle(Offset(x, y), 2.4 * s, Paint()..color = const Color(0xFFD5CFC4));
        canvas.drawCircle(Offset(x, y), 2.4 * s, CozyPalette.outlinePaint(strokeWidth: 0.7 * s, alpha: 0.4));
      }
    }
    if (!isLit) return null;
    return LampAnchor(
      position: Offset((pStart.dx + pEnd.dx) * 0.5, (pStart.dy + pEnd.dy) * 0.5 + 10 * s),
      radius: iso.tileWidth * 2.4,
      color: CozyPalette.warmAmber,
      strength: 0.85,
    );
  }

  static void _drawWateredSheen(
    Canvas canvas,
    Offset center,
    double s,
    double timeSeconds, {
    Rect? plantBounds,
  }) {
    final rx = plantBounds != null ? plantBounds.width * 0.36 : 12.0 * s;
    final ry = plantBounds != null ? plantBounds.height * 0.24 : 6.0 * s;
    final anchorC = plantBounds != null
        ? Offset(plantBounds.center.dx, plantBounds.top + plantBounds.height * 0.34)
        : Offset(center.dx, center.dy - 4 * s);

    // Dewdrops gently hugging the plant contour
    for (var i = 0; i < 4; i++) {
      final angle = -math.pi * 0.85 + i * 0.72 + math.sin(timeSeconds * 1.8 + i) * 0.14;
      final bob = math.sin(timeSeconds * 3.0 + i * 1.5) * 1.5 * s;
      final twinkle = (0.68 + math.sin(timeSeconds * 3.8 + i * 2.1) * 0.28).clamp(0.4, 0.98);
      final p = Offset(
        anchorC.dx + math.cos(angle) * rx,
        anchorC.dy + math.sin(angle) * ry + bob,
      );
      ParticleSystem.paintWaterDropletIcon(
        canvas,
        p,
        (5.6 + (i.isEven ? 1.2 : 0.0)) * s,
        alpha: twinkle,
      );
    }
    ParticleSystem.paintSparkle(
      canvas,
      Offset(anchorC.dx + rx * 0.65, anchorC.dy - ry * 0.95),
      (3.0 + math.sin(timeSeconds * 4.2) * 1.1) * s,
      CozyPalette.mint.withValues(alpha: 0.92),
    );
    ParticleSystem.paintSparkle(
      canvas,
      Offset(anchorC.dx - rx * 0.55, anchorC.dy - ry * 0.4),
      (2.4 + math.cos(timeSeconds * 3.7) * 0.9) * s,
      CozyPalette.capizGlow.withValues(alpha: 0.88),
    );
  }

  static void _drawWallFrame(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    final c = iso.gridToScreen(gx.clamp(0.4, 5.4), 0.04, z: iso.wallHeight * 0.52);
    final frame = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 22 * s, height: 18 * s),
      Radius.circular(2.0 * s),
    );
    canvas.drawRRect(frame, Paint()..color = CozyPalette.windowFrame);
    canvas.drawRRect(frame, outline);
    canvas.drawRect(Rect.fromCenter(center: c, width: 17 * s, height: 13 * s), Paint()..color = primary);
    // Tiny botanical leaf motif inside frame
    canvas.drawOval(Rect.fromCenter(center: Offset(c.dx - 2 * s, c.dy), width: 6 * s, height: 9 * s), Paint()..color = accent);
    canvas.drawCircle(Offset(c.dx + 4 * s, c.dy - 2 * s), 2.4 * s, Paint()..color = CozyPalette.peach);
  }

  static void _drawFallbackBox(
    Canvas canvas,
    IsoMath iso,
    double gx,
    double gy,
    int w,
    int h,
    Color primary,
    Color accent,
    double s,
    Paint outline,
  ) {
    _drawShadowDiamond(canvas, iso, gx + 0.08, gy + 0.08, w - 0.16, h - 0.16);
    _drawBox(canvas, iso, gx + 0.12, gy + 0.12, w - 0.24, h - 0.24, 0, 20 * s, primary, outline);
    canvas.drawCircle(iso.footprintCenter(gx, gy, w, h, z: 22 * s), 4 * s, Paint()..color = accent);
  }
}
