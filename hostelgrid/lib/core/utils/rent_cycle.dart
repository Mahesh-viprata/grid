/// Rent billing-cycle and part-payment maths (pure Dart, no Flutter/DB).
///
/// Rules (DEC-059):
/// * A resident's billing cycle is anchored to the **joining day-of-month**,
///   never to the day the money was collected. Joined 1 Oct and paid on 5 Oct
///   => cycle is 1 Oct..31 Oct and the next cycle starts on 1 Nov.
/// * When the joining day does not exist in a month (29/30/31) the cycle start
///   is clamped to the last day of that month, but the anchor day is kept, so
///   joining on 31 Jan gives 31 Jan, 28 Feb, 31 Mar, 30 Apr...
/// * A cycle ends the day before the next cycle starts (inclusive end date).
class RentCycle {
  RentCycle._();

  static const String tenureFortnight = '15-Day Fortnightly';
  static const String tenureMonth = '1 Month Standard';
  static const String tenureTwoMonths = '2 Months Advance';

  static const List<String> cycleBillTypes = [
    'monthly_rent',
    'monthly_balance',
    'advance_booking',
  ];

  static int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  /// Start date of cycle [index] (0 = the joining cycle) for [anchor].
  static DateTime cycleStart(DateTime anchor, int index) {
    final total = anchor.year * 12 + (anchor.month - 1) + index;
    final year = total ~/ 12;
    final month = total % 12 + 1;
    final dim = daysInMonth(year, month);
    return DateTime(year, month, anchor.day > dim ? dim : anchor.day);
  }

  /// Inclusive last day of cycle [index] for [anchor].
  static DateTime cycleEnd(DateTime anchor, int index) =>
      addDays(cycleStart(anchor, index + 1), -1);

  /// Index of the cycle that contains [date].
  static int cycleIndexFor(DateTime anchor, DateTime date) {
    final d = dateOnly(date);
    var idx = (d.year - anchor.year) * 12 + (d.month - anchor.month);
    while (d.isBefore(cycleStart(anchor, idx))) {
      idx--;
    }
    while (!d.isBefore(cycleStart(anchor, idx + 1))) {
      idx++;
    }
    return idx;
  }

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

  static int daysBetweenInclusive(DateTime from, DateTime to) =>
      dateOnly(to).difference(dateOnly(from)).inDays.abs() + 1;

  /// `yyyy-MM-dd`
  static String fmt(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime? tryParse(String? s) {
    if (s == null || s.trim().isEmpty) return null;
    final parsed = DateTime.tryParse(s.trim());
    return parsed == null ? null : dateOnly(parsed);
  }

  static double _round(double v) => (v * 100).roundToDouble() / 100;

  /// Works out what a collection covers.
  ///
  /// [periodStart] is the first day of the (remaining) period being paid,
  /// [cycleEnd] the inclusive end of that billing cycle and [nextCycleEnd] the
  /// end of the cycle after it (used by the 2-months tenure).
  /// [dueAmount] is the outstanding amount of the due being paid.
  /// [collected] is the cash received (it may include [lateFine]) and
  /// [discount] is the amount the owner waives.
  static PaymentPlan planPayment({
    required DateTime periodStart,
    required DateTime cycleEnd,
    required DateTime nextCycleEnd,
    required double dueAmount,
    required double collected,
    double discount = 0,
    double lateFine = 0,
    String tenure = tenureMonth,
  }) {
    final start = dateOnly(periodStart);
    final endOfCycle = dateOnly(cycleEnd);
    final endOfNext = dateOnly(nextCycleEnd);

    final rentCollected = collected - lateFine < 0 ? 0.0 : collected - lateFine;
    final safeDiscount = discount < 0 ? 0.0 : discount;
    final settled = _round(rentCollected + safeDiscount);

    final isTwoMonths = tenure == tenureTwoMonths;
    final isFortnight = tenure == tenureFortnight;
    final billedTotal = _round(isTwoMonths ? dueAmount * 2 : dueAmount);
    final tenureShare = _round(isFortnight ? dueAmount / 2 : billedTotal);
    final fullEnd = isTwoMonths ? endOfNext : endOfCycle;

    DateTime tenureEnd;
    if (isFortnight) {
      final fortnightEnd = addDays(start, 14);
      tenureEnd = fortnightEnd.isAfter(endOfCycle) ? endOfCycle : fortnightEnd;
    } else {
      tenureEnd = fullEnd;
    }

    final remaining = billedTotal - settled > 0.005 ? _round(billedTotal - settled) : 0.0;

    DateTime periodEnd;
    if (remaining == 0) {
      periodEnd = fullEnd;
    } else if (settled + 0.005 >= tenureShare) {
      periodEnd = tenureEnd;
    } else {
      // Short of the chosen tenure: cover a pro-rata number of its days.
      final tenureDays = daysBetweenInclusive(start, tenureEnd);
      var days = tenureShare <= 0 ? 1 : (tenureDays * settled / tenureShare).floor();
      if (days < 1) days = 1;
      periodEnd = addDays(start, days - 1);
    }

    return PaymentPlan(
      collected: _round(collected),
      discount: _round(safeDiscount),
      lateFine: _round(lateFine),
      rentSettled: settled,
      billedTotal: billedTotal,
      remaining: remaining,
      periodStart: start,
      periodEnd: periodEnd,
      balanceStart: remaining > 0 ? addDays(periodEnd, 1) : null,
      balanceEnd: remaining > 0 ? fullEnd : null,
    );
  }
}

/// Result of [RentCycle.planPayment].
class PaymentPlan {
  final double collected;
  final double discount;
  final double lateFine;
  final double rentSettled;
  final double billedTotal;
  final double remaining;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime? balanceStart;
  final DateTime? balanceEnd;

  const PaymentPlan({
    required this.collected,
    required this.discount,
    required this.lateFine,
    required this.rentSettled,
    required this.billedTotal,
    required this.remaining,
    required this.periodStart,
    required this.periodEnd,
    this.balanceStart,
    this.balanceEnd,
  });

  bool get isPartial => remaining > 0;
  bool get isOverpaid => rentSettled - billedTotal > 0.005;
  int get daysCovered => RentCycle.daysBetweenInclusive(periodStart, periodEnd);
}

/// Compact payment history shown in the Bed Matrix resident sheet.
class RentPaymentSummary {
  /// Inclusive end date of the latest paid period (`yyyy-MM-dd`).
  final String? paidThrough;
  final double lastPaidAmount;
  final double lastDiscount;
  final String? lastPaidDate;

  /// Start of the earliest unpaid rent period, i.e. where the balance begins.
  final String? balanceFrom;

  /// True when an unpaid balance exists because of a part payment.
  final bool isPartPaid;

  const RentPaymentSummary({
    this.paidThrough,
    this.lastPaidAmount = 0,
    this.lastDiscount = 0,
    this.lastPaidDate,
    this.balanceFrom,
    this.isPartPaid = false,
  });

  bool get hasPayment => paidThrough != null;

  /// Builds the summary for one resident from raw `dues` rows.
  static RentPaymentSummary fromDues(Iterable<Map<String, dynamic>> rows) {
    Map<String, dynamic>? latestPaid;
    String? earliestUnpaid;
    var partPaid = false;
    String? paidThrough;

    for (final r in rows) {
      final billType = r['bill_type'] as String?;
      if (billType != null && !RentCycle.cycleBillTypes.contains(billType)) continue;
      final status = (r['status'] as String? ?? '').toLowerCase();
      if (status == 'paid') {
        final end = r['end_date'] as String?;
        if (end != null && (paidThrough == null || end.compareTo(paidThrough) > 0)) {
          paidThrough = end;
        }
        final cur = latestPaid;
        final paidDate = r['paid_date'] as String? ?? '';
        final curDate = cur == null ? '' : (cur['paid_date'] as String? ?? '');
        final endStr = r['end_date'] as String? ?? '';
        final curEnd = cur == null ? '' : (cur['end_date'] as String? ?? '');
        if (cur == null ||
            paidDate.compareTo(curDate) > 0 ||
            (paidDate == curDate && endStr.compareTo(curEnd) > 0)) {
          latestPaid = r;
        }
      } else {
        final start = (r['start_date'] as String?) ?? (r['due_date'] as String?);
        if (start != null && (earliestUnpaid == null || start.compareTo(earliestUnpaid) < 0)) {
          earliestUnpaid = start;
        }
        if (billType == 'monthly_balance') partPaid = true;
      }
    }

    return RentPaymentSummary(
      paidThrough: paidThrough,
      lastPaidAmount: (latestPaid?['amount'] as num?)?.toDouble() ?? 0,
      lastDiscount: (latestPaid?['discount'] as num?)?.toDouble() ?? 0,
      lastPaidDate: latestPaid?['paid_date'] as String?,
      balanceFrom: earliestUnpaid,
      isPartPaid: partPaid,
    );
  }
}
