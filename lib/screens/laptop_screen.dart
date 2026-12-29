import 'package:material_ui/material_ui.dart';
import 'package:tahanan_cozy_mom/audio/cozy_audio_service.dart';
import 'package:tahanan_cozy_mom/data/catalogs.dart';
import 'package:tahanan_cozy_mom/models/models.dart';
import 'package:tahanan_cozy_mom/rendering/cozy_palette.dart';
import 'package:tahanan_cozy_mom/state/game_controller.dart';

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
  });

  final GameController controller;
  final CozyAudioService? audio;
  final VoidCallback? onOpenAppliancesShop;
  final VoidCallback? onOpenGrocery;

  @override
  State<LaptopScreen> createState() => _LaptopScreenState();
}

class _LaptopScreenState extends State<LaptopScreen> {
  int _selectedTab = 0; // 0: Bills, 1: Budget, 2: Grocery, 3: Goals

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

  void _handlePayBill(HouseholdBill bill) {
    final ok = widget.controller.payBill(bill.id);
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
      final safeTarget = (parsed == null || parsed < 100) ? current.targetAmount : parsed;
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
                top: !isCompact,
                child: Column(
                  children: [
                    if (isCompact) _buildDragHandle(),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 500),
                          child: Padding(
                            padding: isCompact
                                ? const EdgeInsets.fromLTRB(10, 0, 10, 6)
                                : const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            child: widget.controller.hasLaptop
                                ? _buildTahananOS(
                                    context,
                                    isCompact: isCompact,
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
        child: CustomPaint(
          painter: _RuledPaperPainter(
            firstLineY: isCompact ? 64.0 : 78.0,
            marginTop: isCompact ? 50.0 : 56.0,
          ),
          child: Column(
            children: [
              // Notebook header
              Container(
                padding: isCompact
                    ? const EdgeInsets.fromLTRB(14, 6, 6, 6)
                    : const EdgeInsets.fromLTRB(14, 12, 8, 10),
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
                    IconButton(
                      visualDensity: isCompact
                          ? VisualDensity.compact
                          : VisualDensity.standard,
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
              Expanded(
                child: ListView(
                  padding: isCompact
                      ? const EdgeInsets.fromLTRB(26, 10, 14, 16)
                      : const EdgeInsets.fromLTRB(26, 14, 14, 18),
                  children: [
                    // Cash & payday note
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: CozyPalette.cardSurface.withValues(alpha: 0.92),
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
                          color: CozyPalette.terracotta.withValues(alpha: 0.55),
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
                            'Unlock TahananOS: Auto-Pay bills, visual budget charts, recipe grocery planner, and your home upgrade roadmap!',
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
                              icon: const Icon(Icons.storefront_rounded, size: 18),
                              label: const Text('Visit Appliances Shop'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Due Bills
                    Text(
                      'Due Bills (${dueBills.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (dueBills.isEmpty)
                      _cozyEmptyNote('All bayarin settled! Galing ni Mom ✨')
                    else
                      ...dueBills.map(
                        (bill) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _NotebookBillRow(
                            bill: bill,
                            currentDay: state.day,
                            canAfford: finance.cash >= bill.amount,
                            onPay: () => _handlePayBill(bill),
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    // Quick grocery notes
                    Row(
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
                            icon: const Icon(Icons.shopping_basket_rounded, size: 16),
                            label: const Text('Palengke'),
                          ),
                      ],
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
                          color: CozyPalette.cardSurface.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: CozyPalette.softBorder),
                        ),
                        child: Column(
                          children: noteItems.entries.map((entry) {
                            final item = GroceryCatalog.byId(entry.key);
                            if (item == null) return const SizedBox.shrink();
                            final price = GroceryCatalog.effectivePrice(
                              entry.key,
                              state.dailyDealItemIds,
                            );
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Text(item.emoji, style: const TextStyle(fontSize: 16)),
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
                    ? const EdgeInsets.fromLTRB(12, 4, 4, 4)
                    : const EdgeInsets.fromLTRB(12, 8, 6, 8),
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
                    const SizedBox(width: 2),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 32),
                      tooltip: 'Close Laptop',
                      onPressed: () {
                        widget.audio?.playTap();
                        Navigator.of(context).maybePop();
                      },
                      icon: const Icon(Icons.close_rounded, size: 20),
                      color: CozyPalette.cocoaInk,
                    ),
                  ],
                ),
              ),
              // Status strip + 4 tabs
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
                          child: Text(
                            'Balance: ${_formatPeso(cash)}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        if (pendingBills > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: CozyPalette.blush.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$pendingBills bill${pendingBills == 1 ? '' : 's'} due',
                              style: const TextStyle(
                                fontSize: 10.5,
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
                child: IndexedStack(
                  index: _selectedTab,
                  children: [
                    _buildBillsTab(isCompact: isCompact),
                    _buildBudgetTab(isCompact: isCompact),
                    _buildGroceryTab(isCompact: isCompact),
                    _buildGoalsTab(isCompact: isCompact),
                  ],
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
    final streakBonus = finance.onTimeBillStreak * 100;

    return ListView(
      padding: EdgeInsets.all(isCompact ? 10 : 12),
      children: [
        // On-Time Streak banner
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
          child: Row(
            children: [
              const Text('🔥', style: TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'On-Time Streak: ${finance.onTimeBillStreak}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: CozyPalette.cocoaInk,
                      ),
                    ),
                    Text(
                      streakBonus > 0
                          ? '+${_formatPeso(streakBonus)} bonus on next Payday (Day ${finance.nextPaydayDay})'
                          : 'Pay bayarin before due day to earn +₱100 payday bonus!',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: CozyPalette.cocoaInk.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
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
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(bill.type.emoji, style: const TextStyle(fontSize: 22)),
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
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bill.isPaid
                                          ? CozyPalette.mint.withValues(alpha: 0.6)
                                          : (isUrgent
                                              ? CozyPalette.errorSoft
                                                  .withValues(alpha: 0.2)
                                              : CozyPalette.peach
                                                  .withValues(alpha: 0.35)),
                                      borderRadius: BorderRadius.circular(10),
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
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: CozyPalette.mint.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Text(
                              'Paid ✓',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CozyPalette.cocoaInk,
                              ),
                            ),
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
                        const Icon(
                          Icons.autorenew_rounded,
                          size: 16,
                          color: CozyPalette.sage,
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Auto-Pay on due day',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CozyPalette.cocoaInk,
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 30,
                          child: Switch(
                            value: bill.autoPay,
                            onChanged: (_) {
                              widget.audio?.playTap();
                              widget.controller.toggleBillAutoPay(bill.id);
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  // --- Tab 2: Budget ---

  Widget _buildBudgetTab({bool isCompact = false}) {
    final finance = widget.controller.state.finance;
    final goal = finance.savingsGoal;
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
        // Savings Goal Card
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
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: goal.progress,
                  minHeight: 10,
                  backgroundColor: CozyPalette.cream,
                  color: CozyPalette.sage,
                ),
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
                  const SizedBox(width: 8),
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

  // --- Tab 4: Goals (Home Upgrade Roadmap & Appliances) ---

  Widget _buildGoalsTab({bool isCompact = false}) {
    final state = widget.controller.state;
    final currentTier = state.houseTier;
    final roadmap = const [
      HouseTier.tahanangMaaliwalas,
      HouseTier.pangarapNaTahanan,
    ];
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: CozyPalette.cream,
                      color: isUnlocked
                          ? CozyPalette.sage
                          : CozyPalette.terracotta,
                    ),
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
        const SizedBox(height: 6),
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
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: CozyPalette.colorFromHex(app.primaryColorHex),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CozyPalette.softBorder),
                      ),
                      child: const Icon(
                        Icons.kitchen_rounded,
                        size: 18,
                        color: CozyPalette.cocoaInk,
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

class _NotebookBillRow extends StatelessWidget {
  const _NotebookBillRow({
    required this.bill,
    required this.currentDay,
    required this.canAfford,
    required this.onPay,
  });

  final HouseholdBill bill;
  final int currentDay;
  final bool canAfford;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: CozyPalette.cardSurface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: CozyPalette.softBorder),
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
                  'Due Day ${bill.dueDay} • ${_formatPeso(bill.amount)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: bill.dueDay <= currentDay + 1
                        ? CozyPalette.terracotta
                        : CozyPalette.cocoaInk.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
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

class _RuledPaperPainter extends CustomPainter {
  const _RuledPaperPainter({
    this.firstLineY = 78.0,
    this.marginTop = 56.0,
  });

  final double firstLineY;
  final double marginTop;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = CozyPalette.skyBlue.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;

    for (var y = firstLineY; y < size.height; y += 26.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    final marginPaint = Paint()
      ..color = CozyPalette.blush.withValues(alpha: 0.75)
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
                    child: CustomPaint(
                      painter: _HorizontalBarPainter(
                        fraction: (entries[i].value / maxVal).clamp(0.05, 1.0),
                        barColor: _palette[i % _palette.length],
                      ),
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
