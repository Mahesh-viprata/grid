import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/utils/late_fine_policy.dart';

/// Auto-generation of the next rent cycle + settings-driven late fines.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;
  late DatabaseService svc;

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
    svc = DatabaseService(database: db);
    // Remove seeded residents/dues so only the test data exists.
    await db.delete('dues');
    await db.delete('residents');
  });

  tearDown(() async {
    await db.close();
  });

  /// Pavan: joined 2026-08-07, rent 9000, two cycles paid (paid till 2026-10-06).
  Future<void> seedPavan() async {
    await db.insert('residents', {
      'id': 'res_p',
      'name': 'pavan',
      'phone': '7843578435',
      'bed_id': 'bed_102_b',
      'room_id': 'room_102',
      'admission_date': '2026-08-07',
      'monthly_rent': 9000.0,
      'security_deposit': 0.0,
      'balance_due': 0.0,
    });
    for (final c in [
      ['0', '2026-08-07', '2026-09-06'],
      ['1', '2026-09-07', '2026-10-06'],
    ]) {
      await db.insert('dues', {
        'id': 'due_res_p_cycle_${c[0]}',
        'resident_id': 'res_p',
        'resident_name': 'pavan',
        'room_number': '102',
        'bed_label': 'B',
        'amount': 9000.0,
        'due_date': c[1],
        'status': 'paid',
        'paid_date': c[1],
        'start_date': c[1],
        'end_date': c[2],
        'bill_type': 'monthly_rent',
      });
    }
  }

  Future<List<Map<String, dynamic>>> pending() =>
      db.query('dues', where: "resident_id = 'res_p' AND status != 'paid'");

  test('no record the day before the paid period ends (5 Oct)', () async {
    await seedPavan();
    final n = await svc.generateNextCycleDues(today: DateTime(2026, 10, 5));
    expect(n, 0);
    expect(await pending(), isEmpty);
  });

  test('record is created on the last paid day (6 Oct) for 7 Oct - 6 Nov', () async {
    await seedPavan();
    final n = await svc.generateNextCycleDues(today: DateTime(2026, 10, 6));
    expect(n, 1);
    final rows = await pending();
    expect(rows, hasLength(1));
    expect(rows.first['start_date'], '2026-10-07');
    expect(rows.first['end_date'], '2026-11-06');
    expect(rows.first['due_date'], '2026-10-07');
    expect(rows.first['amount'], 9000.0);
    expect(rows.first['bill_type'], 'monthly_rent');
    final bal = (await db.query('residents', where: "id = 'res_p'")).first['balance_due'];
    expect(bal, 9000.0);
  });

  test('is idempotent and catches up missed cycles', () async {
    await seedPavan();
    await svc.generateNextCycleDues(today: DateTime(2026, 10, 6));
    expect(await svc.generateNextCycleDues(today: DateTime(2026, 10, 6)), 0);
    expect(await pending(), hasLength(1));

    // App not opened for a long while: Nov 6 and Dec 6 cycles are caught up.
    final n = await svc.generateNextCycleDues(today: DateTime(2026, 12, 20));
    expect(n, 2);
    final starts = (await pending()).map((r) => r['start_date']).toSet();
    expect(starts, {'2026-10-07', '2026-11-07', '2026-12-07'});
  });

  group('LateFinePolicy', () {
    // Vanga: due 2026-09-25, today 2026-10-05 => 10 days overdue.
    const dueDate = '2026-09-25';
    final today = DateTime(2026, 10, 5);

    test('daily fine 0 in settings => no fine (was wrongly Rs 350)', () {
      const p = LateFinePolicy(graceDays: 3, dailyFine: 0);
      expect(p.fineFor(dueDate, today: today), 0);
    });

    test('Rs 50/day after 3 grace days => 7 x 50 = 350', () {
      const p = LateFinePolicy(graceDays: 3, dailyFine: 50);
      expect(p.fineFor(dueDate, today: today), 350);
    });

    test('grace days from settings are honoured', () {
      const p = LateFinePolicy(graceDays: 0, dailyFine: 10);
      expect(p.fineFor(dueDate, today: today), 100);
    });

    test('load() reads 0 from the saved property without defaulting to 50', () async {
      await db.update('properties', {'daily_late_fine': 0.0, 'grace_days': 3});
      final p = await LateFinePolicy.load(svc);
      expect(p.dailyFine, 0);
    });
  });
}
