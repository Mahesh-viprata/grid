import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/data/repositories/room_bed_repository_impl.dart';
import 'package:hostelgrid/features/bed_matrix/domain/bed_status_policy.dart';
import 'package:hostelgrid/features/bed_matrix/domain/entities/bed.dart';

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

void main() {
  // ---------------------------------------------------------------------------
  // Pure rules
  // ---------------------------------------------------------------------------
  group('BedStatusPolicy.decide - the 4x4 status matrix', () {
    const vacant = Bed(id: 'b', roomId: 'r', bedLabel: '1-A', status: 'available');
    const occupied = Bed(
      id: 'b',
      roomId: 'r',
      bedLabel: '1-A',
      status: 'occupied',
      residentId: 'res',
      residentName: 'Sai',
    );
    const vacating = Bed(
      id: 'b',
      roomId: 'r',
      bedLabel: '1-A',
      status: 'vacating',
      residentId: 'res',
      residentName: 'Sai',
    );
    const hold = Bed(
      id: 'b',
      roomId: 'r',
      bedLabel: '1-A',
      status: 'advance hold',
      holdName: 'Ravi',
    );

    void expectAction(Bed bed, BedTarget target, BedChangeAction action) {
      expect(
        BedStatusPolicy.decide(bed, target).action,
        action,
        reason: '${bed.status} -> $target',
      );
    }

    test('VACANT bed: occupying needs the admission form; vacating is impossible', () {
      expectAction(vacant, BedTarget.vacant, BedChangeAction.noop);
      expectAction(vacant, BedTarget.occupied, BedChangeAction.openAdmission);
      expectAction(vacant, BedTarget.vacating, BedChangeAction.blocked);
      expectAction(vacant, BedTarget.advanceHold, BedChangeAction.openHoldForm);
    });

    test('OCCUPIED bed: only the vacate flow can free it; it cannot be put on hold', () {
      expectAction(occupied, BedTarget.vacant, BedChangeAction.vacateFlow);
      expectAction(occupied, BedTarget.occupied, BedChangeAction.noop);
      expectAction(occupied, BedTarget.vacating, BedChangeAction.startNotice);
      expectAction(occupied, BedTarget.advanceHold, BedChangeAction.blocked);
    });

    test('VACATING bed: freeing it means checkout; going back to occupied cancels the notice', () {
      expectAction(vacating, BedTarget.vacant, BedChangeAction.completeCheckout);
      expectAction(vacating, BedTarget.occupied, BedChangeAction.cancelNotice);
      expectAction(vacating, BedTarget.vacating, BedChangeAction.noop);
      expectAction(vacating, BedTarget.advanceHold, BedChangeAction.openHoldForm);
    });

    test('HOLD bed: release, convert to admission or edit - never a silent status write', () {
      expectAction(hold, BedTarget.vacant, BedChangeAction.releaseHold);
      expectAction(hold, BedTarget.occupied, BedChangeAction.convertHold);
      expectAction(hold, BedTarget.vacating, BedChangeAction.blocked);
      expectAction(hold, BedTarget.advanceHold, BedChangeAction.openHoldForm);
    });

    test('a bed with a resident can never be freed without going through a vacate/checkout flow', () {
      for (final bed in [occupied, vacating]) {
        final action = BedStatusPolicy.decide(bed, BedTarget.vacant).action;
        expect(
          action,
          anyOf(BedChangeAction.vacateFlow, BedChangeAction.completeCheckout),
          reason: '${bed.status} -> vacant must be guarded',
        );
      }
    });

    test('blocked decisions always explain why', () {
      for (final (bed, target) in [
        (vacant, BedTarget.vacating),
        (hold, BedTarget.vacating),
        (occupied, BedTarget.advanceHold),
      ]) {
        final d = BedStatusPolicy.decide(bed, target);
        expect(d.isBlocked, isTrue);
        expect((d.message ?? '').isNotEmpty, isTrue);
      }
    });

    test('legacy/alias statuses are still understood', () {
      expect(BedStatusPolicy.isHoldStatus('hold'), isTrue);
      expect(BedStatusPolicy.isHoldStatus('Advance Hold'), isTrue);
      expect(BedStatusPolicy.isHoldStatus('reserved'), isTrue);
      expect(BedStatusPolicy.isHoldStatus('occupied'), isFalse);
      const vacantAlias = Bed(id: 'b', roomId: 'r', bedLabel: '1-A', status: 'vacant');
      expectAction(vacantAlias, BedTarget.occupied, BedChangeAction.openAdmission);
    });

    test('isCurrent highlights the bed\'s real status', () {
      expect(BedStatusPolicy.isCurrent(vacant, BedTarget.vacant), isTrue);
      expect(BedStatusPolicy.isCurrent(occupied, BedTarget.occupied), isTrue);
      expect(BedStatusPolicy.isCurrent(vacating, BedTarget.vacating), isTrue);
      expect(BedStatusPolicy.isCurrent(hold, BedTarget.advanceHold), isTrue);
      expect(BedStatusPolicy.isCurrent(occupied, BedTarget.vacant), isFalse);
    });
  });

  group('BedStatusPolicy wording', () {
    final today = DateTime(2026, 10, 10);

    test('departureText: future, tomorrow, today, overdue and missing', () {
      expect(BedStatusPolicy.departureText('2026-10-15', today: today), 'Leaves 15-10-2026 (in 5 days)');
      expect(BedStatusPolicy.departureText('2026-10-11', today: today), 'Leaves 11-10-2026 (tomorrow)');
      expect(BedStatusPolicy.departureText('2026-10-10', today: today), 'Leaves today (10-10-2026)');
      expect(BedStatusPolicy.departureText('2026-10-09', today: today), 'Was due to leave 09-10-2026 (1 day ago)');
      expect(BedStatusPolicy.departureText('2026-10-01', today: today), 'Was due to leave 01-10-2026 (9 days ago)');
      expect(BedStatusPolicy.departureText(null, today: today), 'Departure date not set');
      expect(BedStatusPolicy.departureText('', today: today), 'Departure date not set');
    });

    test('headline: a vacating bed with a booking reads as ONE clear sentence', () {
      const bed = Bed(
        id: 'b',
        roomId: 'r',
        bedLabel: '1-A',
        status: 'vacating',
        residentId: 'res',
        residentName: 'Sai',
        departureDate: '2026-10-15',
        holdName: 'Ravi',
      );
      final text = BedStatusPolicy.headline(bed, today: today);
      expect(text, contains('Sai vacating'));
      expect(text, contains('Leaves 15-10-2026 (in 5 days)'));
      expect(text, contains('Next: Ravi'));
      // The old confusing mix of "vacating" and "occupied/booked" is gone.
      expect(text.toLowerCase(), isNot(contains('occupied')));
    });

    test('headline for the other statuses', () {
      expect(
        BedStatusPolicy.headline(const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'occupied', residentName: 'Sai')),
        '● Occupied by Sai',
      );
      expect(
        BedStatusPolicy.headline(const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'advance hold', holdName: 'Ravi')),
        '● Advance Hold (Booked for Ravi)',
      );
      expect(
        BedStatusPolicy.headline(const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'available')),
        '● Vacant & Ready for Allocation',
      );
    });
  });

  group('Bed entity additions', () {
    test('hasNextBooking only for a vacating bed with a named next tenant', () {
      expect(
        const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'vacating', holdName: 'Ravi').hasNextBooking,
        isTrue,
      );
      expect(
        const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'vacating', holdName: '  ').hasNextBooking,
        isFalse,
      );
      expect(
        const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'advance hold', holdName: 'Ravi').hasNextBooking,
        isFalse,
      );
      expect(const Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'occupied').hasNextBooking, isFalse);
    });

    test('departureDate is part of copyWith and equality', () {
      const a = Bed(id: 'b', roomId: 'r', bedLabel: '1', status: 'vacating', departureDate: '2026-10-15');
      expect(a.copyWith(departureDate: '2026-10-20').departureDate, '2026-10-20');
      expect(a == a.copyWith(departureDate: '2026-10-20'), isFalse);
      expect(a == a.copyWith(), isTrue);
    });
  });

  // ---------------------------------------------------------------------------
  // Database rules (real in-memory SQLite)
  // ---------------------------------------------------------------------------
  group('Bed lifecycle in the database', () {
    late DatabaseService dbService;
    late Database raw;

    setUpAll(() async {
      await sl.reset();
      TestWidgetsFlutterBinding.ensureInitialized();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'is_setup_completed': true});
      raw = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await DatabaseService.createTables(db);
            await DatabaseService.seedInitialData(db);
          },
        ),
      );
      dbService = DatabaseService(database: raw);
    });

    tearDownAll(() async {
      await dbService.close();
    });

    /// Sai occupies 101-A with ₹3000 deposit and ₹1000 pending rent.
    /// All other beds are vacant with no booking.
    Future<void> seed() async {
      await raw.delete('dues');
      await raw.delete('incidents');
      await raw.delete('residents');
      await raw.update('beds', {
        'status': 'available',
        'resident_id': null,
        'hold_name': null,
        'hold_phone': null,
        'hold_date': null,
        'hold_token': 0.0,
        'hold_notes': null,
      });
      await raw.insert('residents', {
        'id': 'res_sai',
        'name': 'Sai Harshith',
        'phone': '7013240357',
        'bed_id': 'bed_101_a',
        'room_id': 'room_101',
        'admission_date': '2026-01-01',
        'monthly_rent': 5500.0,
        'security_deposit': 3000.0,
        'balance_due': 1000.0,
      });
      await raw.update('beds', {'status': 'occupied', 'resident_id': 'res_sai'},
          where: 'id = ?', whereArgs: ['bed_101_a']);
      await raw.insert('dues', {
        'id': 'due_sai_1',
        'resident_id': 'res_sai',
        'resident_name': 'Sai Harshith',
        'room_number': '101',
        'bed_label': '101-A',
        'amount': 1000.0,
        'due_date': '2026-09-01',
        'status': 'pending',
        'bill_type': 'rent',
      });
    }

    Future<Map<String, Object?>> bed(String id) async =>
        (await raw.query('beds', where: 'id = ?', whereArgs: [id])).single;

    Future<Map<String, Object?>> resident(String id) async =>
        (await raw.query('residents', where: 'id = ?', whereArgs: [id])).single;

    Future<void> startNotice({int days = 15}) async {
      final today = DateTime.now();
      final start = DateTime(today.year, today.month, today.day);
      await dbService.startVacatingNotice(
        residentId: 'res_sai',
        bedId: 'bed_101_a',
        noticeDate: start,
        departureDate: start.add(Duration(days: days)),
      );
    }

    Future<void> reserveNext() => dbService.setBedAdvanceHold(
          bedId: 'bed_101_a',
          holdName: 'Ravi Kumar',
          holdPhone: '9876543210',
          holdDate: '2026-12-01',
          holdToken: 2000,
          holdNotes: 'Next tenant',
        );

    setUp(seed);

    test('an OCCUPIED bed cannot be put on advance hold (resident data is protected)', () async {
      await expectLater(
        reserveNext(),
        throwsA(isA<StateError>()),
      );
      final b = await bed('bed_101_a');
      expect(b['status'], 'occupied');
      expect(b['resident_id'], 'res_sai');
      expect(b['hold_name'], isNull);
      expect((await resident('res_sai'))['name'], 'Sai Harshith');
    });

    test('a VACANT bed goes to advance hold with its booking details', () async {
      await dbService.setBedAdvanceHold(bedId: 'bed_102_a', holdName: 'Ravi', holdPhone: '9876543210');
      final b = await bed('bed_102_a');
      expect(b['status'], 'advance hold');
      expect(b['hold_name'], 'Ravi');
      expect(b['resident_id'], isNull);
    });

    test('a VACATING bed can be reserved: it stays vacating and keeps its resident', () async {
      await startNotice();
      await reserveNext();
      final b = await bed('bed_101_a');
      expect(b['status'], 'vacating');
      expect(b['resident_id'], 'res_sai');
      expect(b['hold_name'], 'Ravi Kumar');
      expect(b['hold_token'], 2000.0);
    });

    test('releaseBedHold on a plain hold frees the bed and clears the booking', () async {
      await dbService.setBedAdvanceHold(bedId: 'bed_102_a', holdName: 'Ravi', holdPhone: '9876543210');
      await dbService.releaseBedHold('bed_102_a');
      final b = await bed('bed_102_a');
      expect(b['status'], 'available');
      expect(b['hold_name'], isNull);
      expect(b['hold_phone'], isNull);
    });

    test('releaseBedHold on a vacating bed only removes the booking - the resident stays', () async {
      await startNotice();
      await reserveNext();
      await dbService.releaseBedHold('bed_101_a');
      final b = await bed('bed_101_a');
      expect(b['status'], 'vacating');
      expect(b['resident_id'], 'res_sai');
      expect(b['hold_name'], isNull);
    });

    test('releaseBedHold on a legacy "advance hold + resident" row restores occupied (no ghost resident)', () async {
      await raw.update('beds', {'status': 'advance hold', 'hold_name': 'Old Hold'},
          where: 'id = ?', whereArgs: ['bed_101_a']);
      await dbService.releaseBedHold('bed_101_a');
      final b = await bed('bed_101_a');
      expect(b['status'], 'occupied');
      expect(b['resident_id'], 'res_sai');
      expect(b['hold_name'], isNull);
    });

    test('startVacatingNotice records notice + departure dates and marks the bed vacating', () async {
      await startNotice(days: 10);
      final r = await resident('res_sai');
      final today = DateTime.now();
      final start = DateTime(today.year, today.month, today.day);
      expect(r['notice_date'], _iso(start));
      expect(r['departure_date'], _iso(start.add(const Duration(days: 10))));
      expect((await bed('bed_101_a'))['status'], 'vacating');
    });

    test('the repository exposes departure date and next booking on the Bed', () async {
      await startNotice(days: 7);
      await reserveNext();
      final result = await RoomBedRepositoryImpl(dbService).getRoomsWithBeds();
      result.fold((_) => fail('Expected rooms'), (rooms) {
        final b = rooms.expand((r) => r.beds).firstWhere((b) => b.id == 'bed_101_a');
        final today = DateTime.now();
        final expected = _iso(DateTime(today.year, today.month, today.day).add(const Duration(days: 7)));
        expect(b.isVacating, isTrue);
        expect(b.departureDate, expected);
        expect(b.hasNextBooking, isTrue);
        expect(b.holdName, 'Ravi Kumar');
        expect(b.residentName, 'Sai Harshith');
      });
    });

    test('cancelVacatingNotice returns the bed to occupied, clears dates and drops the booking', () async {
      await startNotice();
      await reserveNext();
      await dbService.cancelVacatingNotice(residentId: 'res_sai', bedId: 'bed_101_a');
      final b = await bed('bed_101_a');
      final r = await resident('res_sai');
      expect(b['status'], 'occupied');
      expect(b['resident_id'], 'res_sai');
      expect(b['hold_name'], isNull);
      expect(r['notice_date'], isNull);
      expect(r['departure_date'], isNull);
    });

    test('cancelVacatingNotice(clearReservation: false) keeps the booking', () async {
      await startNotice();
      await reserveNext();
      await dbService.cancelVacatingNotice(residentId: 'res_sai', bedId: 'bed_101_a', clearReservation: false);
      final b = await bed('bed_101_a');
      expect(b['status'], 'occupied');
      expect(b['hold_name'], 'Ravi Kumar');
    });

    test('vacateResident without a booking frees the bed to vacant and reports false', () async {
      await startNotice();
      final nextBooked = await dbService.vacateResident(residentId: 'res_sai', bedId: 'bed_101_a');
      expect(nextBooked, isFalse);
      final b = await bed('bed_101_a');
      expect(b['status'], 'available');
      expect(b['resident_id'], isNull);
      expect(b['hold_name'], isNull);
      final r = await resident('res_sai');
      expect(r['bed_id'], isNull);
      expect(r['departure_date'], _iso(DateTime.now()));
    });

    test('vacateResident WITH a booking hands the bed to the next tenant (advance hold) and reports true', () async {
      await startNotice();
      await reserveNext();
      final nextBooked = await dbService.vacateResident(residentId: 'res_sai', bedId: 'bed_101_a');
      expect(nextBooked, isTrue);
      final b = await bed('bed_101_a');
      expect(b['status'], 'advance hold');
      expect(b['resident_id'], isNull);
      expect(b['hold_name'], 'Ravi Kumar');
      expect(b['hold_phone'], '9876543210');
      expect(b['hold_date'], '2026-12-01');
      expect(b['hold_token'], 2000.0);
    });

    test('Instant Checkout settlement: deposit covers dues, balance is refunded, ledger is written', () async {
      // Deposit 3000 - dues 1000 = refund 2000 (what the settlement sheet passes).
      await dbService.vacateResident(
        residentId: 'res_sai',
        bedId: 'bed_101_a',
        depositApplied: 1000,
        refundAmount: 2000,
        refundMode: 'UPI',
        settlePendingDues: true,
      );
      final dues = await raw.query('dues', where: 'resident_id = ?', whereArgs: ['res_sai']);
      expect(dues.where((d) => d['status'] != 'paid'), isEmpty, reason: 'nothing left unpaid');
      expect(dues.any((d) => d['bill_type'] == 'refund' && d['amount'] == 2000.0 && d['payment_mode'] == 'UPI'), isTrue);
      expect((await resident('res_sai'))['balance_due'], 0.0);
    });

    test('Instant Checkout settlement: deductions above the deposit are collected', () async {
      await raw.update('residents', {'security_deposit': 500.0}, where: 'id = ?', whereArgs: ['res_sai']);
      // Deposit 500 - dues 1000 = collect 500 more.
      await dbService.vacateResident(
        residentId: 'res_sai',
        bedId: 'bed_101_a',
        depositApplied: 500,
        directPaymentAmount: 500,
        directPaymentMode: 'Cash',
        settlePendingDues: true,
      );
      final dues = await raw.query('dues', where: 'resident_id = ?', whereArgs: ['res_sai']);
      expect(dues.where((d) => d['status'] != 'paid'), isEmpty);
      expect(dues.any((d) => d['payment_mode'] == 'Cash'), isTrue);
      expect((await resident('res_sai'))['balance_due'], 0.0);
    });

    test('shifting a vacating resident keeps the notice status and the old bed\'s booking', () async {
      await startNotice();
      await reserveNext();
      await dbService.transferResident(
        residentId: 'res_sai',
        fromBedId: 'bed_101_a',
        toBedId: 'bed_102_a',
        toRoomId: 'room_102',
      );
      final from = await bed('bed_101_a');
      final to = await bed('bed_102_a');
      expect(from['status'], 'advance hold');
      expect(from['resident_id'], isNull);
      expect(from['hold_name'], 'Ravi Kumar');
      expect(to['status'], 'vacating');
      expect(to['resident_id'], 'res_sai');
    });

    test('shifting a normal occupied resident still works', () async {
      await dbService.transferResident(
        residentId: 'res_sai',
        fromBedId: 'bed_101_a',
        toBedId: 'bed_102_a',
        toRoomId: 'room_102',
      );
      expect((await bed('bed_101_a'))['status'], 'available');
      final to = await bed('bed_102_a');
      expect(to['status'], 'occupied');
      expect(to['resident_id'], 'res_sai');
    });

    test('full lifecycle: occupied -> notice -> reserve -> checkout -> next tenant held -> released', () async {
      await startNotice();
      await reserveNext();
      expect((await bed('bed_101_a'))['status'], 'vacating');
      await dbService.vacateResident(residentId: 'res_sai', bedId: 'bed_101_a');
      expect((await bed('bed_101_a'))['status'], 'advance hold');
      await dbService.releaseBedHold('bed_101_a');
      final b = await bed('bed_101_a');
      expect(b['status'], 'available');
      expect(b['hold_name'], isNull);
      expect(b['resident_id'], isNull);
    });
  });
}
