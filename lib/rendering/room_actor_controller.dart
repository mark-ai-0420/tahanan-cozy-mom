import 'dart:math' as math;

import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/furniture_painter.dart';
import 'package:tahanan_cozy_mom/rendering/isometric_room_painter.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

/// Smooth 60fps actor animation, furniture-aware pathing, and daily commute
/// controller for Mom, Toddler (Milo), and Husband (Paolo).
class RoomActorController {
  /// Exact grid anchor of the '90s Filipino Front Door threshold in Living Room.
  static const (double, double) frontDoorGrid = (5.1, 4.7);

  // Mom state
  double momX = 1.6;
  double momY = 3.6;
  bool momFacingLeft = false;
  CharacterPose momPose = CharacterPose.idle;
  String? momBubble;

  // Toddler state
  double toddlerX = 2.5;
  double toddlerY = 4.5;
  bool toddlerFacingLeft = false;
  ToddlerPose toddlerPose = ToddlerPose.playingBlocks;

  // Husband state
  double husbandX = 3.8;
  double husbandY = 3.2;
  bool husbandVisible = true;
  bool husbandFacingLeft = true;
  CharacterPose husbandPose = CharacterPose.idle;
  String? husbandBubble;
  bool husbandCarryingBag = false;

  // Internal navigation timers
  RoomId? _lastRoom;
  MomActivity _lastMomActivity = MomActivity.idle;
  HusbandActivity _lastHusbandActivity = HusbandActivity.morningHome;
  (double, double)? _momTarget;
  bool _momManualWalk = false;
  double _momIdleTimer = 3.8;
  double _momActionTimer = 0.0;
  bool _momWateringDone = false;
  double _toddlerTimer = 3.2;
  (double, double)? _toddlerTarget;
  ToddlerPose _toddlerRestPose = ToddlerPose.playingBlocks;
  bool _initialized = false;
  int _wanderSeed = 0;

  /// Requests Mom to walk smoothly to an open floor coordinate `(gx, gy)`.
  void walkMomTo(double gx, double gy) {
    _momTarget = (gx.clamp(0.45, 5.45), gy.clamp(0.85, 5.35));
    _momManualWalk = true;
    _momIdleTimer = 7.5;
    momPose = CharacterPose.walking;
  }

  /// Advances all room actors cleanly by [dt] seconds (clamped for stability).
  void update(double dt, GameController controller, double timeSeconds) {
    final safeDt = dt.clamp(0.0, 0.1);
    final state = controller.state;
    final room = state.activeRoom;

    if (!_initialized || _lastRoom != room) {
      _snapForRoom(state, controller);
      _lastRoom = room;
      _initialized = true;
    }

    _updateMom(safeDt, controller, state, room);
    _updateToddler(safeDt, state, room);
    _updateHusband(safeDt, controller, state, room);
  }

  void _snapForRoom(GameState state, GameController controller) {
    final room = state.activeRoom;
    final (mx, my) = IsometricRoomPainter.momGridSpot(room);
    momX = mx;
    momY = my;
    _momTarget = null;
    _momManualWalk = false;
    _momIdleTimer = 4.0;
    _momActionTimer = 0.0;
    _momWateringDone = false;
    momPose = CharacterPose.idle;
    momBubble = controller.momSpeechBubble;
    _lastMomActivity = controller.momActivity;

    toddlerX = state.toddler.gridX + 0.5;
    toddlerY = state.toddler.gridY + 0.5;
    _toddlerTarget = null;
    _toddlerTimer = 3.5;
    toddlerPose = state.toddler.isNapping
        ? ToddlerPose.napping
        : ToddlerPose.playingBlocks;

    final hActivity = controller.husbandActivity;
    _lastHusbandActivity = hActivity;
    final (hx, hy) = IsometricRoomPainter.husbandGridSpot(room);
    if (hActivity == HusbandActivity.returningHome) {
      husbandX = frontDoorGrid.$1;
      husbandY = frontDoorGrid.$2;
    } else {
      husbandX = hx;
      husbandY = hy;
    }
    husbandFacingLeft = true;
    husbandVisible = _isHusbandVisibleInRoom(hActivity, room);
    husbandCarryingBag = hActivity == HusbandActivity.leavingForWork ||
        hActivity == HusbandActivity.returningHome;
    husbandBubble = _husbandBubbleFor(hActivity);
    husbandPose = hActivity == HusbandActivity.leavingForWork ||
            hActivity == HusbandActivity.returningHome
        ? CharacterPose.walking
        : CharacterPose.idle;
  }

  void _updateMom(
    double dt,
    GameController controller,
    GameState state,
    RoomId room,
  ) {
    final activity = controller.momActivity;
    if (activity != _lastMomActivity) {
      final preserveManualWalk =
          activity == MomActivity.idle && _momManualWalk && _momTarget != null;
      _lastMomActivity = activity;
      if (!preserveManualWalk) {
        _momManualWalk = false;
        _momTarget = _resolveMomTarget(activity, controller, state, room);
      }
      _momActionTimer = 0.0;
      _momWateringDone = false;
      momBubble = controller.momSpeechBubble;
      if (activity == MomActivity.idle && !preserveManualWalk) {
        _momIdleTimer = 4.5;
      }
    } else if (controller.momSpeechBubble != null) {
      momBubble = controller.momSpeechBubble;
    }

    switch (activity) {
      case MomActivity.leavingHouse:
        momBubble ??= 'Off to palengke! 🧺';
        final arrived = _moveActor(
          frontDoorGrid.$1,
          frontDoorGrid.$2,
          2.65 * dt,
          isMom: true,
        );
        momPose = CharacterPose.carryingBayong;
        if (arrived) {
          momFacingLeft = false;
        }
        return;

      case MomActivity.wateringPlants:
        final target = controller.momTargetGrid ??
            _resolveMomTarget(activity, controller, state, room) ??
            (4.6, 1.3);
        if (_momWateringDone) {
          momPose = CharacterPose.idle;
          return;
        }
        final arrived = _moveActor(target.$1, target.$2, 2.0 * dt, isMom: true);
        if (!arrived) {
          momPose = CharacterPose.walking;
        } else {
          momPose = CharacterPose.wateringPlants;
          momBubble = controller.momSpeechBubble ?? 'Fresh water for you 💧';
          _momActionTimer += dt;
          if (_momActionTimer >= 2.2) {
            _momWateringDone = true;
            momPose = CharacterPose.idle;
          }
        }
        return;

      case MomActivity.sittingCouchPhone:
        final target = _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (2.0, 0.9);
        final arrived = _moveActor(target.$1, target.$2, 2.05 * dt, isMom: true);
        momPose = arrived
            ? CharacterPose.sittingCouchPhone
            : CharacterPose.walking;
        return;

      case MomActivity.sittingDeskBudget:
        final target = _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (4.5, 1.0);
        final arrived = _moveActor(target.$1, target.$2, 2.05 * dt, isMom: true);
        momPose = arrived
            ? CharacterPose.sittingDeskBudget
            : CharacterPose.walking;
        return;

      case MomActivity.cookingAtStove:
        final target = _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (1.5, 1.3);
        final arrived = _moveActor(target.$1, target.$2, 2.1 * dt, isMom: true);
        momPose = arrived ? CharacterPose.cooking : CharacterPose.walking;
        return;

      case MomActivity.sweepingFloor:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (3.4, 3.2);
        final arrived = _moveActor(target.$1, target.$2, 2.1 * dt, isMom: true);
        momPose = arrived ? CharacterPose.sweeping : CharacterPose.walking;
        return;

      case MomActivity.doingLaundry:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (2.4, 2.8);
        final arrived = _moveActor(target.$1, target.$2, 2.0 * dt, isMom: true);
        momPose = arrived ? CharacterPose.laundry : CharacterPose.walking;
        return;

      case MomActivity.washingDishes:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (2.5, 1.4);
        final arrived = _moveActor(target.$1, target.$2, 2.0 * dt, isMom: true);
        momPose = arrived ? CharacterPose.cooking : CharacterPose.walking;
        return;

      case MomActivity.tidyingToys:
      case MomActivity.playingWithToddler:
        final target = controller.momTargetGrid ??
            _momTarget ??
            (toddlerX - 0.55, toddlerY - 0.25);
        final arrived = _moveActor(target.$1, target.$2, 2.0 * dt, isMom: true);
        momPose = arrived ? CharacterPose.waving : CharacterPose.walking;
        return;

      case MomActivity.walking:
        final target = controller.momTargetGrid ?? _momTarget;
        if (target != null) {
          final arrived = _moveActor(target.$1, target.$2, 2.1 * dt, isMom: true);
          momPose = arrived ? CharacterPose.idle : CharacterPose.walking;
        } else {
          momPose = CharacterPose.idle;
        }
        return;

      case MomActivity.idle:
        momBubble = controller.momSpeechBubble;
        if (_momTarget != null) {
          final arrived = _moveActor(
            _momTarget!.$1,
            _momTarget!.$2,
            (_momManualWalk ? 2.15 : 1.25) * dt,
            isMom: true,
          );
          momPose = arrived ? CharacterPose.idle : CharacterPose.walking;
          if (arrived) {
            _momTarget = null;
            _momIdleTimer = _momManualWalk ? 8.0 : 6.8;
            _momManualWalk = false;
          }
          return;
        }
        momPose = CharacterPose.idle;
        _momIdleTimer -= dt;
        if (_momIdleTimer <= 0) {
          _momTarget = _pickOpenSpot(state, room, seedOffset: 3);
          _momIdleTimer = 7.0;
        }
    }
  }

  void _updateToddler(double dt, GameState state, RoomId room) {
    if (state.toddler.currentRoom != room) return;
    if (state.toddler.isNapping) {
      toddlerPose = ToddlerPose.napping;
      _toddlerTarget = null;
      return;
    }

    if (_toddlerTarget != null) {
      final arrived = _moveActor(
        _toddlerTarget!.$1,
        _toddlerTarget!.$2,
        0.92 * dt,
        isToddler: true,
      );
      toddlerPose = arrived ? _toddlerRestPose : ToddlerPose.toddling;
      if (arrived) {
        _toddlerTarget = null;
        _toddlerTimer = 5.4 + ((_wanderSeed % 3) * 0.6);
      }
      return;
    }

    toddlerPose = _toddlerRestPose;
    _toddlerTimer -= dt;
    if (_toddlerTimer <= 0) {
      _toddlerRestPose = (_wanderSeed.isEven)
          ? ToddlerPose.playingBlocks
          : ToddlerPose.huggingPlushie;
      _toddlerTarget = _pickOpenSpot(
        state,
        room,
        seedOffset: 7,
        minY: 2.3,
        maxY: 5.0,
      );
    }
  }

  void _updateHusband(
    double dt,
    GameController controller,
    GameState state,
    RoomId room,
  ) {
    final activity = controller.husbandActivity;
    final (homeX, homeY) = IsometricRoomPainter.husbandGridSpot(room);
    if (activity != _lastHusbandActivity) {
      _lastHusbandActivity = activity;
      if (activity == HusbandActivity.returningHome && room == RoomId.living) {
        husbandX = frontDoorGrid.$1;
        husbandY = frontDoorGrid.$2;
      }
    }

    husbandVisible = _isHusbandVisibleInRoom(activity, room);
    husbandBubble = _husbandBubbleFor(activity);
    if (!husbandVisible) return;

    switch (activity) {
      case HusbandActivity.morningHome:
        husbandCarryingBag = false;
        husbandBubble = null;
        final arrived = _moveActor(homeX, homeY, 1.4 * dt, isHusband: true);
        husbandPose = arrived ? CharacterPose.idle : CharacterPose.walking;
      case HusbandActivity.leavingForWork:
        husbandCarryingBag = true;
        final arrived = _moveActor(
          frontDoorGrid.$1,
          frontDoorGrid.$2,
          1.7 * dt,
          isHusband: true,
        );
        husbandPose = arrived ? CharacterPose.waving : CharacterPose.walking;
      case HusbandActivity.atWork:
        husbandCarryingBag = false;
        husbandVisible = false;
      case HusbandActivity.returningHome:
        husbandCarryingBag = true;
        final arrived = _moveActor(homeX, homeY, 1.65 * dt, isHusband: true);
        husbandPose = arrived ? CharacterPose.waving : CharacterPose.walking;
      case HusbandActivity.eveningHome:
        husbandCarryingBag = false;
        husbandBubble = null;
        final arrived = _moveActor(homeX, homeY, 1.4 * dt, isHusband: true);
        husbandPose = arrived ? CharacterPose.idle : CharacterPose.walking;
    }
  }

  bool _isHusbandVisibleInRoom(HusbandActivity activity, RoomId room) {
    if (activity == HusbandActivity.atWork) return false;
    if (activity == HusbandActivity.leavingForWork ||
        activity == HusbandActivity.returningHome) {
      return room == RoomId.living;
    }
    return true;
  }

  String? _husbandBubbleFor(HusbandActivity activity) {
    switch (activity) {
      case HusbandActivity.leavingForWork:
        return 'Off to work, mahal! 👋';
      case HusbandActivity.returningHome:
        return 'Nandito na ako! 🏡';
      case HusbandActivity.morningHome:
      case HusbandActivity.atWork:
      case HusbandActivity.eveningHome:
        return null;
    }
  }

  (double, double)? _resolveMomTarget(
    MomActivity activity,
    GameController controller,
    GameState state,
    RoomId room,
  ) {
    final items = state.placedFurniture.where((p) => p.room == room);

    (double, double)? findByPredicate(bool Function(PlacedFurniture, String) test, {double dy = 0.72, double dx = 0.0}) {
      for (final p in items) {
        final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
        final app = p.isAppliance ? AppliancesCatalog.byId(p.itemId) : null;
        final iconKey = furn?.iconKey ?? app?.iconKey ?? '';
        if (test(p, iconKey)) {
          final (rw, rh) = FurniturePainter.rotatedFootprint(
            furn?.width ?? 1,
            furn?.height ?? 1,
            p.rotationQuarterTurns,
          );
          return (
            (p.gridX + rw * 0.5 + dx).clamp(0.45, 5.45),
            (p.gridY + rh * 0.5 + dy).clamp(0.65, 5.35),
          );
        }
      }
      return null;
    }

    switch (activity) {
      case MomActivity.sittingCouchPhone:
        return findByPredicate((_, k) => k == 'sofa', dy: 0.42);
      case MomActivity.sittingDeskBudget:
        return findByPredicate(
          (p, k) => p.itemId == 'cozy_desk' || k == 'desk',
          dy: 0.58,
        );
      case MomActivity.cookingAtStove:
        return findByPredicate((_, k) => k == 'stove', dy: 0.85);
      case MomActivity.wateringPlants:
        if (controller.momTargetGrid != null) return controller.momTargetGrid;
        return findByPredicate(
          (p, k) =>
              p.itemId == 'malunggay_pot' ||
              p.itemId == 'balcony_herb_garden' ||
              k.startsWith('plant') ||
              k == 'herb_garden',
          dx: -0.65,
          dy: 0.45,
        );
      case MomActivity.leavingHouse:
        return frontDoorGrid;
      case MomActivity.sweepingFloor:
        return _choreTileFor(state, room, ChoreType.sweepFloor) ??
            controller.momTargetGrid;
      case MomActivity.doingLaundry:
        return _choreTileFor(state, room, ChoreType.laundry) ??
            controller.momTargetGrid;
      case MomActivity.washingDishes:
        return _choreTileFor(state, room, ChoreType.washDishes) ??
            controller.momTargetGrid;
      case MomActivity.tidyingToys:
        return _choreTileFor(state, room, ChoreType.tidyToys) ??
            controller.momTargetGrid;
      case MomActivity.playingWithToddler:
        return (toddlerX - 0.5, toddlerY - 0.25);
      case MomActivity.walking:
        return controller.momTargetGrid;
      case MomActivity.idle:
        return null;
    }
  }

  (double, double)? _choreTileFor(
    GameState state,
    RoomId room,
    ChoreType type,
  ) {
    for (final c in state.chores) {
      if (!c.isCompleted && c.room == room && c.type == type) {
        return (c.gridX + 0.25, c.gridY + 0.55);
      }
    }
    return null;
  }

  bool _moveActor(
    double targetX,
    double targetY,
    double maxStep, {
    bool isMom = false,
    bool isToddler = false,
    bool isHusband = false,
  }) {
    final curX = isMom ? momX : (isToddler ? toddlerX : husbandX);
    final curY = isMom ? momY : (isToddler ? toddlerY : husbandY);
    final dx = targetX - curX;
    final dy = targetY - curY;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= 0.05) {
      if (isMom) {
        momX = targetX;
        momY = targetY;
      } else if (isToddler) {
        toddlerX = targetX;
        toddlerY = targetY;
      } else {
        husbandX = targetX;
        husbandY = targetY;
      }
      return true;
    }

    final step = math.min(dist, maxStep);
    final nx = curX + (dx / dist) * step;
    final ny = curY + (dy / dist) * step;
    // Screen X delta in isometric projection is proportional to (dx - dy).
    final screenDx = dx - dy;
    final flipKnown = screenDx.abs() > 0.04;
    final faceLeft = screenDx < 0;

    if (isMom) {
      momX = nx;
      momY = ny;
      if (flipKnown) momFacingLeft = faceLeft;
    } else if (isToddler) {
      toddlerX = nx;
      toddlerY = ny;
      if (flipKnown) toddlerFacingLeft = faceLeft;
    } else if (isHusband) {
      husbandX = nx;
      husbandY = ny;
      if (flipKnown) husbandFacingLeft = faceLeft;
    }
    return false;
  }

  (double, double) _pickOpenSpot(
    GameState state,
    RoomId room, {
    required int seedOffset,
    double minY = 1.6,
    double maxY = 4.9,
  }) {
    _wanderSeed++;
    final candidates = [
      (1.4, 3.6),
      (2.8, 3.9),
      (3.6, 2.8),
      (2.1, 2.9),
      (4.1, 4.1),
      (1.7, 4.6),
      (3.2, 4.7),
      (4.5, 2.7),
    ];
    final items = state.placedFurniture.where((p) => p.room == room).toList();
    for (var i = 0; i < candidates.length; i++) {
      final idx = (_wanderSeed + seedOffset + i) % candidates.length;
      final (cx, cy) = candidates[idx];
      if (cy < minY || cy > maxY) continue;
      final blocked = items.any((p) {
        final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
        final iconKey = furn?.iconKey ?? '';
        if (iconKey == 'rug' ||
            iconKey == 'play_mat' ||
            iconKey == 'fairy_lights' ||
            iconKey == 'wall_frame') {
          return false;
        }
        final (rw, rh) = FurniturePainter.rotatedFootprint(
          furn?.width ?? 1,
          furn?.height ?? 1,
          p.rotationQuarterTurns,
        );
        return cx >= p.gridX - 0.15 &&
            cx <= p.gridX + rw + 0.15 &&
            cy >= p.gridY - 0.15 &&
            cy <= p.gridY + rh + 0.15;
      });
      if (!blocked) return (cx, cy);
    }
    return IsometricRoomPainter.momGridSpot(room);
  }
}
