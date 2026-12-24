import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/widgets/phone_form_field.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/pages/bed_matrix_page.dart';

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);
DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Real pages + real in-memory SQLite. Proves the owner can no longer lose
/// resident data from the "Change Bed Status" chips.
void main() {
  late Database raw;
  late DatabaseService dbService;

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
    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => dbService);
    }
    await initDependencies();
  });

  setUp(() {
    if (sl.isRegistered<BedMatrixBloc>()) sl.unregister<BedMatrixBloc>();
    sl.registerLazySingleton<BedMatrixBloc>(
      () => BedMatrixBloc(getRoomsWithBeds: sl(), updateBedStatus: sl()),
    );
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) await sl<DatabaseService>().close();
  });

  // --------------------------------------------------------------- helpers

  /// Sai (101-A) is occupied: deposit 3000, one pending bill of 1000.
  /// 102-A is vacant. Notice period is 15 days unless a test changes it.
  Future<void> seed(WidgetTester tester) async {
    await tester.runAsync(() async {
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
      await raw.update('properties', {'notice_period_days': 15});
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
        'bill_type': 'custom',
      });
    });
  }

  Future<void> startNotice(WidgetTester tester, {int days = 5}) async {
    await tester.runAsync(() => dbService.startVacatingNotice(
          residentId: 'res_sai',
          bedId: 'bed_101_a',
          noticeDate: _today(),
          departureDate: _today().add(Duration(days: days)),
        ));
  }

  Future<void> reserveNext(WidgetTester tester, {String bedId = 'bed_101_a'}) async {
    await tester.runAsync(() => dbService.setBedAdvanceHold(
          bedId: bedId,
          holdName: 'Ravi Kumar',
          holdPhone: '9876543210',
          holdDate: '2026-12-01',
          holdToken: 2000,
        ));
  }

  Future<void> pumpMatrix(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: BedMatrixPage())),
      GoRoute(
        path: '/admission',
        builder: (_, state) => Scaffold(
          body: Text(
            'ADMISSION bed=${state.uri.queryParameters['bedId']} name=${state.uri.queryParameters['name'] ?? ''}',
          ),
        ),
      ),
    ]);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
  }

  /// Lets real sqflite I/O finish, then settles animations.
  Future<void> settle(WidgetTester tester, {int ms = 700}) async {
    await tester.runAsync(() => Future.delayed(Duration(milliseconds: ms)));
    await tester.pumpAndSettle();
  }

  /// Polls (real time) until [cond] holds or [maxMs] elapses, then settles.
  Future<void> waitFor(WidgetTester tester, bool Function() cond, {int maxMs = 8000}) async {
    var waited = 0;
    while (!cond() && waited < maxMs) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 50));
      waited += 200;
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitForFinder(WidgetTester tester, Finder f) =>
      waitFor(tester, () => f.evaluate().isNotEmpty);

  Future<void> waitForGone(WidgetTester tester, Finder f) =>
      waitFor(tester, () => f.evaluate().isEmpty);

  /// Lets in-flight bloc reloads (dues/dashboard) finish so no timer is left pending.
  Future<void> drain(WidgetTester tester) async {
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 1200)));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> openSheet(WidgetTester tester, String bedLabel) async {
    await tester.tap(find.text(bedLabel));
    await tester.pumpAndSettle();
  }

  Future<void> tapChip(WidgetTester tester, String key) async {
    final chip = find.byKey(ValueKey('bed_status_chip_$key'));
    await tester.ensureVisible(chip);
    await tester.tap(chip);
    await settle(tester);
  }

  Future<void> tapKey(WidgetTester tester, String key, {int ms = 500}) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await settle(tester, ms: ms);
  }

  Future<Map<String, Object?>> bedRow(WidgetTester tester, String id) async {
    late Map<String, Object?> row;
    await tester.runAsync(() async {
      row = (await raw.query('beds', where: 'id = ?', whereArgs: [id])).single;
    });
    return row;
  }

  Future<Map<String, Object?>> residentRow(WidgetTester tester, String id) async {
    late Map<String, Object?> row;
    await tester.runAsync(() async {
      row = (await raw.query('residents', where: 'id = ?', whereArgs: [id])).single;
    });
    return row;
  }

  Future<List<Map<String, Object?>>> duesOf(WidgetTester tester, String residentId) async {
    late List<Map<String, Object?>> rows;
    await tester.runAsync(() async {
      rows = await raw.query('dues', where: 'resident_id = ?', whereArgs: [residentId]);
    });
    return rows;
  }

  // ------------------------------------------------------- occupied bed

  group('OCCUPIED bed (Sai, 101-A)', () {
    testWidgets('"Vacant" chip opens the vacate flow and NEVER wipes the resident', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'vacant');

      expect(find.byKey(const ValueKey('vacate_dialog')), findsOneWidget);
      expect(find.text('Vacate Bed?'), findsOneWidget);

      await tapKey(tester, 'vacate_cancel_button');

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'occupied');
      expect(bed['resident_id'], 'res_sai');
      expect((await residentRow(tester, 'res_sai'))['name'], 'Sai Harshith');
      expect((await duesOf(tester, 'res_sai')).single['status'], 'pending');
    });

    testWidgets('"Advance Hold" chip is blocked with a clear reason and changes nothing', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'advance_hold');

      expect(find.byKey(const ValueKey('status_blocked_dialog')), findsOneWidget);
      expect(find.textContaining('Start a vacating notice first'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'occupied');
      expect(bed['resident_id'], 'res_sai');
      expect(bed['hold_name'], isNull);
    });

    testWidgets('"Occupied" chip on an occupied bed does nothing', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'occupied');

      expect(find.byKey(const ValueKey('vacate_dialog')), findsNothing);
      expect(find.byKey(const ValueKey('status_blocked_dialog')), findsNothing);
      expect((await bedRow(tester, 'bed_101_a'))['status'], 'occupied');
    });

    testWidgets('"Vacating" chip starts the HOSTEL\'s notice period (10 days here), with dates', (tester) async {
      await seed(tester);
      await tester.runAsync(() => raw.update('properties', {'notice_period_days': 10}));
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'vacating');

      expect(find.byKey(const ValueKey('vacate_dialog')), findsOneWidget);
      expect(find.text('Start 10-Day Notice'), findsOneWidget);

      await tapKey(tester, 'start_notice_button');

      final bed = await bedRow(tester, 'bed_101_a');
      final res = await residentRow(tester, 'res_sai');
      expect(bed['status'], 'vacating');
      expect(bed['resident_id'], 'res_sai');
      expect(res['notice_date'], _iso(_today()));
      expect(res['departure_date'], _iso(_today().add(const Duration(days: 10))));

      // The matrix card now tells the owner when the resident leaves.
      await waitForFinder(tester, find.byKey(const ValueKey('bed-card-departure')));
      expect(find.byKey(const ValueKey('bed-card-departure')), findsOneWidget);
      expect(find.textContaining('in 10 days'), findsWidgets);
      await drain(tester);
    });

    testWidgets('Instant Checkout goes through the settlement sheet and settles deposit, dues and refund', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      final vacateBtn = find.text('Vacate Bed');
      await tester.ensureVisible(vacateBtn);
      await tester.tap(vacateBtn);
      await settle(tester);

      expect(find.byKey(const ValueKey('vacate_dialog')), findsOneWidget);
      await tapKey(tester, 'instant_checkout_button');

      // Settlement sheet: deposit 3000 - dues 1000 = refund 2000.
      await waitForFinder(tester, find.text('Checkout & Settlement Sheet'));
      expect(find.text('Checkout & Settlement Sheet'), findsOneWidget);
      expect(find.text('+ ₹3000'), findsOneWidget);
      expect(find.text('- ₹1000'), findsOneWidget);
      expect(find.text('Net Refund to Resident'), findsOneWidget);
      expect(find.text('₹2000'), findsOneWidget);
      // Nothing has been freed yet.
      expect((await bedRow(tester, 'bed_101_a'))['status'], 'occupied');

      await tapKey(tester, 'confirm-settlement-btn', ms: 700);

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'available');
      expect(bed['resident_id'], isNull);
      final dues = await duesOf(tester, 'res_sai');
      expect(dues.where((d) => d['status'] != 'paid'), isEmpty);
      expect(dues.any((d) => d['bill_type'] == 'refund' && d['amount'] == 2000.0), isTrue);
      expect((await residentRow(tester, 'res_sai'))['balance_due'], 0.0);
      await waitForFinder(tester, find.textContaining('Bed 101-A is now Vacant'));
      expect(find.textContaining('Bed 101-A is now Vacant'), findsOneWidget);
    });

    testWidgets('closing the settlement sheet cancels the checkout - the bed stays occupied', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'vacant');
      await tapKey(tester, 'instant_checkout_button');
      await waitForFinder(tester, find.text('Checkout & Settlement Sheet'));
      expect(find.text('Checkout & Settlement Sheet'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await settle(tester);

      expect((await bedRow(tester, 'bed_101_a'))['status'], 'occupied');
      expect((await bedRow(tester, 'bed_101_a'))['resident_id'], 'res_sai');
    });
  });

  // --------------------------------------------------------- vacant bed

  group('VACANT bed (102-A)', () {
    testWidgets('"Occupied" chip opens the admission form - no phantom occupied bed is written', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '102-A');
      await tapChip(tester, 'occupied');

      expect(find.textContaining('ADMISSION bed=bed_102_a'), findsOneWidget);
      final bed = await bedRow(tester, 'bed_102_a');
      expect(bed['status'], 'available');
      expect(bed['resident_id'], isNull);
    });

    testWidgets('"Vacating" chip is blocked: there is no resident to vacate', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '102-A');
      await tapChip(tester, 'vacating');

      expect(find.byKey(const ValueKey('status_blocked_dialog')), findsOneWidget);
      expect(find.textContaining('no resident to vacate'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect((await bedRow(tester, 'bed_102_a'))['status'], 'available');
    });
  });

  // ------------------------------------------------------- vacating bed

  group('VACATING bed (Sai on notice)', () {
    testWidgets('the card and sheet say when the resident leaves; "Occupied" chip cancels the notice after confirming', (tester) async {
      await seed(tester);
      await startNotice(tester, days: 5);
      await pumpMatrix(tester);

      await waitForFinder(tester, find.byKey(const ValueKey('bed-card-departure')));
      expect(find.byKey(const ValueKey('bed-card-departure')), findsOneWidget);
      expect(find.textContaining('in 5 days'), findsOneWidget);

      await openSheet(tester, '101-A');
      expect(find.textContaining('Sai Harshith vacating'), findsOneWidget);

      await tapChip(tester, 'occupied');
      expect(find.byKey(const ValueKey('cancel_notice_dialog')), findsOneWidget);
      // Nothing changes until the owner confirms.
      expect((await bedRow(tester, 'bed_101_a'))['status'], 'vacating');

      await tapKey(tester, 'confirm_cancel_notice_button');

      final bed = await bedRow(tester, 'bed_101_a');
      final res = await residentRow(tester, 'res_sai');
      expect(bed['status'], 'occupied');
      expect(bed['resident_id'], 'res_sai');
      expect(res['notice_date'], isNull);
      expect(res['departure_date'], isNull);
    });

    testWidgets('"Vacant" chip opens the settlement sheet (not a silent free); confirming frees the bed', (tester) async {
      await seed(tester);
      await startNotice(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'vacant');

      // No silent free: the owner first sees the notice dialog, then the settlement sheet.
      expect(find.byKey(const ValueKey('vacating_dialog')), findsOneWidget);
      expect((await bedRow(tester, 'bed_101_a'))['status'], 'vacating');
      await tapKey(tester, 'complete_checkout_button');
      await waitForFinder(tester, find.text('Checkout & Settlement Sheet'));
      expect(find.text('Checkout & Settlement Sheet'), findsOneWidget);
      expect((await bedRow(tester, 'bed_101_a'))['status'], 'vacating');

      await tapKey(tester, 'confirm-settlement-btn', ms: 700);

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'available');
      expect(bed['resident_id'], isNull);
      await waitForFinder(tester, find.textContaining('Bed 101-A is now Vacant'));
      expect(find.textContaining('Bed 101-A is now Vacant'), findsOneWidget);
    });

    testWidgets('the Vacate button on a vacating bed offers Cancel Notice and Complete Checkout', (tester) async {
      await seed(tester);
      await startNotice(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      final btn = find.text('Finalize Checkout');
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await settle(tester);

      expect(find.byKey(const ValueKey('vacating_dialog')), findsOneWidget);
      expect(find.byKey(const ValueKey('cancel_notice_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('complete_checkout_button')), findsOneWidget);
      expect(find.textContaining('Leaves'), findsWidgets);
    });

    testWidgets('"Reserve for Next Tenant" books the bed while the resident stays until checkout', (tester) async {
      await seed(tester);
      await startNotice(tester, days: 5);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapKey(tester, 'reserve_next_tenant_button');

      expect(find.text('Reserve Bed 101-A for Next Tenant'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextFormField, 'Prospective Resident Name *'), 'Ravi Kumar');
      await tester.enterText(
        find.descendant(of: find.byType(PhoneFormField), matching: find.byType(TextFormField)),
        '9876543210',
      );
      await tester.tap(find.text('Save Advance Hold'));
      await settle(tester, ms: 600);

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'vacating');
      expect(bed['resident_id'], 'res_sai');
      expect(bed['hold_name'], 'Ravi Kumar');
      // Default move-in is the day after the resident leaves.
      expect(bed['hold_date'], _iso(_today().add(const Duration(days: 6))));
      await waitForFinder(tester, find.byKey(const ValueKey('bed-card-next-tenant')));
      expect(find.byKey(const ValueKey('bed-card-next-tenant')), findsOneWidget);
    });
  });

  // -------------------------- vacating bed that already has a new booking

  group('VACATING bed with the NEXT TENANT booked', () {
    testWidgets('shows ONE clear message (leaves on X, next: Y) instead of mixing vacating and occupied/booked', (tester) async {
      await seed(tester);
      await startNotice(tester, days: 5);
      await reserveNext(tester);
      await pumpMatrix(tester);

      // Card
      await waitForFinder(tester, find.byKey(const ValueKey('bed-card-departure')));
      expect(find.byKey(const ValueKey('bed-card-departure')), findsOneWidget);
      await waitForFinder(tester, find.byKey(const ValueKey('bed-card-next-tenant')));
      expect(find.byKey(const ValueKey('bed-card-next-tenant')), findsOneWidget);
      expect(find.text('Next: Ravi Kumar'), findsOneWidget);
      // Bed card itself should not show Advance Hold (legend strip still has 'Advance Hold')
      expect(find.descendant(of: find.byKey(const ValueKey('bed-card-next-tenant')), matching: find.text('Advance Hold')), findsNothing);

      // Sheet
      await openSheet(tester, '101-A');
      expect(find.byKey(const ValueKey('next_tenant_card')), findsOneWidget);
      expect(find.text('Next Tenant Booked'), findsOneWidget);
      expect(find.textContaining('Sai Harshith vacating'), findsOneWidget);
      expect(find.textContaining('Next: Ravi Kumar'), findsWidgets);
      expect(find.textContaining('Occupied by'), findsNothing);
      // The old "Advance Hold Booking Active" panel is not shown for a bed that still has its resident.
      expect(find.text('Advance Hold Booking Active'), findsNothing);
    });

    testWidgets('checkout hands the bed to the next tenant (advance hold) instead of losing the booking', (tester) async {
      await seed(tester);
      await startNotice(tester);
      await reserveNext(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'vacant');
      expect(find.byKey(const ValueKey('vacating_dialog')), findsOneWidget);
      await tapKey(tester, 'complete_checkout_button');
      await waitForFinder(tester, find.text('Checkout & Settlement Sheet'));
      expect(find.text('Checkout & Settlement Sheet'), findsOneWidget);
      await tapKey(tester, 'confirm-settlement-btn', ms: 700);

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'advance hold');
      expect(bed['resident_id'], isNull);
      expect(bed['hold_name'], 'Ravi Kumar');
      await waitForFinder(tester, find.textContaining('reserved for Ravi Kumar'));
      expect(find.textContaining('reserved for Ravi Kumar'), findsOneWidget);
      // Card now shows the booking as a plain advance hold.
      await waitForFinder(tester, find.text('Advance Hold'));
      expect(find.text('Advance Hold'), findsWidgets);
      await waitForGone(tester, find.byKey(const ValueKey('bed-card-departure')));
      expect(find.byKey(const ValueKey('bed-card-departure')), findsNothing);
    });

    testWidgets('cancelling the notice warns about the booking and removes it', (tester) async {
      await seed(tester);
      await startNotice(tester);
      await reserveNext(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapChip(tester, 'occupied');

      expect(find.byKey(const ValueKey('cancel_notice_dialog')), findsOneWidget);
      expect(find.textContaining('Ravi Kumar'), findsWidgets);
      await tapKey(tester, 'confirm_cancel_notice_button');

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'occupied');
      expect(bed['resident_id'], 'res_sai');
      expect(bed['hold_name'], isNull);
    });

    testWidgets('"Cancel Booking" removes only the booking - Sai stays on notice', (tester) async {
      await seed(tester);
      await startNotice(tester);
      await reserveNext(tester);
      await pumpMatrix(tester);

      await openSheet(tester, '101-A');
      await tapKey(tester, 'cancel_reservation_button');
      await tapKey(tester, 'confirm_release_hold_button');

      final bed = await bedRow(tester, 'bed_101_a');
      expect(bed['status'], 'vacating');
      expect(bed['resident_id'], 'res_sai');
      expect(bed['hold_name'], isNull);
      await waitForGone(tester, find.byKey(const ValueKey('bed-card-next-tenant')));
      expect(find.byKey(const ValueKey('bed-card-next-tenant')), findsNothing);
    });
  });

  // ------------------------------------------------------------ hold bed

  group('ADVANCE HOLD bed (102-A booked for Ravi)', () {
    testWidgets('"Vacant" chip releases the hold after confirmation', (tester) async {
      await seed(tester);
      await reserveNext(tester, bedId: 'bed_102_a');
      await pumpMatrix(tester);

      await openSheet(tester, '102-A');
      await tapChip(tester, 'vacant');
      expect(find.text('Release Hold on Bed 102-A?'), findsOneWidget);
      // Not released until confirmed.
      expect((await bedRow(tester, 'bed_102_a'))['status'], 'advance hold');

      await tapKey(tester, 'confirm_release_hold_button');

      final bed = await bedRow(tester, 'bed_102_a');
      expect(bed['status'], 'available');
      expect(bed['hold_name'], isNull);
    });

    testWidgets('"Occupied" chip converts the booking: admission form opens pre-filled', (tester) async {
      await seed(tester);
      await reserveNext(tester, bedId: 'bed_102_a');
      await pumpMatrix(tester);

      await openSheet(tester, '102-A');
      await tapChip(tester, 'occupied');

      expect(find.textContaining('ADMISSION bed=bed_102_a name=Ravi Kumar'), findsOneWidget);
      // Still just a booking until the admission is actually saved.
      expect((await bedRow(tester, 'bed_102_a'))['status'], 'advance hold');
    });

    testWidgets('"Vacating" chip on a hold bed is blocked', (tester) async {
      await seed(tester);
      await reserveNext(tester, bedId: 'bed_102_a');
      await pumpMatrix(tester);

      await openSheet(tester, '102-A');
      await tapChip(tester, 'vacating');

      expect(find.byKey(const ValueKey('status_blocked_dialog')), findsOneWidget);
      expect((await bedRow(tester, 'bed_102_a'))['status'], 'advance hold');
    });
  });
}
