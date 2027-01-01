import 'dart:collection';
import 'dart:math' as math;

import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/character_painter.dart';
import 'package:tahanan_cozy_mom/rendering/furniture_painter.dart';
import 'package:tahanan_cozy_mom/rendering/iso_math.dart';
import 'package:tahanan_cozy_mom/rendering/isometric_room_painter.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

/// Smooth 60fps actor animation, 6x6 furniture- & appliance-aware A* pathing,
/// soft separation, rituals, and daily commute controller for Mom, Milo, and Paolo.
class RoomActorController {
  /// Exact grid anchor of the '90s Filipino Front Door threshold in Living Room.
  static const (double, double) frontDoorGrid = (5.1, 4.7);

  static const double _minCoord = 0.35;
  static const double _maxCoord = 5.65;
  static const int _gridSize = IsoMath.gridSize;

  // Mom state
  double momX = 1.6;
  double momY = 3.6;
  bool momFacingLeft = false;
  CharacterPose momPose = CharacterPose.idle;
  String? momBubble;
  bool momSparkleEyes = false;

  // Toddler state
  double toddlerX = 2.5;
  double toddlerY = 4.5;
  bool toddlerFacingLeft = false;
  ToddlerPose toddlerPose = ToddlerPose.playingBlocks;
  bool toddlerBathing = false;

  // Husband state
  double husbandX = 3.8;
  double husbandY = 3.2;
  bool husbandVisible = true;
  bool husbandFacingLeft = true;
  CharacterPose husbandPose = CharacterPose.idle;
  String? husbandBubble;
  bool husbandCarryingBag = false;
  bool husbandWearingWorkOutfit = false;

  // Transient burst signals consumed by RoomViewport
  final List<(double, double)> _pendingHeartBursts = [];

  // Internal navigation & ritual timers
  RoomId? _lastRoom;
  MomActivity _lastMomActivity = MomActivity.idle;
  HusbandActivity _lastHusbandActivity = HusbandActivity.morningHome;
  double _lastEnergy = 75.0;
  int _lastCompletedChores = 0;
  double _momSparkleTimer = 0.0;
  (double, double)? _momTarget;
  bool _momManualWalk = false;
  double _momIdleTimer = 3.8;
  double _momActionTimer = 0.0;
  bool _momWateringDone = false;
  double _toddlerTimer = 3.2;
  double _toddlerWaveTimer = 0.0;
  (double, double)? _toddlerTarget;
  ToddlerPose _toddlerRestPose = ToddlerPose.playingBlocks;
  bool _husbandArrivedHome = false;
  double _husbandWaveTimer = 0.0;
  bool _initialized = false;
  int _wanderSeed = 0;

  // Cached grid & A* waypoint queues
  String _cachedLayoutKey = '';
  List<List<bool>> _blocked = List.generate(
    _gridSize,
    (_) => List.filled(_gridSize, false),
  );
  List<(double, double)> _momPath = const [];
  String _momPathKey = '';
  List<(double, double)> _toddlerPath = const [];
  String _toddlerPathKey = '';
  List<(double, double)> _husbandPath = const [];
  String _husbandPathKey = '';

  /// Requests Mom to walk smoothly to an open floor coordinate `(gx, gy)`.
  void walkMomTo(double gx, double gy) {
    _momTarget = (gx.clamp(_minCoord, _maxCoord), gy.clamp(_minCoord, _maxCoord));
    _momPathKey = '';
    _momManualWalk = true;
    _momIdleTimer = 7.5;
    momPose = CharacterPose.walking;
  }

  /// Triggers Milo's joyful wave animation when tapped.
  void notifyToddlerTapped() {
    _toddlerWaveTimer = 2.6;
    if (toddlerPose != ToddlerPose.napping) {
      toddlerPose = ToddlerPose.waving;
    }
  }

  /// Drains any queued world-space heart bursts (e.g. Paolo bag-drop greeting).
  List<(double, double)> consumePendingHeartBursts() {
    if (_pendingHeartBursts.isEmpty) return const [];
    final out = List<(double, double)>.from(_pendingHeartBursts);
    _pendingHeartBursts.clear();
    return out;
  }

  /// Advances all room actors cleanly by [dt] seconds (clamped for stability).
  void update(double dt, GameController controller, double timeSeconds) {
    final safeDt = dt.clamp(0.0, 0.1);
    final state = controller.state;
    final room = state.activeRoom;

    _syncBlockedGrid(state, room);

    if (!_initialized || _lastRoom != room) {
      _snapForRoom(state, controller);
      _lastRoom = room;
      _initialized = true;
    }

    // Track sparkle-eye trigger after chores or kape energy surge
    final completedChores = state.chores.where((c) => c.isCompleted).length;
    if (completedChores > _lastCompletedChores ||
        state.momStats.energy - _lastEnergy >= 12.0) {
      _momSparkleTimer = 4.2;
    }
    _lastCompletedChores = completedChores;
    _lastEnergy = state.momStats.energy;
    if (_momSparkleTimer > 0) {
      _momSparkleTimer = math.max(0.0, _momSparkleTimer - safeDt);
    }
    momSparkleEyes = _momSparkleTimer > 0 || state.momStats.energy >= 88.0;

    _updateMom(safeDt, controller, state, room, timeSeconds);
    _updateToddler(safeDt, controller, state, room);
    _updateHusband(safeDt, controller, state, room);
    _applySoftSeparation(controller, state, room, safeDt);
  }

  void _syncBlockedGrid(GameState state, RoomId room) {
    final items = state.placedFurniture.where((p) => p.room == room);
    final buf = StringBuffer(room.name);
    for (final p in items) {
      buf.write('|${p.itemId}:${p.gridX},${p.gridY},${p.rotationQuarterTurns},${p.isAppliance ? 1 : 0}');
    }
    final key = buf.toString();
    if (key == _cachedLayoutKey) return;
    _cachedLayoutKey = key;
    _momPathKey = '';
    _toddlerPathKey = '';
    _husbandPathKey = '';

    final grid = List.generate(
      _gridSize,
      (_) => List.filled(_gridSize, false),
    );
    for (final p in items) {
      final furn = p.isAppliance ? null : FurnitureCatalog.byId(p.itemId);
      final app = p.isAppliance ? AppliancesCatalog.byId(p.itemId) : null;
      final iconKey = furn?.iconKey ?? app?.iconKey ?? '';
      // Allow flat floor coverings, wall accents, and ceiling pendant lamps!
      if (iconKey == 'rug' ||
          iconKey == 'play_mat' ||
          iconKey == 'fairy_lights' ||
          iconKey == 'wall_frame' ||
          furn?.canPlaceOnWall == true ||
          p.itemId == 'pendant_glow_lamp') {
        continue;
      }
      final (rw, rh) = FurniturePainter.rotatedFootprint(
        furn?.width ?? 1,
        furn?.height ?? 1,
        p.rotationQuarterTurns,
      );
      for (var dx = 0; dx < rw; dx++) {
        for (var dy = 0; dy < rh; dy++) {
          final cx = (p.gridX + dx).clamp(0, _gridSize - 1);
          final cy = (p.gridY + dy).clamp(0, _gridSize - 1);
          grid[cx][cy] = true;
        }
      }
    }
    _blocked = grid;
  }

  void _snapForRoom(GameState state, GameController controller) {
    final room = state.activeRoom;
    final (mx, my) = IsometricRoomPainter.momGridSpot(room);
    momX = mx;
    momY = my;
    _momTarget = null;
    _momPath = const [];
    _momPathKey = '';
    _momManualWalk = false;
    _momIdleTimer = 4.0;
    _momActionTimer = 0.0;
    _momWateringDone = false;
    momPose = CharacterPose.idle;
    momBubble = controller.momSpeechBubble;
    _lastMomActivity = controller.momActivity;

    toddlerX = (state.toddler.gridX + 0.5).clamp(_minCoord, _maxCoord);
    toddlerY = (state.toddler.gridY + 0.5).clamp(_minCoord, _maxCoord);
    _toddlerTarget = null;
    _toddlerPath = const [];
    _toddlerPathKey = '';
    _toddlerTimer = 3.5;
    toddlerPose = state.toddler.isNapping
        ? ToddlerPose.napping
        : ToddlerPose.playingBlocks;

    final hActivity = controller.husbandActivity;
    _lastHusbandActivity = hActivity;
    _husbandArrivedHome = false;
    _husbandWaveTimer = 0.0;
    _husbandPath = const [];
    _husbandPathKey = '';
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
    husbandWearingWorkOutfit = hActivity == HusbandActivity.morningHome ||
        hActivity == HusbandActivity.leavingForWork ||
        hActivity == HusbandActivity.returningHome;
    husbandBubble = _husbandBubbleFor(hActivity);
    husbandPose = hActivity == HusbandActivity.leavingForWork ||
            hActivity == HusbandActivity.returningHome
        ? CharacterPose.walking
        : _husbandIdlePoseForRoom(room, hActivity);
  }

  void _updateMom(
    double dt,
    GameController controller,
    GameState state,
    RoomId room,
    double timeSeconds,
  ) {
    final activity = controller.momActivity;
    if (activity != _lastMomActivity) {
      final preserveManualWalk =
          activity == MomActivity.idle && _momManualWalk && _momTarget != null;
      _lastMomActivity = activity;
      if (!preserveManualWalk) {
        _momManualWalk = false;
        _momTarget = _resolveMomTarget(activity, controller, state, room);
        _momPathKey = '';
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
        final arrived = _moveActorAlongPath(
          frontDoorGrid.$1,
          frontDoorGrid.$2,
          2.65 * dt,
          actor: _ActorKind.mom,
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
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.0 * dt,
          actor: _ActorKind.mom,
          allowBlockedGoal: true,
        );
        if (!arrived) {
          momPose = CharacterPose.walking;
        } else {
          momPose = CharacterPose.wateringPlants;
          momBubble = controller.momSpeechBubble ?? 'Fresh water for you!';
          _momActionTimer += dt;
          if (_momActionTimer >= 2.2) {
            _momWateringDone = true;
            _momSparkleTimer = 3.6;
            momPose = CharacterPose.idle;
          }
        }
        return;

      case MomActivity.sittingCouchPhone:
        final target = _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (2.0, 0.9);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.05 * dt,
          actor: _ActorKind.mom,
          allowBlockedGoal: true,
        );
        momPose = arrived
            ? CharacterPose.sittingCouchPhone
            : CharacterPose.walking;
        return;

      case MomActivity.sittingDeskBudget:
        final target = _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (4.5, 1.0);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.05 * dt,
          actor: _ActorKind.mom,
          allowBlockedGoal: true,
        );
        momPose = arrived
            ? CharacterPose.sittingDeskBudget
            : CharacterPose.walking;
        return;

      case MomActivity.cookingAtStove:
        final target = _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (1.5, 1.3);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.1 * dt,
          actor: _ActorKind.mom,
          allowBlockedGoal: true,
        );
        momPose = arrived ? CharacterPose.cooking : CharacterPose.walking;
        return;

      case MomActivity.sweepingFloor:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (3.4, 3.2);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.1 * dt,
          actor: _ActorKind.mom,
        );
        momPose = arrived ? CharacterPose.sweeping : CharacterPose.walking;
        return;

      case MomActivity.doingLaundry:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (2.4, 2.8);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.0 * dt,
          actor: _ActorKind.mom,
        );
        if (arrived) {
          _momActionTimer += dt;
          momPose = (_momActionTimer % 6.4 < 3.2)
              ? CharacterPose.laundry
              : CharacterPose.foldingLaundry;
        } else {
          momPose = CharacterPose.walking;
        }
        return;

      case MomActivity.washingDishes:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (2.5, 1.4);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.0 * dt,
          actor: _ActorKind.mom,
          allowBlockedGoal: true,
        );
        momPose = arrived ? CharacterPose.washingDishes : CharacterPose.walking;
        return;

      case MomActivity.tidyingToys:
        final target = controller.momTargetGrid ??
            _momTarget ??
            _resolveMomTarget(activity, controller, state, room) ??
            (toddlerX - 0.55, toddlerY - 0.25);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.0 * dt,
          actor: _ActorKind.mom,
        );
        momPose = arrived ? CharacterPose.tidyingToys : CharacterPose.walking;
        return;

      case MomActivity.playingWithToddler:
        final target = controller.momTargetGrid ??
            _momTarget ??
            (toddlerX - 0.45, toddlerY - 0.15);
        final arrived = _moveActorAlongPath(
          target.$1,
          target.$2,
          2.0 * dt,
          actor: _ActorKind.mom,
        );
        if (arrived) {
          _momActionTimer += dt;
          momPose = (_momActionTimer % 4.4 < 2.2)
              ? CharacterPose.huggingMilo
              : CharacterPose.waving;
        } else {
          momPose = CharacterPose.walking;
        }
        return;

      case MomActivity.walking:
        final target = controller.momTargetGrid ?? _momTarget;
        if (target != null) {
          final arrived = _moveActorAlongPath(
            target.$1,
            target.$2,
            2.1 * dt,
            actor: _ActorKind.mom,
          );
          momPose = arrived ? CharacterPose.idle : CharacterPose.walking;
        } else {
          momPose = CharacterPose.idle;
        }
        return;

      case MomActivity.idle:
        momBubble = controller.momSpeechBubble;
        if (_momTarget != null) {
          final arrived = _moveActorAlongPath(
            _momTarget!.$1,
            _momTarget!.$2,
            (_momManualWalk ? 2.15 : 1.25) * dt,
            actor: _ActorKind.mom,
          );
          momPose = arrived ? CharacterPose.idle : CharacterPose.walking;
          if (arrived) {
            _momTarget = null;
            _momPathKey = '';
            _momIdleTimer = _momManualWalk ? 8.0 : 6.8;
            _momManualWalk = false;
          }
          return;
        }
        final morningKape = (room == RoomId.kitchen || room == RoomId.balcony) &&
            state.minuteOfDay < 540 &&
            (timeSeconds % 12.0 < 6.0);
        momPose = morningKape ? CharacterPose.sippingKape : CharacterPose.idle;
        _momIdleTimer -= dt;
        if (_momIdleTimer <= 0) {
          _momTarget = _pickOpenSpot(state, room, seedOffset: 3);
          _momPathKey = '';
          _momIdleTimer = 7.0;
        }
    }
  }

  void _updateToddler(
    double dt,
    GameController controller,
    GameState state,
    RoomId room,
  ) {
    if (state.toddler.currentRoom != room) return;
    final moodLower = state.toddler.moodBubble.toLowerCase();
    toddlerBathing = moodLower.contains('bath') ||
        moodLower.contains('bubble') ||
        moodLower.contains('soap') ||
        moodLower.contains('scrub') ||
        moodLower.contains('splash');

    if (state.toddler.isNapping) {
      toddlerPose = ToddlerPose.napping;
      _toddlerTarget = null;
      _toddlerPath = const [];
      _toddlerWaveTimer = 0.0;
      return;
    }

    if (_toddlerWaveTimer > 0) {
      _toddlerWaveTimer = math.max(0.0, _toddlerWaveTimer - dt);
    }

    final shouldWave = _toddlerWaveTimer > 0 ||
        controller.momActivity == MomActivity.playingWithToddler ||
        (controller.husbandActivity == HusbandActivity.returningHome &&
            husbandVisible);
    if (shouldWave) {
      toddlerPose = ToddlerPose.waving;
      toddlerFacingLeft = husbandVisible &&
              controller.husbandActivity == HusbandActivity.returningHome
          ? (husbandX - husbandY) < (toddlerX - toddlerY)
          : (momX - momY) < (toddlerX - toddlerY);
      return;
    }

    if (_toddlerTarget != null) {
      final arrived = _moveActorAlongPath(
        _toddlerTarget!.$1,
        _toddlerTarget!.$2,
        0.92 * dt,
        actor: _ActorKind.toddler,
      );
      toddlerPose = arrived ? _toddlerRestPose : ToddlerPose.toddling;
      if (arrived) {
        _toddlerTarget = null;
        _toddlerPathKey = '';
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
      _toddlerPathKey = '';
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
      _husbandPathKey = '';
      if (activity == HusbandActivity.returningHome && room == RoomId.living) {
        husbandX = frontDoorGrid.$1;
        husbandY = frontDoorGrid.$2;
        _husbandArrivedHome = false;
        _husbandWaveTimer = 0.0;
      } else if (activity != HusbandActivity.returningHome) {
        _husbandArrivedHome = false;
      }
    }

    husbandVisible = _isHusbandVisibleInRoom(activity, room);
    husbandBubble = _husbandBubbleFor(activity);
    if (!husbandVisible) return;

    if (_husbandWaveTimer > 0) {
      _husbandWaveTimer = math.max(0.0, _husbandWaveTimer - dt);
    }

    switch (activity) {
      case HusbandActivity.morningHome:
        husbandCarryingBag = false;
        husbandWearingWorkOutfit = true;
        husbandBubble = null;
        final arrived = _moveActorAlongPath(
          homeX,
          homeY,
          1.4 * dt,
          actor: _ActorKind.husband,
        );
        husbandPose = arrived
            ? _husbandIdlePoseForRoom(room, activity)
            : CharacterPose.walking;
      case HusbandActivity.leavingForWork:
        husbandCarryingBag = true;
        husbandWearingWorkOutfit = true;
        final arrived = _moveActorAlongPath(
          frontDoorGrid.$1,
          frontDoorGrid.$2,
          1.7 * dt,
          actor: _ActorKind.husband,
        );
        husbandPose = arrived ? CharacterPose.waving : CharacterPose.walking;
      case HusbandActivity.atWork:
        husbandCarryingBag = false;
        husbandVisible = false;
      case HusbandActivity.returningHome:
        if (_husbandArrivedHome) {
          husbandCarryingBag = false;
          husbandWearingWorkOutfit = false;
          husbandPose = _husbandWaveTimer > 0
              ? CharacterPose.waving
              : _husbandIdlePoseForRoom(room, activity);
        } else {
          husbandCarryingBag = true;
          husbandWearingWorkOutfit = true;
          final arrived = _moveActorAlongPath(
            homeX,
            homeY,
            1.65 * dt,
            actor: _ActorKind.husband,
          );
          if (arrived) {
            _husbandArrivedHome = true;
            husbandCarryingBag = false;
            husbandWearingWorkOutfit = false;
            _husbandWaveTimer = 2.8;
            husbandPose = CharacterPose.waving;
            _pendingHeartBursts.add((husbandX, husbandY));
          } else {
            husbandPose = CharacterPose.walking;
          }
        }
      case HusbandActivity.eveningHome:
        husbandCarryingBag = false;
        husbandWearingWorkOutfit = false;
        husbandBubble = null;
        final arrived = _moveActorAlongPath(
          homeX,
          homeY,
          1.4 * dt,
          actor: _ActorKind.husband,
        );
        husbandPose = arrived
            ? _husbandIdlePoseForRoom(room, activity)
            : CharacterPose.walking;
    }
  }

  CharacterPose _husbandIdlePoseForRoom(RoomId room, HusbandActivity activity) {
    switch (room) {
      case RoomId.kitchen:
      case RoomId.balcony:
        return CharacterPose.sippingKape;
      case RoomId.living:
        return activity == HusbandActivity.morningHome
            ? CharacterPose.sippingKape
            : CharacterPose.readingBook;
      case RoomId.nursery:
        return CharacterPose.tidyingToys;
      case RoomId.laundry:
        return CharacterPose.foldingLaundry;
      case RoomId.bedroom:
        return CharacterPose.idle;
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

    (double, double)? findByPredicate(
      bool Function(PlacedFurniture, String) test, {
      double dy = 0.72,
      double dx = 0.0,
    }) {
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
            (p.gridX + rw * 0.5 + dx).clamp(_minCoord, _maxCoord),
            (p.gridY + rh * 0.5 + dy).clamp(_minCoord, _maxCoord),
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
        return (
          (toddlerX - 0.45).clamp(_minCoord, _maxCoord),
          (toddlerY - 0.15).clamp(_minCoord, _maxCoord),
        );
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
        return (
          (c.gridX + 0.25).clamp(_minCoord, _maxCoord),
          (c.gridY + 0.55).clamp(_minCoord, _maxCoord),
        );
      }
    }
    return null;
  }

  bool _moveActorAlongPath(
    double rawTargetX,
    double rawTargetY,
    double maxStep, {
    required _ActorKind actor,
    bool allowBlockedGoal = false,
  }) {
    final targetX = rawTargetX.clamp(_minCoord, _maxCoord);
    final targetY = rawTargetY.clamp(_minCoord, _maxCoord);
    final curX = switch (actor) {
      _ActorKind.mom => momX,
      _ActorKind.toddler => toddlerX,
      _ActorKind.husband => husbandX,
    };
    final curY = switch (actor) {
      _ActorKind.mom => momY,
      _ActorKind.toddler => toddlerY,
      _ActorKind.husband => husbandY,
    };

    final totalDx = targetX - curX;
    final totalDy = targetY - curY;
    if (math.sqrt(totalDx * totalDx + totalDy * totalDy) <= 0.05) {
      _setActorPos(actor, targetX, targetY);
      _setActorPath(actor, const [], '');
      return true;
    }

    final goalCellX = targetX.floor().clamp(0, _gridSize - 1);
    final goalCellY = targetY.floor().clamp(0, _gridSize - 1);
    final pKey = '$goalCellX,$goalCellY,$allowBlockedGoal';
    final cachedKey = switch (actor) {
      _ActorKind.mom => _momPathKey,
      _ActorKind.toddler => _toddlerPathKey,
      _ActorKind.husband => _husbandPathKey,
    };
    var path = switch (actor) {
      _ActorKind.mom => _momPath,
      _ActorKind.toddler => _toddlerPath,
      _ActorKind.husband => _husbandPath,
    };

    if (cachedKey != pKey || path.isEmpty) {
      path = _computeAStarPath(
        curX,
        curY,
        targetX,
        targetY,
        allowBlockedGoal: allowBlockedGoal,
      );
      _setActorPath(actor, path, pKey);
    }

    final nextWp = path.isNotEmpty ? path.first : (targetX, targetY);
    final arrivedWp = _stepToward(actor, nextWp.$1, nextWp.$2, maxStep);
    if (arrivedWp) {
      if (path.length > 1) {
        _setActorPath(actor, path.sublist(1), pKey);
        return false;
      }
      _setActorPath(actor, const [], '');
      return true;
    }
    return false;
  }

  /// 6x6 A* pathfinder with BFS nearest-open-tile fallback and no corner cutting.
  List<(double, double)> _computeAStarPath(
    double startX,
    double startY,
    double goalX,
    double goalY, {
    required bool allowBlockedGoal,
  }) {
    final sx = startX.floor().clamp(0, _gridSize - 1);
    final sy = startY.floor().clamp(0, _gridSize - 1);
    var gx = goalX.floor().clamp(0, _gridSize - 1);
    var gy = goalY.floor().clamp(0, _gridSize - 1);

    if (sx == gx && sy == gy) {
      return [(goalX, goalY)];
    }

    if (_blocked[gx][gy] && !allowBlockedGoal) {
      final nearest = _nearestOpenCell(gx, gy, preferFromX: sx, preferFromY: sy);
      if (nearest != null) {
        gx = nearest.$1;
        gy = nearest.$2;
        goalX = gx + 0.5;
        goalY = gy + 0.5;
      }
    }

    int idx(int x, int y) => y * _gridSize + x;
    final total = _gridSize * _gridSize;
    final gScore = List<double>.filled(total, double.infinity);
    final fScore = List<double>.filled(total, double.infinity);
    final cameFrom = List<int>.filled(total, -1);
    final open = <int>{idx(sx, sy)};
    final closed = <int>{};

    double heuristic(int x, int y) {
      final dx = (x - gx).abs().toDouble();
      final dy = (y - gy).abs().toDouble();
      return math.sqrt(dx * dx + dy * dy);
    }

    gScore[idx(sx, sy)] = 0.0;
    fScore[idx(sx, sy)] = heuristic(sx, sy);

    const dirs = [
      (1, 0, 1.0),
      (-1, 0, 1.0),
      (0, 1, 1.0),
      (0, -1, 1.0),
      (1, 1, 1.414),
      (1, -1, 1.414),
      (-1, 1, 1.414),
      (-1, -1, 1.414),
    ];

    final goalIdx = idx(gx, gy);
    var found = false;
    while (open.isNotEmpty) {
      var current = open.first;
      var bestF = fScore[current];
      for (final node in open) {
        if (fScore[node] < bestF) {
          bestF = fScore[node];
          current = node;
        }
      }
      if (current == goalIdx) {
        found = true;
        break;
      }
      open.remove(current);
      closed.add(current);

      final cx = current % _gridSize;
      final cy = current ~/ _gridSize;

      for (final (dx, dy, cost) in dirs) {
        final nx = cx + dx;
        final ny = cy + dy;
        if (nx < 0 || ny < 0 || nx >= _gridSize || ny >= _gridSize) continue;
        final nIdx = idx(nx, ny);
        if (closed.contains(nIdx)) continue;

        final isGoalCell = nIdx == goalIdx && allowBlockedGoal;
        if (_blocked[nx][ny] && !isGoalCell) continue;
        // Prevent diagonal clipping through blocked furniture corners.
        if (dx != 0 && dy != 0) {
          if (_blocked[cx + dx][cy] || _blocked[cx][cy + dy]) {
            continue;
          }
        }

        final tentativeG = gScore[current] + cost;
        if (tentativeG < gScore[nIdx]) {
          cameFrom[nIdx] = current;
          gScore[nIdx] = tentativeG;
          fScore[nIdx] = tentativeG + heuristic(nx, ny);
          open.add(nIdx);
        }
      }
    }

    if (!found) {
      // Fallback straight line if completely boxed in by player decor.
      return [(goalX, goalY)];
    }

    final cells = <(int, int)>[];
    var cur = goalIdx;
    while (cur != -1 && cur != idx(sx, sy)) {
      cells.add((cur % _gridSize, cur ~/ _gridSize));
      cur = cameFrom[cur];
    }
    final reversed = cells.reversed.toList();
    final waypoints = <(double, double)>[];
    for (var i = 0; i < reversed.length - 1; i++) {
      waypoints.add((reversed[i].$1 + 0.5, reversed[i].$2 + 0.5));
    }
    waypoints.add((goalX, goalY));
    return waypoints;
  }

  (int, int)? _nearestOpenCell(
    int gx,
    int gy, {
    required int preferFromX,
    required int preferFromY,
  }) {
    final visited = List.generate(_gridSize, (_) => List.filled(_gridSize, false));
    final q = Queue<(int, int)>()..add((gx, gy));
    visited[gx][gy] = true;
    while (q.isNotEmpty) {
      final (cx, cy) = q.removeFirst();
      if (!_blocked[cx][cy]) return (cx, cy);
      for (final (dx, dy) in const [(0, 1), (0, -1), (1, 0), (-1, 0)]) {
        final nx = cx + dx;
        final ny = cy + dy;
        if (nx < 0 || ny < 0 || nx >= _gridSize || ny >= _gridSize) continue;
        if (visited[nx][ny]) continue;
        visited[nx][ny] = true;
        q.add((nx, ny));
      }
    }
    return (preferFromX, preferFromY);
  }

  bool _stepToward(_ActorKind actor, double targetX, double targetY, double maxStep) {
    final curX = switch (actor) {
      _ActorKind.mom => momX,
      _ActorKind.toddler => toddlerX,
      _ActorKind.husband => husbandX,
    };
    final curY = switch (actor) {
      _ActorKind.mom => momY,
      _ActorKind.toddler => toddlerY,
      _ActorKind.husband => husbandY,
    };
    final dx = targetX - curX;
    final dy = targetY - curY;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist <= 0.05) {
      _setActorPos(actor, targetX, targetY);
      return true;
    }

    final step = math.min(dist, maxStep);
    final nx = (curX + (dx / dist) * step).clamp(_minCoord, _maxCoord);
    final ny = (curY + (dy / dist) * step).clamp(_minCoord, _maxCoord);
    final screenDx = dx - dy;
    final flipKnown = screenDx.abs() > 0.04;
    final faceLeft = screenDx < 0;

    _setActorPos(actor, nx, ny);
    if (flipKnown) {
      switch (actor) {
        case _ActorKind.mom:
          momFacingLeft = faceLeft;
        case _ActorKind.toddler:
          toddlerFacingLeft = faceLeft;
        case _ActorKind.husband:
          husbandFacingLeft = faceLeft;
      }
    }
    return false;
  }

  void _applySoftSeparation(
    GameController controller,
    GameState state,
    RoomId room,
    double dt,
  ) {
    if (dt <= 0) return;
    final skipMom = controller.momActivity == MomActivity.playingWithToddler ||
        controller.momActivity == MomActivity.sittingCouchPhone ||
        controller.momActivity == MomActivity.sittingDeskBudget ||
        controller.momActivity == MomActivity.leavingHouse;
    final skipToddler = state.toddler.currentRoom != room ||
        state.toddler.isNapping ||
        controller.momActivity == MomActivity.playingWithToddler;
    final skipHusband = !husbandVisible ||
        controller.husbandActivity == HusbandActivity.leavingForWork ||
        controller.husbandActivity == HusbandActivity.returningHome;

    void separate(
      _ActorKind a,
      _ActorKind b,
      double minDist,
    ) {
      final (ax, ay) = _getActorPos(a);
      final (bx, by) = _getActorPos(b);
      final dx = ax - bx;
      final dy = ay - by;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d <= 0.001 || d >= minDist) return;
      final push = math.min((minDist - d) * 0.5, 0.9 * dt);
      final ux = dx / d;
      final uy = dy / d;
      final nax = (ax + ux * push).clamp(_minCoord, _maxCoord);
      final nay = (ay + uy * push).clamp(_minCoord, _maxCoord);
      final nbx = (bx - ux * push).clamp(_minCoord, _maxCoord);
      final nby = (by - uy * push).clamp(_minCoord, _maxCoord);
      if (!_blocked[nax.floor().clamp(0, 5)][nay.floor().clamp(0, 5)]) {
        _setActorPos(a, nax, nay);
      }
      if (!_blocked[nbx.floor().clamp(0, 5)][nby.floor().clamp(0, 5)]) {
        _setActorPos(b, nbx, nby);
      }
    }

    if (!skipMom && !skipHusband) {
      separate(_ActorKind.mom, _ActorKind.husband, 0.58);
    }
    if (!skipMom && !skipToddler) {
      separate(_ActorKind.mom, _ActorKind.toddler, 0.56);
    }
    if (!skipHusband && !skipToddler) {
      separate(_ActorKind.husband, _ActorKind.toddler, 0.56);
    }
  }

  (double, double) _getActorPos(_ActorKind actor) => switch (actor) {
        _ActorKind.mom => (momX, momY),
        _ActorKind.toddler => (toddlerX, toddlerY),
        _ActorKind.husband => (husbandX, husbandY),
      };

  void _setActorPos(_ActorKind actor, double x, double y) {
    final cx = x.clamp(_minCoord, _maxCoord);
    final cy = y.clamp(_minCoord, _maxCoord);
    switch (actor) {
      case _ActorKind.mom:
        momX = cx;
        momY = cy;
      case _ActorKind.toddler:
        toddlerX = cx;
        toddlerY = cy;
      case _ActorKind.husband:
        husbandX = cx;
        husbandY = cy;
    }
  }

  void _setActorPath(_ActorKind actor, List<(double, double)> path, String key) {
    switch (actor) {
      case _ActorKind.mom:
        _momPath = path;
        _momPathKey = key;
      case _ActorKind.toddler:
        _toddlerPath = path;
        _toddlerPathKey = key;
      case _ActorKind.husband:
        _husbandPath = path;
        _husbandPathKey = key;
    }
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
    for (var i = 0; i < candidates.length; i++) {
      final idx = (_wanderSeed + seedOffset + i) % candidates.length;
      final (cx, cy) = candidates[idx];
      if (cy < minY || cy > maxY) continue;
      final gx = cx.floor().clamp(0, _gridSize - 1);
      final gy = cy.floor().clamp(0, _gridSize - 1);
      if (!_blocked[gx][gy]) return (cx, cy);
    }
    return IsometricRoomPainter.momGridSpot(room);
  }
}

enum _ActorKind { mom, toddler, husband }
