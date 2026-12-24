import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/features/vacating/domain/turnover_projection.dart';

void main() {
  group('TurnoverProjection Domain Engine Tests', () {
    final referenceDate = DateTime(2026, 10, 10);

    final mockRooms = [
      {'id': 'room_1', 'room_number': '101', 'floor_number': 1},
      {'id': 'room_2', 'room_number': '102', 'floor_number': 1},
    ];

    test('Identifies upcoming vacating departures within 7, 15, and 30 day horizons', () {
      final mockBeds = [
        {'id': 'bed_1', 'room_id': 'room_1', 'bed_label': '101-A', 'status': 'vacating', 'resident_id': 'res_1'},
        {'id': 'bed_2', 'room_id': 'room_1', 'bed_label': '101-B', 'status': 'vacating', 'resident_id': 'res_2'},
        {'id': 'bed_3', 'room_id': 'room_2', 'bed_label': '102-A', 'status': 'occupied', 'resident_id': 'res_3'},
      ];

      final mockResidents = [
        {
          'id': 'res_1',
          'name': 'Sai Harshith',
          'phone': '9876543210',
          'bed_id': 'bed_1',
          'departure_date': '2026-10-15', // 5 days from Oct 10 (Within 7D)
          'monthly_rent': 10000.0,
          'security_deposit': 5000.0,
          'balance_due': 0.0,
        },
        {
          'id': 'res_2',
          'name': 'Venkatesh R',
          'phone': '9876543211',
          'bed_id': 'bed_2',
          'departure_date': '2026-10-22', // 12 days from Oct 10 (Outside 7D, Within 15D)
          'monthly_rent': 8000.0,
          'security_deposit': 4000.0,
          'balance_due': 1000.0,
        },
        {
          'id': 'res_3',
          'name': 'Rahul Sharma',
          'phone': '9876543212',
          'bed_id': 'bed_3',
          'departure_date': '2026-11-05', // 26 days from Oct 10 (Occupied, not vacating)
          'monthly_rent': 9000.0,
          'security_deposit': 5000.0,
          'balance_due': 0.0,
        },
      ];

      // 7-day projection: Only res_1 (Oct 15)
      final proj7 = TurnoverProjection.evaluate(
        beds: mockBeds,
        residents: mockResidents,
        rooms: mockRooms,
        horizon: TurnoverHorizon.next7Days,
        referenceDate: referenceDate,
      );
      expect(proj7.exitsCount, 1);
      expect(proj7.upcomingExits.first.residentName, 'Sai Harshith');
      expect(proj7.upcomingExits.first.daysRemaining, 5);
      expect(proj7.monthlyRentAtRisk, 10000.0);

      // 15-day projection: res_1 (Oct 15) and res_2 (Oct 22)
      final proj15 = TurnoverProjection.evaluate(
        beds: mockBeds,
        residents: mockResidents,
        rooms: mockRooms,
        horizon: TurnoverHorizon.next15Days,
        referenceDate: referenceDate,
      );
      expect(proj15.exitsCount, 2);
      expect(proj15.upcomingExits[0].residentName, 'Sai Harshith');
      expect(proj15.upcomingExits[1].residentName, 'Venkatesh R');
      expect(proj15.monthlyRentAtRisk, 18000.0);
    });

    test('Identifies upcoming move-ins from Advance Hold bookings', () {
      final mockBeds = [
        {
          'id': 'bed_hold_1',
          'room_id': 'room_1',
          'bed_label': '101-C',
          'status': 'advance hold',
          'hold_name': 'Karthik Rao',
          'hold_phone': '9123456780',
          'hold_date': '2026-10-14', // 4 days away
          'hold_token': 2000.0,
        },
        {
          'id': 'bed_hold_2',
          'room_id': 'room_2',
          'bed_label': '102-B',
          'status': 'advance hold',
          'hold_name': 'Ananya Sen',
          'hold_phone': '9123456781',
          'hold_date': '2026-10-28', // 18 days away
          'hold_token': 3000.0,
        },
      ];

      final proj15 = TurnoverProjection.evaluate(
        beds: mockBeds,
        residents: const [],
        rooms: mockRooms,
        horizon: TurnoverHorizon.next15Days,
        referenceDate: referenceDate,
      );

      expect(proj15.moveInsCount, 1);
      expect(proj15.upcomingMoveIns.first.holdName, 'Karthik Rao');
      expect(proj15.upcomingMoveIns.first.daysUntilMoveIn, 4);
      expect(proj15.advanceSecured, 2000.0);

      final proj30 = TurnoverProjection.evaluate(
        beds: mockBeds,
        residents: const [],
        rooms: mockRooms,
        horizon: TurnoverHorizon.next30Days,
        referenceDate: referenceDate,
      );

      expect(proj30.moveInsCount, 2);
      expect(proj30.advanceSecured, 5000.0);
    });

    test('Computes net inventory change accurately', () {
      final mockBeds = [
        {'id': 'bed_1', 'room_id': 'room_1', 'bed_label': '101-A', 'status': 'vacating', 'resident_id': 'res_1'},
        {'id': 'bed_2', 'room_id': 'room_1', 'bed_label': '101-B', 'status': 'vacating', 'resident_id': 'res_2'},
        {
          'id': 'bed_hold_1',
          'room_id': 'room_2',
          'bed_label': '102-A',
          'status': 'advance hold',
          'hold_name': 'New Resident',
          'hold_date': '2026-10-18',
          'hold_token': 1500.0,
        },
      ];

      final mockResidents = [
        {
          'id': 'res_1',
          'name': 'Sai',
          'bed_id': 'bed_1',
          'departure_date': '2026-10-12',
          'monthly_rent': 6000.0,
        },
        {
          'id': 'res_2',
          'name': 'Harsha',
          'bed_id': 'bed_2',
          'departure_date': '2026-10-19',
          'monthly_rent': 6000.0,
        },
      ];

      final proj = TurnoverProjection.evaluate(
        beds: mockBeds,
        residents: mockResidents,
        rooms: mockRooms,
        horizon: TurnoverHorizon.next15Days,
        referenceDate: referenceDate,
      );

      // 2 exits, 1 move-in => net +1 vacant bed
      expect(proj.exitsCount, 2);
      expect(proj.moveInsCount, 1);
      expect(proj.netBedChange, 1);
    });
  });
}
