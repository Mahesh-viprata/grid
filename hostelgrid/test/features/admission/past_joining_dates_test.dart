import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';

void main() {
  late Database db;
  late DatabaseService dbService;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await DatabaseService.createTables(db);
        },
      ),
    );
    dbService = DatabaseService(database: db);

    // Create a property, room, and bed
    await db.insert('properties', {
      'id': 'prop_1',
      'name': 'Sri Balaji PG',
      'notice_period_days': 15,
      'grace_days': 3,
      'daily_late_fine': 50.0,
    });
    await db.insert('rooms', {
      'id': 'room_101',
      'floor_number': 1,
      'room_number': '101',
      'sharing_type': 2,
      'monthly_rent': 8000.0,
    });
    await db.insert('beds', {
      'id': 'bed_101_a',
      'room_id': 'room_101',
      'bed_label': '101-A',
      'status': 'available',
    });
    await db.insert('beds', {
      'id': 'bed_101_b',
      'room_id': 'room_101',
      'bed_label': '101-B',
      'status': 'available',
    });
  });

  tearDown(() async {
    await db.close();
  });

  group('Phase 1: Past Joining Dates & Cycle Engine', () {
    test('Scenario 1: Joined 2026-02-01 with 4 pending months (paid Feb-Jun, unpaid Jul-Oct)', () async {
      await dbService.admitResident(
        resident: {
          'id': 'res_feb',
          'name': 'Ramesh Kumar',
          'phone': '9876543210',
          'admission_date': '2026-02-01',
          'monthly_rent': 8000.0,
          'security_deposit': 5000.0,
          'past_months_paid': false,
          'pending_months_count': 4,
          'room_number': '101',
          'bed_label': '101-A',
        },
        bedId: 'bed_101_a',
        today: DateTime(2026, 10, 6),
      );

      final dues = await dbService.getDues();
      expect(dues.isNotEmpty, isTrue);

      final paidDues = dues.where((d) => d['status'] == 'paid').toList();
      final pendingDues = dues.where((d) => d['status'] == 'pending').toList();

      expect(pendingDues.length, 4, reason: 'July, August, September, October should be pending');
      expect(paidDues.length, 5, reason: 'Feb, March, April, May, June should be settled receipts');

      // Check balance_due
      final residents = await dbService.getResidents();
      final ramesh = residents.firstWhere((r) => r['id'] == 'res_feb');
      expect((ramesh['balance_due'] as num).toDouble(), 4 * 8000.0);
    });

    test('Scenario 2: Joined 2026-08-25 all months paid - current cycle active until Oct 24', () async {
      await dbService.admitResident(
        resident: {
          'id': 'res_aug',
          'name': 'Suresh Reddy',
          'phone': '9876543211',
          'admission_date': '2026-08-25',
          'monthly_rent': 8000.0,
          'security_deposit': 5000.0,
          'past_months_paid': true,
          'room_number': '101',
          'bed_label': '101-B',
        },
        bedId: 'bed_101_b',
        today: DateTime(2026, 10, 6),
      );

      final dues = await dbService.getDues();
      final sureshDues = dues.where((d) => d['resident_id'] == 'res_aug').toList();

      // Cycles: Aug 25 to Sep 24, Sep 25 to Oct 24
      expect(sureshDues.length, 2);
      expect(sureshDues.every((d) => d['status'] == 'paid'), isTrue);

      final residents = await dbService.getResidents();
      final suresh = residents.firstWhere((r) => r['id'] == 'res_aug');
      expect((suresh['balance_due'] as num).toDouble(), 0.0);

      // Verify that next cycle generator does NOT create a due on 2026-10-06 because cycle ends on Oct 24
      final newDuesCount = await dbService.generateNextCycleDues(today: DateTime(2026, 10, 6));
      expect(newDuesCount, 0);
    });

    test('Scenario 3: Joined 2025-10-01 (1 year ago) all months paid', () async {
      await dbService.admitResident(
        resident: {
          'id': 'res_2025',
          'name': 'Praveen V',
          'phone': '9876543212',
          'admission_date': '2025-10-01',
          'monthly_rent': 8000.0,
          'security_deposit': 5000.0,
          'past_months_paid': true,
          'room_number': '101',
          'bed_label': '101-A',
        },
        bedId: 'bed_101_a',
        today: DateTime(2026, 10, 6),
      );

      final dues = await dbService.getDues();
      final praveenDues = dues.where((d) => d['resident_id'] == 'res_2025').toList();

      // 13 cycles from Oct 2025 to Oct 2026
      expect(praveenDues.length, 13);
      expect(praveenDues.every((d) => d['status'] == 'paid'), isTrue);

      final residents = await dbService.getResidents();
      final praveen = residents.firstWhere((r) => r['id'] == 'res_2025');
      expect((praveen['balance_due'] as num).toDouble(), 0.0);
    });
  });
}
