import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/utils/rent_cycle.dart';
import 'package:hostelgrid/features/bed_matrix/data/repositories/room_bed_repository_impl.dart';

/// DEC-059: part payments, owner discount and joining-day anchoring.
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
  });

  tearDown(() async {
    await db.close();
  });

  /// Seeds a resident on the free bed 102-A with one pending monthly due.
  Future<void> seedResident({
    required String joined,
    required String start,
    required String end,
    double rent = 10000,
  }) async {
    await db.insert('residents', {
      'id': 'res_t',
      'name': 'Test Resident',
      'phone': '9000000001',
      'bed_id': 'bed_102_a',
      'room_id': 'room_102',
      'admission_date': joined,
      'monthly_rent': rent,
      'security_deposit': 0.0,
      'balance_due': rent,
    });
    await db.update('beds', {'status': 'occupied', 'resident_id': 'res_t'}, where: 'id = ?', whereArgs: ['bed_102_a']);
    await db.insert('dues', {
      'id': 'due_t',
      'resident_id': 'res_t',
      'resident_name': 'Test Resident',
      'room_number': '102',
      'bed_label': '102-A',
      'amount': rent,
      'due_date': start,
      'status': 'pending',
      'start_date': start,
      'end_date': end,
      'bill_type': 'monthly_rent',
      'month_label': 'October 2026 Rent',
    });
  }

  Future<Map<String, dynamic>> due(String id) async =>
      (await db.query('dues', where: 'id = ?', whereArgs: [id])).first;

  Future<List<Map<String, dynamic>>> unpaidDues() async =>
      db.query('dues', where: "resident_id = 'res_t' AND status != 'paid'", orderBy: 'start_date ASC');

  Future<double> residentBalance() async =>
      ((await db.query('residents', where: "id = 'res_t'")).first['balance_due'] as num).toDouble();

  group('Admit flow creates the dues record', () {
    test('admitting a resident joined on day 1 of this month creates a pending monthly due anchored to day 1', () async {
      final now = DateTime.now();
      final joined = DateTime(now.year, now.month, 1);
      await svc.admitResident(
        resident: {
          'id': 'res_new',
          'name': 'New Resident',
          'phone': '9000000002',
          'bed_id': 'bed_102_a',
          'room_id': 'room_102',
          'admission_date': RentCycle.fmt(joined),
          'monthly_rent': 10000.0,
          'security_deposit': 0.0,
          'balance_due': 10000.0,
        },
        bedId: 'bed_102_a',
      );
      final rows = await db.query('dues', where: "resident_id = 'res_new'");
      expect(rows.length, 1);
      final d = rows.first;
      expect(d['status'], 'pending');
      expect(d['amount'], 10000.0);
      expect(d['bill_type'], 'monthly_rent');
      expect(d['start_date'], RentCycle.fmt(joined));
      expect(d['end_date'], RentCycle.fmt(RentCycle.cycleEnd(joined, 0)));
      expect(await svc.getResidents().then((r) => r.firstWhere((x) => x['id'] == 'res_new')['balance_due']), 10000.0);
    });

    test('past joining on day 31 creates cycles that keep the anchor day (clamped to month end)', () async {
      await svc.admitResident(
        resident: {
          'id': 'res_31',
          'name': 'Day 31',
          'phone': '9000000003',
          'bed_id': 'bed_102_a',
          'room_id': 'room_102',
          'admission_date': '2025-01-31',
          'monthly_rent': 8000.0,
          'security_deposit': 0.0,
          'balance_due': 8000.0,
          'past_months_paid': false,
          'pending_months_count': 21,
        },
        bedId: 'bed_102_a',
      );
      final rows = await db.query('dues', where: "resident_id = 'res_31'", orderBy: 'start_date ASC');
      expect(rows.length, greaterThanOrEqualTo(4));
      expect(rows[0]['start_date'], '2025-01-31');
      expect(rows[0]['end_date'], '2025-02-27');
      expect(rows[1]['start_date'], '2025-02-28');
      expect(rows[1]['end_date'], '2025-03-30');
      expect(rows[2]['start_date'], '2025-03-31');
      expect(rows[3]['start_date'], '2025-04-30');
      expect(rows[3]['end_date'], '2025-05-30');
    });
  });

  group('Part payment (15-day tenure)', () {
    test('₹5,000 for 15 days on ₹10,000 rent: paid record shows 15 days and ₹5,000 stays pending', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 5000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
      );

      final paid = await due('due_t');
      expect(paid['status'], 'paid');
      expect(paid['amount'], 5000.0);
      expect(paid['start_date'], '2026-10-05');
      expect(paid['end_date'], '2026-10-19'); // NOT 2026-11-04
      expect(paid['paid_date'], '2026-10-05');
      expect(paid['payment_mode'], 'UPI');
      expect(paid['month_label'], contains('15 days'));

      final pending = await unpaidDues();
      expect(pending.length, 1);
      expect(pending.first['amount'], 5000.0);
      expect(pending.first['status'], 'pending');
      expect(pending.first['bill_type'], 'monthly_balance');
      expect(pending.first['start_date'], '2026-10-20');
      expect(pending.first['end_date'], '2026-11-04');
      expect(pending.first['month_label'], endsWith('(Balance)'));

      expect(await residentBalance(), 5000.0);
    });

    test('Bed Matrix data: payable ₹5,000, part-paid summary, paid till 19 Oct, balance from 20 Oct', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 5000,
        paymentMode: 'Cash',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
      );
      final result = await RoomBedRepositoryImpl(svc).getRoomsWithBeds();
      final rooms = result.getOrElse(() => []);
      final bed = rooms.expand((r) => r.beds).firstWhere((b) => b.id == 'bed_102_a');
      expect(bed.balanceDue, 5000.0);
      expect(bed.hasDue, isTrue);
      expect(bed.paymentSummary, isNotNull);
      expect(bed.paymentSummary!.isPartPaid, isTrue);
      expect(bed.paymentSummary!.paidThrough, '2026-10-19');
      expect(bed.paymentSummary!.balanceFrom, '2026-10-20');
    });

    test('settling the remaining balance later closes the cycle on 4 Nov and clears Payable', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 5000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
      );
      final balanceId = (await unpaidDues()).first['id'] as String;
      // Even if the UI asked for "15-Day" again, a balance is always settled in full.
      await svc.recordPayment(
        dueId: balanceId,
        amount: 5000,
        paymentMode: 'UPI',
        paidDate: '2026-10-18',
        tenure: RentCycle.tenureFortnight,
      );
      final settled = await due(balanceId);
      expect(settled['status'], 'paid');
      expect(settled['start_date'], '2026-10-20');
      expect(settled['end_date'], '2026-11-04');
      expect(await unpaidDues(), isEmpty);
      expect(await residentBalance(), 0.0);
    });

    test('collecting less than the 15-day share covers pro-rata days and keeps the rest pending', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 2500,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
      );
      expect((await due('due_t'))['end_date'], '2026-10-11');
      final pending = await unpaidDues();
      expect(pending.first['amount'], 7500.0);
      expect(pending.first['start_date'], '2026-10-12');
      expect(await residentBalance(), 7500.0);
    });
  });

  group('Owner discount', () {
    test('₹5,000 discount on the pending half: balance closes with a discount note, Payable becomes 0', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 5000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
      );
      final balanceId = (await unpaidDues()).first['id'] as String;
      await svc.recordPayment(
        dueId: balanceId,
        amount: 0,
        paymentMode: 'Cash',
        paidDate: '2026-10-06',
        discount: 5000,
      );
      final closed = await due(balanceId);
      expect(closed['status'], 'paid');
      expect(closed['amount'], 0.0);
      expect(closed['discount'], 5000.0);
      expect(closed['notes'], contains('₹5000 discount'));
      expect(await unpaidDues(), isEmpty);
      expect(await residentBalance(), 0.0);

      final rooms = (await RoomBedRepositoryImpl(svc).getRoomsWithBeds()).getOrElse(() => []);
      final bed = rooms.expand((r) => r.beds).firstWhere((b) => b.id == 'bed_102_a');
      expect(bed.balanceDue, 0.0);
      expect(bed.paymentSummary!.lastDiscount, 5000.0);
      expect(bed.paymentSummary!.paidThrough, '2026-11-04');
    });

    test('₹5,000 cash + ₹5,000 discount with 15-Day tenure settles the whole month in one go', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 5000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
        discount: 5000,
      );
      final d = await due('due_t');
      expect(d['status'], 'paid');
      expect(d['amount'], 5000.0);
      expect(d['discount'], 5000.0);
      expect(d['end_date'], '2026-11-04');
      expect(await unpaidDues(), isEmpty);
      expect(await residentBalance(), 0.0);
    });

    test('partial cash + discount leaves only the uncovered rest pending', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 6000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        discount: 1000,
      );
      expect(await residentBalance(), 3000.0);
      expect((await unpaidDues()).first['amount'], 3000.0);
    });
  });

  group('Full / advance payments and anchoring', () {
    test('full month keeps the cycle period and creates no balance', () async {
      await seedResident(joined: '2026-10-05', start: '2026-10-05', end: '2026-11-04');
      await svc.recordPayment(dueId: 'due_t', amount: 10000, paymentMode: 'UPI', paidDate: '2026-10-05');
      final d = await due('due_t');
      expect(d['status'], 'paid');
      expect(d['start_date'], '2026-10-05');
      expect(d['end_date'], '2026-11-04');
      expect(await unpaidDues(), isEmpty);
      expect(await residentBalance(), 0.0);
    });

    test('joined 1 Oct, paid on 5 Oct: period ends 31 Oct (renews 1 Nov), never 4/5 Nov', () async {
      await seedResident(joined: '2026-10-01', start: '2026-10-01', end: '2026-10-31');
      await svc.recordPayment(dueId: 'due_t', amount: 10000, paymentMode: 'UPI', paidDate: '2026-10-05');
      final d = await due('due_t');
      expect(d['start_date'], '2026-10-01');
      expect(d['end_date'], '2026-10-31');
      expect(d['paid_date'], '2026-10-05');
    });

    test('joined 1 Oct, paid on 5 Oct for 15 days: covers 1-15 Oct, balance 16-31 Oct', () async {
      await seedResident(joined: '2026-10-01', start: '2026-10-01', end: '2026-10-31');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 5000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureFortnight,
      );
      expect((await due('due_t'))['end_date'], '2026-10-15');
      final pending = (await unpaidDues()).first;
      expect(pending['start_date'], '2026-10-16');
      expect(pending['end_date'], '2026-10-31');
    });

    test('2 months advance from 1 Oct runs to 30 Nov (next cycle 1 Dec)', () async {
      await seedResident(joined: '2026-10-01', start: '2026-10-01', end: '2026-10-31');
      await svc.recordPayment(
        dueId: 'due_t',
        amount: 20000,
        paymentMode: 'UPI',
        paidDate: '2026-10-05',
        tenure: RentCycle.tenureTwoMonths,
      );
      final d = await due('due_t');
      expect(d['end_date'], '2026-11-30');
      expect(d['amount'], 20000.0);
      expect(await unpaidDues(), isEmpty);
    });

    test('joining day 31: month payment ends 27 Feb, 2 months ends 30 Mar', () async {
      await seedResident(joined: '2027-01-31', start: '2027-01-31', end: '2027-02-27');
      await svc.recordPayment(dueId: 'due_t', amount: 10000, paymentMode: 'UPI', paidDate: '2027-02-01');
      expect((await due('due_t'))['end_date'], '2027-02-27');

      await db.delete('dues', where: "id = 'due_t'");
      await db.insert('dues', {
        'id': 'due_t2',
        'resident_id': 'res_t',
        'resident_name': 'Test Resident',
        'room_number': '102',
        'bed_label': '102-A',
        'amount': 10000.0,
        'due_date': '2027-01-31',
        'status': 'pending',
        'start_date': '2027-01-31',
        'end_date': '2027-02-27',
        'bill_type': 'monthly_rent',
        'month_label': 'January 2027 Rent',
      });
      await svc.recordPayment(
        dueId: 'due_t2',
        amount: 20000,
        paymentMode: 'UPI',
        paidDate: '2027-02-01',
        tenure: RentCycle.tenureTwoMonths,
      );
      expect((await due('due_t2'))['end_date'], '2027-03-30');
    });
  });

  group('Non-cycle bills and backwards compatibility', () {
    test('legacy due without a period: part payment keeps the unpaid rest as a new pending due', () async {
      await svc.recordPayment(dueId: 'due_1', amount: 4000, paymentMode: 'UPI', paidDate: '2026-10-05');
      final paid = await due('due_1');
      expect(paid['status'], 'paid');
      expect(paid['amount'], 4000.0);
      final balance = (await db.query('dues', where: "id LIKE 'due_1_bal_%'")).first;
      expect(balance['status'], 'pending');
      expect(balance['amount'], 2500.0);
      expect(balance['due_date'], '2026-04-05');
      final rahul = (await db.query('residents', where: "id = 'res_1'")).first;
      expect(rahul['balance_due'], 2500.0);
    });

    test('legacy due paid in full behaves exactly as before (no extra rows)', () async {
      final before = (await svc.getDues()).length;
      await svc.recordPayment(dueId: 'due_1', amount: 6500, paymentMode: 'Cash', paidDate: '2026-10-05');
      expect((await svc.getDues()).length, before);
      expect((await due('due_1'))['status'], 'paid');
    });

    test('unknown due id is a no-op', () async {
      final n = await svc.recordPayment(dueId: 'nope', amount: 1, paymentMode: 'UPI');
      expect(n, 0);
    });
  });
}
