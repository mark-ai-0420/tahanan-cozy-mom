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
  });

  final GameController controller;
  final CozyAudioService? audio;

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

  late final AnimationController _ringPulseController;

  @override
  void initState() {
    super.initState();
    _ringPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _syncRingAnimation();
  }

  void _syncRingAnimation() {
    final shouldPulse = widget.controller.hasIncomingCall && _selectedTab == 0;
    if (shouldPulse) {
      if (!_ringPulseController.isAnimating) {
        _ringPulseController.repeat(reverse: true);
      }
    } else {
      if (_ringPulseController.isAnimating) {
        _ringPulseController.stop();
        _ringPulseController.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _ringPulseController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    widget.audio?.playTap();
    setState(() {
      _selectedTab = index;
    });
    _syncRingAnimation();
    if (index == 1 && widget.controller.unreadMessagesCount > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.controller.markMessagesRead();
      });
    }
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

  void _handleCelebrateDate(PlannedDate date) {
    final memory = widget.controller.celebratePlannedDate(date.id);
    if (memory != null) {
      widget.audio?.playLevelUp();
      setState(() {
        _cutsceneLineIndex = 0;
      });
    }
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
        if (cutscene != _lastSeenCutscene) {
          _lastSeenCutscene = cutscene;
          _cutsceneLineIndex = 0;
        }
        if (widget.controller.hasIncomingCall && _selectedTab == 0) {
          if (!_ringPulseController.isAnimating) {
            _ringPulseController.repeat(reverse: true);
          }
        } else if (_ringPulseController.isAnimating) {
          _ringPulseController.stop();
          _ringPulseController.value = 0;
        }

        if (_selectedTab == 1 && widget.controller.unreadMessagesCount > 0) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _selectedTab == 1) {
              widget.controller.markMessagesRead();
            }
          });
        }

        return Scaffold(
          backgroundColor: CozyPalette.cream,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxHeight < 620;
              return SafeArea(
                top: !isCompact,
                child: Column(
                  children: [
                    if (isCompact) _buildDragHandle(),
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
                                            child: IndexedStack(
                                              index: _selectedTab,
                                              children: [
                                                _buildCallsTab(
                                                  isCompact: isCompact,
                                                ),
                                                _buildMessagesTab(
                                                  isCompact: isCompact,
                                                ),
                                                _buildDatesTab(
                                                  isCompact: isCompact,
                                                ),
                                                _buildAlbumTab(
                                                  isCompact: isCompact,
                                                ),
                                              ],
                                            ),
                                          ),
                                          _buildBottomNav(isCompact: isCompact),
                                        ],
                                      ),
                                      if (cutscene != null)
                                        Positioned.fill(
                                          child: _buildCutsceneOverlay(
                                            cutscene,
                                            isCompact: isCompact,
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
          ? const EdgeInsets.fromLTRB(14, 4, 6, 4)
          : const EdgeInsets.fromLTRB(14, 8, 6, 8),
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
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Close Phone',
            onPressed: () {
              widget.audio?.playTap();
              Navigator.of(context).maybePop();
            },
            icon: const Icon(Icons.close_rounded, size: 19),
            color: CozyPalette.cocoaInk,
          ),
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
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: (phone.loveScore / 100.0).clamp(0.0, 1.0),
                        minHeight: 9,
                        backgroundColor: Colors.white.withValues(alpha: 0.7),
                        color: CozyPalette.terracotta,
                      ),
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
                    '🛍️ Bringing at 5:00 PM: ${phone.pendingHusbandDelivery.entries.map((e) => '${e.value}× ${GroceryCatalog.byId(e.key)?.name ?? e.key}').join(', ')}',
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
        // Incoming Call Card
        if (incoming != null) ...[
          AnimatedBuilder(
            animation: _ringPulseController,
            builder: (context, child) {
              final scale = 1.0 + _ringPulseController.value * 0.018;
              return Transform.scale(scale: scale, child: child);
            },
            child: Container(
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
                      const Icon(
                        Icons.ring_volume_rounded,
                        color: CozyPalette.terracotta,
                        size: 22,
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
                        visualDensity: VisualDensity.compact,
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
        Text(
          'Call ${phone.husbandName}',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: CozyPalette.cocoaInk,
          ),
        ),
        const SizedBox(height: 8),
        ...DialogueCatalog.outgoingHusbandActions.map((action) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CozyPalette.cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: CozyPalette.softBorder),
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
                            Text(
                              action.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                            Text(
                              action.subtitle,
                              style: TextStyle(
                                fontSize: 11,
                                color:
                                    CozyPalette.cocoaInk.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton(
                        onPressed: () => _handleOutgoingCall(action),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 36),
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
                      initialValue: _selectedGroceryItemId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pick grocery item for 5:00 PM',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: GroceryCatalog.all
                          .map(
                            (g) => DropdownMenuItem(
                              value: g.id,
                              child: Text(
                                '${g.emoji} ${g.name}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedGroceryItemId = val);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
      ],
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
                        : CozyPalette.terracotta.withValues(alpha: 0.55),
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
                          Text(
                            d.isCelebrated
                                ? 'Memory saved in Album 📸'
                                : 'Scheduled Day ${d.scheduledDay}',
                            style: TextStyle(
                              fontSize: 11,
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
                        onPressed: () => _handleCelebrateDate(d),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          textStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: const Text('Celebrate'),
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
            _dayOffsetChip(2, 'Day ${state.day + 2}'),
          ],
        ),
        const SizedBox(height: 10),
        ...DateTheme.values.map((theme) {
          final canAfford = finance.cash >= theme.cost;
          return Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CozyPalette.cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: CozyPalette.softBorder),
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
                      onPressed: canAfford ? () => _handlePlanDate(theme) : null,
                      icon: const Icon(Icons.favorite_border_rounded, size: 16),
                      label: Text(
                        theme == DateTheme.anniversaryStaycation
                            ? 'Plan Anniversary (D${phone.nextAnniversaryDay})'
                            : 'Plan ${theme.label}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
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
    if (memories.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Celebrate dates and milestones to fill your cozy Polaroid album!',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return GridView.builder(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 12,
        childAspectRatio: 0.74,
      ),
      itemCount: memories.length,
      itemBuilder: (context, index) {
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
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // DATE CUTSCENE OVERLAY
  // ---------------------------------------------------------------------------

  Widget _buildCutsceneOverlay(
    DateCutsceneScript script, {
    bool isCompact = false,
  }) {
    final isLastLine = _cutsceneLineIndex >= script.lines.length - 1;
    final line = script.lines[_cutsceneLineIndex.clamp(0, script.lines.length - 1)];

    return Container(
      color: CozyPalette.lavenderNight.withValues(alpha: 0.82),
      padding: isCompact
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
          : const EdgeInsets.all(18),
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            padding: isCompact
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 10)
                : const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: CozyPalette.cream,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: CozyPalette.warmAmber,
                width: 2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  script.theme.emoji,
                  style: TextStyle(fontSize: isCompact ? 28 : 42),
                ),
                SizedBox(height: isCompact ? 3 : 6),
                Text(
                  script.title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: isCompact ? 15.5 : 17,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
                SizedBox(height: isCompact ? 8 : 12),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isCompact ? 10 : 14),
                  decoration: BoxDecoration(
                    color: CozyPalette.cardSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: CozyPalette.softBorder),
                  ),
                  child: Text(
                    line,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: isCompact ? 12.5 : 13.5,
                      color: CozyPalette.cocoaInk,
                      height: isCompact ? 1.3 : 1.4,
                    ),
                  ),
                ),
                if (isLastLine) ...[
                  SizedBox(height: isCompact ? 8 : 12),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: isCompact ? 7 : 10,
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
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: isCompact ? 10 : 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (!isLastLine) {
                        widget.audio?.playTap();
                        setState(() => _cutsceneLineIndex++);
                      } else {
                        widget.audio?.playSuccess();
                        widget.controller.clearDateCutscene();
                        _selectTab(3);
                      }
                    },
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
