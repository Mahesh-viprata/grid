import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/pages/bed_matrix_page.dart';
import 'package:hostelgrid/features/dues_collections/presentation/bloc/dues_bloc.dart';
import 'package:hostelgrid/features/dues_collections/presentation/pages/dues_page.dart';

/// End-to-end (real pages + real in-memory SQLite) check of the owner's scenario:
/// 15-day part payment, remaining ₹5,000 visible in Bed Matrix, then a ₹5,000
/// owner discount that closes the balance.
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
          await db.delete('dues');
          await db.update('residents', {'balance_due': 0.0});
          await db.insert('residents', {
            'id': 'res_flow',
            'name': 'Flow Resident',
            'phone': '9000000009',
            'bed_id': 'bed_102_a',
            'room_id': 'room_102',
            'admission_date': '2026-10-05',
            'monthly_rent': 10000.0,
            'security_deposit': 0.0,
            'balance_due': 10000.0,
          });
          await db.update('beds', {'status': 'occupied', 'resident_id': 'res_flow'}, where: 'id = ?', whereArgs: ['bed_102_a']);
          await db.insert('dues', {
            'id': 'due_flow',
            'resident_id': 'res_flow',
            'resident_name': 'Flow Resident',
            'room_number': '102',
            'bed_label': '102-A',
            'amount': 10000.0,
            // far-future due_date => no late fine regardless of when the test runs
            'due_date': '2099-01-01',
            'status': 'pending',
            'start_date': '2026-10-05',
            'end_date': '2026-11-04',
            'bill_type': 'monthly_rent',
            'month_label': 'October 2026 Rent',
          });
        },
      ),
    );

    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(
        () => DatabaseService(database: db, clock: () => DateTime(2026, 10, 10)),
      );
    }
    await initDependencies();
  });

  setUp(() {
    if (sl.isRegistered<BedMatrixBloc>()) sl.unregister<BedMatrixBloc>();
    sl.registerLazySingleton<BedMatrixBloc>(() => BedMatrixBloc(getRoomsWithBeds: sl(), updateBedStatus: sl()));
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) await sl<DatabaseService>().close();
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Dues page: 15-Day tenure collects ₹5,000, paid record shows 15 days, ₹5,000 balance stays pending', (tester) async {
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

    expect(find.text('Flow Resident'), findsOneWidget);
    expect(find.text('Base ₹10,000'), findsOneWidget);
    expect(find.text('05-10-2026 – 04-11-2026'), findsOneWidget);

    await tester.tap(find.text('Collect'));
    await settle(tester);

    expect(find.text('Billing cycle: 05-10-2026 → 04-11-2026'), findsOneWidget);
    await tester.tap(find.byKey(const Key('collect_tenure_15')));
    await tester.pump();
    expect(find.text('Covers: 05-10-2026 → 19-10-2026 (15 days)'), findsOneWidget);
    expect(find.text('Balance after this payment: ₹5000 (20-10-2026 → 04-11-2026)'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('collect_submit_button')));
    await tester.tap(find.byKey(const Key('collect_submit_button')));
    await settle(tester);

    // DB truth
    await tester.runAsync(() async {
      final paid = (await db.query('dues', where: "id = 'due_flow'")).first;
      expect(paid['status'], 'paid');
      expect(paid['amount'], 5000.0);
      expect(paid['end_date'], '2026-10-19');
      final pending = await db.query('dues', where: "status != 'paid'");
      expect(pending.length, 1);
      expect(pending.first['amount'], 5000.0);
      final res = (await db.query('residents', where: "id = 'res_flow'")).first;
      expect(res['balance_due'], 5000.0);
    });

    // Unpaid tab: only the ₹5,000 balance, with its remaining period
    expect(find.text('Balance ₹5,000'), findsOneWidget);
    expect(find.text('20-10-2026 – 04-11-2026'), findsOneWidget);
    expect(find.text('October 2026 Rent (15 days) (Balance)'), findsNothing);
    expect(find.text('October 2026 Rent (Balance)'), findsOneWidget);

    // Paid tab: 15-day period, ₹5,000 collected
    await tester.ensureVisible(find.textContaining('Paid ('));
    await tester.pump();
    await tester.tap(find.textContaining('Paid ('));
    await settle(tester);
    expect(find.text('05-10-2026 – 19-10-2026'), findsOneWidget);
    expect(find.text('Collected ₹5,000'), findsOneWidget);
    expect(find.text('October 2026 Rent (15 days)'), findsOneWidget);
  });

  testWidgets('Bed Matrix: shows Payable ₹5,000 + part-paid details, then a ₹5,000 discount closes the balance', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BedMatrixPage())));
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    await tester.tap(find.text('102-A'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('bedSheetResidentProfile')), findsOneWidget);
    expect(find.text('Flow Resident'), findsWidgets);
    expect(find.text('₹10,000'), findsWidgets); // monthly rent
    expect(find.text('₹5,000'), findsWidgets); // payable
    expect(find.text('Part Paid · Balance ₹5,000'), findsOneWidget);
    expect(find.text('Rent Paid'), findsNothing);
    expect(find.text('Paid Till'), findsOneWidget);
    expect(find.text('19-10-2026'), findsOneWidget);
    expect(find.text('Balance From'), findsOneWidget);
    expect(find.text('20-10-2026'), findsOneWidget);
    expect(find.text('Discount Given'), findsNothing);

    // Collect Rent → shared form for the ₹5,000 balance; owner waives all of it.
    await tester.tap(find.text('Collect Rent'));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    expect(find.text('Collect Rent: Flow Resident'), findsOneWidget);
    expect(find.text('Billing cycle: 20-10-2026 → 04-11-2026'), findsOneWidget);
    expect(find.byKey(const Key('collect_balance_note')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('collect_discount_field')), '5000');
    await tester.pump();
    expect(find.text('Discount applied: ₹5000'), findsOneWidget);
    expect(find.text('Fully settled — no balance pending.'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('collect_submit_button')));
      await Future.delayed(const Duration(milliseconds: 700));
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 600)));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      final closed = (await db.query('dues', where: "bill_type = 'monthly_balance'")).first;
      expect(closed['status'], 'paid');
      expect(closed['discount'], 5000.0);
      expect(closed['amount'], 0.0);
      final res = (await db.query('residents', where: "id = 'res_flow'")).first;
      expect(res['balance_due'], 0.0);
    });

    // Reopen the sheet: Payable ₹0, Rent Paid, discount shown, paid till 4 Nov.
    await tester.tap(find.text('102-A'));
    await tester.pumpAndSettle();
    expect(find.text('Rent Paid'), findsOneWidget);
    expect(find.text('₹0'), findsOneWidget);
    expect(find.text('Discount Given'), findsOneWidget);
    expect(find.text('₹5,000'), findsOneWidget); // discount value only (payable is ₹0 now)
    expect(find.text('Paid Till'), findsOneWidget);
    expect(find.text('04-11-2026'), findsOneWidget);
    expect(find.text('Balance From'), findsNothing);
  });
}
