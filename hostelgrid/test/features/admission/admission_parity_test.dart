import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/admission/presentation/pages/walkin_admission_page.dart';
import 'package:hostelgrid/features/dues_collections/presentation/pages/dues_page.dart';
import 'package:hostelgrid/features/dues_collections/presentation/bloc/dues_bloc.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

void main() {
  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({'is_setup_completed': true});

    final db = await databaseFactory.openDatabase(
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
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('Admission: saves separate occupation, company, work_address and updates bed status', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<BedMatrixBloc>.value(value: sl<BedMatrixBloc>()),
            BlocProvider<DuesBloc>.value(value: sl<DuesBloc>()),
          ],
          child: const MaterialApp(
            home: WalkInAdmissionPage(),
          ),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify fields exist
    expect(find.text('Occupation (Optional)'), findsOneWidget);
    expect(find.text('Company / Workplace Name (Optional)'), findsOneWidget);
    expect(find.text('Work / Office Address (Optional)'), findsOneWidget);

    final nameField = find.widgetWithText(TextFormField, 'Full Name *');
    final phoneField = find.widgetWithText(TextFormField, '10-Digit Mobile Number *');
    final occField = find.widgetWithText(TextFormField, 'Occupation (Optional)');
    final compField = find.widgetWithText(TextFormField, 'Company / Workplace Name (Optional)');
    final addrField = find.widgetWithText(TextFormField, 'Work / Office Address (Optional)');

    await tester.enterText(nameField, 'Venkatesh Vanga');
    await tester.enterText(phoneField, '9876543210');
    await tester.enterText(occField, 'Software Engineer');
    await tester.enterText(compField, 'Viprata');
    await tester.enterText(addrField, 'Hyderabad, Miyapur');
    await tester.pump();

    final submitButton = find.text('Admit Resident & Lock Bed');
    await tester.ensureVisible(submitButton);
    await tester.pump();
    await tester.tap(submitButton);
    await tester.pump();

    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 600));
      final db = sl<DatabaseService>();
      final residents = await db.getResidents();
      final venkat = residents.firstWhere((r) => r['name'] == 'Venkatesh Vanga');
      expect(venkat['occupation'], 'Software Engineer');
      expect(venkat['company'], 'Viprata');
      expect(venkat['work_address'], 'Hyderabad, Miyapur');

      // Verify bed status changed to occupied
      final beds = await db.getBeds();
      final allottedBed = beds.firstWhere((b) => b['id'] == venkat['bed_id']);
      expect(allottedBed['status'].toString().toLowerCase(), 'occupied');
      expect(allottedBed['resident_id'], venkat['id']);
    });
    await tester.pump();
  });

  testWidgets('DuesPage: renders Wireframe 4 filter chips, record payment, and card action buttons', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        BlocProvider<DuesBloc>.value(
          value: sl<DuesBloc>()..add(const LoadDues()),
          child: const MaterialApp(
            home: DuesPage(),
          ),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Dues screen elements
    expect(find.text('Dues'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.textContaining('All Unpaid'), findsOneWidget);
    expect(find.textContaining('Overdue ('), findsOneWidget);
    expect(find.textContaining('Upcoming (4d)'), findsOneWidget);
    expect(find.textContaining('PTP Snoozed'), findsOneWidget);
    expect(find.textContaining('Paid'), findsOneWidget);

    // Verify action buttons on unpaid cards
    expect(
      find.text('Remind').evaluate().isNotEmpty ||
          find.text('Notice').evaluate().isNotEmpty,
      isTrue,
    );
    expect(find.text('Collect'), findsWidgets);
    expect(find.text('Set PTP'), findsWidgets);
  });

  test('DatabaseService: PTP commitment and Payment collection persistence', () async {
    final db = sl<DatabaseService>();
    final dues = await db.getDues();
    final firstDue = dues.first;

    // Set PTP
    await db.setPtpCommitment(
      dueId: firstDue['id'],
      ptpDate: '2026-10-10 17:00',
      ptpNotes: 'Salary promised',
    );
    final duesAfterPtp = await db.getDues();
    final updatedDue = duesAfterPtp.firstWhere((d) => d['id'] == firstDue['id']);
    expect(updatedDue['ptp_date'], '2026-10-10 17:00');
    expect(updatedDue['ptp_notes'], 'Salary promised');

    // Record Payment
    await db.recordPayment(
      dueId: firstDue['id'],
      amount: 6500.0,
      paymentMode: 'UPI',
    );
    final duesAfterPay = await db.getDues();
    final paidDue = duesAfterPay.firstWhere((d) => d['id'] == firstDue['id']);
    expect(paidDue['status'], 'paid');
    expect(paidDue['payment_mode'], 'UPI');
  });
}
