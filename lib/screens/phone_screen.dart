import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

String _formatPesoPhone(int amount) {
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final fromRight = digits.length - i;
    buffer.write(digits[i]);
    if (fromRight > 1 && fromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  return '₱$buffer';
}

/// Stylized pastel Smartphone housing Calls (incoming & outgoing husband calls),
/// Messages (with quick replies), Dates & Anniversary planner, and Polaroid Album.
class PhoneScreen extends StatefulWidget {
  const PhoneScreen({
    super.key,
    required this.controller,
    this.audio,
    this.isDocked = false,
  });

  final GameController controller;
  final CozyAudioService? audio;
  final bool isDocked;

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen>
    with SingleTickerProviderStateMixin {
  int _selectedTab = 0; // 0: Calls, 1: Messages, 2: Dates, 3: Album
  String _selectedGroceryItemId = 'malunggay';
  String? _lastCallResponse;
  int _selectedDateDayOffset = 0;
  int _cutsceneLineIndex = 0;
  DateCutsceneScript? _lastSeenCutscene;
  bool _markReadScheduled = false;
  int _shutterFlashSeq = 0;

  late final AnimationController _ringPulseController;

  @override
  void initState() {
    super.initState();
    _ringPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    _lastSeenCutscene = widget.controller.activeDateCutscene;
    widget.controller.addListener(_onControllerChanged);
    _syncRingAnimation();
  }

  @override
  void didUpdateWidget(covariant PhoneScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _lastSeenCutscene = widget.controller.activeDateCutscene;
      _syncRingAnimation();
      _maybeScheduleMarkMessagesRead();
    }
  }

  void _onControllerChanged() {
    final cutscene = widget.controller.activeDateCutscene;
    if (cutscene != _lastSeenCutscene) {
      _lastSeenCutscene = cutscene;
      _cutsceneLineIndex = 0;
    }
    _syncRingAnimation();
    _maybeScheduleMarkMessagesRead();
  }

  void _syncRingAnimation() {
    final shouldPulse = widget.controller.hasIncomingCall && _selectedTab == 0;
    if (shouldPulse) {
      if (!_ringPulseController.isAnimating) {
        _ringPulseController.repeat();
      }
    } else if (_ringPulseController.isAnimating) {
      _ringPulseController.stop();
      _ringPulseController.value = 0;
    }
  }

  void _maybeScheduleMarkMessagesRead() {
    if (_selectedTab != 1 ||
        widget.controller.unreadMessagesCount <= 0 ||
        _markReadScheduled) {
      return;
    }
    _markReadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _markReadScheduled = false;
      if (mounted &&
          _selectedTab == 1 &&
          widget.controller.unreadMessagesCount > 0) {
        widget.controller.markMessagesRead();
      }
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _ringPulseController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    widget.audio?.playTap();
    setState(() {
      _selectedTab = index;
    });
    _syncRingAnimation();
    _maybeScheduleMarkMessagesRead();
  }

  void _handleAnswerIncoming(int optionIndex) {
    final response = widget.controller.answerIncomingCall(optionIndex);
    if (response != null) {
      widget.audio?.playHeart();
      setState(() => _lastCallResponse = response);
      _syncRingAnimation();
    }
  }

  void _handleOutgoingCall(OutgoingCallAction action) {
    if (action.schedulesGrocery) {
      widget.audio?.playPhoneRing();
    } else {
      widget.audio?.playHeart();
    }
    final response = widget.controller.callHusbandAction(
      action.actionType,
      requestedItemId:
          action.schedulesGrocery ? _selectedGroceryItemId : null,
    );
    if (response != null) {
      setState(() => _lastCallResponse = response);
    }
  }

  void _handlePlanDate(DateTheme theme) {
    final targetDay = theme == DateTheme.anniversaryStaycation
        ? widget.controller.state.phone.nextAnniversaryDay
        : widget.controller.state.day + _selectedDateDayOffset;
    final created = widget.controller.planDate(theme, targetDay);
    if (created != null) {
      widget.audio?.playHeart();
    } else {
      widget.audio?.playTap();
    }
  }

  void _handleCelebrateDate(PlannedDate date, {required bool allowEarly}) {
    final memory = widget.controller.celebratePlannedDate(
      date.id,
      allowEarly: allowEarly,
    );
    if (memory != null) {
      widget.audio?.playLevelUp();
      setState(() {
        _cutsceneLineIndex = 0;
      });
    }
  }

  void _handleSaveCutsceneToAlbum() {
    widget.audio?.playSuccess();
    setState(() {
      _shutterFlashSeq++;
      _selectedTab = 3;
    });
    widget.controller.clearDateCutscene();
    _syncRingAnimation();
  }

  Future<void> _showPolaroidLightbox(FamilyMemory mem, int index) async {
    widget.audio?.playTap();
    final frameTint = switch (mem.category) {
      'anniversary' => CozyPalette.blush.withValues(alpha: 0.52),
      'date' => CozyPalette.warmAmber.withValues(alpha: 0.34),
      'milestone' => CozyPalette.sageLight,
      _ => CozyPalette.peach.withValues(alpha: 0.4),
    };
    final categoryLabel = switch (mem.category) {
      'anniversary' => 'Anniversary',
      'date' => 'Date Night',
      'milestone' => 'Milestone',
      _ => 'Family Memory',
    };
    final startTilt = (index.isEven ? -0.05 : 0.05);

    await showDialog<void>(
      context: context,
      barrierColor: CozyPalette.cocoaInk.withValues(alpha: 0.55),
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 340),
              curve: Curves.easeOutBack,
              builder: (context, t, child) {
                return Transform.translate(
                  offset: Offset(0, (1.0 - t) * 20),
                  child: Transform.rotate(
                    angle: startTilt * (1.0 - t),
                    child: Transform.scale(
                      scale: 0.88 + 0.12 * t,
                      child: child,
                    ),
                  ),
                );
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: CozyPalette.softBorder, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.28),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 170,
                          decoration: BoxDecoration(
                            color: frameTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Stack(
                            children: [
                              Center(
                                child: Text(
                                  mem.emoji,
                                  style: const TextStyle(fontSize: 72),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                top: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.88),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    categoryLabel,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: CozyPalette.terracotta,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 10,
                                bottom: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    'Day ${mem.day}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: CozyPalette.cocoaInk,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          mem.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: CozyPalette.cocoaInk,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          mem.caption,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.82),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () {
                            widget.audio?.playTap();
                            Navigator.of(ctx).pop();
                          },
                          icon: const Icon(Icons.close_rounded, size: 17),
                          label: const Text('Close Polaroid'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDragHandle() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Container(
          key: const ValueKey('phone_drag_handle'),
          width: 40,
          height: 4.5,
          decoration: BoxDecoration(
            color: CozyPalette.cocoaInk.withValues(alpha: 0.24),
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final cutscene = widget.controller.activeDateCutscene;

        return Scaffold(
          backgroundColor: CozyPalette.cream,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxHeight < 620;
              return SafeArea(
                top: !isCompact && !widget.isDocked,
                child: Column(
                  children: [
                    if (isCompact && !widget.isDocked) _buildDragHandle(),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Padding(
                            padding: isCompact
                                ? const EdgeInsets.fromLTRB(10, 0, 10, 6)
                                : const EdgeInsets.fromLTRB(12, 8, 12, 8),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF6B534B),
                                borderRadius:
                                    BorderRadius.circular(isCompact ? 26 : 32),
                                boxShadow: [
                                  BoxShadow(
                                    color: CozyPalette.cocoaInk
                                        .withValues(alpha: 0.22),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              padding: EdgeInsets.all(isCompact ? 4 : 6),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(isCompact ? 22 : 26),
                                child: Container(
                                  color: CozyPalette.cream,
                                  child: Stack(
                                    children: [
                                      Column(
                                        children: [
                                          _buildStatusBar(
                                            context,
                                            isCompact: isCompact,
                                          ),
                                          Expanded(
                                            child: AnimatedSwitcher(
                                              duration: const Duration(
                                                  milliseconds: 170),
                                              switchInCurve: Curves.easeOutCubic,
                                              switchOutCurve: Curves.easeInCubic,
                                              transitionBuilder:
                                                  (child, animation) {
                                                final slide = Tween<Offset>(
                                                  begin:
                                                      const Offset(0.03, 0.0),
                                                  end: Offset.zero,
                                                ).animate(animation);
                                                return FadeTransition(
                                                  opacity: animation,
                                                  child: SlideTransition(
                                                    position: slide,
                                                    child: child,
                                                  ),
                                                );
                                              },
                                              child: KeyedSubtree(
                                                key: ValueKey(
                                                  'phone_tab_$_selectedTab',
                                                ),
                                                child: switch (_selectedTab) {
                                                  0 => _buildCallsTab(
                                                      isCompact: isCompact,
                                                    ),
                                                  1 => _buildMessagesTab(
                                                      isCompact: isCompact,
                                                    ),
                                                  2 => _buildDatesTab(
                                                      isCompact: isCompact,
                                                    ),
                                                  _ => _buildAlbumTab(
                                                      isCompact: isCompact,
                                                    ),
                                                },
                                              ),
                                            ),
                                          ),
                                          _buildBottomNav(isCompact: isCompact),
                                        ],
                                      ),
                                      if (cutscene != null)
                                        Positioned.fill(
                                          child: _DateCutsceneOverlay(
                                            script: cutscene,
                                            lineIndex: _cutsceneLineIndex,
                                            isCompact: isCompact,
                                            onNextLine: () {
                                              widget.audio?.playTap();
                                              setState(
                                                () => _cutsceneLineIndex++,
                                              );
                                            },
                                            onSaveToAlbum:
                                                _handleSaveCutsceneToAlbum,
                                          ),
                                        ),
                                      if (_shutterFlashSeq > 0)
                                        Positioned.fill(
                                          child: IgnorePointer(
                                            child: TweenAnimationBuilder<double>(
                                              key: ValueKey(
                                                'shutter_$_shutterFlashSeq',
                                              ),
                                              tween: Tween<double>(
                                                begin: 0.92,
                                                end: 0.0,
                                              ),
                                              duration: const Duration(
                                                  milliseconds: 360),
                                              curve: Curves.easeOutQuad,
                                              builder: (context, alpha, _) {
                                                if (alpha <= 0.01) {
                                                  return const SizedBox.shrink();
                                                }
                                                return ColoredBox(
                                                  color: Colors.white
                                                      .withValues(alpha: alpha),
                                                );
                                              },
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
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildStatusBar(BuildContext context, {bool isCompact = false}) {
    return Container(
      padding: isCompact
          ? EdgeInsets.fromLTRB(14, 3, widget.isDocked ? 14 : 4, 3)
          : EdgeInsets.fromLTRB(14, 6, widget.isDocked ? 14 : 4, 6),
      decoration: BoxDecoration(
        color: CozyPalette.peach.withValues(alpha: 0.36),
        border: const Border(
          bottom: BorderSide(color: CozyPalette.softBorder),
        ),
      ),
      child: Row(
        children: [
          Text(
            widget.controller.timeOfDayLabel,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const Spacer(),
          Container(
            width: 56,
            height: 6,
            decoration: BoxDecoration(
              color: CozyPalette.cocoaInk.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const Spacer(),
          const Icon(Icons.signal_cellular_alt_rounded,
              size: 14, color: CozyPalette.cocoaInk),
          const SizedBox(width: 4),
          const Icon(Icons.battery_full_rounded,
              size: 15, color: CozyPalette.cocoaInk),
          if (!widget.isDocked) ...[
            const SizedBox(width: 2),
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              tooltip: 'Close Phone',
              onPressed: () {
                widget.audio?.playTap();
                Navigator.of(context).maybePop();
              },
              icon: const Icon(Icons.close_rounded, size: 21),
              color: CozyPalette.cocoaInk,
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: CALLS
  // ---------------------------------------------------------------------------

  Widget _buildCallsTab({bool isCompact = false}) {
    final state = widget.controller.state;
    final phone = state.phone;
    final incoming = phone.activeIncomingCall;
    final isAfterFivePm = state.minuteOfDay >= 1020;
    final missing = widget.controller.missingIngredientsForPinnedRecipes;

    final sortedGroceries = List<GroceryItem>.from(GroceryCatalog.all)
      ..sort((a, b) {
        final aMissing = (missing[a.id] ?? 0) > 0;
        final bMissing = (missing[b.id] ?? 0) > 0;
        if (aMissing != bMissing) return aMissing ? -1 : 1;
        return 0;
      });
    final selectedGroceryId =
        sortedGroceries.any((g) => g.id == _selectedGroceryItemId)
            ? _selectedGroceryItemId
            : sortedGroceries.first.id;

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        // Love Meter + Husband Status + Baon Status
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                CozyPalette.blush.withValues(alpha: 0.4),
                CozyPalette.peach.withValues(alpha: 0.35),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: CozyPalette.blush.withValues(alpha: 0.7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: CozyPalette.skyBlue.withValues(alpha: 0.65),
                    child: const Text('👨', style: TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          phone.husbandName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        Text(
                          phone.husbandAtWork
                              ? 'At work • home at 5:00 PM'
                              : 'Home with family 🏡',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: phone.baonPackedToday
                          ? CozyPalette.mint.withValues(alpha: 0.8)
                          : CozyPalette.cardSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: CozyPalette.softBorder),
                    ),
                    child: Text(
                      phone.baonPackedToday ? 'Baon Packed ✓' : 'No Baon Yet',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.favorite_rounded,
                      size: 16, color: CozyPalette.terracotta),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0.0,
                        end: (phone.loveScore / 100.0).clamp(0.0, 1.0),
                      ),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: value.clamp(0.0, 1.0),
                            minHeight: 9,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.7),
                            color: CozyPalette.terracotta,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${phone.loveScore.round()}/100',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ],
              ),
              if (phone.pendingHusbandDelivery.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: CozyPalette.cardSurface.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${isAfterFivePm ? "🛍️ For Tomorrow's 5:00 PM" : '🛍️ Bringing at 5:00 PM'}: ${phone.pendingHusbandDelivery.entries.map((e) => '${e.value}× ${GroceryCatalog.byId(e.key)?.name ?? e.key}').join(', ')}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Incoming Call Card with radial ripple ring
        if (incoming != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CozyPalette.warmAmber.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: CozyPalette.terracotta,
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: AnimatedBuilder(
                        animation: _ringPulseController,
                        builder: (context, child) {
                          final t1 = _ringPulseController.value;
                          final t2 = (_ringPulseController.value + 0.5) % 1.0;
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              _rippleRing(t1),
                              _rippleRing(t2),
                              child!,
                            ],
                          );
                        },
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: CozyPalette.terracotta,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.ring_volume_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Incoming Call • ${incoming.callerName}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          Text(
                            incoming.title,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: CozyPalette.terracotta,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      tooltip: 'Dismiss Call',
                      onPressed: () {
                        widget.audio?.playTap();
                        widget.controller.dismissIncomingCall();
                      },
                      icon: const Icon(Icons.call_end_rounded,
                          color: CozyPalette.errorSoft),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: CozyPalette.cardSurface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '"${incoming.greeting}"',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontStyle: FontStyle.italic,
                      color: CozyPalette.cocoaInk,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < incoming.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: ElevatedButton(
                      onPressed: () => _handleAnswerIncoming(i),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: i == 0
                            ? CozyPalette.terracotta
                            : CozyPalette.sage,
                        foregroundColor:
                            i == 0 ? Colors.white : CozyPalette.cocoaInk,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      child: Text(
                        incoming.options[i].label,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_lastCallResponse != null) ...[
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: CozyPalette.mint.withValues(alpha: 0.48),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CozyPalette.sage.withValues(alpha: 0.6)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💬 ', style: TextStyle(fontSize: 15)),
                Expanded(
                  child: Text(
                    _lastCallResponse!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        // Outgoing Call Husband quick-dial cards
        Row(
          children: [
            Expanded(
              child: Text(
                'Call ${phone.husbandName}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: CozyPalette.cocoaInk,
                ),
              ),
            ),
            if (!phone.husbandAtWork)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: CozyPalette.mint.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: CozyPalette.sage.withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  'At home now',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
          ],
        ),
        if (!phone.husbandAtWork)
          Padding(
            padding: const EdgeInsets.only(top: 3, bottom: 2),
            child: Text(
              'He’s home with you — quick dials still leave sweet messages!',
              style: TextStyle(
                fontSize: 11,
                color: CozyPalette.cocoaInk.withValues(alpha: 0.68),
              ),
            ),
          ),
        const SizedBox(height: 8),
        ...DialogueCatalog.outgoingHusbandActions.map((action) {
          final remainingPabili = widget.controller.remainingPabiliToday;
          final canBudget = widget.controller.canRequestBudgetToday;
          final remainingMissYou =
              (PhoneState.maxMissYouPerDay - phone.missYouCountToday)
                  .clamp(0, PhoneState.maxMissYouPerDay);

          final (limitLabel, isCapped) = switch (action.actionType) {
            'request_budget' => (
                canBudget ? '1/1 today' : '0/1 today',
                !canBudget,
              ),
            'ask_grocery' => (
                '$remainingPabili/${PhoneState.maxPabiliPerDay} left',
                remainingPabili <= 0,
              ),
            'miss_you' => (
                '$remainingMissYou/${PhoneState.maxMissYouPerDay} left',
                !widget.controller.canMissYouToday,
              ),
            _ => ('Anytime', false),
          };

          final effectiveSubtitle = (action.schedulesGrocery && isAfterFivePm)
              ? "For Tomorrow's 5:00 PM delivery"
              : action.subtitle;

          final shouldSoften = isCapped || (!phone.husbandAtWork && !action.schedulesGrocery);

          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Opacity(
              opacity: isCapped ? 0.68 : (shouldSoften ? 0.92 : 1.0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isCapped
                      ? CozyPalette.cream
                      : CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isCapped
                        ? CozyPalette.softBorder.withValues(alpha: 0.7)
                        : CozyPalette.softBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(action.emoji, style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    action.label,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                      color: CozyPalette.cocoaInk,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isCapped
                                          ? CozyPalette.softBorder
                                              .withValues(alpha: 0.55)
                                          : (action.actionType == 'check_in'
                                              ? CozyPalette.mint
                                                  .withValues(alpha: 0.6)
                                              : CozyPalette.peach
                                                  .withValues(alpha: 0.42)),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      limitLabel,
                                      style: TextStyle(
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w800,
                                        color: isCapped
                                            ? CozyPalette.cocoaInk
                                                .withValues(alpha: 0.62)
                                            : CozyPalette.cocoaInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                isCapped
                                    ? 'Daily limit reached — resets tomorrow morning'
                                    : effectiveSubtitle,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        ElevatedButton(
                          onPressed: isCapped
                              ? null
                              : () => _handleOutgoingCall(action),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(58, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 13),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('Call'),
                        ),
                      ],
                    ),
                    if (action.schedulesGrocery) ...[
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: selectedGroceryId,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: isAfterFivePm
                              ? "For Tomorrow's 5:00 PM"
                              : 'Pick grocery item for 5:00 PM',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: sortedGroceries.map((g) {
                          final needQty = missing[g.id] ?? 0;
                          return DropdownMenuItem(
                            value: g.id,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${g.emoji} ${g.name}',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                                if (needQty > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: CozyPalette.terracotta
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: CozyPalette.terracotta
                                            .withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Text(
                                      'Need $needQty',
                                      style: const TextStyle(
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w800,
                                        color: CozyPalette.terracotta,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: isCapped
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _selectedGroceryItemId = val);
                                }
                              },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _rippleRing(double progress) {
    final size = 28.0 + progress * 18.0;
    final alpha = (1.0 - progress).clamp(0.0, 1.0) * 0.55;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: CozyPalette.terracotta.withValues(alpha: alpha),
          width: 2.0,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: MESSAGES
  // ---------------------------------------------------------------------------

  Widget _buildMessagesTab({bool isCompact = false}) {
    final messages = widget.controller.state.phone.messages;
    if (messages.isEmpty) {
      return const Center(
        child: Text('No cozy messages yet.'),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final msg = messages[index];
        final isMom = msg.isFromPlayer;
        final avatarColor = switch (msg.senderRole) {
          'husband' => CozyPalette.skyBlue.withValues(alpha: 0.65),
          'lola' => CozyPalette.peach.withValues(alpha: 0.7),
          'neighbor' => CozyPalette.sageLight,
          _ => CozyPalette.blush.withValues(alpha: 0.5),
        };
        final avatarEmoji = switch (msg.senderRole) {
          'husband' => '👨',
          'lola' => '👵',
          'neighbor' => '👩',
          _ => '💖',
        };

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Align(
            alignment: isMom ? Alignment.centerRight : Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 310),
              child: Column(
                crossAxisAlignment:
                    isMom ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!isMom) ...[
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: avatarColor,
                          child: Text(
                            avatarEmoji,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                        const SizedBox(width: 7),
                      ],
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: isMom
                                ? CozyPalette.peach.withValues(alpha: 0.55)
                                : CozyPalette.cardSurface,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(18),
                              topRight: const Radius.circular(18),
                              bottomLeft: Radius.circular(isMom ? 18 : 6),
                              bottomRight: Radius.circular(isMom ? 6 : 18),
                            ),
                            border: Border.all(color: CozyPalette.softBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMom)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    msg.senderName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: CozyPalette.terracotta,
                                    ),
                                  ),
                                ),
                              Text(
                                msg.text,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: CozyPalette.cocoaInk,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Day ${msg.day}',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (msg.hasUnansweredChoices) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(left: 37),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var ci = 0; ci < msg.choices.length; ci++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 5),
                              child: OutlinedButton(
                                onPressed: () {
                                  final choice = msg.choices[ci];
                                  final ok = widget.controller
                                      .replyToMessage(msg.id, ci);
                                  if (ok) {
                                    if (choice.cashBonus > 0) {
                                      widget.audio?.playCoin();
                                    } else {
                                      widget.audio?.playTap();
                                    }
                                  }
                                },
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: CozyPalette.sageLight
                                      .withValues(alpha: 0.55),
                                  side: const BorderSide(
                                    color: CozyPalette.sage,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                child: Text(
                                  msg.choices[ci].label,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: DATES & ANNIVERSARY
  // ---------------------------------------------------------------------------

  Widget _buildDatesTab({bool isCompact = false}) {
    final state = widget.controller.state;
    final finance = state.finance;
    final phone = state.phone;
    final daysToAnniv = (phone.nextAnniversaryDay - state.day).clamp(0, 999);
    final nextBill = finance.bills.where((b) => !b.isPaid).toList()
      ..sort((a, b) => a.dueDay.compareTo(b.dueDay));

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        // Upcoming milestones strip
        Row(
          children: [
            Expanded(
              child: _calendarMiniCard(
                emoji: '💰',
                title: 'Payday',
                value: 'Day ${finance.nextPaydayDay}',
                bg: CozyPalette.sageLight,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _calendarMiniCard(
                emoji: '🧾',
                title: 'Next Bill',
                value: nextBill.isEmpty
                    ? 'All Paid'
                    : 'Day ${nextBill.first.dueDay}',
                bg: CozyPalette.peach.withValues(alpha: 0.4),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _calendarMiniCard(
                emoji: '💞',
                title: 'Anniv.',
                value: daysToAnniv == 0 ? 'Today!' : 'In ${daysToAnniv}d',
                bg: CozyPalette.blush.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (phone.plannedDates.isNotEmpty) ...[
          const Text(
            'Planned Dates',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: CozyPalette.cocoaInk,
            ),
          ),
          const SizedBox(height: 6),
          ...phone.plannedDates.map((d) {
            final isFutureDate = state.day < d.scheduledDay;
            final isExactDay = state.day == d.scheduledDay;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: d.isCelebrated
                      ? CozyPalette.mint.withValues(alpha: 0.35)
                      : CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: d.isCelebrated
                        ? CozyPalette.sage
                        : (isExactDay
                            ? CozyPalette.sage
                            : CozyPalette.terracotta.withValues(alpha: 0.55)),
                  ),
                ),
                child: Row(
                  children: [
                    Text(d.theme.emoji, style: const TextStyle(fontSize: 22)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.title,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          const SizedBox(height: 2),
                          if (d.isCelebrated)
                            Text(
                              'Memory saved in Album 📸',
                              style: TextStyle(
                                fontSize: 11,
                                color:
                                    CozyPalette.cocoaInk.withValues(alpha: 0.72),
                              ),
                            )
                          else if (isExactDay)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: CozyPalette.mint.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Ready Today! (+5 Love)',
                                style: TextStyle(
                                  fontSize: 10.2,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF3E6440),
                                ),
                              ),
                            )
                          else if (!isFutureDate)
                            const Text(
                              'Ready Today!',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF4F7A52),
                              ),
                            )
                          else
                            Text(
                              'Scheduled Day ${d.scheduledDay} (+5 Love on time)',
                              style: TextStyle(
                                fontSize: 10.8,
                                color:
                                    CozyPalette.cocoaInk.withValues(alpha: 0.72),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (!d.isCelebrated)
                      ElevatedButton(
                        onPressed: () => _handleCelebrateDate(
                          d,
                          allowEarly: isFutureDate,
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isFutureDate
                              ? CozyPalette.peach
                              : CozyPalette.terracotta,
                          foregroundColor: isFutureDate
                              ? CozyPalette.cocoaInk
                              : Colors.white,
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          textStyle: const TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: Text(isFutureDate ? 'Celebrate Early' : 'Celebrate'),
                      )
                    else
                      const Icon(
                        Icons.verified_rounded,
                        color: CozyPalette.sage,
                      ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
        const Text(
          'Plan a Date or Anniversary',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: CozyPalette.cocoaInk,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _dayOffsetChip(0, 'Today (D${state.day})'),
            _dayOffsetChip(1, 'Tomorrow (D${state.day + 1})'),
            _dayOffsetChip(2, 'In 2d (D${state.day + 2})'),
          ],
        ),
        const SizedBox(height: 10),
        ...DateTheme.values.map((theme) {
          final targetDay = theme == DateTheme.anniversaryStaycation
              ? phone.nextAnniversaryDay
              : state.day + _selectedDateDayOffset;
          final alreadyPlanned = phone.plannedDates.any(
            (d) =>
                !d.isCelebrated &&
                d.theme == theme &&
                d.scheduledDay == targetDay,
          );
          final canAfford = finance.cash >= theme.cost;
          final canPlan = canAfford && !alreadyPlanned;

          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Opacity(
              opacity: alreadyPlanned ? 0.72 : 1.0,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: alreadyPlanned
                        ? CozyPalette.sage.withValues(alpha: 0.65)
                        : CozyPalette.softBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(theme.emoji, style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                theme.label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                              Text(
                                '+${theme.loveGain.round()} Love • ${_formatPesoPhone(theme.cost)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: CozyPalette.terracotta,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      theme.description,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.78),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: canPlan ? () => _handlePlanDate(theme) : null,
                        icon: Icon(
                          alreadyPlanned
                              ? Icons.event_available_rounded
                              : Icons.favorite_border_rounded,
                          size: 16,
                        ),
                        label: Text(
                          alreadyPlanned
                              ? 'Already Planned (D$targetDay)'
                              : (theme == DateTheme.anniversaryStaycation
                                  ? 'Plan Anniversary (D${phone.nextAnniversaryDay})'
                                  : 'Plan ${theme.label}'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _calendarMiniCard({
    required String emoji,
    required String title,
    required String value,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: CozyPalette.softBorder),
      ),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 2),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayOffsetChip(int offset, String label) {
    final selected = _selectedDateDayOffset == offset;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : CozyPalette.cocoaInk,
        ),
      ),
      selected: selected,
      selectedColor: CozyPalette.terracotta,
      backgroundColor: CozyPalette.cardSurface,
      onSelected: (_) {
        widget.audio?.playTap();
        setState(() => _selectedDateDayOffset = offset);
      },
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: POLAROID ALBUM
  // ---------------------------------------------------------------------------

  Widget _buildAlbumTab({bool isCompact = false}) {
    final memories = widget.controller.state.phone.memories;
    final placeholderSpecs = const <(String, String, IconData)>[
      ('Upcoming Milestone', 'Celebrate toddler firsts', Icons.auto_awesome_rounded),
      ('Next Date Night', 'Plan a cozy date', Icons.favorite_outline_rounded),
      ('Family Snapshot', 'More memories ahead', Icons.photo_camera_outlined),
    ];
    final placeholderCount = memories.length >= 4
        ? 0
        : (4 - memories.length).clamp(2, 3);
    final totalItems = memories.length + placeholderCount;

    return GridView.builder(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 12,
        childAspectRatio: 0.74,
      ),
      itemCount: totalItems,
      itemBuilder: (context, index) {
        if (index >= memories.length) {
          final specIdx = (index - memories.length) % placeholderSpecs.length;
          final (title, hint, icon) = placeholderSpecs[specIdx];
          return _buildPlaceholderPolaroid(title: title, hint: hint, icon: icon);
        }

        final mem = memories[index];
        final tilt = (index.isEven ? -1.0 : 1.0) * 0.025;
        final frameTint = switch (mem.category) {
          'anniversary' => CozyPalette.blush.withValues(alpha: 0.52),
          'date' => CozyPalette.warmAmber.withValues(alpha: 0.34),
          'milestone' => CozyPalette.sageLight,
          _ => CozyPalette.peach.withValues(alpha: 0.4),
        };

        return Transform.rotate(
          angle: tilt * math.pi * 0.5,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _showPolaroidLightbox(mem, index),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.fromLTRB(7, 7, 7, 9),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: CozyPalette.softBorder),
                  boxShadow: [
                    BoxShadow(
                      color: CozyPalette.honeyWood.withValues(alpha: 0.16),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 70,
                      decoration: BoxDecoration(
                        color: frameTint,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Text(
                              mem.emoji,
                              style: const TextStyle(fontSize: 32),
                            ),
                          ),
                          Positioned(
                            right: 5,
                            bottom: 4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.8),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'D${mem.day}',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      mem.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Expanded(
                      child: Text(
                        mem.caption,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlaceholderPolaroid({
    required String title,
    required String hint,
    required IconData icon,
  }) {
    return CustomPaint(
      painter: _DashedRoundedBorderPainter(
        color: CozyPalette.honeyWood.withValues(alpha: 0.42),
        radius: 10,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 10, 9, 10),
        decoration: BoxDecoration(
          color: CozyPalette.cardSurface.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: CozyPalette.peach.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 22,
                color: CozyPalette.cocoaInk.withValues(alpha: 0.42),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: CozyPalette.cocoaInk.withValues(alpha: 0.56),
                height: 1.2,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              hint,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.8,
                color: CozyPalette.cocoaInk.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BOTTOM NAV
  // ---------------------------------------------------------------------------

  Widget _buildBottomNav({bool isCompact = false}) {
    final unread = widget.controller.unreadMessagesCount;
    final ringing = widget.controller.hasIncomingCall;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: 6,
        vertical: isCompact ? 4 : 7,
      ),
      decoration: const BoxDecoration(
        color: CozyPalette.cardSurface,
        border: Border(top: BorderSide(color: CozyPalette.softBorder)),
      ),
      child: Row(
        children: [
          _navItem(
            0,
            'Calls',
            Icons.call_rounded,
            showDot: ringing,
            isCompact: isCompact,
          ),
          _navItem(
            1,
            'Messages',
            Icons.chat_bubble_rounded,
            badgeCount: unread,
            isCompact: isCompact,
          ),
          _navItem(
            2,
            'Dates',
            Icons.favorite_rounded,
            isCompact: isCompact,
          ),
          _navItem(
            3,
            'Album',
            Icons.photo_library_rounded,
            isCompact: isCompact,
          ),
        ],
      ),
    );
  }

  Widget _navItem(
    int index,
    String label,
    IconData icon, {
    bool showDot = false,
    int badgeCount = 0,
    bool isCompact = false,
  }) {
    final selected = _selectedTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => _selectTab(index),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: isCompact ? 3 : 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: selected
                        ? CozyPalette.terracotta
                        : CozyPalette.cocoaInk.withValues(alpha: 0.55),
                  ),
                  if (showDot || badgeCount > 0)
                    Positioned(
                      right: -5,
                      top: -3,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: CozyPalette.errorSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 10,
                          minHeight: 10,
                        ),
                        child: badgeCount > 0
                            ? Text(
                                '$badgeCount',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? CozyPalette.terracotta
                      : CozyPalette.cocoaInk.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Date cutscene overlay with gentle candlelight bokeh and typewriter fade-in.
class _DateCutsceneOverlay extends StatefulWidget {
  const _DateCutsceneOverlay({
    required this.script,
    required this.lineIndex,
    required this.isCompact,
    required this.onNextLine,
    required this.onSaveToAlbum,
  });

  final DateCutsceneScript script;
  final int lineIndex;
  final bool isCompact;
  final VoidCallback onNextLine;
  final VoidCallback onSaveToAlbum;

  @override
  State<_DateCutsceneOverlay> createState() => _DateCutsceneOverlayState();
}

class _DateCutsceneOverlayState extends State<_DateCutsceneOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bokehController;

  @override
  void initState() {
    super.initState();
    _bokehController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5400),
    )..repeat();
  }

  @override
  void dispose() {
    _bokehController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final script = widget.script;
    final clampedIndex = widget.lineIndex.clamp(0, script.lines.length - 1);
    final isLastLine = clampedIndex >= script.lines.length - 1;
    final line = script.lines[clampedIndex];

    return Container(
      color: CozyPalette.lavenderNight.withValues(alpha: 0.85),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _bokehController,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _CandlelightBokehPainter(
                      phase: _bokehController.value * 2 * math.pi,
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: widget.isCompact
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                : const EdgeInsets.all(18),
            child: Center(
              child: SingleChildScrollView(
                child: Container(
                  padding: widget.isCompact
                      ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                      : const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: CozyPalette.cream,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: CozyPalette.warmAmber,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: CozyPalette.warmAmber.withValues(alpha: 0.25),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        script.theme.emoji,
                        style: TextStyle(fontSize: widget.isCompact ? 28 : 42),
                      ),
                      SizedBox(height: widget.isCompact ? 3 : 6),
                      Text(
                        script.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: widget.isCompact ? 15.5 : 17,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                      SizedBox(height: widget.isCompact ? 8 : 12),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(widget.isCompact ? 10 : 14),
                        decoration: BoxDecoration(
                          color: CozyPalette.cardSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: CozyPalette.softBorder),
                        ),
                        child: TweenAnimationBuilder<double>(
                          key: ValueKey('cut_${script.title}_$clampedIndex'),
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          duration: Duration(
                            milliseconds:
                                (line.length * 16).clamp(320, 760),
                          ),
                          curve: Curves.easeOut,
                          builder: (context, t, _) {
                            final visibleCount =
                                (line.length * t).round().clamp(0, line.length);
                            return Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: line.substring(0, visibleCount),
                                    style: TextStyle(
                                      fontSize: widget.isCompact ? 12.5 : 13.5,
                                      color: CozyPalette.cocoaInk.withValues(
                                        alpha: (0.45 + 0.55 * t).clamp(0.0, 1.0),
                                      ),
                                      height: widget.isCompact ? 1.3 : 1.4,
                                    ),
                                  ),
                                  if (visibleCount < line.length)
                                    TextSpan(
                                      text: line.substring(visibleCount),
                                      style: TextStyle(
                                        fontSize: widget.isCompact ? 12.5 : 13.5,
                                        color: Colors.transparent,
                                        height: widget.isCompact ? 1.3 : 1.4,
                                      ),
                                    ),
                                ],
                              ),
                              textAlign: TextAlign.center,
                            );
                          },
                        ),
                      ),
                      if (isLastLine) ...[
                        SizedBox(height: widget.isCompact ? 8 : 12),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: widget.isCompact ? 7 : 10,
                          ),
                          decoration: BoxDecoration(
                            color: CozyPalette.sageLight.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '📸 ${script.memoryTitle}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                script.memoryCaption,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: CozyPalette.cocoaInk
                                      .withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(height: widget.isCompact ? 10 : 14),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed:
                              isLastLine ? widget.onSaveToAlbum : widget.onNextLine,
                          icon: Icon(
                            isLastLine
                                ? Icons.photo_album_rounded
                                : Icons.arrow_forward_rounded,
                          ),
                          label: Text(isLastLine ? 'Save to Album' : 'Next'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CandlelightBokehPainter extends CustomPainter {
  const _CandlelightBokehPainter({required this.phase});

  final double phase;

  static const _orbs = <(double x, double y, double r, double speed, Color c)>[
    (0.18, 0.22, 34, 1.0, Color(0xFFFFD89B)),
    (0.82, 0.18, 28, -0.8, Color(0xFFF6C2A8)),
    (0.12, 0.74, 42, 0.6, Color(0xFFFFC978)),
    (0.86, 0.78, 36, -1.1, Color(0xFFFFE5B8)),
    (0.52, 0.12, 24, 1.3, Color(0xFFFFDDA0)),
    (0.46, 0.88, 30, -0.7, Color(0xFFF2B6B6)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _orbs.length; i++) {
      final (nx, ny, radius, speed, color) = _orbs[i];
      final dx = math.sin(phase * speed + i) * 10.0;
      final dy = math.cos(phase * speed + i * 1.4) * 12.0;
      final pulse = 0.16 + 0.1 * (0.5 + 0.5 * math.sin(phase * 1.5 + i));
      final paint = Paint()
        ..color = color.withValues(alpha: pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
      canvas.drawCircle(
        Offset(nx * size.width + dx, ny * size.height + dy),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CandlelightBokehPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _DashedRoundedBorderPainter extends CustomPainter {
  const _DashedRoundedBorderPainter({
    required this.color,
    this.radius = 10,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius));
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    const dashWidth = 6.0;
    const dashGap = 4.5;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
