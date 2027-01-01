import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';
import 'package:tahanan_cozy_mom/widgets/item_artwork.dart';

String _formatPeso(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final fromRight = digits.length - i;
    buffer.write(digits[i]);
    if (fromRight > 1 && fromRight % 3 == 1) {
      buffer.write(',');
    }
  }
  return '${negative ? '-' : ''}₱$buffer';
}

/// Mom's Household Hub: starts as a charming ruled Paper Budget Notebook
/// and upgrades into the pastel TahananOS laptop once `cozy_laptop` is owned.
class LaptopScreen extends StatefulWidget {
  const LaptopScreen({
    super.key,
    required this.controller,
    this.audio,
    this.onOpenAppliancesShop,
    this.onOpenGrocery,
    this.isDocked = false,
  });

  final GameController controller;
  final CozyAudioService? audio;
  final VoidCallback? onOpenAppliancesShop;
  final VoidCallback? onOpenGrocery;
  final bool isDocked;

  @override
  State<LaptopScreen> createState() => _LaptopScreenState();
}

class _LaptopScreenState extends State<LaptopScreen> {
  int _selectedTab = 0; // 0: Bills, 1: Budget, 2: Grocery, 3: Goals

  // Paper Notebook scroll jump keys
  final GlobalKey _notebookUpgradeKey = GlobalKey();
  final GlobalKey _notebookBillsKey = GlobalKey();
  final GlobalKey _notebookGroceryKey = GlobalKey();

  // Rubber-stamp animation tracking
  final Set<String> _stampedBillIds = <String>{};
  final Map<String, HouseholdBill> _transientPaidNotebookBills =
      <String, HouseholdBill>{};
  final Map<String, Timer> _notebookStampTimers = <String, Timer>{};

  // One-time Notebook -> TahananOS boot-up splash
  bool _lastHasLaptop = false;
  bool _bootSplashPlayed = false;
  bool _showBootSplash = false;
  Timer? _bootSplashTimer;

  @override
  void initState() {
    super.initState();
    _lastHasLaptop = widget.controller.hasLaptop;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant LaptopScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _lastHasLaptop = widget.controller.hasLaptop;
    }
  }

  void _onControllerChanged() {
    final nowHasLaptop = widget.controller.hasLaptop;
    if (!_lastHasLaptop && nowHasLaptop && !_bootSplashPlayed) {
      _bootSplashPlayed = true;
      _showBootSplash = true;
      widget.audio?.playSuccess();
      _bootSplashTimer?.cancel();
      _bootSplashTimer = Timer(const Duration(milliseconds: 1650), () {
        if (mounted) {
          setState(() => _showBootSplash = false);
        }
      });
      if (mounted) setState(() {});
    }
    _lastHasLaptop = nowHasLaptop;
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _bootSplashTimer?.cancel();
    for (final timer in _notebookStampTimers.values) {
      timer.cancel();
    }
    _notebookStampTimers.clear();
    super.dispose();
  }

  void _dismissBootSplash() {
    _bootSplashTimer?.cancel();
    if (_showBootSplash) {
      setState(() => _showBootSplash = false);
    }
  }

  void _jumpToSection(GlobalKey key) {
    widget.audio?.playTap();
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: 0.04,
      );
    }
  }

  void _openAppliances() {
    widget.audio?.playTap();
    if (widget.onOpenAppliancesShop != null) {
      widget.onOpenAppliancesShop!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _openGrocery() {
    widget.audio?.playTap();
    if (widget.onOpenGrocery != null) {
      widget.onOpenGrocery!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _handlePayBill(HouseholdBill bill, {bool fromNotebook = false}) {
    final ok = widget.controller.payBill(bill.id);
    if (ok) {
      widget.audio?.playPaperStamp();
      setState(() {
        _stampedBillIds.add(bill.id);
        if (fromNotebook) {
          _transientPaidNotebookBills[bill.id] =
              bill.copyWith(isPaid: true, paidOnDay: widget.controller.state.day);
        }
      });
      if (fromNotebook) {
        _notebookStampTimers[bill.id]?.cancel();
        _notebookStampTimers[bill.id] =
            Timer(const Duration(milliseconds: 1150), () {
          if (mounted) {
            setState(() {
              _transientPaidNotebookBills.remove(bill.id);
            });
          }
          _notebookStampTimers.remove(bill.id);
        });
      }
    } else {
      widget.audio?.playTap();
    }
  }

  void _handleSavingsDeposit() {
    final ok = widget.controller.depositToSavingsGoal(500);
    if (ok) {
      widget.audio?.playCoin();
    } else {
      widget.audio?.playTap();
    }
  }

  void _handleSavingsWithdraw() {
    final ok = widget.controller.withdrawFromSavingsGoal(500);
    if (ok) {
      widget.audio?.playCoin();
    } else {
      widget.audio?.playTap();
    }
  }

  Future<void> _showEditSavingsGoalDialog(SavingsGoal current) async {
    final titleCtrl = TextEditingController(text: current.title);
    final targetCtrl =
        TextEditingController(text: current.targetAmount.toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.savings_rounded, color: CozyPalette.terracotta),
              SizedBox(width: 8),
              Flexible(child: Text('Edit Savings Goal')),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  maxLength: 32,
                  decoration: const InputDecoration(
                    labelText: 'Goal Name',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Target Amount (₱)',
                    prefixText: '₱ ',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save Goal'),
            ),
          ],
        );
      },
    );

    if (saved == true && mounted) {
      final parsed = int.tryParse(targetCtrl.text.replaceAll(',', '').trim());
      final safeTarget =
          (parsed == null || parsed < 100) ? current.targetAmount : parsed;
      widget.controller.setSavingsGoal(titleCtrl.text, safeTarget);
      widget.audio?.playSuccess();
    }
    titleCtrl.dispose();
    targetCtrl.dispose();
  }

  Widget _buildDragHandle() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 4),
        child: Container(
          key: const ValueKey('laptop_drag_handle'),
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
                          constraints: const BoxConstraints(maxWidth: 500),
                          child: Padding(
                            padding: isCompact
                                ? const EdgeInsets.fromLTRB(10, 0, 10, 6)
                                : const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: widget.controller.hasLaptop
                                ? Stack(
                                    children: [
                                      _buildTahananOS(
                                        context,
                                        isCompact: isCompact,
                                      ),
                                      if (_showBootSplash)
                                        Positioned.fill(
                                          child: _TahananOsBootSplash(
                                            onDismiss: _dismissBootSplash,
                                          ),
                                        ),
                                    ],
                                  )
                                : _buildPaperNotebook(
                                    context,
                                    isCompact: isCompact,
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

  // ---------------------------------------------------------------------------
  // PAPER BUDGET NOTEBOOK (pre-laptop starter view)
  // ---------------------------------------------------------------------------

  Widget _buildPaperNotebook(BuildContext context, {bool isCompact = false}) {
    final state = widget.controller.state;
    final finance = state.finance;
    final dueBills = finance.bills.where((b) => !b.isPaid).toList();
    final displayBills = <HouseholdBill>[
      ...dueBills,
      for (final stamped in _transientPaidNotebookBills.values)
        if (!dueBills.any((b) => b.id == stamped.id)) stamped,
    ]..sort((a, b) => a.dueDay.compareTo(b.dueDay));

    final missing = widget.controller.missingIngredientsForPinnedRecipes;
    final noteItems = <String, int>{...missing};
    finance.groceryList.forEach((k, v) {
      if ((noteItems[k] ?? 0) < v) noteItems[k] = v;
    });

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        borderRadius: BorderRadius.circular(isCompact ? 20 : 24),
        border: Border.all(
          color: CozyPalette.honeyWood.withValues(alpha: 0.6),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.honeyWood.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(isCompact ? 18 : 22),
        child: Column(
          children: [
            // Notebook header
            Container(
              padding: isCompact
                  ? EdgeInsets.fromLTRB(14, 5, widget.isDocked ? 14 : 4, 5)
                  : EdgeInsets.fromLTRB(14, 10, widget.isDocked ? 14 : 6, 8),
              decoration: BoxDecoration(
                color: CozyPalette.peach.withValues(alpha: 0.35),
                border: Border(
                  bottom: BorderSide(
                    color: CozyPalette.terracotta.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    color: CozyPalette.terracotta,
                    size: isCompact ? 20 : 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Paper Budget Notebook',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: isCompact ? 15 : 16,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        Text(
                          'Kusina Ledger & Palengke Notes',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: isCompact ? 11 : 11.5,
                            fontWeight: FontWeight.w600,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.isDocked)
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      tooltip: 'Close Notebook',
                      onPressed: () {
                        widget.audio?.playTap();
                        Navigator.of(context).maybePop();
                      },
                      icon: const Icon(Icons.close_rounded),
                      color: CozyPalette.cocoaInk,
                    ),
                ],
              ),
            ),
            // Compact jump pills above the fold
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: isCompact ? 5 : 7,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF5E4),
                border: Border(
                  bottom: BorderSide(
                    color: CozyPalette.softBorder.withValues(alpha: 0.8),
                  ),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _jumpPill(
                      label: 'Bills',
                      icon: Icons.receipt_long_rounded,
                      onTap: () => _jumpToSection(_notebookBillsKey),
                      badgeCount: dueBills.length,
                    ),
                    const SizedBox(width: 6),
                    _jumpPill(
                      label: 'Grocery',
                      icon: Icons.shopping_basket_rounded,
                      onTap: () => _jumpToSection(_notebookGroceryKey),
                      badgeCount: noteItems.length,
                    ),
                    const SizedBox(width: 6),
                    _jumpPill(
                      label: 'Upgrade',
                      icon: Icons.laptop_mac_rounded,
                      onTap: () => _jumpToSection(_notebookUpgradeKey),
                      highlight: true,
                    ),
                  ],
                ),
              ),
            ),
            // Scrollable ruled paper body (ruled lines scroll naturally with content!)
            Expanded(
              child: SingleChildScrollView(
                child: CustomPaint(
                  painter: const _RuledPaperPainter(
                    firstLineY: 22.0,
                    marginTop: 0.0,
                  ),
                  child: Padding(
                    padding: isCompact
                        ? const EdgeInsets.fromLTRB(26, 10, 14, 18)
                        : const EdgeInsets.fromLTRB(26, 14, 14, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Cash & payday note
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color:
                                CozyPalette.cardSurface.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: CozyPalette.softBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Household Cash',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: CozyPalette.cocoaInk
                                            .withValues(alpha: 0.72),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _formatPeso(finance.cash),
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        color: CozyPalette.cocoaInk,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Safe after bills: ${_formatPeso(widget.controller.safeToSpendCash)}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            widget.controller.safeToSpendCash >=
                                                    0
                                                ? const Color(0xFF4F7A52)
                                                : CozyPalette.terracotta,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: CozyPalette.sageLight,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  'Payday: Day ${finance.nextPaydayDay}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Upgrade promo card
                        Container(
                          key: _notebookUpgradeKey,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                CozyPalette.peach.withValues(alpha: 0.52),
                                CozyPalette.warmAmber.withValues(alpha: 0.35),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: CozyPalette.terracotta
                                  .withValues(alpha: 0.55),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.laptop_mac_rounded,
                                    color: CozyPalette.terracotta,
                                    size: 22,
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Upgrade to Cozy Laptop (₱3,200 • Lv 2)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                        color: CozyPalette.cocoaInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Unlock TahananOS: Auto-Pay bills, visual budget charts, recipe grocery planner, alkansya jar, and Daily Quests!',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: CozyPalette.cocoaInk,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: _openAppliances,
                                  icon: const Icon(Icons.storefront_rounded,
                                      size: 18),
                                  label: const Text('Visit Appliances Shop'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Due Bills
                        Container(
                          key: _notebookBillsKey,
                          child: Text(
                            'Due Bills (${dueBills.length})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (displayBills.isEmpty)
                          _cozyEmptyNote('All bayarin settled! Galing ni Mom ✨')
                        else
                          ...displayBills.map(
                            (bill) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _NotebookBillRow(
                                bill: bill,
                                currentDay: state.day,
                                canAfford: finance.cash >= bill.amount,
                                justStamped: _stampedBillIds.contains(bill.id) &&
                                    bill.isPaid,
                                onPay: () => _handlePayBill(
                                  bill,
                                  fromNotebook: true,
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        // Quick grocery notes
                        Container(
                          key: _notebookGroceryKey,
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Quick Grocery Notes',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                              ),
                              if (widget.onOpenGrocery != null)
                                TextButton.icon(
                                  onPressed: _openGrocery,
                                  icon: const Icon(
                                    Icons.shopping_basket_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Palengke'),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        if (noteItems.isEmpty)
                          _cozyEmptyNote(
                            'Pantry is stocked! Jot down missing items from Recipes anytime.',
                          )
                        else
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: CozyPalette.cardSurface
                                  .withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: CozyPalette.softBorder),
                            ),
                            child: Column(
                              children: noteItems.entries.map((entry) {
                                final item = GroceryCatalog.byId(entry.key);
                                if (item == null) {
                                  return const SizedBox.shrink();
                                }
                                final price = GroceryCatalog.effectivePrice(
                                  entry.key,
                                  state.dailyDealItemIds,
                                );
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Text(item.emoji,
                                          style: const TextStyle(fontSize: 16)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          '${entry.value}× ${item.name}',
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: CozyPalette.cocoaInk,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _formatPeso(price * entry.value),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 12.5,
                                          color: CozyPalette.terracotta,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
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
      ),
    );
  }

  Widget _jumpPill({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
    int badgeCount = 0,
    bool highlight = false,
  }) {
    return Material(
      color: highlight
          ? CozyPalette.terracotta.withValues(alpha: 0.14)
          : CozyPalette.cardSurface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: highlight
                  ? CozyPalette.terracotta.withValues(alpha: 0.5)
                  : CozyPalette.softBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: highlight
                    ? CozyPalette.terracotta
                    : CozyPalette.cocoaInk,
              ),
              const SizedBox(width: 4),
              Text(
                badgeCount > 0 ? '$label ($badgeCount)' : label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: highlight
                      ? CozyPalette.terracotta
                      : CozyPalette.cocoaInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAHANAN OS (unlocked after purchasing cozy_laptop)
  // ---------------------------------------------------------------------------

  Widget _buildTahananOS(BuildContext context, {bool isCompact = false}) {
    final cash = widget.controller.state.finance.cash;
    final safeToSpend = widget.controller.safeToSpendCash;
    final pendingBills = widget.controller.pendingBillsCount;

    return Container(
      decoration: BoxDecoration(
        color: CozyPalette.cocoaInk.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(isCompact ? 22 : 26),
        boxShadow: [
          BoxShadow(
            color: CozyPalette.cocoaInk.withValues(alpha: 0.2),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: EdgeInsets.all(isCompact ? 4 : 6),
      child: Container(
        decoration: BoxDecoration(
          color: CozyPalette.cream,
          borderRadius: BorderRadius.circular(isCompact ? 18 : 20),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(isCompact ? 18 : 20),
          child: Column(
            children: [
              // Laptop title bar
              Container(
                padding: isCompact
                    ? EdgeInsets.fromLTRB(12, 3, widget.isDocked ? 12 : 4, 3)
                    : EdgeInsets.fromLTRB(12, 6, widget.isDocked ? 12 : 4, 6),
                decoration: BoxDecoration(
                  color: CozyPalette.peach.withValues(alpha: 0.42),
                  border: const Border(
                    bottom: BorderSide(color: CozyPalette.softBorder),
                  ),
                ),
                child: Row(
                  children: [
                    _windowDot(CozyPalette.terracotta),
                    const SizedBox(width: 5),
                    _windowDot(CozyPalette.warmAmber),
                    const SizedBox(width: 5),
                    _windowDot(CozyPalette.sage),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'TahananOS',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: CozyPalette.cardSurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CozyPalette.softBorder),
                      ),
                      child: Text(
                        widget.controller.timeOfDayLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                    ),
                    if (!widget.isDocked) ...[
                      const SizedBox(width: 2),
                      IconButton(
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 40, minHeight: 40),
                        tooltip: 'Close Laptop',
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
              ),
              // Status strip + Safe to Spend + 4 tabs
              Container(
                padding: isCompact
                    ? const EdgeInsets.fromLTRB(10, 5, 10, 5)
                    : const EdgeInsets.fromLTRB(10, 8, 10, 8),
                color: CozyPalette.cardSurface,
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.account_balance_wallet_rounded,
                          size: 16,
                          color: CozyPalette.sage,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Balance: ${_formatPeso(cash)}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.2,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: safeToSpend >= 0
                                      ? CozyPalette.mint.withValues(alpha: 0.6)
                                      : CozyPalette.errorSoft
                                          .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Safe: ${_formatPeso(safeToSpend)}',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: safeToSpend >= 0
                                        ? const Color(0xFF3E6440)
                                        : CozyPalette.errorSoft,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (pendingBills > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: CozyPalette.blush.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$pendingBills due',
                              style: const TextStyle(
                                fontSize: 10.2,
                                fontWeight: FontWeight.w700,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: isCompact ? 5 : 8),
                    Row(
                      children: [
                        _osTabButton(
                          0,
                          'Bills',
                          Icons.receipt_long_rounded,
                          isCompact: isCompact,
                        ),
                        const SizedBox(width: 5),
                        _osTabButton(
                          1,
                          'Budget',
                          Icons.bar_chart_rounded,
                          isCompact: isCompact,
                        ),
                        const SizedBox(width: 5),
                        _osTabButton(
                          2,
                          'Grocery',
                          Icons.local_grocery_store_rounded,
                          isCompact: isCompact,
                        ),
                        const SizedBox(width: 5),
                        _osTabButton(
                          3,
                          'Goals',
                          Icons.flag_rounded,
                          isCompact: isCompact,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: CozyPalette.softBorder),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 170),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.025, 0.0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey('os_tab_$_selectedTab'),
                    child: switch (_selectedTab) {
                      0 => _buildBillsTab(isCompact: isCompact),
                      1 => _buildBudgetTab(isCompact: isCompact),
                      2 => _buildGroceryTab(isCompact: isCompact),
                      _ => _buildGoalsTab(isCompact: isCompact),
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _windowDot(Color color) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _osTabButton(
    int index,
    String label,
    IconData icon, {
    bool isCompact = false,
  }) {
    final selected = _selectedTab == index;
    return Expanded(
      child: Material(
        color: selected ? CozyPalette.terracotta : CozyPalette.cream,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () {
            widget.audio?.playTap();
            setState(() => _selectedTab = index);
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: EdgeInsets.symmetric(
              vertical: isCompact ? 5 : 7,
              horizontal: 4,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? CozyPalette.terracotta
                    : CozyPalette.softBorder,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? Colors.white : CozyPalette.cocoaInk,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : CozyPalette.cocoaInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- Tab 1: Bills (Bayarin) ---

  Widget _buildBillsTab({bool isCompact = false}) {
    final state = widget.controller.state;
    final finance = state.finance;
    final streakCount =
        finance.onTimeBillStreak.clamp(0, FinanceState.maxOnTimeBillStreak);
    final streakBonus = streakCount * 100;
    final paydayTotal = finance.baseAllowance + streakBonus;
    final nextWeeklyDay = ((state.day ~/ 7) + 1) * 7;
    final nextBiweeklyDay = ((state.day ~/ 14) + 1) * 14;

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        // On-Time Streak & Payday Breakdown banner
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                CozyPalette.sageLight,
                CozyPalette.mint.withValues(alpha: 0.55),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: CozyPalette.sage.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('🔥', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'On-Time Streak: $streakCount/${FinanceState.maxOnTimeBillStreak}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        Text(
                          streakBonus > 0
                              ? '+${_formatPeso(streakBonus)} bonus on Day ${finance.nextPaydayDay} (cap ${FinanceState.maxOnTimeBillStreak})'
                              : 'Pay bayarin on time for +₱100 payday bonus (cap ${FinanceState.maxOnTimeBillStreak})!',
                          style: TextStyle(
                            fontSize: 11.2,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Payday D${finance.nextPaydayDay}: Base ${_formatPeso(finance.baseAllowance)} + Streak +${_formatPeso(streakBonus)} = ${_formatPeso(paydayTotal)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (finance.bills.isEmpty)
          _cozyEmptyNote('No household bills queued right now.')
        else
          ...finance.bills.map((bill) {
            final daysLeft = bill.dueDay - state.day;
            final isUrgent = !bill.isPaid && daysLeft <= 1;
            final shouldThump =
                bill.isPaid && _stampedBillIds.contains(bill.id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: bill.isPaid
                        ? CozyPalette.sage.withValues(alpha: 0.5)
                        : (isUrgent
                            ? CozyPalette.errorSoft.withValues(alpha: 0.6)
                            : CozyPalette.softBorder),
                    width: 1.3,
                  ),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      children: [
                        Row(
                          children: [
                            Text(bill.type.emoji,
                                style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bill.title,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13.5,
                                      color: CozyPalette.cocoaInk,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: bill.isPaid
                                              ? CozyPalette.mint
                                                  .withValues(alpha: 0.6)
                                              : (isUrgent
                                                  ? CozyPalette.errorSoft
                                                      .withValues(alpha: 0.2)
                                                  : CozyPalette.peach
                                                      .withValues(alpha: 0.35)),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          bill.isPaid
                                              ? 'Paid Day ${bill.paidOnDay ?? bill.dueDay}'
                                              : 'Due Day ${bill.dueDay}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: CozyPalette.cocoaInk,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _formatPeso(bill.amount),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: CozyPalette.terracotta,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            if (bill.isPaid)
                              _PaidRubberStamp(
                                key: ValueKey('stamp_${bill.id}_$shouldThump'),
                                animateThump: shouldThump,
                              )
                            else
                              ElevatedButton(
                                onPressed: finance.cash >= bill.amount
                                    ? () => _handlePayBill(bill)
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  minimumSize: const Size(0, 36),
                                  textStyle: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                child: const Text('Pay'),
                              ),
                          ],
                        ),
                        const Divider(height: 16, color: CozyPalette.softBorder),
                        Row(
                          children: [
                            Icon(
                              Icons.autorenew_rounded,
                              size: 16,
                              color: bill.isPaid
                                  ? CozyPalette.cocoaInk.withValues(alpha: 0.4)
                                  : CozyPalette.sage,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Auto-Pay on due day',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: bill.isPaid
                                          ? CozyPalette.cocoaInk
                                              .withValues(alpha: 0.55)
                                          : CozyPalette.cocoaInk,
                                    ),
                                  ),
                                  if (bill.isPaid)
                                    Text(
                                      'Applies next cycle',
                                      style: TextStyle(
                                        fontSize: 10.2,
                                        fontWeight: FontWeight.w600,
                                        color: CozyPalette.cocoaInk
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: 30,
                              child: Switch(
                                value: bill.autoPay,
                                onChanged: bill.isPaid
                                    ? null
                                    : (_) {
                                        widget.audio?.playTap();
                                        widget.controller
                                            .toggleBillAutoPay(bill.id);
                                      },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        const SizedBox(height: 4),
        // Recurring Day 7/14 Preview card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CozyPalette.peach.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CozyPalette.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.calendar_month_rounded,
                      size: 16, color: CozyPalette.terracotta),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Upcoming Recurring Schedule',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _recurringPreviewRow(
                label: 'Day $nextWeeklyDay (every 7d)',
                items: 'Meralco ₱880 + Rent ₱1,600',
                total: '₱2,480',
              ),
              const SizedBox(height: 4),
              _recurringPreviewRow(
                label: 'Day $nextBiweeklyDay (every 14d)',
                items: 'Water ₱320 + Toddler ₱650 + Wi-Fi ₱999',
                total: '₱1,969',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _recurringPreviewRow({
    required String label,
    required String items,
    required String total,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              Text(
                items,
                style: TextStyle(
                  fontSize: 10.5,
                  color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          total,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: CozyPalette.terracotta,
          ),
        ),
      ],
    );
  }

  // --- Tab 2: Budget ---

  Widget _buildBudgetTab({bool isCompact = false}) {
    final finance = widget.controller.state.finance;
    final goal = finance.savingsGoal;
    final safeToSpend = widget.controller.safeToSpendCash;
    final dueSoon = widget.controller.unpaidDueSoonTotal;
    final canDeposit =
        finance.cash >= 500 && goal.currentSaved < goal.targetAmount;
    final canWithdraw = goal.currentSaved > 0;

    final spendingByCat = <String, int>{};
    for (final tx in finance.transactions) {
      if (!tx.isIncome) {
        spendingByCat[tx.category] =
            (spendingByCat[tx.category] ?? 0) + tx.amount.abs();
      }
    }

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        // Safe to Spend banner
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: safeToSpend >= 0
                ? CozyPalette.mint.withValues(alpha: 0.42)
                : CozyPalette.errorSoft.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: safeToSpend >= 0
                  ? CozyPalette.sage.withValues(alpha: 0.6)
                  : CozyPalette.errorSoft.withValues(alpha: 0.55),
            ),
          ),
          child: Row(
            children: [
              Icon(
                safeToSpend >= 0
                    ? Icons.verified_user_rounded
                    : Icons.warning_amber_rounded,
                size: 20,
                color: safeToSpend >= 0
                    ? const Color(0xFF4F7A52)
                    : CozyPalette.errorSoft,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Safe to Spend: ${_formatPeso(safeToSpend)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    Text(
                      dueSoon > 0
                          ? 'After ${_formatPeso(dueSoon)} in bills due within 3 days'
                          : 'No unpaid bills due in the next 3 days!',
                      style: TextStyle(
                        fontSize: 10.8,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Income vs Expenses
        Row(
          children: [
            Expanded(
              child: _summaryMetricCard(
                label: 'Total Earned',
                value: _formatPeso(finance.totalEarned),
                color: CozyPalette.sageLight,
                icon: Icons.trending_up_rounded,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _summaryMetricCard(
                label: 'Total Spent',
                value: _formatPeso(finance.totalSpent),
                color: CozyPalette.blush.withValues(alpha: 0.42),
                icon: Icons.trending_down_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        // True Savings Bucket Card with Animated Glass Alkansya Jar
        Container(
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
                  const Icon(
                    Icons.savings_rounded,
                    color: CozyPalette.terracotta,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      goal.title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () {
                      widget.audio?.playTap();
                      _showEditSavingsGoalDialog(goal);
                    },
                    child: const Text('Edit'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Animated glass alkansya jar
                  SizedBox(
                    width: 62,
                    height: 76,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: goal.progress),
                      duration: const Duration(milliseconds: 520),
                      curve: Curves.easeOutCubic,
                      builder: (context, fill, _) {
                        return CustomPaint(
                          painter: _AlkansyaJarPainter(
                            fillFraction: fill.clamp(0.0, 1.0),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: goal.progress),
                          duration: const Duration(milliseconds: 480),
                          curve: Curves.easeOutCubic,
                          builder: (context, val, _) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: val.clamp(0.0, 1.0),
                                minHeight: 10,
                                backgroundColor: CozyPalette.cream,
                                color: CozyPalette.sage,
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${_formatPeso(goal.currentSaved)} / ${_formatPeso(goal.targetAmount)}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: CozyPalette.cocoaInk,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${(goal.progress * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.sage,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed:
                                    canDeposit ? _handleSavingsDeposit : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: CozyPalette.sage,
                                  foregroundColor: CozyPalette.cocoaInk,
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                child: const Text('+₱500 Save'),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: OutlinedButton(
                                onPressed:
                                    canWithdraw ? _handleSavingsWithdraw : null,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 34),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                child: const Text('-₱500'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Category Breakdown Bar Chart
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CozyPalette.cardSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: CozyPalette.softBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Spending Breakdown',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: CozyPalette.cocoaInk,
                ),
              ),
              const SizedBox(height: 8),
              if (spendingByCat.isEmpty)
                Text(
                  'No expenses logged yet — cozy & thrifty!',
                  style: TextStyle(
                    fontSize: 12,
                    color: CozyPalette.cocoaInk.withValues(alpha: 0.72),
                  ),
                )
              else
                _CategoryBreakdownChart(categoryTotals: spendingByCat),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Recent Ledger',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: CozyPalette.cocoaInk,
          ),
        ),
        const SizedBox(height: 6),
        ...finance.transactions.take(15).map((tx) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: CozyPalette.cardSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: CozyPalette.softBorder),
              ),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: tx.isIncome
                          ? CozyPalette.sageLight
                          : CozyPalette.blush.withValues(alpha: 0.4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      tx.isIncome
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      size: 15,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tx.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                        Text(
                          'Day ${tx.day} • ${tx.category}',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: CozyPalette.cocoaInk.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${tx.isIncome ? '+' : '-'}${_formatPeso(tx.amount.abs())}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: tx.isIncome
                          ? const Color(0xFF4F7A52)
                          : CozyPalette.terracotta,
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

  // --- Tab 3: Grocery Planner ---

  Widget _buildGroceryTab({bool isCompact = false}) {
    final state = widget.controller.state;
    final pinnedIds = state.finance.pinnedRecipeIds;
    final missing = widget.controller.missingIngredientsForPinnedRecipes;
    var estimatedTotal = 0;
    missing.forEach((itemId, qty) {
      estimatedTotal +=
          GroceryCatalog.effectivePrice(itemId, state.dailyDealItemIds) * qty;
    });

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        // Missing checklist card
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: CozyPalette.sageLight.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: CozyPalette.sage.withValues(alpha: 0.6)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.checklist_rounded,
                    color: CozyPalette.cocoaInk,
                    size: 19,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Missing Ingredients (${missing.length})',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                  ),
                  Text(
                    _formatPeso(estimatedTotal),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: CozyPalette.terracotta,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (missing.isEmpty)
                const Text(
                  'Pin recipes below to auto-calculate what you need at the Palengke!',
                  style: TextStyle(fontSize: 12, color: CozyPalette.cocoaInk),
                )
              else
                ...missing.entries.map((entry) {
                  final item = GroceryCatalog.byId(entry.key);
                  if (item == null) return const SizedBox.shrink();
                  final cost = GroceryCatalog.effectivePrice(
                        entry.key,
                        state.dailyDealItemIds,
                      ) *
                      entry.value;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Text(item.emoji),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${entry.value}× ${item.name}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        Text(
                          _formatPeso(cost),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openGrocery,
                  icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                  label: const Text('Shop at Palengke'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Pin Recipes for Meal Planning',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: CozyPalette.cocoaInk,
          ),
        ),
        const SizedBox(height: 6),
        ...RecipesCatalog.all.map((recipe) {
          final isPinned = pinnedIds.contains(recipe.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: InkWell(
              onTap: () {
                widget.audio?.playTap();
                if (isPinned) {
                  widget.controller.unpinRecipeFromGroceryList(recipe.id);
                } else {
                  widget.controller.pinRecipeToGroceryList(recipe.id);
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isPinned
                      ? CozyPalette.peach.withValues(alpha: 0.25)
                      : CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isPinned
                        ? CozyPalette.terracotta
                        : CozyPalette.softBorder,
                    width: isPinned ? 1.5 : 1.1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isPinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      size: 18,
                      color: isPinned
                          ? CozyPalette.terracotta
                          : CozyPalette.cocoaInk.withValues(alpha: 0.55),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            recipe.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          Text(
                            recipe.subtitle,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  CozyPalette.cocoaInk.withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isPinned ? 'Pinned' : 'Pin',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: isPinned
                            ? CozyPalette.terracotta
                            : CozyPalette.cocoaInk.withValues(alpha: 0.65),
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

  // --- Tab 4: Goals (Home Upgrade Roadmap, Daily Quests & Wishlist) ---

  Widget _buildGoalsTab({bool isCompact = false}) {
    final state = widget.controller.state;
    final currentTier = state.houseTier;
    final roadmap = const [
      HouseTier.tahanangMaaliwalas,
      HouseTier.pangarapNaTahanan,
    ];
    final quests = state.quests;
    final unownedAppliances = AppliancesCatalog.all
        .where((a) => !state.ownedApplianceIds.contains(a.id))
        .toList();

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        const Text(
          'Home Upgrade Roadmap',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: CozyPalette.cocoaInk,
          ),
        ),
        const SizedBox(height: 8),
        ...roadmap.map((tier) {
          final isUnlocked = currentTier.index >= tier.index;
          final isNext = currentTier.nextTier == tier;
          final progress = isUnlocked
              ? 1.0
              : (state.finance.cash / tier.upgradeCost).clamp(0.0, 1.0);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUnlocked
                    ? CozyPalette.mint.withValues(alpha: 0.35)
                    : CozyPalette.cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isUnlocked
                      ? CozyPalette.sage
                      : (isNext
                          ? CozyPalette.terracotta.withValues(alpha: 0.6)
                          : CozyPalette.softBorder),
                  width: 1.4,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isUnlocked
                            ? Icons.check_circle_rounded
                            : Icons.cottage_rounded,
                        color: isUnlocked
                            ? const Color(0xFF4F7A52)
                            : CozyPalette.terracotta,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tier.label,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: CozyPalette.cocoaInk,
                          ),
                        ),
                      ),
                      Text(
                        isUnlocked ? 'Unlocked' : _formatPeso(tier.upgradeCost),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: CozyPalette.terracotta,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tier.subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: CozyPalette.cocoaInk.withValues(alpha: 0.78),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.0, end: progress),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder: (context, val, _) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: LinearProgressIndicator(
                          value: val.clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: CozyPalette.cream,
                          color: isUnlocked
                              ? CozyPalette.sage
                              : CozyPalette.terracotta,
                        ),
                      );
                    },
                  ),
                  if (isNext) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Lv ${tier.requiredLevel} recommended',
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  CozyPalette.cocoaInk.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: state.finance.cash >= tier.upgradeCost
                              ? () {
                                  if (widget.controller.upgradeHouseTier()) {
                                    widget.audio?.playLevelUp();
                                  }
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Text('Expand Home'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        }),
        // Compact embedded Daily Quests card
        if (quests.isNotEmpty) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: CozyPalette.peach.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: CozyPalette.warmAmber.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.task_alt_rounded,
                        size: 18, color: CozyPalette.terracotta),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'Daily Quests',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: CozyPalette.cocoaInk,
                        ),
                      ),
                    ),
                    Text(
                      '${quests.where((q) => q.isClaimed).length}/${quests.length} claimed',
                      style: TextStyle(
                        fontSize: 10.8,
                        fontWeight: FontWeight.w700,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...quests.map((q) {
                  final canClaim = q.isCompleted && !q.isClaimed;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: q.isClaimed
                            ? CozyPalette.mint.withValues(alpha: 0.3)
                            : CozyPalette.cardSurface,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: canClaim
                              ? CozyPalette.terracotta.withValues(alpha: 0.65)
                              : CozyPalette.softBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  q.title,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: CozyPalette.cocoaInk,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                TweenAnimationBuilder<double>(
                                  tween: Tween<double>(
                                    begin: 0.0,
                                    end: q.progress,
                                  ),
                                  duration: const Duration(milliseconds: 420),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, val, _) {
                                    return ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: val.clamp(0.0, 1.0),
                                        minHeight: 5,
                                        backgroundColor: CozyPalette.cream,
                                        color: q.isCompleted
                                            ? CozyPalette.sage
                                            : CozyPalette.terracotta,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${q.currentCount}/${q.targetCount} • +${_formatPeso(q.rewardCash)} · +${q.rewardXp} XP',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: CozyPalette.cocoaInk
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (q.isClaimed)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 19,
                              color: CozyPalette.sage,
                            )
                          else if (canClaim)
                            ElevatedButton(
                              onPressed: () {
                                if (widget.controller.claimQuest(q.id)) {
                                  widget.audio?.playSuccess();
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 32),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              child: const Text('Claim'),
                            )
                          else
                            Text(
                              '${q.currentCount}/${q.targetCount}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.cocoaInk
                                    .withValues(alpha: 0.52),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            const Expanded(
              child: Text(
                'Appliances Wishlist',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13.5,
                  color: CozyPalette.cocoaInk,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _openAppliances,
              icon: const Icon(Icons.storefront_rounded, size: 16),
              label: const Text('Shop'),
            ),
          ],
        ),
        if (unownedAppliances.isEmpty)
          _cozyEmptyNote('Every cozy appliance is already in Tahanan! 🎉')
        else
          ...unownedAppliances.map((app) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: CozyPalette.cardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: CozyPalette.softBorder),
                ),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CozyPalette.softBorder),
                      ),
                      child: ItemArtwork(
                        itemId: app.id,
                        size: 38,
                        fallbackIcon: Icons.kitchen_rounded,
                        fallbackColor: CozyPalette.cocoaInk,
                        backgroundColor:
                            CozyPalette.colorFromHex(app.primaryColorHex),
                        borderRadius: 11,
                        padding: 4,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          Text(
                            '${app.subtitle} • Lv ${app.unlockLevel}',
                            overflow: TextOverflow.ellipsis,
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
                    Text(
                      _formatPeso(app.price),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: CozyPalette.terracotta,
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

  Widget _summaryMetricCard({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CozyPalette.softBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: CozyPalette.cocoaInk),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: CozyPalette.cocoaInk,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cozyEmptyNote(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CozyPalette.softBorder),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: CozyPalette.cocoaInk.withValues(alpha: 0.8),
        ),
      ),
    );
  }
}

class _PaidRubberStamp extends StatelessWidget {
  const _PaidRubberStamp({
    super.key,
    required this.animateThump,
  });

  final bool animateThump;

  @override
  Widget build(BuildContext context) {
    final badge = Transform.rotate(
      angle: -0.18,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: CozyPalette.mint.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: const Color(0xFF4F7A52),
            width: 2.0,
          ),
        ),
        child: const Text(
          'PAID',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.2,
            color: Color(0xFF3E6440),
          ),
        ),
      ),
    );

    if (!animateThump) return badge;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutBack,
      builder: (context, t, child) {
        final scale = 1.95 - 0.95 * t;
        final opacity = (t * 1.4).clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: badge,
    );
  }
}

class _NotebookBillRow extends StatelessWidget {
  const _NotebookBillRow({
    required this.bill,
    required this.currentDay,
    required this.canAfford,
    required this.justStamped,
    required this.onPay,
  });

  final HouseholdBill bill;
  final int currentDay;
  final bool canAfford;
  final bool justStamped;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: bill.isPaid
              ? CozyPalette.sage.withValues(alpha: 0.65)
              : CozyPalette.softBorder,
        ),
      ),
      child: Row(
        children: [
          Text(bill.type.emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bill.title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: CozyPalette.cocoaInk,
                  ),
                ),
                Text(
                  bill.isPaid
                      ? 'Settled • ${_formatPeso(bill.amount)}'
                      : 'Due Day ${bill.dueDay} • ${_formatPeso(bill.amount)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: bill.isPaid
                        ? const Color(0xFF4F7A52)
                        : (bill.dueDay <= currentDay + 1
                            ? CozyPalette.terracotta
                            : CozyPalette.cocoaInk.withValues(alpha: 0.72)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (bill.isPaid)
            _PaidRubberStamp(
              key: ValueKey('nb_stamp_${bill.id}_$justStamped'),
              animateThump: justStamped,
            )
          else
            ElevatedButton(
              onPressed: canAfford ? onPay : null,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
              child: const Text('Pay'),
            ),
        ],
      ),
    );
  }
}

class _TahananOsBootSplash extends StatefulWidget {
  const _TahananOsBootSplash({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  State<_TahananOsBootSplash> createState() => _TahananOsBootSplashState();
}

class _TahananOsBootSplashState extends State<_TahananOsBootSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onDismiss,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFFF5EA),
                Color(0xFFFDE6D9),
                Color(0xFFE7F2E4),
              ],
            ),
          ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final logoScale = Curves.easeOutBack.transform(
                (t / 0.45).clamp(0.0, 1.0),
              );
              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BootConfettiPainter(progress: t),
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: logoScale,
                            child: Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: CozyPalette.terracotta
                                      .withValues(alpha: 0.4),
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: CozyPalette.terracotta
                                        .withValues(alpha: 0.18),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.cottage_rounded,
                                  size: 38,
                                  color: CozyPalette.terracotta,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Welcome to TahananOS',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Upgrading your paper notebook… ✨',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color:
                                  CozyPalette.cocoaInk.withValues(alpha: 0.72),
                            ),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: 190,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: Curves.easeInOut.transform(t),
                                minHeight: 8,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.8),
                                color: CozyPalette.terracotta,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BootConfettiPainter extends CustomPainter {
  const _BootConfettiPainter({required this.progress});

  final double progress;

  static const _dots = <(double x, double y, double r, Color c)>[
    (0.16, 0.24, 6, CozyPalette.terracotta),
    (0.84, 0.22, 5, CozyPalette.sage),
    (0.22, 0.74, 7, CozyPalette.warmAmber),
    (0.80, 0.72, 6, CozyPalette.blush),
    (0.46, 0.14, 5, CozyPalette.skyBlue),
    (0.62, 0.84, 5, CozyPalette.sage),
    (0.12, 0.50, 4, CozyPalette.blush),
    (0.89, 0.48, 5, CozyPalette.warmAmber),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _dots.length; i++) {
      final (nx, ny, r, color) = _dots[i];
      final drift = math.sin(progress * math.pi * 2 + i) * 8.0;
      final alpha = (math.sin(progress * math.pi)).clamp(0.0, 1.0) * 0.72;
      canvas.drawCircle(
        Offset(nx * size.width, ny * size.height + drift),
        r,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BootConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _AlkansyaJarPainter extends CustomPainter {
  const _AlkansyaJarPainter({required this.fillFraction});

  final double fillFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Lid
    final lidRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.2, 2, w * 0.6, 11),
      const Radius.circular(4),
    );
    canvas.drawRRect(lidRect, Paint()..color = CozyPalette.honeyWood);
    canvas.drawRRect(
      lidRect,
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Jar body
    final jarRect = Rect.fromLTWH(w * 0.1, 13, w * 0.8, h - 16);
    final jarRRect = RRect.fromRectAndRadius(jarRect, const Radius.circular(14));
    canvas.drawRRect(
      jarRRect,
      Paint()..color = const Color(0xFFEAF3F7).withValues(alpha: 0.75),
    );

    // Clipped liquid/coin fill inside jar
    canvas.save();
    canvas.clipRRect(jarRRect);
    final fillHeight = (jarRect.height - 4) * fillFraction.clamp(0.0, 1.0);
    if (fillHeight > 0.5) {
      final fillTop = jarRect.bottom - fillHeight;
      final fillPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            CozyPalette.warmAmber.withValues(alpha: 0.82),
            CozyPalette.sage.withValues(alpha: 0.88),
          ],
        ).createShader(Rect.fromLTRB(jarRect.left, fillTop, jarRect.right, jarRect.bottom));
      canvas.drawRect(
        Rect.fromLTRB(jarRect.left, fillTop, jarRect.right, jarRect.bottom),
        fillPaint,
      );

      // Tiny gold peso coins resting in the jar
      final coinPaint = Paint()..color = CozyPalette.goldStar;
      final coinStroke = Paint()
        ..color = CozyPalette.honeyWood.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      final coinOffsets = <Offset>[
        Offset(jarRect.center.dx - 9, jarRect.bottom - 9),
        Offset(jarRect.center.dx + 7, jarRect.bottom - 10),
        Offset(jarRect.center.dx - 1, jarRect.bottom - 17),
        Offset(jarRect.center.dx + 8, jarRect.bottom - 24),
        Offset(jarRect.center.dx - 8, jarRect.bottom - 29),
      ];
      for (final pos in coinOffsets) {
        if (pos.dy >= fillTop + 2) {
          canvas.drawCircle(pos, 5.2, coinPaint);
          canvas.drawCircle(pos, 5.2, coinStroke);
        }
      }
    }
    canvas.restore();

    // Specular glass highlight
    final shinePath = Path()
      ..moveTo(jarRect.left + 7, jarRect.top + 8)
      ..lineTo(jarRect.left + 7, jarRect.bottom - 14);
    canvas.drawPath(
      shinePath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // Jar outline
    canvas.drawRRect(
      jarRRect,
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // Slot hint on lid
    canvas.drawLine(
      Offset(w * 0.36, 7.5),
      Offset(w * 0.64, 7.5),
      Paint()
        ..color = CozyPalette.cocoaInk.withValues(alpha: 0.55)
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _AlkansyaJarPainter oldDelegate) =>
      oldDelegate.fillFraction != fillFraction;
}

class _RuledPaperPainter extends CustomPainter {
  const _RuledPaperPainter({
    this.firstLineY = 22.0,
    this.marginTop = 0.0,
  });

  final double firstLineY;
  final double marginTop;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = CozyPalette.skyBlue.withValues(alpha: 0.28)
      ..strokeWidth = 1.0;

    for (var y = firstLineY; y < size.height; y += 26.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final marginPaint = Paint()
      ..color = CozyPalette.blush.withValues(alpha: 0.78)
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(18, marginTop),
      Offset(18, size.height),
      marginPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RuledPaperPainter oldDelegate) =>
      oldDelegate.firstLineY != firstLineY ||
      oldDelegate.marginTop != marginTop;
}

class _CategoryBreakdownChart extends StatelessWidget {
  const _CategoryBreakdownChart({required this.categoryTotals});

  final Map<String, int> categoryTotals;

  static const List<Color> _palette = [
    CozyPalette.terracotta,
    CozyPalette.sage,
    CozyPalette.warmAmber,
    CozyPalette.skyBlue,
    CozyPalette.blush,
    CozyPalette.honeyWood,
  ];

  @override
  Widget build(BuildContext context) {
    final entries = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxVal = entries.first.value.clamp(1, 1 << 30);

    return Column(
      children: [
        for (var i = 0; i < entries.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(
                    entries[i].key,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SizedBox(
                    height: 12,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0.0,
                        end: (entries[i].value / maxVal).clamp(0.05, 1.0),
                      ),
                      duration: const Duration(milliseconds: 480),
                      curve: Curves.easeOutCubic,
                      builder: (context, frac, _) {
                        return CustomPaint(
                          painter: _HorizontalBarPainter(
                            fraction: frac,
                            barColor: _palette[i % _palette.length],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 60,
                  child: Text(
                    _formatPeso(entries[i].value),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: CozyPalette.cocoaInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _HorizontalBarPainter extends CustomPainter {
  const _HorizontalBarPainter({
    required this.fraction,
    required this.barColor,
  });

  final double fraction;
  final Color barColor;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height / 2);
    final bgRect = RRect.fromRectAndRadius(Offset.zero & size, radius);
    canvas.drawRRect(bgRect, Paint()..color = CozyPalette.cream);

    final fillWidth = (size.width * fraction).clamp(size.height, size.width);
    final fillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, fillWidth, size.height),
      radius,
    );
    canvas.drawRRect(fillRect, Paint()..color = barColor);
  }

  @override
  bool shouldRepaint(covariant _HorizontalBarPainter oldDelegate) {
    return oldDelegate.fraction != fraction || oldDelegate.barColor != barColor;
  }
}
