class ResidentReliabilityScore {
  final int score; // 0..100
  final String grade; // A+ | B | C | D
  final String label; // Reliable | Steady | Watch | High Risk
  final String breakdown;
  final int paidCount;
  final int unpaidCount;
  final int openIncidentsCount;
  final int tenureMonths;

  const ResidentReliabilityScore({
    required this.score,
    required this.grade,
    required this.label,
    required this.breakdown,
    required this.paidCount,
    required this.unpaidCount,
    required this.openIncidentsCount,
    required this.tenureMonths,
  });
}

/// Pure-Dart Resident Payment Pulse & Reliability Score Engine (Wave F2).
/// Computes a transparent 0-100 track record directly from on-device SQLite
/// dues and incident history so wardens can make informed PTP/discount calls.
class ResidentReliabilityEngine {
  ResidentReliabilityEngine._();

  static ResidentReliabilityScore evaluate({
    required String residentId,
    required String? admissionDate,
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> incidents,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayClean = DateTime(now.year, now.month, now.day);

    final admDt = admissionDate != null ? DateTime.tryParse(admissionDate) : null;
    final tenureDays = admDt != null
        ? todayClean.difference(DateTime(admDt.year, admDt.month, admDt.day)).inDays
        : 0;
    final tenureMonths = tenureDays > 0 ? (tenureDays / 30).floor() : 0;

    int totalBills = 0;
    int paidCount = 0;
    int paidOnTime = 0;
    int unpaidCount = 0;
    int maxOverdueDays = 0;

    for (final d in dues) {
      if ((d['resident_id'] as String? ?? '').trim() != residentId) continue;
      final billType = (d['bill_type'] as String? ?? '').toLowerCase();
      if (billType == 'refund' || billType == 'security_deposit') continue;

      totalBills++;
      final status = (d['status'] as String? ?? '').toLowerCase().trim();
      final dueDt = DateTime.tryParse(d['due_date'] as String? ?? '');

      if (status == 'paid') {
        paidCount++;
        final paidDt = DateTime.tryParse(d['paid_date'] as String? ?? '');
        if (dueDt == null ||
            paidDt == null ||
            paidDt.difference(dueDt).inDays <= 3) {
          paidOnTime++;
        }
      } else {
        unpaidCount++;
        if (dueDt != null && todayClean.isAfter(dueDt)) {
          final days = todayClean.difference(dueDt).inDays;
          if (days > maxOverdueDays) maxOverdueDays = days;
        }
      }
    }

    int openIncidents = 0;
    for (final inc in incidents) {
      if ((inc['resident_id'] as String? ?? '').trim() != residentId) continue;
      if ((inc['status'] as String? ?? 'Open').toLowerCase() != 'resolved') {
        openIncidents++;
      }
    }

    // Transparent scoring starting from 92 baseline
    int score;
    if (totalBills == 0) {
      score = (90 - (openIncidents * 15)).clamp(20, 100);
    } else {
      final paidRatio = paidCount / totalBills;
      final onTimeRatio = paidCount > 0 ? (paidOnTime / paidCount) : 1.0;
      double raw = (paidRatio * 65.0) + (onTimeRatio * 30.0) + 5.0;
      if (maxOverdueDays > 30) {
        raw -= 28;
      } else if (maxOverdueDays > 10) {
        raw -= 16;
      } else if (maxOverdueDays > 3) {
        raw -= 8;
      }
      raw -= openIncidents * 12;
      if (tenureMonths >= 6 && unpaidCount == 0) raw += 5;
      score = raw.round().clamp(15, 100);
    }

    final (grade, label) = score >= 88
        ? ('A+', 'Reliable')
        : (score >= 70
            ? ('B', 'Steady')
            : (score >= 45 ? ('C', 'Watch') : ('D', 'High Risk')));

    final stayTxt = tenureMonths >= 1 ? '$tenureMonths mo stay' : 'New resident';
    final billTxt = totalBills == 0
        ? 'No bills yet'
        : '$paidCount/$totalBills bills paid';
    final incTxt = openIncidents == 0
        ? '0 open incidents'
        : '$openIncidents open incident${openIncidents == 1 ? '' : 's'}';

    return ResidentReliabilityScore(
      score: score,
      grade: grade,
      label: label,
      breakdown: '$billTxt · $incTxt · $stayTxt',
      paidCount: paidCount,
      unpaidCount: unpaidCount,
      openIncidentsCount: openIncidents,
      tenureMonths: tenureMonths,
    );
  }
}
