import 'dart:math' as math;
import 'dart:ui';

/// Clean 2:1 isometric projection math for the 6x6 room grid.
class IsoMath {
  const IsoMath({
    required this.tileWidth,
    required this.tileHeight,
    required this.origin,
    required this.wallHeight,
  });

  /// Number of tiles along both X and Y axes of every room.
  static const int gridSize = 6;

  final double tileWidth;
  final double tileHeight;
  final Offset origin;
  final double wallHeight;

  double get halfTileW => tileWidth * 0.5;
  double get halfTileH => tileHeight * 0.5;

  /// Slab thickness visible beneath the cutaway isometric floor edges.
  double get floorThickness => tileHeight * 0.42;

  /// Fits the complete 6x6 room (walls + floor slab + padding) comfortably
  /// inside [size], tuned for narrow 360-412px portrait viewports and wide screens.
  factory IsoMath.fitRoom(Size size) {
    final safeW = math.max(120.0, size.width);
    final safeH = math.max(120.0, size.height);

    // Total width spanned by 6x6 diamond is 6 * tileWidth.
    // Total vertical height is wallHeight + 6 * tileHeight + floorThickness.
    // With tileHeight = 0.5 * tileWidth and wallHeight = 1.48 * tileWidth:
    //   totalH = (1.48 + 3.0 + 0.21) * tileWidth = 4.69 * tileWidth.
    final maxTileByW = (safeW * 0.90) / gridSize;
    final maxTileByH = (safeH * 0.87) / 4.72;
    final tileW = math.max(24.0, math.min(maxTileByW, maxTileByH));
    final tileH = tileW * 0.5;
    final wallH = tileW * 1.48;
    final slabH = tileH * 0.42;

    final totalRoomH = wallH + (gridSize * tileH) + slabH;
    final topY = (safeH - totalRoomH) * 0.5 + wallH;
    // Slight vertical shift so wall decorations and bottom characters balance nicely.
    final origin = Offset(safeW * 0.5, topY + safeH * 0.015);

    return IsoMath(
      tileWidth: tileW,
      tileHeight: tileH,
      origin: origin,
      wallHeight: wallH,
    );
  }

  /// Projects isometric grid coordinates `(gx, gy, z)` into canvas coordinates.
  ///
  /// `(0, 0, 0)` maps to the top (back) corner of the floor diamond.
  /// Positive `gx` runs down-right; positive `gy` runs down-left; positive `z`
  /// rises straight upward in pixels.
  Offset gridToScreen(double gx, double gy, {double z = 0.0}) {
    return Offset(
      origin.dx + (gx - gy) * halfTileW,
      origin.dy + (gx + gy) * halfTileH - z,
    );
  }

  /// Returns the screen point at the center of tile `(gx, gy)` elevated by [z].
  Offset tileCenter(double gx, double gy, {double z = 0.0}) {
    return gridToScreen(gx + 0.5, gy + 0.5, z: z);
  }

  /// Returns the screen center of a multi-tile footprint `(width x height)`.
  Offset footprintCenter(
    double gx,
    double gy,
    int width,
    int height, {
    double z = 0.0,
  }) {
    return gridToScreen(gx + width * 0.5, gy + height * 0.5, z: z);
  }

  /// Exact inverse of [gridToScreen] on the ground plane (`z = 0`).
  ({double gx, double gy}) screenToGridFractional(Offset screen) {
    final dx = (screen.dx - origin.dx) / halfTileW;
    final dy = (screen.dy - origin.dy) / halfTileH;
    return (
      gx: (dx + dy) * 0.5,
      gy: (dy - dx) * 0.5,
    );
  }

  /// Maps a screen tap to an integer tile `(gx, gy)` inside `0..gridSize-1`.
  ///
  /// Returns `null` if the point lies outside the room floor unless
  /// [clampToBounds] is true.
  (int, int)? screenToGrid(Offset screen, {bool clampToBounds = false}) {
    final frac = screenToGridFractional(screen);
    final gx = frac.gx.floor();
    final gy = frac.gy.floor();
    if (clampToBounds) {
      return (gx.clamp(0, gridSize - 1), gy.clamp(0, gridSize - 1));
    }
    if (gx < 0 || gy < 0 || gx >= gridSize || gy >= gridSize) {
      return null;
    }
    return (gx, gy);
  }

  /// Painter's algorithm depth key (larger values render later / in front).
  static double depthKey(double gx, double gy, {double bias = 0.0}) {
    return gx + gy + bias;
  }

  /// Diamond path spanning `[gx, gx + width] x [gy, gy + height]` at height [z].
  Path tileDiamond(
    double gx,
    double gy, {
    double width = 1.0,
    double height = 1.0,
    double z = 0.0,
  }) {
    final top = gridToScreen(gx, gy, z: z);
    final right = gridToScreen(gx + width, gy, z: z);
    final bottom = gridToScreen(gx + width, gy + height, z: z);
    final left = gridToScreen(gx, gy + height, z: z);
    return Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(bottom.dx, bottom.dy)
      ..lineTo(left.dx, left.dy)
      ..close();
  }

  /// Top face of an axis-aligned isometric box.
  Path boxTop(
    double gx,
    double gy,
    double w,
    double h,
    double zBase,
    double zHeight,
  ) {
    return tileDiamond(gx, gy, width: w, height: h, z: zBase + zHeight);
  }

  /// Front-left face (`gy + h` edge) of an isometric box.
  Path boxLeftFace(
    double gx,
    double gy,
    double w,
    double h,
    double zBase,
    double zHeight,
  ) {
    final tl = gridToScreen(gx, gy + h, z: zBase + zHeight);
    final tr = gridToScreen(gx + w, gy + h, z: zBase + zHeight);
    final br = gridToScreen(gx + w, gy + h, z: zBase);
    final bl = gridToScreen(gx, gy + h, z: zBase);
    return Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();
  }

  /// Front-right face (`gx + w` edge) of an isometric box.
  Path boxRightFace(
    double gx,
    double gy,
    double w,
    double h,
    double zBase,
    double zHeight,
  ) {
    final tl = gridToScreen(gx + w, gy, z: zBase + zHeight);
    final tr = gridToScreen(gx + w, gy + h, z: zBase + zHeight);
    final br = gridToScreen(gx + w, gy + h, z: zBase);
    final bl = gridToScreen(gx + w, gy, z: zBase);
    return Path()
      ..moveTo(tl.dx, tl.dy)
      ..lineTo(tr.dx, tr.dy)
      ..lineTo(br.dx, br.dy)
      ..lineTo(bl.dx, bl.dy)
      ..close();
  }
}
