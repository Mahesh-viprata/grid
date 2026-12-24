/// Status + month helpers for the Incident Diary.
///
/// An incident's fine only counts while the incident is still active. Once the
/// owner marks it **Resolved** the incident is closed and the fine is waived, so
/// it no longer shows up in the vacating (checkout) evaluation.
class IncidentStatus {
  IncidentStatus._();

  static const open = 'Open';
  static const inProgress = 'In Progress';
  static const resolved = 'Resolved';

  /// Display / storage order.
  static const all = [open, inProgress, resolved];

  /// Normalised status of an incident row. Rows created before statuses
  /// existed (null / blank / unknown) are treated as [open], so their fines
  /// keep counting until the owner resolves them.
  static String of(Map<String, dynamic> incident) {
    final raw = (incident['status'] as String?)?.trim() ?? '';
    for (final s in all) {
      if (s.toLowerCase() == raw.toLowerCase()) return s;
    }
    return open;
  }

  static bool isResolved(Map<String, dynamic> incident) => of(incident) == resolved;
}

class IncidentHelpers {
  IncidentHelpers._();

  /// Fine recorded on the incident, regardless of status.
  static double recordedFine(Map<String, dynamic> incident) =>
      (incident['fine_amount'] as num?)?.toDouble() ?? 0.0;

  /// Fine that is still payable: 0 once the incident is resolved.
  static double outstandingFine(Map<String, dynamic> incident) =>
      IncidentStatus.isResolved(incident) ? 0.0 : recordedFine(incident);

  /// Total payable fine across [incidents] belonging to [residentId].
  static double outstandingFineFor(List<Map<String, dynamic>> incidents, String residentId) {
    var total = 0.0;
    for (final inc in incidents) {
      if (inc['resident_id'] == residentId) total += outstandingFine(inc);
    }
    return total;
  }

  /// Number of still-active (not resolved) incidents for [residentId].
  static int activeCountFor(List<Map<String, dynamic>> incidents, String residentId) {
    var n = 0;
    for (final inc in incidents) {
      if (inc['resident_id'] == residentId && !IncidentStatus.isResolved(inc)) n++;
    }
    return n;
  }

  /// `yyyy-MM` key of an incident timestamp (`yyyy-MM-dd HH:mm`), or null.
  static String? monthKey(Object? timestamp) {
    final s = (timestamp as String?)?.trim() ?? '';
    final m = RegExp(r'^(\d{4})-(\d{2})').firstMatch(s);
    if (m == null) return null;
    final month = int.parse(m.group(2)!);
    if (month < 1 || month > 12) return null;
    return '${m.group(1)}-${m.group(2)}';
  }

  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// `2026-10` -> `October 2026`.
  static String monthLabel(String key) {
    final parts = key.split('-');
    if (parts.length != 2) return key;
    final month = int.tryParse(parts[1]) ?? 0;
    if (month < 1 || month > 12) return key;
    return '${_monthNames[month - 1]} ${parts[0]}';
  }

  /// Short chip label: `2026-10` -> `Oct 2026`.
  static String monthShortLabel(String key) {
    final label = monthLabel(key);
    final space = label.indexOf(' ');
    if (space < 0) return label;
    return '${label.substring(0, 3)}${label.substring(space)}';
  }

  /// Current month key for [now].
  static String currentMonthKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
  }

  /// Months to offer in the month filter, newest first: every month that has
  /// an incident, plus the current month so "this month" is always one tap away.
  static List<String> monthKeys(List<Map<String, dynamic>> incidents, {DateTime? now}) {
    final keys = <String>{currentMonthKey(now)};
    for (final inc in incidents) {
      final k = monthKey(inc['timestamp']);
      if (k != null) keys.add(k);
    }
    final list = keys.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  /// Month shown when the screen opens: the newest month that has incidents
  /// (so the owner lands on real data), or the current month when there are none.
  static String defaultMonth(List<Map<String, dynamic>> incidents, {DateTime? now}) {
    String? newest;
    for (final inc in incidents) {
      final k = monthKey(inc['timestamp']);
      if (k != null && (newest == null || k.compareTo(newest) > 0)) newest = k;
    }
    return newest ?? currentMonthKey(now);
  }
}
