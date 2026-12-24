import 'package:intl/intl.dart';
import '../../../core/utils/rent_cycle.dart';

class RenewalBillCandidate {
  final String residentId;
  final String residentName;
  final String roomNumber;
  final String bedLabel;
  final double monthlyRent;
  final String startDate; // yyyy-MM-dd
  final String endDate; // yyyy-MM-dd
  final String dueDate; // yyyy-MM-dd
  final String monthLabel;
  final int daysUntilDue;

  const RenewalBillCandidate({
    required this.residentId,
    required this.residentName,
    required this.roomNumber,
    required this.bedLabel,
    required this.monthlyRent,
    required this.startDate,
    required this.endDate,
    required this.dueDate,
    required this.monthLabel,
    required this.daysUntilDue,
  });

  String get deterministicDueId =>
      'due_cyc_${residentId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '')}_${startDate.replaceAll('-', '')}';

  Map<String, dynamic> toDueMap({double discount = 0}) {
    final cleanDisc = discount.clamp(0.0, monthlyRent);
    final netAmt = (monthlyRent - cleanDisc).clamp(0.0, monthlyRent);
    return {
      'id': deterministicDueId,
      'resident_id': residentId,
      'resident_name': residentName,
      'room_number': roomNumber,
      'bed_label': bedLabel,
      'amount': netAmt,
      'due_date': dueDate,
      'status': 'Pending',
      'paid_date': null,
      'ptp_date': null,
      'ptp_notes': null,
      'payment_mode': null,
      'start_date': startDate,
      'end_date': endDate,
      'bill_type': 'monthly_rent',
      'month_label': monthLabel,
      'stay_days': null,
      'daily_rate': null,
      'discount': cleanDisc,
      'notes': 'Generated via anchored rent cycle billing',
      'reminder_notified': 0,
    };
  }
}

/// Pure-Dart Anchored Rent Cycle Bulk Billing Engine (Wave D4).
/// Anchors every renewal bill to the resident's individual joining day via
/// [RentCycle] and strictly skips any cycle that overlaps an existing bill.
class BulkCycleBillingEngine {
  BulkCycleBillingEngine._();

  static List<RenewalBillCandidate> computeUpcomingRenewals({
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> existingDues,
    int windowDays = 7,
    DateTime? today,
  }) {
    final now = RentCycle.dateOnly(today ?? DateTime.now());
    final horizonEnd = RentCycle.addDays(now, windowDays);
    final lookbackStart = RentCycle.addDays(now, -2);

    final roomById = <String, Map<String, dynamic>>{
      for (final r in rooms) (r['id'] as String? ?? ''): r,
    };
    final bedById = <String, Map<String, dynamic>>{
      for (final b in beds) (b['id'] as String? ?? ''): b,
    };

    // Group existing dues by residentId for fast overlap detection
    final duesByResident = <String, List<Map<String, dynamic>>>{};
    for (final d in existingDues) {
      final rId = (d['resident_id'] as String? ?? '').trim();
      if (rId.isNotEmpty) {
        duesByResident.putIfAbsent(rId, () => []).add(d);
      }
    }

    final out = <RenewalBillCandidate>[];
    final monthFmt = DateFormat('MMM yyyy');

    for (final r in residents) {
      final resId = (r['id'] as String? ?? '').trim();
      final bedId = (r['bed_id'] as String? ?? '').trim();
      if (resId.isEmpty || bedId.isEmpty) continue;

      final monthlyRent = (r['monthly_rent'] as num?)?.toDouble() ?? 0.0;
      if (monthlyRent <= 0) continue;

      // Skip residents already departing before or on the cycle start
      final depDate = RentCycle.tryParse(r['departure_date'] as String?);
      final anchor = RentCycle.tryParse(r['admission_date'] as String?) ?? now;
      final currentIdx = RentCycle.cycleIndexFor(anchor, now);

      // Evaluate current cycle and next cycle for window fit
      for (final idx in [currentIdx, currentIdx + 1]) {
        final start = RentCycle.cycleStart(anchor, idx);
        final end = RentCycle.cycleEnd(anchor, idx);
        if (start.isBefore(lookbackStart) || start.isAfter(horizonEnd)) {
          continue;
        }
        if (depDate != null && !depDate.isAfter(start)) {
          continue;
        }

        if (_hasOverlappingBill(duesByResident[resId] ?? const [], start, end)) {
          continue;
        }

        final bed = bedById[bedId];
        final room = roomById[(r['room_id'] as String? ?? '').trim()];
        final roomNum = (room?['room_number'] as String? ?? '').trim();
        final bedLabel = (bed?['bed_label'] as String? ?? '').trim();

        out.add(RenewalBillCandidate(
          residentId: resId,
          residentName: (r['name'] as String? ?? 'Resident').trim(),
          roomNumber: roomNum.isNotEmpty ? roomNum : '-',
          bedLabel: bedLabel.isNotEmpty ? bedLabel : '-',
          monthlyRent: monthlyRent,
          startDate: RentCycle.fmt(start),
          endDate: RentCycle.fmt(end),
          dueDate: RentCycle.fmt(start),
          monthLabel: '${monthFmt.format(start)} Rent',
          daysUntilDue: start.difference(now).inDays,
        ));
        break; // One candidate per resident per batch
      }
    }

    out.sort((a, b) {
      final cmp = a.daysUntilDue.compareTo(b.daysUntilDue);
      if (cmp != 0) return cmp;
      return a.roomNumber.compareTo(b.roomNumber);
    });
    return out;
  }

  static bool _hasOverlappingBill(
    List<Map<String, dynamic>> residentDues,
    DateTime start,
    DateTime end,
  ) {
    final startIso = RentCycle.fmt(start);
    for (final d in residentDues) {
      final billType = (d['bill_type'] as String? ?? 'monthly_rent').toLowerCase();
      if (billType == 'security_deposit' ||
          billType == 'refund' ||
          billType == 'custom') {
        continue;
      }
      final existingStart = RentCycle.tryParse(d['start_date'] as String?);
      final existingEnd = RentCycle.tryParse(d['end_date'] as String?);
      final existingDue = (d['due_date'] as String? ?? '').trim();

      if (existingDue == startIso) return true;
      if (existingStart != null && existingEnd != null) {
        // Inclusive date interval overlap check
        if (!existingEnd.isBefore(start) && !existingStart.isAfter(end)) {
          return true;
        }
      }
    }
    return false;
  }
}
