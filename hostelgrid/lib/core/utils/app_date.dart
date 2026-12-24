/// App-wide *display* format for dates: `dd-MM-yyyy` (and `dd-MM-yyyy HH:mm`
/// when a time is present).
///
/// Storage, database values, date pickers and all date maths stay ISO
/// (`yyyy-MM-dd`) - only call this when showing a date to the user.
class AppDate {
  AppDate._();

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// `2026-10-07` -> `07-10-2026`, `2026-10-12 11:00` -> `12-10-2026 11:00`.
  /// Returns [fallback] for null/empty input and the original text when it is
  /// not a recognisable date.
  static String display(String? raw, {String fallback = ''}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final text = raw.trim();
    final parsed = DateTime.tryParse(text);
    if (parsed == null) return text;
    final hasTime = text.length > 10 && (text.contains(' ') || text.contains('T'));
    return hasTime ? fromDateTime(parsed, withTime: true) : fromDateTime(parsed);
  }

  static String fromDateTime(DateTime d, {bool withTime = false}) {
    final date = '${_two(d.day)}-${_two(d.month)}-${d.year.toString().padLeft(4, '0')}';
    return withTime ? '$date ${_two(d.hour)}:${_two(d.minute)}' : date;
  }
}
