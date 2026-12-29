import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/rendering/iso_math.dart';

/// Interactive stall or showroom booth inside an outing world map.
class OutingStation {
  const OutingStation({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.vendorName,
    required this.categoryKey,
    required this.gridX,
    required this.gridY,
    required this.awningColor,
    required this.accentColor,
    required this.greeting,
    required this.iconKey,
  });

  final String id;
  final String title;
  final String subtitle;
  final String vendorName;
  final String categoryKey;
  final double gridX;
  final double gridY;
  final Color awningColor;
  final Color accentColor;
  final String greeting;
  final String iconKey;
}

/// Static station catalogs for the Palengke Market and Appliance Showroom.
abstract final class OutingWorldCatalog {
  static const List<OutingStation> palengkeStations = [
    OutingStation(
      id: 'fruit',
      title: 'Prutas Bilao',
      subtitle: 'Mangga, saba & kalamansi',
      vendorName: 'Ate Rosa',
      categoryKey: 'fruits',
      gridX: 1.0,
      gridY: 2.3,
      awningColor: Color(0xFFE6996A),
      accentColor: Color(0xFFF6C65B),
      greeting: 'Sweet mangoes today, suki!',
      iconKey: 'fruit',
    ),
    OutingStation(
      id: 'veggie',
      title: 'Fresh Gulay',
      subtitle: 'Malunggay, sayote & talong',
      vendorName: 'Aling Nena',
      categoryKey: 'vegetables',
      gridX: 3.2,
      gridY: 0.95,
      awningColor: Color(0xFF79AE80),
      accentColor: Color(0xFFB5DCA8),
      greeting: 'Bagong pitas na gulay!',
      iconKey: 'veggie',
    ),
    OutingStation(
      id: 'fish',
      title: 'Sariwang Isda',
      subtitle: 'Bangus, salmon & hipon',
      vendorName: 'Mang Jun',
      categoryKey: 'fish',
      gridX: 6.1,
      gridY: 1.35,
      awningColor: Color(0xFF7BB3CE),
      accentColor: Color(0xFFD5EFFA),
      greeting: 'Freshly iced bangus!',
      iconKey: 'fish',
    ),
    OutingStation(
      id: 'meat',
      title: 'Carnehan Corner',
      subtitle: 'Manok, baboy & baka',
      vendorName: 'Kuya Ben',
      categoryKey: 'meat',
      gridX: 1.1,
      gridY: 5.0,
      awningColor: Color(0xFFDD9297),
      accentColor: Color(0xFFF7D6D8),
      greeting: 'Clean cuts for tinola!',
      iconKey: 'meat',
    ),
    OutingStation(
      id: 'racks',
      title: 'Suki Pantry Racks',
      subtitle: 'Rice, eggs, milk & soap',
      vendorName: 'Tita Liza',
      categoryKey: 'pantry',
      gridX: 5.9,
      gridY: 4.5,
      awningColor: Color(0xFFE7C475),
      accentColor: Color(0xFFFDF0CA),
      greeting: 'Everyday staples here!',
      iconKey: 'racks',
    ),
    OutingStation(
      id: 'exit',
      title: 'Go Home',
      subtitle: 'Head back to Tahanan',
      vendorName: 'Jeepney Stop',
      categoryKey: 'exit',
      gridX: 4.6,
      gridY: 6.7,
      awningColor: Color(0xFF8DB39B),
      accentColor: Color(0xFFFFF8EE),
      greeting: 'Tara uwi na sa bahay! 🏡',
      iconKey: 'exit',
    ),
  ];

  static const List<OutingStation> applianceStations = [
    OutingStation(
      id: 'kitchen',
      title: 'Kitchen Appliances',
      subtitle: 'Rice cooker, air fryer & fridge',
      vendorName: 'Ate Maris',
      categoryKey: 'kitchen',
      gridX: 1.15,
      gridY: 2.35,
      awningColor: Color(0xFFEDAA8A),
      accentColor: Color(0xFFFFE5D4),
      greeting: 'Easy-cook helpers here!',
      iconKey: 'kitchen',
    ),
    OutingStation(
      id: 'laundry',
      title: 'Laundry Care',
      subtitle: 'Twin tub & smart washers',
      vendorName: 'Kuya Rico',
      categoryKey: 'laundry',
      gridX: 4.3,
      gridY: 1.0,
      awningColor: Color(0xFF87BDD8),
      accentColor: Color(0xFFE0F3FA),
      greeting: 'Fresh laundry every day!',
      iconKey: 'laundry',
    ),
    OutingStation(
      id: 'tech',
      title: 'Cozy Tech Desk',
      subtitle: 'Cozy Laptop & home tools',
      vendorName: 'Mia',
      categoryKey: 'tech',
      gridX: 1.25,
      gridY: 4.9,
      awningColor: Color(0xFFB7A5D9),
      accentColor: Color(0xFFEFE8FA),
      greeting: 'Budget & recipes hub!',
      iconKey: 'tech',
    ),
    OutingStation(
      id: 'decor',
      title: 'Rattan & Decor Nook',
      subtitle: 'Warm lamps, rugs & sofas',
      vendorName: 'Tita Cora',
      categoryKey: 'decor',
      gridX: 5.85,
      gridY: 4.35,
      awningColor: Color(0xFFDFB27D),
      accentColor: Color(0xFFF9EBD6),
      greeting: 'Make Tahanan glow! ✨',
      iconKey: 'decor',
    ),
    OutingStation(
      id: 'exit',
      title: 'Go Home',
      subtitle: 'Head back to Tahanan',
      vendorName: 'Exit Arch',
      categoryKey: 'exit',
      gridX: 4.6,
      gridY: 6.7,
      awningColor: Color(0xFF8DB39B),
      accentColor: Color(0xFFFFF8EE),
      greeting: 'See you soon! 🏡',
      iconKey: 'exit',
    ),
  ];

  static List<OutingStation> stationsFor(OutingDestination dest) {
    switch (dest) {
      case OutingDestination.palengkeMarket:
        return palengkeStations;
      case OutingDestination.applianceStore:
        return applianceStations;
      case OutingDestination.none:
        return const [];
    }
  }
}

/// Interactive 8x8 isometric world painter for both the nostalgic '90s Filipino
/// Palengke Market and the sunlit Home & Appliance Showroom.
class OutingWorldPainter extends CustomPainter {
  OutingWorldPainter({
    required this.destination,
    required this.momX,
    required this.momY,
    required this.momFacingLeft,
    required this.momWalking,
    required this.momOutfitColorHex,
    required this.timeSeconds,
    this.activeStationId,
    this.targetTile,
    super.repaint,
  });

  static const int marketGridSize = 8;

  final OutingDestination destination;
  final double momX;
  final double momY;
  final bool momFacingLeft;
  final bool momWalking;
  final String momOutfitColorHex;
  final double timeSeconds;
  final String? activeStationId;
  final (double, double)? targetTile;

  /// Clean 8x8 isometric projection helper shared with `OutingWorldScreen`.
  static IsoMath fitMarket(Size size) {
    final safeW = math.max(160.0, size.width);
    final safeH = math.max(160.0, size.height);
    final maxTileByW = (safeW * 0.94) / marketGridSize;
    final maxTileByH = (safeH * 0.80) / 5.45;
    final tileW = math.max(20.0, math.min(maxTileByW, maxTileByH));
    final tileH = tileW * 0.5;
    final wallH = tileW * 1.15;
    final slabH = tileH * 0.42;
    final totalH = wallH + marketGridSize * tileH + slabH;
    final topY = (safeH - totalH) * 0.5 + wallH + safeH * 0.02;
    return IsoMath(
      tileWidth: tileW,
      tileHeight: tileH,
      origin: Offset(safeW * 0.5, topY),
      wallHeight: wallH,
    );
  }

  /// Maps a tap onto the floating-point 8x8 isometric floor (null outside bounds).
  static (double, double)? screenToGrid(Offset pos, Size size) {
    final iso = fitMarket(size);
    final frac = iso.screenToGridFractional(pos);
    if (frac.gx < -0.25 ||
        frac.gy < -0.25 ||
        frac.gx > marketGridSize + 0.25 ||
        frac.gy > marketGridSize + 0.25) {
      return null;
    }
    return (
      frac.gx.clamp(0.4, marketGridSize - 0.4),
      frac.gy.clamp(0.4, marketGridSize - 0.4),
    );
  }

  /// Returns the tapped [OutingStation] if [pos] hits its awning, booth, or sign.
  static OutingStation? hitTestStation(
    Offset pos,
    Size size,
    OutingDestination dest,
  ) {
    final iso = fitMarket(size);
    final s = iso.tileWidth / 44.0;
    final stations = OutingWorldCatalog.stationsFor(dest);
    // Test front-most stations first
    final sorted = List<OutingStation>.from(stations)
      ..sort((a, b) {
        final da = IsoMath.depthKey(a.gridX, a.gridY);
        final db = IsoMath.depthKey(b.gridX, b.gridY);
        return db.compareTo(da);
      });

    for (final st in sorted) {
      final base = iso.gridToScreen(st.gridX, st.gridY, z: 14 * s);
      final hitW = (st.id == 'exit' ? 88 : 94) * s;
      final hitH = (st.id == 'exit' ? 68 : 76) * s;
      final rect = Rect.fromCenter(center: base, width: hitW, height: hitH);
      if (rect.contains(pos)) {
        return st;
      }
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final iso = fitMarket(size);
    final s = iso.tileWidth / 44.0;
    final isPalengke = destination == OutingDestination.palengkeMarket;

    // 1. Bright sunny backdrop sky
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isPalengke
              ? const [Color(0xFFFFF0D4), Color(0xFFF6DDC1)]
              : const [Color(0xFFF7FCFA), Color(0xFFECE6DE)],
        ).createShader(Offset.zero & size),
    );

    // 2. Soft drop shadow beneath 8x8 market plaza slab
    final shadow = iso.tileDiamond(
      -0.08,
      -0.05,
      width: marketGridSize + 0.16,
      height: marketGridSize + 0.16,
      z: -iso.floorThickness - 8 * s,
    );
    canvas.drawPath(
      shadow,
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );

    // 3. Back perimeter walls (breezy market awning wall or sunlit glass showroom wall)
    _paintBackWalls(canvas, iso, isPalengke, s);

    // 4. Cutaway 8x8 floor slab
    _paintMarketFloor(canvas, iso, isPalengke, s);

    // 5. Festive overhead banderitas across Palengke!
    if (isPalengke) {
      _paintBanderitas(canvas, iso, s);
    }

    // 6. Optional tap target ripple ring on floor
    if (targetTile != null) {
      final tc = iso.gridToScreen(targetTile!.$1, targetTile!.$2, z: 1.5);
      final pulse = 0.72 + math.sin(timeSeconds * 6.0) * 0.25;
      canvas.drawOval(
        Rect.fromCenter(center: tc, width: 28 * s * pulse, height: 14 * s * pulse),
        Paint()
          ..color = CozyPalette.goldStar.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s,
      );
    }

    // 7. Depth-sorted stalls + Mom carrying her bayong!
    final stations = OutingWorldCatalog.stationsFor(destination);
    final drawQueue = <({double depth, VoidCallback draw})>[];

    for (final st in stations) {
      drawQueue.add((
        depth: IsoMath.depthKey(st.gridX, st.gridY, bias: 0.05),
        draw: () => _paintStation(
          canvas,
          iso,
          st,
          isPalengke: isPalengke,
          isActive: st.id == activeStationId,
          s: s,
        ),
      ));
    }

    drawQueue.add((
      depth: IsoMath.depthKey(momX, momY, bias: 0.28),
      draw: () {
        final momPos = iso.gridToScreen(momX, momY);
        CharacterPainter.paintMom(
          canvas,
          momPos,
          iso.tileWidth * 1.18,
          timeSeconds,
          outfitColorHex: momOutfitColorHex,
          pose: momWalking
              ? CharacterPose.carryingBayong
              : CharacterPose.idle,
          facingLeft: momFacingLeft,
        );
      },
    ));

    drawQueue.sort((a, b) => a.depth.compareTo(b.depth));
    for (final item in drawQueue) {
      item.draw();
    }

    // 8. Active greeting bubble on top of all booths & Mom (clamped horizontally!)
    if (activeStationId != null) {
      for (final st in stations) {
        if (st.id == activeStationId && st.id != 'exit') {
          final c = iso.gridToScreen(st.gridX, st.gridY);
          final bubbleW = (st.greeting.length * 4.5 + 18).clamp(84.0, 128.0) * s;
          final clampedX = c.dx.clamp(bubbleW * 0.5 + 8.0, size.width - bubbleW * 0.5 - 8.0);
          final bubbleY = math.max(16.0, c.dy - 68 * s + math.sin(timeSeconds * 3.0) * 1.4 * s);
          final bubbleC = Offset(clampedX, bubbleY);
          final bRect = RRect.fromRectAndRadius(
            Rect.fromCenter(center: bubbleC, width: bubbleW, height: 16.5 * s),
            Radius.circular(8.5 * s),
          );
          canvas.drawRRect(bRect, Paint()..color = CozyPalette.cream);
          canvas.drawRRect(
            bRect,
            CozyPalette.outlinePaint(strokeWidth: 1.0 * s, alpha: 0.5),
          );
          _drawLabel(canvas, st.greeting, bubbleC, 6.7 * s, CozyPalette.cocoaInk);
          break;
        }
      }
    }
  }

  void _paintBackWalls(Canvas canvas, IsoMath iso, bool isPalengke, double s) {
    final top = iso.gridToScreen(0, 0);
    final left = iso.gridToScreen(0, marketGridSize.toDouble());
    final right = iso.gridToScreen(marketGridSize.toDouble(), 0);
    final h = iso.wallHeight * 0.72;
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.1 * s, alpha: 0.35);

    final leftWall = Path()
      ..moveTo(top.dx, top.dy - h)
      ..lineTo(left.dx, left.dy - h)
      ..lineTo(left.dx, left.dy)
      ..lineTo(top.dx, top.dy)
      ..close();
    final rightWall = Path()
      ..moveTo(top.dx, top.dy - h)
      ..lineTo(right.dx, right.dy - h)
      ..lineTo(right.dx, right.dy)
      ..lineTo(top.dx, top.dy)
      ..close();

    canvas.drawPath(
      leftWall,
      Paint()
        ..color = isPalengke
            ? const Color(0xFFF6E6CF)
            : const Color(0xFFF3F8F6),
    );
    canvas.drawPath(
      rightWall,
      Paint()
        ..color = isPalengke
            ? const Color(0xFFEEDAC0)
            : const Color(0xFFE7F0ED),
    );

    if (isPalengke) {
      // Swaying tropical palm fronds peeking above left wall
      final sway = math.sin(timeSeconds * 1.4) * 3.5 * s;
      final base = Offset(top.dx - 78 * s, top.dy - h + 18 * s);
      for (var i = -2; i <= 1; i++) {
        final frond = Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(
            base.dx + i * 15 * s + sway,
            base.dy - 24 * s,
            base.dx + i * 22 * s + sway * 1.2,
            base.dy - 8 * s,
          );
        canvas.drawPath(
          frond,
          Paint()
            ..color = CozyPalette.leafGreen.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.0 * s
            ..strokeCap = StrokeCap.round,
        );
      }
      // Friendly "PALENGKE" wooden banner sign lifted cleanly above back corner wall
      final signC = Offset(top.dx, top.dy - h - 16 * s);
      final signRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: signC, width: 108 * s, height: 22 * s),
        Radius.circular(8 * s),
      );
      canvas.drawRRect(signRect, Paint()..color = CozyPalette.terracotta);
      canvas.drawRRect(signRect, outline);
      _drawLabel(canvas, 'PALENGKE', signC, 10.5 * s, CozyPalette.cream);
    } else {
      // Sunlit showroom arched windows on right & left walls
      for (final t in [2.2, 5.4]) {
        final p = iso.gridToScreen(t, 0.04, z: h * 0.48);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: p, width: 32 * s, height: 26 * s),
            Radius.circular(13 * s),
          ),
          Paint()..color = const Color(0xFFCDE9F4).withValues(alpha: 0.72),
        );
      }
      final signC = Offset(top.dx, top.dy - h - 16 * s);
      final signRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: signC, width: 138 * s, height: 22 * s),
        Radius.circular(8 * s),
      );
      canvas.drawRRect(signRect, Paint()..color = CozyPalette.sage);
      canvas.drawRRect(signRect, outline);
      _drawLabel(canvas, 'HOME & APPLIANCES', signC, 9.2 * s, CozyPalette.cream);
    }

    canvas.drawPath(leftWall, outline);
    canvas.drawPath(rightWall, outline);
  }

  void _paintMarketFloor(Canvas canvas, IsoMath iso, bool isPalengke, double s) {
    final thickness = iso.floorThickness;
    final pBottom = iso.gridToScreen(marketGridSize.toDouble(), marketGridSize.toDouble());
    final pLeft = iso.gridToScreen(0, marketGridSize.toDouble());
    final pRight = iso.gridToScreen(marketGridSize.toDouble(), 0);

    final primary = isPalengke
        ? const Color(0xFFF3E2CB)
        : const Color(0xFFFAF5EE);
    final secondary = isPalengke
        ? const Color(0xFFE7CEB1)
        : const Color(0xFFEDE4D8);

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
    canvas.drawPath(leftSlab, Paint()..color = CozyPalette.darken(primary, 0.2));
    canvas.drawPath(rightSlab, Paint()..color = CozyPalette.darken(primary, 0.28));

    for (var gy = 0; gy < marketGridSize; gy++) {
      for (var gx = 0; gx < marketGridSize; gx++) {
        final d = iso.tileDiamond(gx.toDouble(), gy.toDouble());
        final tileCol = (gx + gy).isEven ? primary : secondary;
        canvas.drawPath(d, Paint()..color = tileCol);
        canvas.drawPath(
          d,
          Paint()
            ..color = secondary.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.75 * s,
        );
      }
    }

    // Center walking aisle runner strip
    final aisle = iso.tileDiamond(2.9, 2.3, width: 2.2, height: 4.9, z: 0.6);
    canvas.drawPath(
      aisle,
      Paint()
        ..color = (isPalengke ? CozyPalette.butterYellow : CozyPalette.sageLight)
            .withValues(alpha: 0.36),
    );
  }

  void _paintBanderitas(Canvas canvas, IsoMath iso, double s) {
    final p1 = iso.gridToScreen(0.2, 6.2, z: iso.wallHeight * 0.92);
    final p2 = iso.gridToScreen(6.2, 0.2, z: iso.wallHeight * 0.92);
    final mid = Offset((p1.dx + p2.dx) * 0.5, (p1.dy + p2.dy) * 0.5 + 16 * s);
    final rope = Path()
      ..moveTo(p1.dx, p1.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, p2.dx, p2.dy);
    canvas.drawPath(rope, CozyPalette.outlinePaint(strokeWidth: 0.9 * s, alpha: 0.42));

    final colors = [
      CozyPalette.terracotta,
      CozyPalette.goldStar,
      CozyPalette.sage,
      CozyPalette.skyBlue,
      CozyPalette.blush,
    ];
    for (var i = 1; i < 11; i++) {
      final t = i / 11.0;
      final x = (1 - t) * (1 - t) * p1.dx + 2 * (1 - t) * t * mid.dx + t * t * p2.dx;
      final y = (1 - t) * (1 - t) * p1.dy + 2 * (1 - t) * t * mid.dy + t * t * p2.dy;
      final sway = math.sin(timeSeconds * 2.4 + i) * 1.6 * s;
      final flag = Path()
        ..moveTo(x - 4.5 * s, y)
        ..lineTo(x + 4.5 * s, y)
        ..lineTo(x + sway, y + 9.5 * s)
        ..close();
      canvas.drawPath(flag, Paint()..color = colors[i % colors.length].withValues(alpha: 0.9));
    }
  }

  void _paintStation(
    Canvas canvas,
    IsoMath iso,
    OutingStation st, {
    required bool isPalengke,
    required bool isActive,
    required double s,
  }) {
    final c = iso.gridToScreen(st.gridX, st.gridY);
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.1 * s, alpha: 0.55);

    // Soft glowing ring under active/targeted station
    final pulse = 1.0 + math.sin(timeSeconds * 4.5) * 0.08;
    canvas.drawOval(
      Rect.fromCenter(
        center: c,
        width: (isActive ? 74 : 58) * s * (isActive ? pulse : 1.0),
        height: (isActive ? 38 : 28) * s * (isActive ? pulse : 1.0),
      ),
      Paint()
        ..color = (isActive ? CozyPalette.goldStar : st.awningColor)
            .withValues(alpha: isActive ? 0.38 : 0.16),
    );

    if (st.id == 'exit') {
      _paintExitArch(canvas, c, st, isActive, s, outline);
      return;
    }

    // Compact isometric wooden counter booth (leaves wide open window for vendor!)
    final bx = st.gridX - 0.50;
    final by = st.gridY - 0.34;
    final left = iso.boxLeftFace(bx, by, 1.0, 0.68, 0, 12.5 * s);
    final right = iso.boxRightFace(bx, by, 1.0, 0.68, 0, 12.5 * s);
    final top = iso.boxTop(bx, by, 1.0, 0.68, 0, 12.5 * s);
    final counterBase = isPalengke ? const Color(0xFFD7AD7F) : const Color(0xFFF3ECE2);

    // Friendly waving vendor chibi clearly framed ABOVE the counter & BELOW the awning!
    _paintMiniVendor(
      canvas,
      Offset(c.dx + 4 * s, c.dy - 11 * s),
      s,
      shirtColor: st.awningColor,
      outline: outline,
      wave: true,
      excited: isActive,
    );

    canvas.drawPath(left, Paint()..color = CozyPalette.darken(counterBase, 0.08));
    canvas.drawPath(left, outline);
    canvas.drawPath(right, Paint()..color = CozyPalette.darken(counterBase, 0.16));
    canvas.drawPath(right, outline);
    canvas.drawPath(top, Paint()..color = CozyPalette.lighten(counterBase, 0.05));
    canvas.drawPath(top, outline);

    // Goods displayed on top of counter!
    _paintStationGoods(canvas, Offset(c.dx, c.dy - 14 * s), st, s, outline);

    // Support poles
    final pL = Offset(c.dx - 22 * s, c.dy - 10 * s);
    final pR = Offset(c.dx + 22 * s, c.dy - 10 * s);
    final poleP = CozyPalette.outlinePaint(strokeWidth: 2.0 * s, alpha: 0.62);
    canvas.drawLine(pL, Offset(pL.dx, c.dy - 46 * s), poleP);
    canvas.drawLine(pR, Offset(pR.dx, c.dy - 46 * s), poleP);

    // Striped cloth awning canopy perched cleanly above vendor head!
    final awningTop = c.dy - 54 * s;
    final awningBot = c.dy - 44 * s;
    final stripes = 5;
    for (var i = 0; i < stripes; i++) {
      final t0 = i / stripes;
      final t1 = (i + 1) / stripes;
      final x0 = (c.dx - 24 * s) + 48 * s * t0;
      final x1 = (c.dx - 24 * s) + 48 * s * t1;
      final col = i.isEven ? st.awningColor : CozyPalette.cream;
      canvas.drawRect(
        Rect.fromLTRB(x0, awningTop, x1, awningBot),
        Paint()..color = col,
      );
      canvas.drawCircle(
        Offset((x0 + x1) * 0.5, awningBot),
        4.0 * s,
        Paint()..color = col,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(c.dx - 24 * s, awningTop, c.dx + 24 * s, awningBot),
        Radius.circular(3.5 * s),
      ),
      outline,
    );

    // Compact signboard pill nestled neatly across front counter apron (zero overlap!)
    final shortTitle = _shortPillLabel(st);
    final labelC = Offset(c.dx, c.dy + 6 * s);
    final labelW = (shortTitle.length * 5.2 + 16).clamp(44.0, 74.0) * s;
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(center: labelC, width: labelW, height: 14.5 * s),
      const Radius.circular(999),
    );
    canvas.drawRRect(
      pill,
      Paint()
        ..color = isActive ? CozyPalette.butterYellow : CozyPalette.cardSurface.withValues(alpha: 0.96),
    );
    canvas.drawRRect(
      pill,
      Paint()
        ..color = isActive ? CozyPalette.terracotta : CozyPalette.cocoaInk.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (isActive ? 1.6 : 0.9) * s,
    );
    _drawLabel(canvas, shortTitle, labelC, 7.2 * s, CozyPalette.cocoaInk);
  }

  String _shortPillLabel(OutingStation st) {
    switch (st.id) {
      case 'fruit':
        return 'Prutas';
      case 'veggie':
        return 'Gulay';
      case 'fish':
        return 'Isda';
      case 'meat':
        return 'Karne';
      case 'racks':
        return 'Pantry';
      case 'kitchen':
        return 'Kitchen';
      case 'laundry':
        return 'Laundry';
      case 'tech':
        return 'Tech';
      case 'decor':
        return 'Decor';
      default:
        return st.title;
    }
  }

  void _paintStationGoods(
    Canvas canvas,
    Offset center,
    OutingStation st,
    double s,
    Paint outline,
  ) {
    switch (st.iconKey) {
      case 'fruit':
        // Woven bilao baskets filled with mangga, saba & kalamansi
        canvas.drawOval(
          Rect.fromCenter(center: Offset(center.dx - 10 * s, center.dy), width: 16 * s, height: 8 * s),
          Paint()..color = CozyPalette.honeyWood,
        );
        for (final dx in [-13 * s, -9 * s, -6 * s]) {
          canvas.drawCircle(Offset(center.dx + dx, center.dy - 2.5 * s), 3.0 * s, Paint()..color = CozyPalette.goldStar);
        }
        canvas.drawOval(
          Rect.fromCenter(center: Offset(center.dx + 10 * s, center.dy + 1 * s), width: 16 * s, height: 8 * s),
          Paint()..color = CozyPalette.honeyWood,
        );
        for (final dx in [7 * s, 11 * s]) {
          canvas.drawCircle(Offset(center.dx + dx, center.dy - 1.5 * s), 2.5 * s, Paint()..color = CozyPalette.leafGreen);
        }
      case 'veggie':
        // Green veggie crates: malunggay, sayote & purple talong!
        for (final (dx, col) in [(-11 * s, CozyPalette.leafGreen), (0.0, const Color(0xFF9AC98E)), (11 * s, const Color(0xFF9B72A9))]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + dx, center.dy), width: 10 * s, height: 6.5 * s), Radius.circular(1.8 * s)),
            Paint()..color = CozyPalette.honeyWood,
          );
          canvas.drawCircle(Offset(center.dx + dx, center.dy - 3 * s), 3.8 * s, Paint()..color = col);
        }
      case 'fish':
        // Iced fish trays glistening with bangus, salmon & hipon
        canvas.drawOval(
          Rect.fromCenter(center: center, width: 32 * s, height: 11 * s),
          Paint()..color = const Color(0xFFE3F5FC),
        );
        canvas.drawOval(Rect.fromCenter(center: Offset(center.dx - 7 * s, center.dy - 1 * s), width: 11 * s, height: 4.5 * s), Paint()..color = const Color(0xFF9CB4C7));
        canvas.drawOval(Rect.fromCenter(center: Offset(center.dx + 6 * s, center.dy - 0.5 * s), width: 10 * s, height: 4.5 * s), Paint()..color = const Color(0xFFF2A08D));
        canvas.drawCircle(Offset(center.dx + 1 * s, center.dy + 2 * s), 1.6 * s, Paint()..color = Colors.white);
      case 'meat':
        // Clean butcher tray + hanging cute scale
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: center, width: 26 * s, height: 8 * s), Radius.circular(2.5 * s)),
          Paint()..color = CozyPalette.cream,
        );
        canvas.drawOval(Rect.fromCenter(center: Offset(center.dx - 5 * s, center.dy - 2 * s), width: 9 * s, height: 5 * s), Paint()..color = const Color(0xFFE7999F));
        canvas.drawOval(Rect.fromCenter(center: Offset(center.dx + 6 * s, center.dy - 2 * s), width: 9 * s, height: 5 * s), Paint()..color = const Color(0xFFF0C3A4));
      case 'racks':
        // Rice sack, eggs carton & pastel milk boxes
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx - 10 * s, center.dy - 4 * s), width: 11 * s, height: 11 * s), Radius.circular(3 * s)),
          Paint()..color = const Color(0xFFF5EBDC),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + 4 * s, center.dy - 4 * s), width: 7.5 * s, height: 12 * s), Radius.circular(1.5 * s)),
          Paint()..color = CozyPalette.skyBlue,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + 12 * s, center.dy - 2.5 * s), width: 7.5 * s, height: 9 * s), Radius.circular(1.5 * s)),
          Paint()..color = CozyPalette.peach,
        );
      case 'kitchen':
        // Rice cooker + blender + air fryer mini display
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx - 11 * s, center.dy - 4 * s), width: 10 * s, height: 9 * s), Radius.circular(3 * s)),
          Paint()..color = CozyPalette.cream,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + 1 * s, center.dy - 6 * s), width: 7 * s, height: 12 * s), Radius.circular(2 * s)),
          Paint()..color = CozyPalette.mint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + 12 * s, center.dy - 5 * s), width: 9 * s, height: 11 * s), Radius.circular(3 * s)),
          Paint()..color = CozyPalette.blush,
        );
      case 'laundry':
        // Miniature pastel washer portholes
        for (final dx in [-9 * s, 9 * s]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + dx, center.dy - 5 * s), width: 13 * s, height: 13 * s), Radius.circular(2.5 * s)),
            Paint()..color = CozyPalette.cream,
          );
          canvas.drawCircle(Offset(center.dx + dx, center.dy - 4 * s), 4.2 * s, Paint()..color = CozyPalette.skyBlue);
        }
      case 'tech':
        // Glowing Cozy Laptop display
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx, center.dy - 6 * s), width: 16 * s, height: 11 * s), Radius.circular(2.0 * s)),
          Paint()..color = CozyPalette.blush,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx, center.dy - 6 * s), width: 12 * s, height: 7.5 * s), Radius.circular(1.2 * s)),
          Paint()..color = const Color(0xFFFFF6DC),
        );
      case 'decor':
        // Glowing amber table lamp + potted plant
        canvas.drawCircle(Offset(center.dx - 8 * s, center.dy - 6 * s), 6.0 * s, Paint()..color = CozyPalette.warmAmber.withValues(alpha: 0.45));
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx - 8 * s, center.dy - 5 * s), width: 9 * s, height: 7 * s), Radius.circular(2 * s)),
          Paint()..color = CozyPalette.butterYellow,
        );
        canvas.drawCircle(Offset(center.dx + 9 * s, center.dy - 6 * s), 5.5 * s, Paint()..color = CozyPalette.leafGreen);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(center.dx + 9 * s, center.dy - 1 * s), width: 7 * s, height: 5 * s), Radius.circular(1.5 * s)),
          Paint()..color = CozyPalette.terracotta,
        );
      default:
        break;
    }
  }

  void _paintMiniVendor(
    Canvas canvas,
    Offset footCenter,
    double s, {
    required Color shirtColor,
    required Paint outline,
    required bool wave,
    bool excited = false,
  }) {
    final bob = math.sin(timeSeconds * 3.0 + footCenter.dx * 0.04) * 1.0 * s;
    final hc = Offset(footCenter.dx, footCenter.dy - 17.5 * s + bob);
    // Shirt torso right behind counter top
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(footCenter.dx, footCenter.dy - 6.5 * s + bob), width: 13.5 * s, height: 11.5 * s),
        Radius.circular(4.5 * s),
      ),
      Paint()..color = CozyPalette.lighten(shirtColor, 0.12),
    );
    // Cheerful waving hand raised cleanly inside the stall window!
    if (wave) {
      final w = math.sin(timeSeconds * (excited ? 11.0 : 4.2)) * (excited ? 3.2 : 1.6) * s;
      canvas.drawLine(
        Offset(footCenter.dx + 6.0 * s, footCenter.dy - 10.0 * s + bob),
        Offset(footCenter.dx + 11.5 * s, footCenter.dy - 17.5 * s + w),
        Paint()
          ..color = CozyPalette.lighten(shirtColor, 0.12)
          ..strokeWidth = 3.2 * s
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        Offset(footCenter.dx + 11.5 * s, footCenter.dy - 18.0 * s + w),
        2.3 * s,
        Paint()..color = const Color(0xFFF3CEB3),
      );
    }
    // Cute chibi head + dark hair + glossy eyes + rosy cheeks + smile
    canvas.drawCircle(hc, 6.8 * s, Paint()..color = const Color(0xFFF3CEB3));
    canvas.drawCircle(hc, 6.8 * s, outline);
    canvas.drawArc(
      Rect.fromCenter(center: Offset(hc.dx, hc.dy - 1.2 * s), width: 13.8 * s, height: 11.6 * s),
      math.pi * 0.94,
      math.pi * 1.12,
      true,
      Paint()..color = const Color(0xFF4C342B),
    );
    canvas.drawCircle(Offset(hc.dx - 2.3 * s, hc.dy + 0.9 * s), 1.15 * s, Paint()..color = CozyPalette.cocoaInk);
    canvas.drawCircle(Offset(hc.dx + 2.3 * s, hc.dy + 0.9 * s), 1.15 * s, Paint()..color = CozyPalette.cocoaInk);
    canvas.drawCircle(Offset(hc.dx - 2.6 * s, hc.dy + 0.5 * s), 0.42 * s, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(hc.dx + 2.0 * s, hc.dy + 0.5 * s), 0.42 * s, Paint()..color = Colors.white);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(hc.dx - 3.8 * s, hc.dy + 2.6 * s), width: 2.2 * s, height: 1.3 * s),
      Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.42),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(hc.dx + 3.8 * s, hc.dy + 2.6 * s), width: 2.2 * s, height: 1.3 * s),
      Paint()..color = CozyPalette.roseHeart.withValues(alpha: 0.42),
    );
    canvas.drawArc(
      Rect.fromCenter(center: Offset(hc.dx, hc.dy + 2.7 * s), width: 3.0 * s, height: 2.0 * s),
      0.15,
      math.pi - 0.3,
      false,
      CozyPalette.outlinePaint(strokeWidth: 0.85 * s, alpha: 0.85),
    );
  }

  void _paintExitArch(
    Canvas canvas,
    Offset c,
    OutingStation st,
    bool isActive,
    double s,
    Paint outline,
  ) {
    final archP = Paint()
      ..color = st.awningColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.6 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(c.dx, c.dy - 10 * s), width: 44 * s, height: 48 * s),
      math.pi,
      math.pi,
      false,
      archP,
    );
    // Clean "Go Home" pill placed BELOW the arch bases so the full arch shines!
    final pillC = Offset(c.dx, c.dy + 4 * s);
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(center: pillC, width: 72 * s, height: 16 * s),
      const Radius.circular(999),
    );
    canvas.drawRRect(pill, Paint()..color = isActive ? CozyPalette.butterYellow : CozyPalette.cream);
    canvas.drawRRect(pill, outline);
    _drawLabel(canvas, '🏡 ${st.title}', pillC, 7.6 * s, CozyPalette.cocoaInk);
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize.clamp(6.8, 12.0),
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: 150);
    tp.paint(canvas, Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.5));
  }

  @override
  bool shouldRepaint(covariant OutingWorldPainter oldDelegate) {
    return oldDelegate.destination != destination ||
        oldDelegate.momX != momX ||
        oldDelegate.momY != momY ||
        oldDelegate.momFacingLeft != momFacingLeft ||
        oldDelegate.momWalking != momWalking ||
        oldDelegate.activeStationId != activeStationId ||
        oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.targetTile != targetTile;
  }
}

/// Charming scrolling neighborhood travel cutscene between Tahanan and the
/// Palengke Market / Appliance Showroom.
class TravelScenePainter extends CustomPainter {
  TravelScenePainter({
    required this.destination,
    required this.progress,
    required this.timeSeconds,
    required this.momOutfitColorHex,
    this.returningHome = false,
  });

  final OutingDestination destination;
  final double progress;
  final double timeSeconds;
  final String momOutfitColorHex;
  final bool returningHome;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final w = size.width;
    final h = size.height;
    final dir = returningHome ? -1.0 : 1.0;
    final scroll = progress * 340.0 * dir;
    final outline = CozyPalette.outlinePaint(strokeWidth: 1.2, alpha: 0.45);

    // 1. Warm sunlit sky gradient
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9ED1EE), Color(0xFFFFF1CE)],
          stops: [0.0, 0.72],
        ).createShader(Offset.zero & size),
    );

    // Glowing morning sun
    final sunC = Offset(w * 0.78, h * 0.22);
    canvas.drawCircle(
      sunC,
      46,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFF8CA).withValues(alpha: 0.9),
            const Color(0xFFFFDC73).withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: sunC, radius: 46)),
    );
    canvas.drawCircle(sunC, 18, Paint()..color = const Color(0xFFFFFCE6));

    // Drifting clouds
    for (var i = 0; i < 3; i++) {
      final cx = ((i * w * 0.42 - scroll * 0.16) % (w + 120)) - 40;
      final cy = h * (0.16 + (i % 2) * 0.10);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 64, height: 22), Paint()..color = Colors.white.withValues(alpha: 0.85));
      canvas.drawOval(Rect.fromCenter(center: Offset(cx + 18, cy + 5), width: 42, height: 18), Paint()..color = Colors.white.withValues(alpha: 0.78));
    }

    // 2. Soft distant hills
    final hillY = h * 0.62;
    final hills = Path()
      ..moveTo(0, h)
      ..lineTo(0, hillY)
      ..quadraticBezierTo(w * 0.25, hillY - 38, w * 0.55, hillY + 4)
      ..quadraticBezierTo(w * 0.82, hillY - 30, w, hillY - 6)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFFCDE1C3));

    // 3. Scrolling pastel '90s Filipino Capiz houses, sari-sari store & trees!
    final roadTop = h * 0.68;
    const itemSpan = 165.0;
    final houseColors = [
      const Color(0xFFFDE6CC),
      const Color(0xFFE9F2EC),
      const Color(0xFFF9E1E3),
      const Color(0xFFF6E7C1),
    ];
    for (var i = -1; i < (w / itemSpan).ceil() + 3; i++) {
      final rawX = i * itemSpan - (scroll % itemSpan);
      final idx = ((i + (scroll / itemSpan).floor()) % 4 + 4) % 4;
      final baseX = rawX;

      // Swaying palm/malunggay tree between houses
      final sway = math.sin(timeSeconds * 1.8 + idx) * 4.0;
      final treeX = baseX - 24;
      canvas.drawLine(
        Offset(treeX, roadTop),
        Offset(treeX + sway * 0.4, roadTop - 58),
        Paint()
          ..color = const Color(0xFF9C7654)
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(Offset(treeX + sway - 10, roadTop - 60), 14, Paint()..color = CozyPalette.leafGreen);
      canvas.drawCircle(Offset(treeX + sway + 10, roadTop - 62), 13, Paint()..color = const Color(0xFF84BA84));
      canvas.drawCircle(Offset(treeX + sway, roadTop - 72), 14, Paint()..color = const Color(0xFF96C78F));

      // Charming Capiz house silhouette (every 3rd house has a sari-sari awning!)
      final houseRect = Rect.fromLTWH(baseX, roadTop - 66, 94, 66);
      canvas.drawRect(houseRect, Paint()..color = houseColors[idx]);
      canvas.drawRect(houseRect, outline);
      // Terracotta roof gable
      final roof = Path()
        ..moveTo(baseX - 10, roadTop - 64)
        ..lineTo(baseX + 47, roadTop - 98)
        ..lineTo(baseX + 104, roadTop - 64)
        ..close();
      canvas.drawPath(
        roof,
        Paint()..color = idx.isEven ? CozyPalette.terracotta : CozyPalette.honeyWood,
      );
      canvas.drawPath(roof, outline);
      // Capiz window panes
      final win = Rect.fromLTWH(baseX + 14, roadTop - 48, 28, 22);
      canvas.drawRect(win, Paint()..color = const Color(0xFFFFF5D4));
      canvas.drawRect(win, outline);
      canvas.drawLine(Offset(win.center.dx, win.top), Offset(win.center.dx, win.bottom), outline);
      canvas.drawLine(Offset(win.left, win.center.dy), Offset(win.right, win.center.dy), outline);
      // Door / Sari-sari awning
      if (idx == 2) {
        canvas.drawRect(
          Rect.fromLTWH(baseX + 48, roadTop - 48, 36, 10),
          Paint()..color = CozyPalette.sage,
        );
        canvas.drawRect(
          Rect.fromLTWH(baseX + 52, roadTop - 38, 28, 22),
          Paint()..color = CozyPalette.butterYellow,
        );
      } else {
        canvas.drawRect(
          Rect.fromLTWH(baseX + 56, roadTop - 38, 24, 38),
          Paint()..color = CozyPalette.windowFrame,
        );
      }
    }

    // 4. Sidewalk & sunlit street
    canvas.drawRect(
      Rect.fromLTWH(0, roadTop, w, 18),
      Paint()..color = const Color(0xFFEBDCCB),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, roadTop + 18, w, h - roadTop),
      Paint()..color = const Color(0xFFD5C9BC),
    );
    // Dashed lane line
    for (var i = -1; i < (w / 60).ceil() + 2; i++) {
      final lx = i * 60.0 - (scroll * 1.1 % 60.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(lx, roadTop + 42, 30, 5), const Radius.circular(3)),
        Paint()..color = CozyPalette.cream.withValues(alpha: 0.72),
      );
    }

    // 5. Passing cute pastel Jeepney silhouette behind/beside Mom!
    final jeepBounce = math.sin(timeSeconds * 11.0) * 1.5;
    final jeepX = returningHome
        ? w * (0.85 - progress * 0.72)
        : w * (0.12 + progress * 0.72);
    _paintPastelJeepney(canvas, Offset(jeepX, roadTop + 52 + jeepBounce), returningHome, outline);

    // 6. Walking happy chibi Mom with her woven bayong on the sidewalk!
    final momScreenX = w * 0.50;
    final momScreenY = roadTop + 14;
    CharacterPainter.paintMom(
      canvas,
      Offset(momScreenX, momScreenY),
      68.0,
      timeSeconds,
      outfitColorHex: momOutfitColorHex,
      pose: CharacterPose.carryingBayong,
      facingLeft: returningHome,
      speechBubble: returningHome
          ? 'Going home to Milo! 🏡'
          : (destination == OutingDestination.palengkeMarket
              ? 'Off to Palengke! 🧺'
              : 'Appliance Showroom! 🛍️'),
    );
  }

  void _paintPastelJeepney(
    Canvas canvas,
    Offset center,
    bool facingLeft,
    Paint outline,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (facingLeft) canvas.scale(-1, 1);

    // Soft wheel shadows
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(0, 6), width: 92, height: 10),
      Paint()..color = CozyPalette.shadowSoft,
    );
    // Pastel body
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-42, -32, 74, 34),
      const Radius.circular(8),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFFFFE5B8));
    canvas.drawRRect(body, outline);
    // Classic colorful jeepney stripe
    canvas.drawRect(const Rect.fromLTWH(-42, -11, 74, 5), Paint()..color = CozyPalette.terracotta);
    canvas.drawRect(const Rect.fromLTWH(-42, -6, 74, 3), Paint()..color = CozyPalette.sage);
    // Front hood
    final hood = RRect.fromRectAndRadius(
      const Rect.fromLTWH(24, -18, 22, 20),
      const Radius.circular(5),
    );
    canvas.drawRRect(hood, Paint()..color = CozyPalette.peach);
    canvas.drawRRect(hood, outline);
    // Windows
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-34, -27, 48, 12), const Radius.circular(3)),
      Paint()..color = const Color(0xFFCDE9F4),
    );
    // Cute wheels
    for (final wx in [-24.0, 22.0]) {
      canvas.drawCircle(Offset(wx, 2), 9, Paint()..color = const Color(0xFF564A47));
      canvas.drawCircle(Offset(wx, 2), 4, Paint()..color = CozyPalette.cream);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant TravelScenePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.destination != destination ||
        oldDelegate.returningHome != returningHome;
  }
}
