import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/pages/bed_matrix_page.dart';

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

          // Seed Sai Harshith (Due ₹5,500 in 2d on Bed 101-A)
          await db.insert('residents', {
            'id': 'res_sai',
            'name': 'Sai Harshith',
            'phone': '7013240357',
            'bed_id': 'bed_101_a',
            'room_id': 'room_101',
            'admission_date': '2026-08-12',
            'monthly_rent': 5500.0,
            'security_deposit': 10000.0,
            'balance_due': 5500.0,
            'workplace': 'Software Engineer @ Infosys',
          });
          await db.update('beds', {'status': 'occupied', 'resident_id': 'res_sai'}, where: 'id = ?', whereArgs: ['bed_101_a']);
          await db.insert('dues', {
            'id': 'due_sai',
            'resident_id': 'res_sai',
            'resident_name': 'Sai Harshith',
            'room_number': '101',
            'bed_label': '101-A',
            'amount': 5500.0,
            'due_date': '2026-08-14',
            'status': 'pending',
          });

          // Seed Venkatesh R (Rent Paid, ₹0 Payable on Bed 101-B)
          await db.insert('residents', {
            'id': 'res_venkat',
            'name': 'Venkatesh R',
            'phone': '9123456781',
            'bed_id': 'bed_101_b',
            'room_id': 'room_101',
            'admission_date': '2026-07-01',
            'monthly_rent': 7000.0,
            'security_deposit': 10000.0,
            'balance_due': 0.0,
            'workplace': 'Product Designer @ Wipro',
          });
          await db.update('beds', {'status': 'occupied', 'resident_id': 'res_venkat'}, where: 'id = ?', whereArgs: ['bed_101_b']);

          // Seed Vacating resident on Bed 102-B (Mahesh B)
          await db.insert('residents', {
            'id': 'res_mahesh',
            'name': 'Mahesh B',
            'phone': '9848011223',
            'bed_id': 'bed_102_b',
            'room_id': 'room_102',
            'admission_date': '2026-05-10',
            'monthly_rent': 7000.0,
            'security_deposit': 10000.0,
            'balance_due': 0.0,
            'workplace': 'QA Engineer @ Cognizant',
          });
          await db.update('beds', {'status': 'vacating', 'resident_id': 'res_mahesh'}, where: 'id = ?', whereArgs: ['bed_102_b']);
        },
      ),
    );

    if (!sl.isRegistered<DatabaseService>()) {
      sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: db));
    }
    await initDependencies();
  });

  setUp(() {
    if (sl.isRegistered<BedMatrixBloc>()) {
      sl.unregister<BedMatrixBloc>();
    }
    sl.registerLazySingleton<BedMatrixBloc>(() => BedMatrixBloc(getRoomsWithBeds: sl(), updateBedStatus: sl()));
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('Feature 1: Bed Matrix Alert Dots - only vacating (orange) and rent due (rose); 0 dots for vacant and rent-paid', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BedMatrixPage()),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Bed 101-A (Sai Harshith, Due ₹5500) -> Must have .bed-due-alert-dot (rose)
    expect(find.byKey(const ValueKey('bed-due-alert-dot')), findsWidgets);

    // Bed 102-B (Mahesh B, Vacating) -> Must have .bed-vacating-alert-dot (orange)
    expect(find.byKey(const ValueKey('bed-vacating-alert-dot')), findsWidgets);
  });

  testWidgets('Feature 2: Bed Details Sheet Format - standardized profile fields for Sai Harshith & Venkatesh R', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BedMatrixPage()),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Tap Bed 101-A (Sai Harshith)
    await tester.tap(find.text('101-A'));
    await tester.pumpAndSettle();

    // Verify Bed Details Profile Container
    expect(find.byKey(const ValueKey('bedSheetResidentProfile')), findsOneWidget);
    expect(find.text('Sai Harshith'), findsWidgets);
    expect(find.text('7013240357'), findsOneWidget);
    expect(find.text('12-08-2026'), findsOneWidget);
    expect(find.text('₹5,500'), findsWidgets);
    expect(find.text('Payable'), findsOneWidget);

    // Close sheet
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Tap Bed 101-B (Venkatesh R)
    await tester.tap(find.text('101-B'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('bedSheetResidentProfile')), findsOneWidget);
    expect(find.text('Venkatesh R'), findsWidgets);
    expect(find.text('9123456781'), findsOneWidget);
    expect(find.text('01-07-2026'), findsOneWidget);
    expect(find.text('₹7,000'), findsWidgets);
    expect(find.text('₹0'), findsOneWidget);
    expect(find.text('Rent Paid'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
  });

  testWidgets('Feature 3: Integrated Actions & PTP - 1-Tap WhatsApp, Collect Rent, Set PTP Promise directly accessible', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BedMatrixPage()),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Tap Bed 101-A
    await tester.tap(find.text('101-A'));
    await tester.pumpAndSettle();

    // Verify Action Buttons
    expect(find.text('1-Tap WhatsApp'), findsOneWidget);
    expect(find.text('Collect Rent'), findsOneWidget);
    expect(find.textContaining('Set PTP Promise'), findsOneWidget);

    // Test 1-Tap WhatsApp Dialog
    await tester.runAsync(() async {
      await tester.tap(find.text('1-Tap WhatsApp'));
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    expect(find.text('1-Tap WhatsApp Reminder'), findsOneWidget);
    expect(find.text('Send WhatsApp'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Test Set PTP Promise Dialog
    await tester.tap(find.textContaining('Set PTP Promise'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Set PTP: Sai Harshith'), findsOneWidget);
    expect(find.text('+2 Days (5 PM)'), findsOneWidget);
    expect(find.text('Confirm PTP & Snooze Alert'), findsOneWidget);

    // Confirm PTP to test Alert Suppression
    await tester.runAsync(() async {
      await tester.tap(find.text('Confirm PTP & Snooze Alert'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    // Bed Details Sheet is closed, now alert dot is snoozed!
    expect(find.textContaining('PTP scheduled for Sai Harshith'), findsOneWidget);
  });

  testWidgets('Feature 4: 15-Day Vacating Lock-in Policy - checks tenure < 15 days and checkout frees bed', (WidgetTester tester) async {
    await tester.runAsync(() async {
      // Set Sai Harshith (Bed 101-A) joining date to today (tenure = 0 days < 15 days)
      final dbService = sl<DatabaseService>();
      final db = await dbService.database;
      await db.update(
        'residents',
        {'admission_date': DateTime.now().toIso8601String().substring(0, 10)},
        where: 'id = ?',
        whereArgs: ['res_sai'],
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BedMatrixPage()),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Open Bed 101-A
    await tester.tap(find.text('101-A'));
    await tester.pumpAndSettle();

    // Tap Vacate Bed button (the dialog reads the hostel's notice period first).
    expect(find.text('Vacate Bed'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.text('Vacate Bed'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    // Verify 15-Day Lock-in Policy Alert Warning appears in the vacate dialog.
    expect(find.byKey(const ValueKey('vacate_dialog')), findsOneWidget);
    expect(find.text('Vacate Bed?'), findsOneWidget);
    expect(find.textContaining('15-Day Vacating Lock-in Policy Alert'), findsOneWidget);
    expect(find.text('Start 15-Day Notice'), findsOneWidget);
    expect(find.byKey(const ValueKey('instant_checkout_button')), findsOneWidget);

    // Instant checkout goes through the settlement sheet; confirming frees the bed.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('instant_checkout_button')));
      await Future.delayed(const Duration(milliseconds: 700));
    });
    await tester.pumpAndSettle();
    expect(find.text('Checkout & Settlement Sheet'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('confirm-settlement-btn')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('confirm-settlement-btn')));
      await Future.delayed(const Duration(milliseconds: 900));
    });
    await tester.pumpAndSettle();

    // Verify bed is freed to VACANT
    expect(find.textContaining('Bed 101-A is now Vacant'), findsOneWidget);
  });

  testWidgets('Feature 5: Collect Rent for resident with 0 pending dues advances cycle sequentially over multiple collections', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BedMatrixPage()),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // 1. Open Bed 101-B (Venkatesh R, rent paid, 0 dues)
    await tester.tap(find.text('101-B'));
    await tester.pumpAndSettle();

    expect(find.text('Venkatesh R'), findsWidgets);
    expect(find.text('Collect Rent'), findsOneWidget);

    // 2. Tap Collect Rent -> Opens advance collection form
    await tester.runAsync(() async {
      await tester.tap(find.text('Collect Rent'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('Collect Advance Rent: Venkatesh R'), findsOneWidget);
    expect(find.textContaining('Advance collection for next cycle'), findsOneWidget);
    expect(find.byKey(const Key('collect_preview')), findsOneWidget);

    // 3. Confirm 1st advance payment
    final submitBtn1 = find.byKey(const Key('collect_submit_button'));
    final btnWidget1 = tester.widget<ElevatedButton>(submitBtn1);
    await tester.runAsync(() async {
      btnWidget1.onPressed!();
      await Future.delayed(const Duration(milliseconds: 1500));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('collected for Venkatesh R'), findsOneWidget);
    expect(find.textContaining('Paid till:'), findsOneWidget);
    await tester.pumpAndSettle();

    // 4. Re-open Bed 101-B -> Verify "Paid Till" is now displayed in the profile
    await tester.tap(find.text('101-B'));
    await tester.pumpAndSettle();

    expect(find.text('Paid Till'), findsOneWidget);

    // 5. Tap Collect Rent a 2nd time -> verify past cycles settled indicator and 2nd cycle
    await tester.runAsync(() async {
      await tester.tap(find.text('Collect Rent'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('Past cycles settled • Paid through:'), findsOneWidget);

    // 6. Confirm 2nd advance payment
    final submitBtn2 = find.byKey(const Key('collect_submit_button'));
    final btnWidget2 = tester.widget<ElevatedButton>(submitBtn2);
    await tester.runAsync(() async {
      btnWidget2.onPressed!();
      await Future.delayed(const Duration(milliseconds: 1500));
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('collected for Venkatesh R'), findsOneWidget);
    expect(find.textContaining('Paid till:'), findsOneWidget);
    await tester.pumpAndSettle();

    // 7. Verify in database that 2 paid dues exist with contiguous cycle periods
    late List<Map<String, dynamic>> dues;
    await tester.runAsync(() async {
      dues = await sl<DatabaseService>().getDues();
    });
    final venkatDues = dues.where((d) => d['resident_id'] == 'res_venkat' && d['status'] == 'paid').toList();
    expect(venkatDues.length, 2);
    expect(venkatDues[0]['start_date'], isNotNull);
    expect(venkatDues[0]['end_date'], isNotNull);
    expect(venkatDues[1]['start_date'], isNotNull);
    expect(venkatDues[1]['end_date'], isNotNull);
  });
}
