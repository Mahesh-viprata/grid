import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/features/availability/domain/services/spot_availability_engine.dart';

void main() {
  group('SpotAvailabilityEngine Unit Tests', () {
    final today = DateTime(2026, 10, 10);

    final mockRooms = [
      {'id': 'r101', 'floor_number': 1, 'room_number': '101', 'sharing_type': 2, 'monthly_rent': 7000.0, 'is_ac': 0},
      {'id': 'r102', 'floor_number': 1, 'room_number': '102', 'sharing_type': 1, 'monthly_rent': 9000.0, 'is_ac': 1},
      {'id': 'r201', 'floor_number': 2, 'room_number': '201', 'sharing_type': 3, 'monthly_rent': 6000.0, 'is_ac': 0},
      {'id': 'r202', 'floor_number': 2, 'room_number': '202', 'sharing_type': 2, 'monthly_rent': 7500.0, 'is_ac': 1},
    ];

    final mockResidents = [
      {
        'id': 'res_amit',
        'name': 'Amit Sharma',
        'phone': '9876543210',
        'occupation': 'Software Engineer',
        'company': 'Google',
        'departure_date': '2026-10-14',
      },
      {
        'id': 'res_kiran',
        'name': 'Kiran Patel',
        'phone': '9876543211',
        'occupation': 'Product Manager',
        'company': 'TCS',
        'departure_date': null,
      },
      {
        'id': 'res_deepak',
        'name': 'Deepak Verma',
        'phone': '9876543212',
        'occupation': 'Student',
        'company': 'IIT',
        'departure_date': '2026-10-25',
      },
    ];

    final mockBeds = [
      // Room 101: 2-sharing. Bed A occupied by Amit (vacating Oct 14). Bed B vacant.
      {'id': 'b101_a', 'room_id': 'r101', 'bed_label': 'A', 'status': 'vacating', 'resident_id': 'res_amit'},
      {'id': 'b101_b', 'room_id': 'r101', 'bed_label': 'B', 'status': 'available', 'resident_id': null},

      // Room 102: 1-sharing. Bed A vacant.
      {'id': 'b102_a', 'room_id': 'r102', 'bed_label': 'A', 'status': 'available', 'resident_id': null},

      // Room 201: 3-sharing. Bed A occupied by Kiran (staying). Bed B vacant. Bed C occupied by Deepak (vacating Oct 25).
      {'id': 'b201_a', 'room_id': 'r201', 'bed_label': 'A', 'status': 'occupied', 'resident_id': 'res_kiran'},
      {'id': 'b201_b', 'room_id': 'r201', 'bed_label': 'B', 'status': 'available', 'resident_id': null},
      {'id': 'b201_c', 'room_id': 'r201', 'bed_label': 'C', 'status': 'vacating', 'resident_id': 'res_deepak'},

      // Room 202: 2-sharing. Both beds occupied.
      {'id': 'b202_a', 'room_id': 'r202', 'bed_label': 'A', 'status': 'occupied', 'resident_id': 'res_other1'},
      {'id': 'b202_b', 'room_id': 'r202', 'bed_label': 'B', 'status': 'occupied', 'resident_id': 'res_other2'},
    ];

    test('Computes sharing counts correctly for currently vacant beds', () {
      final res = SpotAvailabilityEngine.evaluate(
        beds: mockBeds,
        rooms: mockRooms,
        residents: mockResidents,
        targetDate: today,
        today: today,
      );

      // Vacant beds:
      // b101_b: 2-share
      // b102_a: 1-share
      // b201_b: 3-share
      expect(res.sharingCounts[1], equals(1));
      expect(res.sharingCounts[2], equals(1));
      expect(res.sharingCounts[3], equals(1));
      expect(res.totalImmediateVacant, equals(3));
    });

    test('Target move-in date Oct 15 includes Amit (Oct 14) but excludes Deepak (Oct 25)', () {
      final targetDate = DateTime(2026, 10, 15);
      final res = SpotAvailabilityEngine.evaluate(
        beds: mockBeds,
        rooms: mockRooms,
        residents: mockResidents,
        targetDate: targetDate,
        today: today,
      );

      // Immediate vacant: 3
      expect(res.totalImmediateVacant, equals(3));
      // Vacating by Oct 15: Amit in Room 101-A (dep: Oct 14) -> eligible!
      // Deepak in Room 201-C (dep: Oct 25) -> exceeds Oct 15 -> not ready by target date!
      expect(res.totalVacatingSoon, equals(1));
      expect(res.totalAvailable, equals(4));

      final vacatingItem = res.items.firstWhere((i) => i.isVacatingSoon);
      expect(vacatingItem.bedId, equals('b101_a'));
      expect(vacatingItem.vacatingResidentName, equals('Amit Sharma'));
      expect(vacatingItem.daysRemaining, equals(4)); // Oct 14 - Oct 10 = 4 days
    });

    test('Filters by sharing type (2-Sharing only)', () {
      final targetDate = DateTime(2026, 10, 15);
      final res = SpotAvailabilityEngine.evaluate(
        beds: mockBeds,
        rooms: mockRooms,
        residents: mockResidents,
        targetDate: targetDate,
        sharingTypeFilter: 2,
        today: today,
      );

      // Only 2-share beds:
      // b101_b (vacant, 2-share)
      // b101_a (vacating by Oct 14, 2-share)
      expect(res.totalImmediateVacant, equals(1));
      expect(res.totalVacatingSoon, equals(1));
      expect(res.totalAvailable, equals(2));
      for (final item in res.items) {
        expect(item.sharingType, equals(2));
      }
    });

    test('Filters by Floor (Floor 2 only)', () {
      final targetDate = DateTime(2026, 10, 30);
      final res = SpotAvailabilityEngine.evaluate(
        beds: mockBeds,
        rooms: mockRooms,
        residents: mockResidents,
        targetDate: targetDate,
        floorFilter: 2,
        today: today,
      );

      // Floor 2 beds:
      // b201_b (vacant, 3-share)
      // b201_c (vacating Oct 25, 3-share)
      expect(res.totalImmediateVacant, equals(1));
      expect(res.totalVacatingSoon, equals(1));
      for (final item in res.items) {
        expect(item.floorNumber, equals(2));
      }
    });

    test('Roommate compatibility: lists other roommates in the room', () {
      final res = SpotAvailabilityEngine.evaluate(
        beds: mockBeds,
        rooms: mockRooms,
        residents: mockResidents,
        targetDate: today,
        today: today,
      );

      // Bed 201-B is vacant in Room 201.
      // Other roommates in Room 201: Kiran (PM @ TCS), Amit is in Room 101.
      final item201B = res.items.firstWhere((i) => i.bedId == 'b201_b');
      expect(item201B.roommates.any((r) => r.name == 'Kiran Patel'), isTrue);
      final kiran = item201B.roommates.firstWhere((r) => r.name == 'Kiran Patel');
      expect(kiran.occupation, equals('Product Manager'));
      expect(kiran.company, equals('TCS'));
      expect(kiran.summary, equals('Kiran Patel (Product Manager @ TCS)'));
    });
  });
}
