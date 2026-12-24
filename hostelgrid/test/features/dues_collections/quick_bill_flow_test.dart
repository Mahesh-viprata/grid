import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/utils/app_date.dart';
import 'package:hostelgrid/core/utils/rent_cycle.dart';
import 'package:hostelgrid/features/dues_collections/presentation/bloc/dues_bloc.dart';
import 'package:hostelgrid/features/dues_collections/presentation/pages/dues_page.dart';

/// Quick billing ("+ Bill") on the Dues page, driven through the real sheet
/// against a real in-memory SQLite database.
void main() {
  late Database db;

  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    SharedPreferences.setMockInitialValues({'is_setup_completed': true});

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

    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: db));
    }
    await initDependencies();
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) await sl<DatabaseService>().close();
  });

  // Asha Rao joined 10 days ago, so her first cycle (already billed and paid)
  // still covers today. Dues load auto-creates any *missed* cycle, so seeding
  // relative to today keeps the data stable whichever day the test runs.
  final today = RentCycle.dateOnly(DateTime.now());
  final admission = RentCycle.addDays(today, -10);
  final billedEnd = RentCycle.cycleEnd(admission, 0);
  final nextStart = RentCycle.addDays(billedEnd, 1);
  final nextEnd = RentCycle.cycleEnd(admission, 1);
  String iso(DateTime d) => RentCycle.fmt(d);
  String shown(DateTime d) => AppDate.display(RentCycle.fmt(d));

  /// Asha Rao sleeps in bed 102-A, pays ₹9,000/month and has one *paid* rent
  /// bill for her first cycle, so the next unbilled cycle is cycle #2.
  Future<void> seedAsha(WidgetTester tester) async {
    await tester.runAsync(() async {
      await db.delete('dues');
      await db.delete('residents');
      await db.update('beds', {'status': 'vacant', 'resident_id': null});
      await db.insert('residents', {
        'id': 'res_asha',
        'name': 'Asha Rao',
        'phone': '9000000011',
        'bed_id': 'bed_102_a',
        'room_id': 'room_102',
        'admission_date': iso(admission),
        'monthly_rent': 9000.0,
        'security_deposit': 0.0,
        'balance_due': 0.0,
      });
      await db.update(
        'beds',
        {'status': 'occupied', 'resident_id': 'res_asha'},
        where: 'id = ?',
        whereArgs: ['bed_102_a'],
      );
      await db.insert('dues', {
        'id': 'due_asha_jan',
        'resident_id': 'res_asha',
        'resident_name': 'Asha Rao',
        'room_number': '102',
        'bed_label': '102-A',
        'amount': 9000.0,
        'due_date': iso(admission),
        'status': 'paid',
        'paid_date': iso(admission),
        'payment_mode': 'UPI',
        'start_date': iso(admission),
        'end_date': iso(billedEnd),
        'bill_type': 'monthly_rent',
        'month_label': 'First cycle rent',
      });
    });
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> pumpDues(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      await tester.pumpWidget(
        BlocProvider<DuesBloc>.value(
          value: sl<DuesBloc>()..add(const LoadDues()),
          child: const MaterialApp(home: DuesPage()),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await settle(tester);
  }

  Future<void> openBillSheet(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Bill'));
    await tester.tap(find.text('Bill'));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('➕ Create Due / Rent Bill').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('➕ Create Due / Rent Bill'), findsOneWidget);
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const Key('bill_generate_button')));
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('bill_generate_button')));
      await Future.delayed(const Duration(milliseconds: 700));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
  }

  Future<List<Map<String, Object?>>> billsOf(WidgetTester tester, {String where = '1 = 1'}) async {
    late List<Map<String, Object?>> rows;
    await tester.runAsync(() async {
      rows = await db.query('dues', where: "id != 'due_asha_jan' AND ($where)");
    });
    return rows;
  }

  testWidgets('Monthly Rent defaults to the next unbilled cycle, real room/bed, and updates the balance', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    // Real location of the resident, not a hard-coded 101 / A.
    expect(find.text('Room 102 • Bed 102-A'), findsOneWidget);
    // Rent pre-filled, period is the cycle right after the one already billed.
    expect(tester.widget<TextFormField>(find.byKey(const Key('bill_amount_field'))).controller!.text, '9000');
    expect(find.byKey(ValueKey('start_${iso(nextStart)}')), findsOneWidget);
    expect(find.byKey(ValueKey('end_${iso(nextEnd)}')), findsOneWidget);
    expect(find.text(shown(nextStart)), findsWidgets);

    await submit(tester);

    final bills = await billsOf(tester);
    expect(bills.length, 1);
    final bill = bills.single;
    expect(bill['resident_id'], 'res_asha');
    expect(bill['room_number'], '102');
    expect(bill['bed_label'], '102-A');
    expect(bill['bill_type'], 'monthly_rent');
    expect(bill['status'], 'pending');
    expect(bill['amount'], 9000.0);
    expect(bill['start_date'], iso(nextStart));
    expect(bill['end_date'], iso(nextEnd));

    await tester.runAsync(() async {
      final res = (await db.query('residents', where: "id = 'res_asha'")).single;
      expect(res['balance_due'], 9000.0);
    });
    expect(find.text('➕ Create Due / Rent Bill'), findsNothing, reason: 'sheet closes on success');
    expect(find.textContaining('Bill record generated for Asha Rao'), findsOneWidget);
  });

  testWidgets('Empty or zero amount is refused inline and nothing is saved', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    await tester.enterText(find.byKey(const Key('bill_amount_field')), '');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('bill_generate_button')));
    await tester.tap(find.byKey(const Key('bill_generate_button')));
    await tester.pump();
    expect(find.byKey(const Key('bill_form_error')), findsOneWidget);
    expect(find.text('Enter a bill amount greater than ₹0.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('bill_amount_field')), '0');
    await tester.pump();
    // typing clears the old message
    expect(find.byKey(const Key('bill_form_error')), findsNothing);
    await tester.tap(find.byKey(const Key('bill_generate_button')));
    await tester.pump();
    expect(find.text('Enter a bill amount greater than ₹0.'), findsOneWidget);

    // sheet is still open and no bill was written
    expect(find.text('➕ Create Due / Rent Bill'), findsOneWidget);
    expect((await billsOf(tester)).isEmpty, isTrue);
  });

  testWidgets('A Monthly Rent period that overlaps an existing rent bill is blocked', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    // Move the start date back to the joining day, inside the already-billed cycle.
    await tester.ensureVisible(find.byKey(ValueKey('start_${iso(nextStart)}')));
    await tester.tap(find.byKey(ValueKey('start_${iso(nextStart)}')));
    await tester.pumpAndSettle();
    final monthsBack = (nextStart.year * 12 + nextStart.month) - (admission.year * 12 + admission.month);
    for (var i = 0; i < monthsBack; i++) {
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('${admission.day}'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('start_${iso(admission)}')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('bill_generate_button')));
    await tester.tap(find.byKey(const Key('bill_generate_button')));
    await tester.pump();

    expect(find.byKey(const Key('bill_form_error')), findsOneWidget);
    expect(
      find.textContaining('A rent bill already covers ${shown(admission)} to ${shown(billedEnd)}'),
      findsOneWidget,
    );
    expect((await billsOf(tester)).isEmpty, isTrue);
  });

  testWidgets('Day-wise stay stores days, rate and a non-negative discount', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    await tester.tap(find.byKey(const Key('bill_type_daywise')));
    await tester.pump();
    // Default daily rate = ₹9000 / 30
    expect(tester.widget<TextFormField>(find.byKey(const Key('bill_daily_rate_field'))).controller!.text, '300');
    expect(find.text('Duration: 1 Day(s)'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('bill_daily_rate_field')), '400');
    await tester.pump();
    expect(tester.widget<TextFormField>(find.byKey(const Key('bill_amount_field'))).controller!.text, '400');

    // Owner gives a ₹150 discount by lowering the total.
    await tester.enterText(find.byKey(const Key('bill_amount_field')), '250');
    await tester.pump();
    expect(find.textContaining('₹150 discount applied'), findsOneWidget);

    await submit(tester);

    final bill = (await billsOf(tester)).single;
    expect(bill['bill_type'], 'day_wise');
    expect(bill['stay_days'], 1);
    expect(bill['daily_rate'], 400.0);
    expect(bill['amount'], 250.0);
    expect(bill['discount'], 150.0);
    expect(bill['room_number'], '102');
  });

  testWidgets('Day-wise total above the standard price never stores a negative discount', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    await tester.tap(find.byKey(const Key('bill_type_daywise')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('bill_amount_field')), '500');
    await tester.pump();
    expect(find.textContaining('discount applied'), findsNothing);

    await submit(tester);

    final bill = (await billsOf(tester)).single;
    expect(bill['amount'], 500.0);
    expect(((bill['discount'] as num?) ?? 0).toDouble(), 0.0);
  });

  testWidgets('Custom bill is saved as a pending custom due', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    await tester.tap(find.byKey(const Key('bill_type_custom')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('bill_amount_field')), '1500');
    await tester.pump();

    await submit(tester);

    final bill = (await billsOf(tester)).single;
    expect(bill['bill_type'], 'custom');
    expect(bill['status'], 'pending');
    expect(bill['amount'], 1500.0);
    await tester.runAsync(() async {
      final res = (await db.query('residents', where: "id = 'res_asha'")).single;
      expect(res['balance_due'], 1500.0);
    });
  });

  testWidgets('Already-paid bill is stored as paid and leaves the balance at zero', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    await tester.tap(find.byKey(const Key('bill_type_custom')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('bill_amount_field')), '700');
    await tester.ensureVisible(find.byKey(const Key('bill_already_paid_toggle')));
    await tester.tap(find.byKey(const Key('bill_already_paid_toggle')));
    await tester.pump();
    expect(find.text('Payment Received On *'), findsOneWidget);

    await submit(tester);

    final bill = (await billsOf(tester)).single;
    expect(bill['status'], 'paid');
    expect(bill['paid_date'], isNotNull);
    expect(bill['payment_mode'], 'UPI');
    await tester.runAsync(() async {
      final res = (await db.query('residents', where: "id = 'res_asha'")).single;
      expect(res['balance_due'], 0.0);
    });
  });

  testWidgets('Double-tapping Generate creates exactly one bill', (tester) async {
    await seedAsha(tester);
    await pumpDues(tester);
    await openBillSheet(tester);

    await tester.tap(find.byKey(const Key('bill_type_custom')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('bill_amount_field')), '900');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('bill_generate_button')));

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('bill_generate_button')));
      await tester.pump();
      // A second tap while saving must be ignored (button is disabled).
      await tester.tap(find.byKey(const Key('bill_generate_button')), warnIfMissed: false);
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 800));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    expect((await billsOf(tester)).length, 1);
  });

  testWidgets('With no residents the sheet does not open and the owner is told why', (tester) async {
    await seedAsha(tester);
    await tester.runAsync(() async {
      await db.delete('dues');
      await db.update('beds', {'status': 'vacant', 'resident_id': null});
      await db.delete('residents');
    });
    await pumpDues(tester);

    await tester.ensureVisible(find.text('Bill'));
    await tester.tap(find.text('Bill'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    expect(find.text('➕ Create Due / Rent Bill'), findsNothing);
    expect(find.text('No residents registered yet to create a bill for.'), findsOneWidget);
  });
}
