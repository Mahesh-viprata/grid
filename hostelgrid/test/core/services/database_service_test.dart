import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/settings_hub/data/models/property_model.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late DatabaseService dbService;

  setUp(() async {
    db = await databaseFactory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, version) async {
          await DatabaseService.createTables(db);
          await DatabaseService.seedInitialData(db);
        },
      ),
    );
    dbService = DatabaseService(
      database: db,
      clock: () => DateTime(2026, 10, 5),
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('DatabaseService Tests', () {
    test('seeds initial data correctly on DB create', () async {
      final properties = await dbService.getProperties();
      expect(properties.length, 1);
      expect(properties.first['name'], 'Sunrise Luxury PG');
      expect(properties.first['phone'], '9876543210');
      expect(properties.first['upi_id'], '');

      final rooms = await dbService.getRooms();
      expect(rooms.length, 4);
      final roomNumbers = rooms.map((r) => r['room_number']).toList();
      expect(roomNumbers, containsAll(['101', '102', '201', '202']));

      final beds = await dbService.getBeds();
      expect(beds.length, 8);

      final residents = await dbService.getResidents();
      expect(residents.length, 3);
      final resNames = residents.map((r) => r['name']).toList();
      expect(resNames, containsAll(['Rahul Sharma', 'Vikram Patel', 'Sneha Reddy']));

      final dues = await dbService.getDues();
      expect(dues.length, 2);
      final statuses = dues.map((d) => d['status']).toList();
      expect(statuses, containsAll(['pending', 'overdue']));
    });

    test('saveProperty updates or inserts property', () async {
      const updatedProp = PropertyModel(
        id: 'prop_1',
        name: 'Grand Sunrise PG',
        phone: '9998887777',
        upiId: 'grandsunrise@upi',
        reminderWindowDays: 5,
        graceDays: 4,
        dailyLateFine: 60.0,
        address: 'Plot 42, Silicon Valley Road',
        location: 'Madhapur',
        city: 'Hyderabad',
        state: 'Telangana',
        pincode: '500081',
        latitude: 17.4483,
        longitude: 78.3915,
      );

      await dbService.saveProperty(updatedProp);

      final properties = await dbService.getProperties();
      expect(properties.length, 1);
      expect(properties.first['name'], 'Grand Sunrise PG');
      expect(properties.first['phone'], '9998887777');
      expect(properties.first['reminder_window_days'], 5);
      expect(properties.first['grace_days'], 4);
      expect(properties.first['daily_late_fine'], 60.0);
      expect(properties.first['address'], 'Plot 42, Silicon Valley Road');
      expect(properties.first['location'], 'Madhapur');
      expect(properties.first['city'], 'Hyderabad');
      expect(properties.first['state'], 'Telangana');
      expect(properties.first['pincode'], '500081');
      expect(properties.first['latitude'], 17.4483);
      expect(properties.first['longitude'], 78.3915);
    });

    test('updateBedStatus updates status of a bed', () async {
      final count = await dbService.updateBedStatus('bed_102_a', 'occupied');
      expect(count, 1);

      final beds = await dbService.getBeds();
      final updatedBed = beds.firstWhere((b) => b['id'] == 'bed_102_a');
      expect(updatedBed['status'], 'occupied');
    });

    test('markDuePaid updates due status to paid and sets paid_date', () async {
      final count = await dbService.markDuePaid('due_1');
      expect(count, 1);

      final dues = await dbService.getDues();
      final paidDue = dues.firstWhere((d) => d['id'] == 'due_1');
      expect(paidDue['status'], 'paid');
      expect(paidDue['paid_date'], isNotNull);
    });

    test('admitResident with is_fee_paid true creates paid due and 0 balance_due', () async {
      final resId = 'res_test_paid_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Karthik Rao',
          'phone': '9876543210',
          'bed_id': 'bed_102_a',
          'room_id': 'room_102',
          'bed_label': '102-A',
          'room_number': '102',
          'admission_date': '2026-10-03',
          'monthly_rent': 7500.0,
          'security_deposit': 5000.0,
          'balance_due': 0.0,
          'is_fee_paid': true,
        },
        bedId: 'bed_102_a',
      );

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['name'], 'Karthik Rao');
      expect(resident['balance_due'], 0.0);

      final dues = await dbService.getDues();
      final due = dues.firstWhere((d) => d['resident_id'] == resId);
      expect(due['amount'], 7500.0);
      expect(due['status'], 'paid');
      expect(due['paid_date'], isNotNull);
    });

    test('admitResident with is_fee_paid false creates pending due and rent balance_due', () async {
      final resId = 'res_test_unpaid_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Deepak Verma',
          'phone': '9876543211',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-03',
          'monthly_rent': 7000.0,
          'security_deposit': 5000.0,
          'balance_due': 7000.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_b',
      );

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['name'], 'Deepak Verma');
      expect(resident['balance_due'], 7000.0);

      final dues = await dbService.getDues();
      final due = dues.firstWhere((d) => d['resident_id'] == resId);
      expect(due['amount'], 7000.0);
      expect(due['status'], 'pending');
      expect(due['paid_date'], isNull);
    });

    test('admitResident with past joining date and pending months generates multiple dues', () async {
      final resId = 'res_test_past_${DateTime.now().millisecondsSinceEpoch}';
      // Joined 4 months ago, 3 months pending, 1 month paid
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Suresh Raina',
          'phone': '9876543212',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2025-11-10',
          'monthly_rent': 6000.0,
          'security_deposit': 5000.0,
          'balance_due': 18000.0,
          'is_fee_paid': false,
          'past_months_paid': false,
          'pending_months_count': 3,
        },
        bedId: 'bed_102_b',
      );

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 18000.0);

      final dues = await dbService.getDues();
      final residentDues = dues.where((d) => d['resident_id'] == resId).toList();
      expect(residentDues.isNotEmpty, true);
      final pendingDues = residentDues.where((d) => d['status'] == 'pending').toList();
      expect(pendingDues.length, 3);
      final paidDues = residentDues.where((d) => d['status'] == 'paid').toList();
      expect(paidDues.isNotEmpty, true);
    });

    test('admitResident with day-wise stay creates day_wise due with discount', () async {
      final resId = 'res_test_daywise_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Ramesh Kumar',
          'phone': '9876543213',
          'bed_id': 'bed_102_a',
          'room_id': 'room_102',
          'bed_label': '102-A',
          'room_number': '102',
          'admission_date': '2026-04-01',
          'monthly_rent': 6000.0,
          'security_deposit': 1000.0,
          'stay_type': 'day_wise',
          'start_date': '2026-04-01',
          'end_date': '2026-04-10',
          'stay_days': 10,
          'daily_rate': 250.0,
          'discount': 300.0,
          'day_wise_amount': 2200.0,
          'balance_due': 2200.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_a',
      );

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 2200.0);

      final dues = await dbService.getDues();
      final due = dues.firstWhere((d) => d['resident_id'] == resId);
      expect(due['bill_type'], 'day_wise');
      expect(due['amount'], 2200.0);
      expect(due['stay_days'], 10);
      expect(due['daily_rate'], 250.0);
      expect(due['discount'], 300.0);
      expect(due['status'], 'pending');
    });

    test('createCustomDue inserts custom bill and updates resident balance_due', () async {
      final customDueId = 'due_custom_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.createCustomDue({
        'id': customDueId,
        'resident_id': 'res_1',
        'resident_name': 'Rahul Sharma',
        'room_number': '101',
        'bed_label': '101-A',
        'amount': 3500.0,
        'due_date': '2026-04-15',
        'status': 'pending',
        'start_date': '2026-04-01',
        'end_date': '2026-04-15',
        'bill_type': 'custom',
        'month_label': 'Maintenance & Electricity',
      });

      final dues = await dbService.getDues();
      final due = dues.firstWhere((d) => d['id'] == customDueId);
      expect(due['amount'], 3500.0);
      expect(due['bill_type'], 'custom');

      final residents = await dbService.getResidents();
      final rahul = residents.firstWhere((r) => r['id'] == 'res_1');
      expect(rahul['balance_due'] >= 3500.0, true);
    });

    test('getUserLogs, insertUserLog, updateUserLog, and deleteUserLog manage facility complaints', () async {
      final initialLogs = await dbService.getUserLogs();
      expect(initialLogs, isEmpty, reason: 'no dummy user logs are seeded');

      final newLogId = 'ulog_test_1';
      await dbService.insertUserLog({
        'id': newLogId,
        'category': 'Power & Water',
        'title': 'Test MCB Tripping',
        'room_number': '101',
        'resident_name': 'Sai Harshith',
        'priority': 'High',
        'status': 'Open',
        'remainder': 'Electrician scheduled for 5 PM',
        'notes': 'MCB trips when geyser is turned on',
        'created_at': DateTime.now().toIso8601String(),
      });

      var logs = await dbService.getUserLogs();
      expect(logs.any((l) => l['id'] == newLogId), true);

      await dbService.updateUserLog(newLogId, {
        'status': 'Resolved',
        'remainder': 'Resolved & Verified',
      });

      logs = await dbService.getUserLogs();
      final updated = logs.firstWhere((l) => l['id'] == newLogId);
      expect(updated['status'], 'Resolved');
      expect(updated['remainder'], 'Resolved & Verified');

      await dbService.deleteUserLog(newLogId);
      logs = await dbService.getUserLogs();
      expect(logs.any((l) => l['id'] == newLogId), false);
    });

    test('migrateSchema removes legacy dummy user logs but keeps owner-created logs', () async {
      final rawDb = await dbService.database;
      await rawDb.insert('user_logs', {
        'id': 'ulog_2',
        'category': 'Fan & Geyser',
        'title': 'Room 101 Ceiling Fan',
        'room_number': '101',
        'resident_name': 'Sai Harshith',
        'priority': 'Medium',
        'status': 'Open',
        'remainder': 'Electrician to replace capacitor today at 5:00 PM',
        'notes': 'legacy dummy',
        'created_at': DateTime.now().toIso8601String(),
      });
      await dbService.insertUserLog({
        'id': 'ulog_real',
        'category': 'Plumbing',
        'title': 'Real owner log',
        'room_number': '101',
        'resident_name': 'Rahul Sharma',
        'priority': 'High',
        'status': 'Open',
        'remainder': 'Follow-up pending',
        'notes': '',
        'created_at': DateTime.now().toIso8601String(),
      });

      await DatabaseService.migrateSchema(rawDb);

      final logs = await dbService.getUserLogs();
      expect(logs.any((l) => l['id'] == 'ulog_2'), isFalse);
      expect(logs.any((l) => l['id'] == 'ulog_real'), isTrue);
      await dbService.deleteUserLog('ulog_real');
    });

    test('vacateResident preserves debt when departed without settlement', () async {
      final resId = 'res_debt_unpaid_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Ramesh Kumar',
          'phone': '9876543211',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-01',
          'monthly_rent': 8000.0,
          'security_deposit': 5000.0,
          'balance_due': 8000.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_b',
      );

      await dbService.vacateResident(
        residentId: resId,
        bedId: 'bed_102_b',
        settledAmount: null,
      );

      final beds = await dbService.getBeds();
      final bed = beds.firstWhere((b) => b['id'] == 'bed_102_b');
      expect(bed['status'], 'available');

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 8000.0);
      expect(resident['departure_date'], isNotNull);

      final dues = await dbService.getDues();
      final due = dues.firstWhere((d) => d['resident_id'] == resId && d['status'] == 'pending');
      expect(due['amount'], 8000.0);
    });

    test('vacateResident preserves debt and with settledAmount records settlement payment and updates balance', () async {
      final resId = 'res_debt_settled_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Suresh Reddy',
          'phone': '9876543212',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-01',
          'monthly_rent': 10000.0,
          'security_deposit': 5000.0,
          'balance_due': 10000.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_b',
      );

      await dbService.vacateResident(
        residentId: resId,
        bedId: 'bed_102_b',
        settledAmount: 6000.0,
        settlementMode: 'UPI',
      );

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 4000.0);

      final dues = await dbService.getDues();
      final settlementDue = dues.firstWhere((d) => d['resident_id'] == resId && d['bill_type'] == 'settlement');
      expect(settlementDue['amount'], 6000.0);
      expect(settlementDue['status'], 'paid');
      expect(settlementDue['payment_mode'], 'UPI');

      final pendingDues = dues.where((d) => d['resident_id'] == resId && d['status'] == 'pending').toList();
      expect(pendingDues.first['amount'], 4000.0);
    });

    test('vacateResident records refund transaction when refundAmount is specified', () async {
      final resId = 'res_refund_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Pooja Refund',
          'phone': '9876543213',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-01',
          'monthly_rent': 10000.0,
          'security_deposit': 5000.0,
          'balance_due': 0.0,
          'is_fee_paid': true,
        },
        bedId: 'bed_102_b',
      );

      await dbService.vacateResident(
        residentId: resId,
        bedId: 'bed_102_b',
        refundAmount: 5000.0,
        refundMode: 'Cash',
      );

      final dues = await dbService.getDues();
      final refundDue = dues.firstWhere((d) => d['resident_id'] == resId && d['bill_type'] == 'refund');
      expect(refundDue['amount'], 5000.0);
      expect(refundDue['status'], 'paid');
      expect(refundDue['payment_mode'], 'Cash');
    });

    test('vacateResident records deposit adjustment and direct payment under separate payment modes', () async {
      final resId = 'res_split_settle_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Split Settlement Tenant',
          'phone': '9876543214',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-01',
          'monthly_rent': 5000.0,
          'security_deposit': 2000.0,
          'balance_due': 5000.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_b',
      );

      await dbService.vacateResident(
        residentId: resId,
        bedId: 'bed_102_b',
        depositApplied: 2000.0,
        directPaymentAmount: 3000.0,
        directPaymentMode: 'UPI',
      );

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 0.0);

      final dues = await dbService.getDues();
      final residentPaidDues = dues.where((d) => d['resident_id'] == resId && d['status'] == 'paid').toList();

      final depositAdj = residentPaidDues.firstWhere((d) => d['payment_mode'] == 'Deposit Adjustment');
      expect(depositAdj['amount'], 2000.0);

      final upiCollection = residentPaidDues.firstWhere((d) => d['payment_mode'] == 'UPI');
      expect(upiCollection['amount'], 3000.0);
    });

    test('recordPayment partial payment creates balance due with reminder_notified == 0 even if original was notified', () async {
      final resId = 'res_part_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Ramesh Part',
          'phone': '9876543219',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-01',
          'monthly_rent': 10000.0,
          'security_deposit': 5000.0,
          'balance_due': 10000.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_b',
      );
      final db = await dbService.database;
      await db.update('dues', {'reminder_notified': 1}, where: 'id = ?', whereArgs: ['due_$resId']);

      await dbService.recordPayment(
        dueId: 'due_$resId',
        amount: 4000.0,
        paymentMode: 'UPI',
      );

      final dues = await dbService.getDues();
      final paidDue = dues.firstWhere((d) => d['id'] == 'due_$resId');
      expect(paidDue['status'], 'paid');
      expect(paidDue['amount'], 4000.0);

      final balanceDue = dues.firstWhere((d) => d['resident_id'] == resId && d['status'] == 'pending');
      expect(balanceDue['amount'], 6000.0);
      expect(balanceDue['reminder_notified'], 0);

      final pendingReminders = await dbService.getPendingDuesReminders(now: DateTime.parse('2026-10-20'));
      expect(pendingReminders.any((d) => d['id'] == balanceDue['id']), isTrue);

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 6000.0);
    });

    test('recordPayment full payment leaves no pending balance and clears balance_due', () async {
      final resId = 'res_full_${DateTime.now().millisecondsSinceEpoch}';
      await dbService.admitResident(
        resident: {
          'id': resId,
          'name': 'Anil Full',
          'phone': '9876543218',
          'bed_id': 'bed_102_b',
          'room_id': 'room_102',
          'bed_label': '102-B',
          'room_number': '102',
          'admission_date': '2026-10-01',
          'monthly_rent': 8000.0,
          'security_deposit': 5000.0,
          'balance_due': 8000.0,
          'is_fee_paid': false,
        },
        bedId: 'bed_102_b',
      );

      await dbService.recordPayment(
        dueId: 'due_$resId',
        amount: 8000.0,
        paymentMode: 'Cash',
      );

      final dues = await dbService.getDues();
      final paidDue = dues.firstWhere((d) => d['id'] == 'due_$resId');
      expect(paidDue['status'], 'paid');
      expect(dues.any((d) => d['resident_id'] == resId && d['status'] == 'pending'), isFalse);

      final residents = await dbService.getResidents();
      final resident = residents.firstWhere((r) => r['id'] == resId);
      expect(resident['balance_due'], 0.0);
    });

    test('ensureBedsSchema adds hold_* columns on legacy beds table and is idempotent', () async {
      final legacyDb = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      try {
        await legacyDb.execute('''
          CREATE TABLE beds (
            id TEXT PRIMARY KEY,
            room_id TEXT NOT NULL,
            bed_label TEXT NOT NULL,
            status TEXT NOT NULL,
            resident_id TEXT
          )
        ''');

        await DatabaseService.ensureBedsSchema(legacyDb);
        // Second call must be a silent no-op (no duplicate column ALTER TABLE error).
        await DatabaseService.ensureBedsSchema(legacyDb);

        final cols = await legacyDb.rawQuery('PRAGMA table_info(beds)');
        final names = cols.map((c) => c['name'] as String).toSet();
        expect(
          names,
          containsAll(['hold_name', 'hold_phone', 'hold_date', 'hold_token', 'hold_notes']),
        );
      } finally {
        await legacyDb.close();
      }
    });
  });
}
