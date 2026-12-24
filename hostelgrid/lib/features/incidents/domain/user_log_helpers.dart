import 'package:intl/intl.dart';

/// Pure helpers for the User Logs screen: floor/room/resident scoping and the
/// split reminder (note + time) model. Kept free of Flutter so it is unit-testable.
class UserLogHelpers {
  UserLogHelpers._();

  /// Floor 0 is "Ground Floor" everywhere else in the app.
  static String floorLabel(int floor) => floor == 0 ? 'Ground Floor' : 'Floor $floor';

  /// Human readable reminder time, e.g. `5 Oct 2026, 4:30 PM`.
  static String formatReminderTime(DateTime dt) => DateFormat('d MMM yyyy, h:mm a').format(dt);

  /// Date part only, e.g. `5 Oct 2026`.
  static String formatReminderDate(DateTime dt) => DateFormat('d MMM yyyy').format(dt);

  /// Time part only, e.g. `4:30 PM`.
  static String formatReminderClock(DateTime dt) => DateFormat('h:mm a').format(dt);

  /// Parses the stored `remainder_at` value (local ISO-8601). Null when unset.
  static DateTime? parseReminderAt(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim());
  }

  /// Value for the legacy NOT NULL `remainder` column: note and time in one
  /// readable string, so older screens/exports keep working.
  static String composeRemainder(String note, DateTime? at) {
    final n = note.trim();
    if (at == null) return n.isEmpty ? 'Follow-up pending' : n;
    final t = formatReminderTime(at);
    return n.isEmpty ? t : '$n • $t';
  }

  /// The reminder note to display. New logs keep it in `remainder_text`;
  /// older logs only have the combined `remainder` string.
  static String reminderNote(Map<String, dynamic> log) {
    final text = (log['remainder_text'] as String?)?.trim();
    if (text != null && text.isNotEmpty) return text;
    final legacy = (log['remainder'] as String?)?.trim();
    return (legacy == null || legacy.isEmpty) ? 'Follow-up pending' : legacy;
  }

  /// A reminder is overdue when it has a time in the past and the issue is not resolved.
  static bool isReminderOverdue(Map<String, dynamic> log, {DateTime? now}) {
    if ((log['status'] as String? ?? '') == 'Resolved') return false;
    final at = parseReminderAt(log['remainder_at']);
    if (at == null) return false;
    return at.isBefore(now ?? DateTime.now());
  }

  static List<String> residentIdsOf(Map<String, dynamic> log) {
    final raw = log['resident_ids'] as String? ?? '';
    return raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }

  static String joinResidentIds(Iterable<String> ids) => ids.join(',');

  /// Sorted distinct floor numbers that have rooms.
  static List<int> floorsOf(List<Map<String, dynamic>> rooms) {
    final floors = rooms.map((r) => (r['floor_number'] as num?)?.toInt()).whereType<int>().toSet().toList();
    floors.sort();
    return floors;
  }

  /// Rooms on [floor], ordered by room number (numeric when possible).
  static List<Map<String, dynamic>> roomsOnFloor(List<Map<String, dynamic>> rooms, int floor) {
    final list = rooms.where((r) => (r['floor_number'] as num?)?.toInt() == floor).toList();
    list.sort((a, b) {
      final an = a['room_number'] as String? ?? '';
      final bn = b['room_number'] as String? ?? '';
      final ai = int.tryParse(an);
      final bi = int.tryParse(bn);
      if (ai != null && bi != null) return ai.compareTo(bi);
      return an.compareTo(bn);
    });
    return list;
  }

  /// Current residents grouped by room id. A resident's room comes from
  /// `room_id`, falling back to the room of their bed.
  static Map<String, List<Map<String, dynamic>>> residentsByRoom(
    List<Map<String, dynamic>> residents,
    List<Map<String, dynamic>> beds,
  ) {
    final bedRoom = <String, String>{
      for (final b in beds)
        if ((b['id'] as String?) != null && (b['room_id'] as String?) != null) b['id'] as String: b['room_id'] as String,
    };
    final result = <String, List<Map<String, dynamic>>>{};
    for (final r in residents) {
      var roomId = (r['room_id'] as String?)?.trim() ?? '';
      if (roomId.isEmpty) roomId = bedRoom[r['bed_id']] ?? '';
      if (roomId.isEmpty) continue;
      result.putIfAbsent(roomId, () => []).add(r);
    }
    for (final list in result.values) {
      list.sort((a, b) => (a['name'] as String? ?? '').compareTo(b['name'] as String? ?? ''));
    }
    return result;
  }

  /// Room ids a log refers to. New logs store `room_id`; older logs only have
  /// free text such as `101 & 102`, so room numbers are matched from that text.
  static Set<String> logRoomIds(Map<String, dynamic> log, List<Map<String, dynamic>> rooms) {
    final direct = (log['room_id'] as String?)?.trim() ?? '';
    if (direct.isNotEmpty) return {direct};
    final text = (log['room_number'] as String? ?? '').toLowerCase();
    final tokens = RegExp(r'[a-z0-9\-]+').allMatches(text).map((m) => m.group(0)!).toSet();
    return {
      for (final r in rooms)
        if (tokens.contains((r['room_number'] as String? ?? '').toLowerCase())) r['id'] as String,
    };
  }

  /// Whether [log] belongs to the chosen floor / room / resident filter.
  /// A selected room takes precedence over its floor. Older logs have no
  /// resident ids, so for them the resident is matched by [residentName].
  static bool matchesScope(
    Map<String, dynamic> log,
    List<Map<String, dynamic>> rooms, {
    int? floor,
    String? roomId,
    String? residentId,
    String? residentName,
  }) {
    if (floor == null && roomId == null && residentId == null) return true;
    final ids = logRoomIds(log, rooms);
    if (roomId != null) {
      if (!ids.contains(roomId)) return false;
    } else if (floor != null) {
      final onFloor = rooms.any((r) => ids.contains(r['id']) && (r['floor_number'] as num?)?.toInt() == floor);
      if (!onFloor) return false;
    }
    if (residentId != null) {
      final logResidentIds = residentIdsOf(log);
      if (logResidentIds.isNotEmpty) {
        if (!logResidentIds.contains(residentId)) return false;
      } else {
        final name = (residentName ?? '').trim().toLowerCase();
        final logNames = (log['resident_name'] as String? ?? '').toLowerCase();
        if (name.isEmpty || !logNames.contains(name)) return false;
      }
    }
    return true;
  }
}
