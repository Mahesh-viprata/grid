import 'package:hostelgrid/features/dues_collections/domain/entities/due_item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/dues_collections/domain/unpaid_stay_evaluator.dart';
import 'package:hostelgrid/features/vacating/domain/turnover_projection.dart';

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
  });

  tearDown(() async {
    await db.close();
  });

  test('Huge Data Scaling Test: 28 Beds across 3 Floors with Complete Scenario Spectrum', () async {
    // 1. Property Setup
    await db.insert('properties', {
      'id': 'prop_1',
      'name': 'Sri Balaji Luxury PG',
      'phone': '9876543210',
      'upi_id': 'balaji@okaxis',
      'notice_period_days': 15,
      'grace_days': 3,
      'daily_late_fine': 50.0,
      'max_unpaid_days': 15,
    });

    // 2. Insert 10 Rooms across 3 Floors (Ground, 1, 2)
    final rooms = [
      {'id': 'r_g01', 'floor_number': 0, 'room_number': 'G01', 'sharing_type': 2, 'monthly_rent': 8000.0},
      {'id': 'r_g02', 'floor_number': 0, 'room_number': 'G02', 'sharing_type': 2, 'monthly_rent': 8000.0},
      {'id': 'r_101', 'floor_number': 1, 'room_number': '101', 'sharing_type': 3, 'monthly_rent': 9000.0},
      {'id': 'r_102', 'floor_number': 1, 'room_number': '102', 'sharing_type': 3, 'monthly_rent': 9000.0},
      {'id': 'r_103', 'floor_number': 1, 'room_number': '103', 'sharing_type': 2, 'monthly_rent': 9500.0},
      {'id': 'r_104', 'floor_number': 1, 'room_number': '104', 'sharing_type': 4, 'monthly_rent': 7500.0},
      {'id': 'r_201', 'floor_number': 2, 'room_number': '201', 'sharing_type': 3, 'monthly_rent': 9000.0},
      {'id': 'r_202', 'floor_number': 2, 'room_number': '202', 'sharing_type': 3, 'monthly_rent': 9000.0},
      {'id': 'r_203', 'floor_number': 2, 'room_number': '203', 'sharing_type': 4, 'monthly_rent': 7500.0},
      {'id': 'r_204', 'floor_number': 2, 'room_number': '204', 'sharing_type': 2, 'monthly_rent': 10000.0},
    ];
    for (final r in rooms) {
      await db.insert('rooms', r);
    }

    // 3. Generate 28 Beds
    final bedLabels = [
      ('r_g01', 'G01-A'), ('r_g01', 'G01-B'),
      ('r_g02', 'G02-A'), ('r_g02', 'G02-B'),
      ('r_101', '101-A'), ('r_101', '101-B'), ('r_101', '101-C'),
      ('r_102', '102-A'), ('r_102', '102-B'), ('r_102', '102-C'),
      ('r_103', '103-A'), ('r_103', '103-B'),
      ('r_104', '104-A'), ('r_104', '104-B'), ('r_104', '104-C'), ('r_104', '104-D'),
      ('r_201', '201-A'), ('r_201', '201-B'), ('r_201', '201-C'),
      ('r_202', '202-A'), ('r_202', '202-B'), ('r_202', '202-C'),
      ('r_203', '203-A'), ('r_203', '203-B'), ('r_203', '203-C'), ('r_203', '203-D'),
      ('r_204', '204-A'), ('r_204', '204-B'),
    ];

    int bedIdx = 0;
    for (final (roomId, label) in bedLabels) {
      bedIdx++;
      String status = 'occupied';
      if (bedIdx <= 16) {
        status = 'occupied';
      } else if (bedIdx <= 20) {
        status = 'vacating';
      } else if (bedIdx <= 24) {
        status = 'hold';
      } else {
        status = 'available';
      }

      await db.insert('beds', {
        'id': 'bed_$bedIdx',
        'room_id': roomId,
        'bed_label': label,
        'status': status,
        'resident_id': (status == 'occupied' || status == 'vacating') ? 'res_$bedIdx' : null,
        'hold_name': status == 'hold' ? 'Prospective Resident $bedIdx' : null,
        'hold_phone': status == 'hold' ? '987650000$bedIdx' : null,
        'hold_date': status == 'hold' ? '2026-10-15' : null,
        'hold_token': status == 'hold' ? 2000.0 : null,
      });
    }

    // 4. Insert 20 Residents
    for (int i = 1; i <= 20; i++) {
      final isVacating = i > 16;
      final depDate = isVacating ? '2026-10-${10 + (i - 16) * 3}' : null;
      await db.insert('residents', {
        'id': 'res_$i',
        'name': 'Resident $i',
        'phone': '98765432$i',
        'room_id': bedLabels[i - 1].$1,
        'bed_id': 'bed_$i',
        'monthly_rent': 8500.0,
        'security_deposit': 5000.0,
        'balance_due': (i % 4 == 0) ? 8500.0 : (i % 4 == 3) ? 12000.0 : 0.0,
        'admission_date': '2026-06-01',
        'notice_date': isVacating ? '2026-10-01' : null,
        'departure_date': depDate,
        'notice_override': (i == 17) ? 1 : 0,
      });
    }

    // 5. Insert Dues
    final refDate = DateTime(2026, 10, 6);
    for (int i = 1; i <= 20; i++) {
      if (i % 4 == 0) {
        await db.insert('dues', {
          'id': 'due_$i',
          'resident_id': 'res_$i',
          'resident_name': 'Resident $i',
          'room_number': '101',
          'bed_label': 'A',
          'amount': 8500.0,
          'due_date': '2026-09-26',
          'status': 'pending',
        });
      } else if (i % 4 == 3) {
        await db.insert('dues', {
          'id': 'due_${i}_a',
          'resident_id': 'res_$i',
          'resident_name': 'Resident $i',
          'room_number': '101',
          'bed_label': 'A',
          'amount': 7000.0,
          'due_date': '2026-09-15',
          'status': 'pending',
        });
        await db.insert('dues', {
          'id': 'due_${i}_b',
          'resident_id': 'res_$i',
          'resident_name': 'Resident $i',
          'room_number': '101',
          'bed_label': 'A',
          'amount': 5000.0,
          'due_date': '2026-08-15',
          'status': 'pending',
        });
      } else {
        await db.insert('dues', {
          'id': 'due_$i',
          'resident_id': 'res_$i',
          'resident_name': 'Resident $i',
          'room_number': '101',
          'bed_label': 'A',
          'amount': 8500.0,
          'due_date': '2026-10-01',
          'status': 'paid',
          'paid_date': '2026-10-02',
          'payment_mode': 'UPI',
        });
      }
    }

    // 6. Incidents & User Logs
    await db.insert('incidents', {
      'id': 'inc_1',
      'resident_id': 'res_1',
      'resident_name': 'Resident 1',
      'room_number': '101',
      'category': 'Noise Violation',
      'severity': 'Medium',
      'fine_amount': 300.0,
      'action_taken': 'Deducted from Deposit at Checkout',
      'timestamp': '2026-10-04T12:00:00Z',
    });
    await db.insert('incidents', {
      'id': 'inc_2',
      'resident_id': 'res_17',
      'resident_name': 'Resident 17',
      'room_number': '201',
      'category': 'Linen Damage',
      'severity': 'High',
      'fine_amount': 500.0,
      'action_taken': 'Pending Collection',
      'timestamp': '2026-10-05T14:30:00Z',
    });

    await db.insert('user_logs', {
      'id': 'ulog_1',
      'category': 'Maintenance',
      'title': 'Room 101 Geyser Not Heating',
      'room_number': '101',
      'resident_name': 'Resident 1',
      'priority': 'High',
      'floor_number': 1,
      'room_id': 'r_101',
      'status': 'open',
      'remainder': 'Call Electrician',
      'remainder_text': 'Call Electrician',
      'remainder_at': '2026-10-07T10:00:00Z',
      'created_at': '2026-10-06T10:00:00Z',
    });

    // 7. Assertions
    final beds = await dbService.getBeds();
    expect(beds.length, 28);

    final residents = await dbService.getResidents();
    expect(residents.length, 20);

    final roomsDb = await dbService.getRooms();
    expect(roomsDb.length, 10);

    // 8. Turnover Projection
    final projection = TurnoverProjection.evaluate(
      beds: beds,
      residents: residents,
      rooms: roomsDb,
      horizon: TurnoverHorizon.next15Days,
      referenceDate: refDate,
    );
    expect(projection.exitsCount, 3);
    expect(projection.moveInsCount, 4);
    expect(projection.netBedChange, -1);

    // 9. Unpaid Stay Breaches
    final duesDb = await dbService.getDues();
    final breaches = <String>[];
    for (final res in residents) {
      final resId = res['id'] as String;
      final resDues = duesDb.where((d) => d['resident_id'] == resId).toList();
      final resDueItems = resDues.map((d) => DueItem(
        id: d['id'] as String,
        residentId: resId,
        residentName: res['name'] as String,
        roomNumber: '101',
        bedLabel: '101-A',
        amount: (d['amount'] as num).toDouble(),
        dueDate: d['due_date'] as String,
        status: d['status'] as String,
      )).toList();

      final verdict = UnpaidStayEvaluator.evaluate(
        residentDues: resDueItems,
        securityDeposit: (res['security_deposit'] as num).toDouble(),
        maxUnpaidDays: 15,
        referenceDate: refDate,
      );
      if (verdict.isBreach) {
        breaches.add(resId);
      }
    }
    expect(breaches.length, 10);

    final overrideResident = residents.firstWhere((r) => r['id'] == 'res_17');
    expect(overrideResident['notice_override'], 1);
  });
}
