import '../services/database_service.dart';

/// Late-fine rules taken from the hostel's *Due Automation & Late Fines*
/// settings (`properties.grace_days` / `properties.daily_late_fine`).
///
/// Fine = (days overdue - grace days) x daily fine, and nothing at all when
/// the daily fine is 0 ("No Late Fine").
class LateFinePolicy {
  final int graceDays;
  final double dailyFine;

  const LateFinePolicy({this.graceDays = 3, this.dailyFine = 50.0});

  /// No fine at all.
  static const LateFinePolicy none = LateFinePolicy(graceDays: 0, dailyFine: 0);

  /// Reads the saved settings. Falls back to the app defaults only when no
  /// property row exists yet (never overrides an explicit 0).
  static Future<LateFinePolicy> load(DatabaseService db) async {
    try {
      final p = await db.getDueAutomationSettings();
      if (p == null) return const LateFinePolicy();
      return LateFinePolicy(
        graceDays: (p['grace_days'] as num?)?.toInt() ?? 3,
        dailyFine: (p['daily_late_fine'] as num?)?.toDouble() ?? 50.0,
      );
    } catch (_) {
      return const LateFinePolicy();
    }
  }

  /// Fine owed for a due whose due date is [dueDateStr] (`yyyy-MM-dd`).
  double fineFor(String dueDateStr, {DateTime? today}) {
    if (dailyFine <= 0) return 0.0;
    final due = DateTime.tryParse(dueDateStr);
    if (due == null) return 0.0;
    final now = today ?? DateTime.now();
    final t = DateTime(now.year, now.month, now.day);
    final target = DateTime(due.year, due.month, due.day);
    final overdueDays = t.difference(target).inDays;
    final pastGrace = overdueDays - graceDays;
    return pastGrace > 0 ? pastGrace * dailyFine : 0.0;
  }
}
