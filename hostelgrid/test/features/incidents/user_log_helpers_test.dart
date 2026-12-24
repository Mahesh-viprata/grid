import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/features/incidents/domain/user_log_helpers.dart';

void main() {
  final rooms = <Map<String, dynamic>>[
    {'id': 'room_101', 'room_number': '101', 'floor_number': 1},
    {'id': 'room_102', 'room_number': '102', 'floor_number': 1},
    {'id': 'room_110', 'room_number': '110', 'floor_number': 1},
    {'id': 'room_204', 'room_number': '204', 'floor_number': 2},
    {'id': 'room_g1', 'room_number': 'G1', 'floor_number': 0},
  ];

  group('floors and rooms', () {
    test('floorLabel treats 0 as Ground Floor', () {
      expect(UserLogHelpers.floorLabel(0), 'Ground Floor');
      expect(UserLogHelpers.floorLabel(2), 'Floor 2');
    });

    test('floorsOf is sorted and distinct', () {
      expect(UserLogHelpers.floorsOf(rooms), [0, 1, 2]);
    });

    test('roomsOnFloor returns only that floor, numerically ordered', () {
      final ids = UserLogHelpers.roomsOnFloor(rooms, 1).map((r) => r['id']).toList();
      expect(ids, ['room_101', 'room_102', 'room_110']);
      expect(UserLogHelpers.roomsOnFloor(rooms, 2).single['room_number'], '204');
      expect(UserLogHelpers.roomsOnFloor(rooms, 9), isEmpty);
    });
  });

  group('residentsByRoom', () {
    test('uses room_id and falls back to the bed room', () {
      final residents = <Map<String, dynamic>>[
        {'id': 'r2', 'name': 'Vikram', 'room_id': 'room_101'},
        {'id': 'r1', 'name': 'Asha', 'room_id': 'room_101'},
        {'id': 'r3', 'name': 'Meera', 'room_id': null, 'bed_id': 'bed_204_a'},
        {'id': 'r4', 'name': 'Lost', 'room_id': null, 'bed_id': 'unknown'},
      ];
      final beds = <Map<String, dynamic>>[
        {'id': 'bed_204_a', 'room_id': 'room_204'},
      ];
      final map = UserLogHelpers.residentsByRoom(residents, beds);
      expect(map['room_101']!.map((r) => r['name']).toList(), ['Asha', 'Vikram']);
      expect(map['room_204']!.single['name'], 'Meera');
      expect(map.values.expand((e) => e).any((r) => r['name'] == 'Lost'), isFalse);
    });
  });

  group('matchesScope', () {
    final floor1Log = {'room_id': 'room_101', 'room_number': '101', 'resident_ids': 'r1,r2', 'resident_name': 'Asha, Vikram'};
    final floor2Log = {'room_id': 'room_204', 'room_number': '204', 'resident_ids': 'r9', 'resident_name': 'Zoya'};

    test('no filter matches everything', () {
      expect(UserLogHelpers.matchesScope(floor1Log, rooms), isTrue);
    });

    test('floor filter works for every floor', () {
      expect(UserLogHelpers.matchesScope(floor1Log, rooms, floor: 1), isTrue);
      expect(UserLogHelpers.matchesScope(floor1Log, rooms, floor: 2), isFalse);
      expect(UserLogHelpers.matchesScope(floor2Log, rooms, floor: 2), isTrue);
    });

    test('room filter works on floor 2 as well as floor 1', () {
      expect(UserLogHelpers.matchesScope(floor2Log, rooms, floor: 2, roomId: 'room_204'), isTrue);
      expect(UserLogHelpers.matchesScope(floor2Log, rooms, floor: 2, roomId: 'room_101'), isFalse);
      expect(UserLogHelpers.matchesScope(floor1Log, rooms, floor: 1, roomId: 'room_101'), isTrue);
    });

    test('resident filter supports multiple residents on one log', () {
      for (final id in ['r1', 'r2']) {
        expect(UserLogHelpers.matchesScope(floor1Log, rooms, roomId: 'room_101', residentId: id), isTrue);
      }
      expect(UserLogHelpers.matchesScope(floor1Log, rooms, roomId: 'room_101', residentId: 'r9'), isFalse);
    });

    test('legacy log with free-text rooms matches each room it names', () {
      final legacy = {'room_number': '101 & 102', 'resident_name': 'Sai Harshith / Kiran'};
      expect(UserLogHelpers.matchesScope(legacy, rooms, roomId: 'room_101'), isTrue);
      expect(UserLogHelpers.matchesScope(legacy, rooms, roomId: 'room_102'), isTrue);
      expect(UserLogHelpers.matchesScope(legacy, rooms, roomId: 'room_110'), isFalse);
      expect(UserLogHelpers.matchesScope(legacy, rooms, floor: 1), isTrue);
      expect(UserLogHelpers.matchesScope(legacy, rooms, floor: 2), isFalse);
    });

    test('legacy log without a known room matches no floor/room filter', () {
      final legacy = {'room_number': '103', 'resident_name': 'Mahesh B'};
      expect(UserLogHelpers.matchesScope(legacy, rooms, floor: 1), isFalse);
      expect(UserLogHelpers.matchesScope(legacy, rooms), isTrue);
    });

    test('legacy log without resident ids falls back to the resident name', () {
      final legacy = {'room_number': '101', 'resident_name': 'Sai Harshith / Kiran'};
      expect(UserLogHelpers.matchesScope(legacy, rooms, roomId: 'room_101', residentId: 'x', residentName: 'Kiran'), isTrue);
      expect(UserLogHelpers.matchesScope(legacy, rooms, roomId: 'room_101', residentId: 'x', residentName: 'Rahul'), isFalse);
      expect(UserLogHelpers.matchesScope(legacy, rooms, roomId: 'room_101', residentId: 'x'), isFalse);
    });
  });

  group('reminder model', () {
    test('composeRemainder keeps note and time readable', () {
      final at = DateTime(2026, 10, 5, 16, 30);
      expect(UserLogHelpers.composeRemainder('Technician visit', at), 'Technician visit • 5 Oct 2026, 4:30 PM');
      expect(UserLogHelpers.composeRemainder('Technician visit', null), 'Technician visit');
      expect(UserLogHelpers.composeRemainder('  ', null), 'Follow-up pending');
    });

    test('formatReminderDate and formatReminderClock split the reminder time', () {
      final at = DateTime(2026, 10, 5, 16, 30);
      expect(UserLogHelpers.formatReminderDate(at), '5 Oct 2026');
      expect(UserLogHelpers.formatReminderClock(at), '4:30 PM');
    });

    test('reminderNote prefers remainder_text and falls back to the legacy column', () {
      expect(UserLogHelpers.reminderNote({'remainder_text': 'Plumber', 'remainder': 'old'}), 'Plumber');
      expect(UserLogHelpers.reminderNote({'remainder_text': '', 'remainder': 'old text'}), 'old text');
      expect(UserLogHelpers.reminderNote({}), 'Follow-up pending');
    });

    test('parseReminderAt handles missing and invalid values', () {
      expect(UserLogHelpers.parseReminderAt(null), isNull);
      expect(UserLogHelpers.parseReminderAt(''), isNull);
      expect(UserLogHelpers.parseReminderAt('garbage'), isNull);
      expect(UserLogHelpers.parseReminderAt('2026-10-05T16:30:00.000'), DateTime(2026, 10, 5, 16, 30));
    });

    test('isReminderOverdue ignores resolved logs and logs without a time', () {
      final now = DateTime(2026, 10, 5, 12);
      final past = DateTime(2026, 10, 5, 9).toIso8601String();
      final future = DateTime(2026, 10, 5, 18).toIso8601String();
      expect(UserLogHelpers.isReminderOverdue({'status': 'Open', 'remainder_at': past}, now: now), isTrue);
      expect(UserLogHelpers.isReminderOverdue({'status': 'Open', 'remainder_at': future}, now: now), isFalse);
      expect(UserLogHelpers.isReminderOverdue({'status': 'Resolved', 'remainder_at': past}, now: now), isFalse);
      expect(UserLogHelpers.isReminderOverdue({'status': 'Open'}, now: now), isFalse);
    });

    test('resident ids round-trip', () {
      expect(UserLogHelpers.joinResidentIds(['a', 'b']), 'a,b');
      expect(UserLogHelpers.residentIdsOf({'resident_ids': ' a, b ,,'}), ['a', 'b']);
      expect(UserLogHelpers.residentIdsOf({}), isEmpty);
    });
  });
}
