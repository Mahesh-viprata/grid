import 'incident_helpers.dart';

/// Active / Resolved split shared by the Incident Diary and User Logs.
///
/// The owner's working list only shows records that still need action
/// (Open + In Progress) across **all** months, so an issue raised last month
/// is never hidden just because the month changed. Resolved records move to a
/// separate **Resolved** archive that is browsed one month at a time (by the
/// month they were closed).
class RecordArchive {
  RecordArchive._();

  /// Sentinel for the "All months" chip.
  static const allMonths = 'all';

  static bool isResolvedStatus(Object? status) =>
      (status as String? ?? '').trim().toLowerCase() == 'resolved';

  /// Month the record was raised (`yyyy-MM`), from [openedField].
  static String? openedMonth(Map<String, dynamic> row, String openedField) =>
      IncidentHelpers.monthKey(row[openedField]);

  /// Month the record was closed: `resolved_at`, falling back to the month it
  /// was raised for rows resolved before `resolved_at` existed.
  static String? closedMonth(Map<String, dynamic> row, String openedField) =>
      IncidentHelpers.monthKey(row['resolved_at']) ?? openedMonth(row, openedField);

  /// Distinct month keys of [rows] (via [keyOf]), newest first. When
  /// [includeCurrent] is set the current month is always offered.
  static List<String> monthKeys(
    Iterable<Map<String, dynamic>> rows,
    String? Function(Map<String, dynamic>) keyOf, {
    bool includeCurrent = false,
    DateTime? now,
  }) {
    final keys = <String>{if (includeCurrent) IncidentHelpers.currentMonthKey(now)};
    for (final r in rows) {
      final k = keyOf(r);
      if (k != null) keys.add(k);
    }
    return keys.toList()..sort((a, b) => b.compareTo(a));
  }

  /// Archive month shown first: the newest month that has resolved records,
  /// or the current month when there are none.
  static String defaultArchiveMonth(
    Iterable<Map<String, dynamic>> resolvedRows,
    String? Function(Map<String, dynamic>) keyOf, {
    DateTime? now,
  }) {
    final keys = monthKeys(resolvedRows, keyOf);
    return keys.isEmpty ? IncidentHelpers.currentMonthKey(now) : keys.first;
  }

  /// Groups [rows] by month (newest month first), keeping the incoming order
  /// inside each month. Rows without a readable date go under `''`, last.
  static List<MapEntry<String, List<Map<String, dynamic>>>> groupByMonth(
    Iterable<Map<String, dynamic>> rows,
    String? Function(Map<String, dynamic>) keyOf,
  ) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final r in rows) {
      groups.putIfAbsent(keyOf(r) ?? '', () => []).add(r);
    }
    final entries = groups.entries.toList()
      ..sort((a, b) {
        if (a.key.isEmpty) return 1;
        if (b.key.isEmpty) return -1;
        return b.key.compareTo(a.key);
      });
    return entries;
  }

  /// Header text for a month group, e.g. `October 2026`.
  static String monthTitle(String key) =>
      key.isEmpty ? 'Undated' : IncidentHelpers.monthLabel(key);
}
