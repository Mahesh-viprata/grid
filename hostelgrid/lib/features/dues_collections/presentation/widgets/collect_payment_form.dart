import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_currency.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../../../../core/utils/app_date.dart';
import '../../domain/entities/due_item.dart';

/// What the owner entered in [CollectPaymentForm].
class CollectPaymentRequest {
  /// Cash received, including any [lateFine].
  final double amount;
  final String paymentMode;
  final String tenure;
  final double discount;
  final double lateFine;

  const CollectPaymentRequest({
    required this.amount,
    required this.paymentMode,
    required this.tenure,
    required this.discount,
    required this.lateFine,
  });
}

/// Shared "collect rent" form used by the Dues page and the Bed Matrix sheet.
///
/// Shows the billing period (anchored to the joining day), the billing tenure
/// (15-Day / 1 Month / 2 Months), an owner discount, the collected amount and
/// a live preview of the period covered and the balance left pending.
class CollectPaymentForm extends StatefulWidget {
  final DueItem due;
  final double lateFine;

  /// Resident joining date. Falls back to the due's own period start.
  final DateTime? anchor;
  final String submitLabel;
  final bool isSaving;
  final ValueChanged<CollectPaymentRequest> onSubmit;
  final String? previousPaidThrough;
  final bool isAdvance;
  final VoidCallback? onCancel;

  const CollectPaymentForm({
    super.key,
    required this.due,
    required this.onSubmit,
    this.lateFine = 0,
    this.anchor,
    this.isSaving = false,
    this.submitLabel = 'Collect Payment & Record Receipt ➔',
    this.previousPaidThrough,
    this.isAdvance = false,
    this.onCancel,
  });

  @override
  State<CollectPaymentForm> createState() => _CollectPaymentFormState();
}

class _CollectPaymentFormState extends State<CollectPaymentForm> {
  late final TextEditingController _amountController;
  late final TextEditingController _discountController;
  String _tenure = RentCycle.tenureMonth;
  String _mode = 'UPI';

  late final bool _isCycleDue;
  late final bool _isBalanceDue;
  DateTime? _start;
  late DateTime _cycleEnd;
  late DateTime _nextCycleEnd;
  late DateTime _anchor;

  double get _dueAmount => widget.due.amount;

  @override
  void initState() {
    super.initState();
    final due = widget.due;
    _start = RentCycle.tryParse(due.startDate);
    _isCycleDue = _start != null && RentCycle.cycleBillTypes.contains(due.billType);
    _isBalanceDue = due.billType == 'monthly_balance';
    if (_isCycleDue) {
      _anchor = widget.anchor != null ? RentCycle.dateOnly(widget.anchor!) : _start!;
      final idx = RentCycle.cycleIndexFor(_anchor, _start!);
      _cycleEnd = RentCycle.cycleEnd(_anchor, idx);
      _nextCycleEnd = RentCycle.cycleEnd(_anchor, idx + 1);
    }
    _discountController = TextEditingController();
    _amountController = TextEditingController(text: _defaultAmount().toStringAsFixed(0));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  double get _discount => double.tryParse(_discountController.text.trim()) ?? 0;

  double get _share {
    switch (_tenure) {
      case RentCycle.tenureFortnight:
        return _dueAmount / 2;
      case RentCycle.tenureTwoMonths:
        return _dueAmount * 2;
      default:
        return _dueAmount;
    }
  }

  double _defaultAmount() {
    final rent = _share - _discount;
    return (rent < 0 ? 0 : rent) + widget.lateFine;
  }

  void _resetAmount() {
    _amountController.text = _defaultAmount().toStringAsFixed(0);
  }

  String _tenureLabel(String t) {
    switch (t) {
      case RentCycle.tenureFortnight:
        return '15-Day';
      case RentCycle.tenureTwoMonths:
        return '2 Months';
      default:
        return '1 Month';
    }
  }

  Key _tenureKey(String t) {
    switch (t) {
      case RentCycle.tenureFortnight:
        return const Key('collect_tenure_15');
      case RentCycle.tenureTwoMonths:
        return const Key('collect_tenure_2m');
      default:
        return const Key('collect_tenure_1m');
    }
  }

  PaymentPlan? _plan(double collected) {
    if (!_isCycleDue) return null;
    return RentCycle.planPayment(
      periodStart: _start!,
      cycleEnd: _cycleEnd,
      nextCycleEnd: _nextCycleEnd,
      dueAmount: _dueAmount,
      collected: collected,
      discount: _discount,
      lateFine: widget.lateFine,
      tenure: _isBalanceDue ? RentCycle.tenureMonth : _tenure,
    );
  }

  @override
  Widget build(BuildContext context) {
    final collected = double.tryParse(_amountController.text.trim()) ?? 0;
    final discount = _discount;
    final rentCollected = (collected - widget.lateFine) < 0 ? 0.0 : collected - widget.lateFine;
    final settled = rentCollected + discount;
    final billed = (_isCycleDue && _tenure == RentCycle.tenureTwoMonths && !_isBalanceDue)
        ? _dueAmount * 2
        : _dueAmount;
    final plan = _plan(collected);
    final remaining = plan != null ? plan.remaining : (billed - settled > 0.005 ? billed - settled : 0.0);

    String? error;
    if (collected < 0 || discount < 0) {
      error = 'Amounts cannot be negative.';
    } else if (settled <= 0) {
      error = 'Enter the collected amount or a discount.';
    } else if (settled - billed > 0.005) {
      error = 'Collected + discount (₹${settled.toStringAsFixed(0)}) is more than the payable ₹${billed.toStringAsFixed(0)}.';
    }

    final cycleInfo = _isCycleDue
        ? 'Billing cycle: ${AppDate.fromDateTime(_start!)} → ${AppDate.fromDateTime(_cycleEnd)}'
        : (widget.due.startDate != null && widget.due.endDate != null
            ? 'Period: ${AppDate.display(widget.due.startDate)} → ${AppDate.display(widget.due.endDate)}'
            : 'Due date: ${AppDate.display(widget.due.dueDate)}');

    final hg = context.hg;
    final coverageRatio = billed > 0 ? (settled / billed).clamp(0.0, 1.0) : 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          key: const Key('collect_cycle_info'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: hg.surfaceTonal,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: hg.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.previousPaidThrough != null) ...[
                Row(
                  children: [
                    Icon(Icons.verified_rounded, size: 13, color: hg.vacant),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        'Past cycles settled • Paid through: ${AppDate.display(widget.previousPaidThrough!)}',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: hg.vacant),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Divider(height: 1, color: hg.border),
                const SizedBox(height: 4),
              ],
              Text(
                cycleInfo,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hg.ink),
              ),
              const SizedBox(height: 2),
              Text(
                _isCycleDue
                    ? (widget.isAdvance
                        ? 'Advance collection for next cycle (renews on day ${_anchor.day} of each month).'
                        : 'Cycle renews on day ${_anchor.day} of each month (joining day), not the payment day.')
                    : 'Amount payable: ${AppCurrency.format(_dueAmount)}',
                style: TextStyle(fontSize: 10.5, color: hg.inkSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Tenure Row
        Row(
          children: [
            Text('Tenure:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: hg.inkSecondary)),
            const SizedBox(width: 6),
            if (!_isCycleDue)
              Text('Not applicable for this bill.', style: TextStyle(fontSize: 11, color: hg.inkMuted))
            else if (_isBalanceDue)
              Text(
                'Settling remaining balance.',
                key: const Key('collect_balance_note'),
                style: TextStyle(fontSize: 11, color: hg.inkMuted),
              )
            else
              Expanded(
                child: Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    for (final t in const [
                      RentCycle.tenureFortnight,
                      RentCycle.tenureMonth,
                      RentCycle.tenureTwoMonths,
                    ])
                      ChoiceChip(
                        key: _tenureKey(t),
                        label: Text(_tenureLabel(t)),
                        selected: _tenure == t,
                        selectedColor: hg.brand,
                        backgroundColor: hg.surfaceTonal,
                        checkmarkColor: hg.onBrand,
                        side: BorderSide(color: _tenure == t ? hg.brand : hg.border),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                        labelStyle: TextStyle(
                          color: _tenure == t ? hg.onBrand : hg.ink,
                          fontWeight: _tenure == t ? FontWeight.w700 : FontWeight.w600,
                          fontSize: 11,
                        ),
                        onSelected: (_) => setState(() {
                          _tenure = t;
                          _resetAmount();
                        }),
                      ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // Payment Mode Row
        Row(
          children: [
            Text('Mode:', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: hg.inkSecondary)),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(
                spacing: 5,
                runSpacing: 4,
                children: [
                  for (final m in const ['UPI', 'Cash', 'Bank Transfer'])
                    ChoiceChip(
                      key: Key('collect_mode_$m'),
                      label: Text(m),
                      selected: _mode == m,
                      selectedColor: hg.brand,
                      backgroundColor: hg.surfaceTonal,
                      checkmarkColor: hg.onBrand,
                      side: BorderSide(color: _mode == m ? hg.brand : hg.border),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                      labelStyle: TextStyle(
                        color: _mode == m ? hg.onBrand : hg.ink,
                        fontWeight: _mode == m ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 11,
                      ),
                      onSelected: (_) => setState(() => _mode = m),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Side-by-side Discount & Amount Fields
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                key: const Key('collect_discount_field'),
                controller: _discountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(
                  labelText: 'Discount (₹)',
                  prefixText: '₹ ',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                style: TextStyle(fontSize: 12.5, color: hg.ink),
                onChanged: (_) => setState(_resetAmount),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                key: const Key('collect_amount_field'),
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                decoration: const InputDecoration(
                  labelText: 'Collected (₹) *',
                  prefixText: '₹ ',
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                ),
                style: AppTheme.display(fontSize: 13.5, fontWeight: FontWeight.w700, color: hg.ink, tabular: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Live Settlement Preview + Animated Cycle-Coverage Meter
        Container(
          key: const Key('collect_preview'),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: error != null
                ? hg.dangerSoft
                : (remaining > 0 ? hg.warningSoft : hg.vacantSoft),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: error != null
                  ? hg.dangerBorder
                  : (remaining > 0 ? hg.warningBorder : hg.vacantBorder),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (error != null)
                Text(error, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.danger))
              else ...[
                // Live Cycle-Coverage Progress Bar
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: coverageRatio),
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          builder: (_, val, _) => LinearProgressIndicator(
                            value: val,
                            minHeight: 5.5,
                            backgroundColor: hg.surface,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              remaining > 0 ? hg.warning : hg.vacant,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${(coverageRatio * 100).round()}%',
                      style: AppTheme.display(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: remaining > 0 ? hg.warning : hg.vacant,
                        tabular: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (plan != null) ...[
                  Text(
                    'Covers: ${AppDate.fromDateTime(plan.periodStart)} → ${AppDate.fromDateTime(plan.periodEnd)} (${plan.daysCovered} days)',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: hg.ink),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(Icons.event_available_rounded, size: 12, color: hg.vacant),
                      const SizedBox(width: 4),
                      Text(
                        'New Paid Till: ${AppDate.fromDateTime(plan.periodEnd)}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: hg.vacant),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                ],
                if (discount > 0)
                  Text(
                    'Discount applied: ₹${discount.toStringAsFixed(0)}',
                    style: TextStyle(fontSize: 10.5, color: hg.vacant, fontWeight: FontWeight.w600),
                  ),
                Text(
                  remaining > 0
                      ? 'Balance after this payment: ₹${remaining.toStringAsFixed(0)}'
                          '${plan?.balanceStart != null ? ' (${AppDate.fromDateTime(plan!.balanceStart!)} → ${AppDate.fromDateTime(plan.balanceEnd!)})' : ''}'
                      : 'Fully settled — no balance pending.',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: remaining > 0 ? hg.danger : hg.vacant,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (widget.onCancel != null) ...[
              Expanded(
                child: OutlinedButton(
                  key: const Key('collect_cancel_button'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
                  onPressed: widget.onCancel,
                  child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              flex: widget.onCancel != null ? 2 : 1,
              child: ElevatedButton(
                key: const Key('collect_submit_button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: hg.brand,
                  foregroundColor: hg.onBrand,
                  minimumSize: const Size(double.infinity, 42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                ),
                onPressed: (error != null || widget.isSaving)
                    ? null
                    : () => widget.onSubmit(
                          CollectPaymentRequest(
                            amount: collected,
                            paymentMode: _mode,
                            tenure: _isBalanceDue ? RentCycle.tenureMonth : _tenure,
                            discount: discount,
                            lateFine: widget.lateFine,
                          ),
                        ),
                child: widget.isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: hg.onBrand),
                      )
                    : Text(widget.submitLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
