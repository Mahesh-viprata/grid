import '../../../core/utils/app_date.dart';
import '../../../core/utils/rent_cycle.dart';
import 'entities/due_item.dart';

/// Bill categories offered by the "+ Bill" (quick bill) sheet.
class BillCategory {
  BillCategory._();

  static const String monthlyRent = 'Monthly Rent';
  static const String dayWise = 'Day-Wise Stay';
  static const String custom = 'Custom Bill';
}

/// Pure validation for the quick-bill sheet. Returns a user-facing message for
/// the first problem found, or `null` when the draft can be saved.
///
/// Kept free of Flutter so every rule is unit-testable.
class BillDraftValidator {
  BillDraftValidator._();

  /// Upper sanity bound for a single bill (guards against stray extra digits).
  static const double maxAmount = 1000000;

  /// Longest day-wise stay that can be billed in one record.
  static const int maxStayDays = 366;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Inclusive number of calendar days from [start] to [end] (0 when reversed).
  /// Uses UTC midnights so daylight-saving shifts can never change the count.
  static int inclusiveDays(DateTime start, DateTime end) {
    final s = DateTime.utc(start.year, start.month, start.day);
    final e = DateTime.utc(end.year, end.month, end.day);
    final days = e.difference(s).inDays + 1;
    return days > 0 ? days : 0;
  }

  /// Next rent cycle that has not been billed yet for a resident.
  ///
  /// Cycles are anchored to the joining day ([admissionDate]). When the resident
  /// already has rent bills the suggestion starts the day after the latest
  /// billed period; otherwise it is the cycle containing [today].
  static ({DateTime start, DateTime end}) suggestRentPeriod({
    required DateTime? admissionDate,
    required String residentId,
    required List<DueItem> existingDues,
    DateTime? today,
  }) {
    final now = _day(today ?? DateTime.now());
    final anchor = admissionDate == null
        ? DateTime(now.year, now.month, 1)
        : _day(admissionDate);

    DateTime? lastBilledEnd;
    for (final d in existingDues) {
      if (d.residentId != residentId) continue;
      if (!RentCycle.cycleBillTypes.contains(d.billType ?? 'monthly_rent')) continue;
      final e = DateTime.tryParse(d.endDate ?? '');
      if (e == null) continue;
      final day = _day(e);
      if (lastBilledEnd == null || day.isAfter(lastBilledEnd)) lastBilledEnd = day;
    }

    final DateTime start;
    if (lastBilledEnd != null) {
      start = RentCycle.addDays(lastBilledEnd, 1);
    } else {
      final idx = RentCycle.cycleIndexFor(anchor, now);
      start = RentCycle.cycleStart(anchor, idx < 0 ? 0 : idx);
    }
    final cycleIdx = RentCycle.cycleIndexFor(anchor, start);
    return (start: start, end: RentCycle.cycleEnd(anchor, cycleIdx));
  }

  static String? validate({
    required String category,
    required double? amount,
    required DateTime? startDate,
    required DateTime? endDate,
    required DateTime? dueDate,
    double? dailyRate,
    bool isAlreadyPaid = false,
    DateTime? paidDate,
    required String residentId,
    List<DueItem> existingDues = const [],
    DateTime? today,
  }) {
    final now = _day(today ?? DateTime.now());

    if (amount == null || amount <= 0) {
      return 'Enter a bill amount greater than ₹0.';
    }
    if (amount > maxAmount) {
      return 'Bill amount looks too large (maximum ₹${maxAmount.toInt()}).';
    }

    if (startDate == null || endDate == null) {
      return 'Choose a valid start and end date.';
    }
    if (_day(endDate).isBefore(_day(startDate))) {
      return 'End date cannot be before the start date.';
    }

    if (category == BillCategory.dayWise) {
      if (dailyRate == null || dailyRate <= 0) {
        return 'Enter a daily rate greater than ₹0.';
      }
      final days = inclusiveDays(startDate, endDate);
      if (days > maxStayDays) {
        return 'A day-wise stay can cover at most $maxStayDays days. Split longer stays into separate bills.';
      }
    } else if (dueDate == null) {
      return 'Choose a valid due date.';
    }

    if (isAlreadyPaid) {
      if (paidDate == null) return 'Choose the date the payment was received.';
      if (_day(paidDate).isAfter(now)) {
        return 'Payment received date cannot be in the future.';
      }
    }

    if (category == BillCategory.monthlyRent) {
      final clash = _overlappingRentBill(
        residentId: residentId,
        start: _day(startDate),
        end: _day(endDate),
        existingDues: existingDues,
      );
      if (clash != null) {
        return 'A rent bill already covers ${AppDate.display(clash.startDate)} to '
            '${AppDate.display(clash.endDate)}. Pick a different period.';
      }
    }

    return null;
  }

  /// First existing rent bill (any status) for [residentId] whose period
  /// overlaps `[start, end]`. Bills without a period are ignored.
  static DueItem? _overlappingRentBill({
    required String residentId,
    required DateTime start,
    required DateTime end,
    required List<DueItem> existingDues,
  }) {
    for (final d in existingDues) {
      if (d.residentId != residentId) continue;
      final type = d.billType ?? 'monthly_rent';
      if (type != 'monthly_rent' && type != 'monthly_balance') continue;
      final s = DateTime.tryParse(d.startDate ?? '');
      final e = DateTime.tryParse(d.endDate ?? '');
      if (s == null || e == null) continue;
      if (!_day(s).isAfter(end) && !_day(e).isBefore(start)) return d;
    }
    return null;
  }
}
