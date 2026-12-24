import 'package:intl/intl.dart';

class FloorYieldItem {
  final int floorNumber;
  final double collected;
  final double pending;
  final int billsCount;

  const FloorYieldItem({
    required this.floorNumber,
    required this.collected,
    required this.pending,
    required this.billsCount,
  });

  double get total => collected + pending;
}

class MonthlyRevenueSummary {
  final String monthKey; // 'yyyy-MM'
  final String shortLabel; // 'Oct'
  final String fullLabel; // 'October 2026'
  final double collected;
  final double pending;
  final double discounts;
  final double refundsIssued;
  final double upiCollected;
  final double cashCollected;
  final double otherCollected;
  final int paidCount;
  final int unpaidCount;
  final List<FloorYieldItem> floorYields;
  final List<Map<String, dynamic>> records;

  const MonthlyRevenueSummary({
    required this.monthKey,
    required this.shortLabel,
    required this.fullLabel,
    required this.collected,
    required this.pending,
    required this.discounts,
    required this.refundsIssued,
    required this.upiCollected,
    required this.cashCollected,
    required this.otherCollected,
    required this.paidCount,
    required this.unpaidCount,
    required this.floorYields,
    required this.records,
  });

  double get billed => collected + pending;
  double get collectionRate =>
      billed <= 0 ? (paidCount > 0 ? 1.0 : 0.0) : (collected / billed).clamp(0.0, 1.0);
}

class RevenueLedgerReport {
  final List<MonthlyRevenueSummary> months; // chronological (oldest -> newest)
  final String defaultMonthKey;

  const RevenueLedgerReport({
    required this.months,
    required this.defaultMonthKey,
  });
}

/// Pure-Dart aggregator powering the Monthly Revenue & Collection Ledger (B2).
/// Computes billed vs. collected vs. pending, Cash/UPI split, owner discounts,
/// deposit refunds, and floor-wise yield straight from on-device SQLite rows.
class MonthlyRevenueEngine {
  static String? _extractMonthKey(String? iso) {
    if (iso == null) return null;
    final trimmed = iso.trim();
    if (trimmed.length >= 7 && RegExp(r'^\d{4}-\d{2}').hasMatch(trimmed)) {
      return trimmed.substring(0, 7);
    }
    final dt = DateTime.tryParse(trimmed);
    if (dt == null) return null;
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
  }

  static DateTime _parseMonthKey(String key) {
    final parts = key.split('-');
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    return DateTime(y, m, 1);
  }

  static RevenueLedgerReport compute({
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> rooms,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final currentKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // Map room_number -> floor_number for floor yield attribution.
    final roomToFloor = <String, int>{};
    for (final r in rooms) {
      final rn = (r['room_number'] as String? ?? '').trim();
      final fn = (r['floor_number'] as num?)?.toInt();
      if (rn.isNotEmpty && fn != null) {
        roomToFloor[rn] = fn;
      }
    }

    final byMonth = <String, List<Map<String, dynamic>>>{};
    for (final d in dues) {
      final status = (d['status'] as String? ?? '').toLowerCase();
      final rawDate = status == 'paid'
          ? (d['paid_date'] as String? ?? d['due_date'] as String?)
          : (d['due_date'] as String?);
      final key = _extractMonthKey(rawDate) ?? currentKey;
      byMonth.putIfAbsent(key, () => <Map<String, dynamic>>[]).add(d);
    }

    if (byMonth.isEmpty) {
      byMonth[currentKey] = <Map<String, dynamic>>[];
    }

    final sortedKeys = byMonth.keys.toList()..sort();
    // Keep up to the 6 most recent active months for clean chart visibility.
    final visibleKeys = sortedKeys.length > 6
        ? sortedKeys.sublist(sortedKeys.length - 6)
        : sortedKeys;

    final summaries = <MonthlyRevenueSummary>[];
    for (final key in visibleKeys) {
      final rows = byMonth[key] ?? const <Map<String, dynamic>>[];
      double collected = 0;
      double pending = 0;
      double discounts = 0;
      double refundsIssued = 0;
      double upiCollected = 0;
      double cashCollected = 0;
      double otherCollected = 0;
      int paidCount = 0;
      int unpaidCount = 0;

      final floorCollected = <int, double>{};
      final floorPending = <int, double>{};
      final floorBills = <int, int>{};

      for (final d in rows) {
        final amount = (d['amount'] as num?)?.toDouble() ?? 0.0;
        final discount = (d['discount'] as num?)?.toDouble() ?? 0.0;
        final status = (d['status'] as String? ?? '').toLowerCase();
        final billType = (d['bill_type'] as String? ?? '').toLowerCase();
        final mode = (d['payment_mode'] as String? ?? '').toLowerCase();
        final roomNum = (d['room_number'] as String? ?? '').trim();
        final floor = roomToFloor[roomNum];

        final isRefund = billType == 'deposit_refund' || amount < 0;
        if (isRefund) {
          refundsIssued += amount.abs();
          continue;
        }

        discounts += discount > 0 ? discount : 0;

        if (status == 'paid') {
          collected += amount;
          paidCount++;
          if (mode.contains('upi') ||
              mode.contains('gpay') ||
              mode.contains('phonepe') ||
              mode.contains('online') ||
              mode.contains('bank')) {
            upiCollected += amount;
          } else if (mode.contains('cash')) {
            cashCollected += amount;
          } else {
            otherCollected += amount;
          }
          if (floor != null) {
            floorCollected[floor] = (floorCollected[floor] ?? 0) + amount;
            floorBills[floor] = (floorBills[floor] ?? 0) + 1;
          }
        } else {
          pending += amount;
          unpaidCount++;
          if (floor != null) {
            floorPending[floor] = (floorPending[floor] ?? 0) + amount;
            floorBills[floor] = (floorBills[floor] ?? 0) + 1;
          }
        }
      }

      final allFloors = <int>{...floorCollected.keys, ...floorPending.keys}.toList()
        ..sort();
      final floorYields = allFloors
          .map(
            (f) => FloorYieldItem(
              floorNumber: f,
              collected: floorCollected[f] ?? 0,
              pending: floorPending[f] ?? 0,
              billsCount: floorBills[f] ?? 0,
            ),
          )
          .toList()
        ..sort((a, b) => b.collected.compareTo(a.collected));

      final sortedRecords = [...rows]
        ..sort((a, b) {
          final aPaid = (a['status'] as String? ?? '').toLowerCase() == 'paid' ? 0 : 1;
          final bPaid = (b['status'] as String? ?? '').toLowerCase() == 'paid' ? 0 : 1;
          if (aPaid != bPaid) return aPaid.compareTo(bPaid);
          final ad = (a['paid_date'] ?? a['due_date']) as String? ?? '';
          final bd = (b['paid_date'] ?? b['due_date']) as String? ?? '';
          return bd.compareTo(ad);
        });

      final dt = _parseMonthKey(key);
      summaries.add(
        MonthlyRevenueSummary(
          monthKey: key,
          shortLabel: DateFormat('MMM').format(dt),
          fullLabel: DateFormat('MMMM yyyy').format(dt),
          collected: collected,
          pending: pending,
          discounts: discounts,
          refundsIssued: refundsIssued,
          upiCollected: upiCollected,
          cashCollected: cashCollected,
          otherCollected: otherCollected,
          paidCount: paidCount,
          unpaidCount: unpaidCount,
          floorYields: floorYields,
          records: sortedRecords,
        ),
      );
    }

    // Default to the latest month that actually has revenue/bills.
    final defaultKey = summaries.isNotEmpty ? summaries.last.monthKey : currentKey;
    return RevenueLedgerReport(months: summaries, defaultMonthKey: defaultKey);
  }
}
