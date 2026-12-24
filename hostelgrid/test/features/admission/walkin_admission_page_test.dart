import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/admission/presentation/pages/walkin_admission_page.dart';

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
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('WalkInAdmissionPage: selects vacant bed, validates input, and admits resident', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WalkInAdmissionPage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify AppBar and Header
    expect(find.text('60s Walk-in Admission'), findsOneWidget);
    expect(find.text('1. Bed Allotment'), findsOneWidget);
    expect(find.text('2. Resident Details'), findsOneWidget);

    // Form fields
    final nameField = find.widgetWithText(TextFormField, 'Full Name *');
    final phoneField = find.widgetWithText(TextFormField, '10-Digit Mobile Number *');

    expect(nameField, findsOneWidget);
    expect(phoneField, findsOneWidget);

    // Verify Date of Joining, Payment Tenure, and 13 House Rules sign-off
    expect(find.text('Date of Joining *'), findsOneWidget);
    expect(find.text('Payment Tenure'), findsOneWidget);
    expect(find.text('Already Amount Paid'), findsOneWidget);
    expect(find.textContaining('Tenant explicitly acknowledged 13 House Rules'), findsOneWidget);

    // Enter resident details
    await tester.enterText(nameField, 'Arjun Reddy');
    await tester.enterText(phoneField, '9123456780');
    await tester.pump();

    // Check "Already Amount Paid"
    final paidCheckboxFinder = find.widgetWithText(InkWell, 'Already Amount Paid');
    await tester.ensureVisible(paidCheckboxFinder);
    await tester.pump();
    await tester.tap(paidCheckboxFinder);
    await tester.pump();

    expect(find.text('First month rent paid on joining date. No pending due.'), findsOneWidget);

    // Submit admission (✅ Admit Resident & Lock Bed)
    final submitButton = find.text('Admit Resident & Lock Bed');
    expect(submitButton, findsOneWidget);
    await tester.ensureVisible(submitButton);
    await tester.pump();

    await tester.tap(submitButton);
    await tester.pump();

    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 600));
      final db = sl<DatabaseService>();
      final residents = await db.getResidents();
      final arjun = residents.firstWhere((r) => r['name'] == 'Arjun Reddy');
      expect(arjun['balance_due'], 0.0);

      final dues = await db.getDues();
      final arjunDue = dues.firstWhere((d) => d['resident_id'] == arjun['id']);
      expect(arjunDue['status'], 'paid');
    });
    await tester.pump();
  });

  testWidgets('WalkInAdmissionPage: enforces phone numbers starting with 5, 6, 7, 8, 9 with 10 digits', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() async => await tester.binding.setSurfaceSize(null));

    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WalkInAdmissionPage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final nameField = find.widgetWithText(TextFormField, 'Full Name *');
    final phoneField = find.widgetWithText(TextFormField, '10-Digit Mobile Number *');
    final emergencyField = find.widgetWithText(TextFormField, 'Parent / Emergency Contact (Optional)');

    await tester.enterText(nameField, 'Test User');

    // 1. Invalid starting digit on mobile number
    await tester.enterText(phoneField, '1234567890');
    await tester.pump();

    final submitButton = find.text('Admit Resident & Lock Bed');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Mobile number must start with 5, 6, 7, 8, or 9'), findsOneWidget);

    // 2. Invalid emergency phone (starting with 3)
    await tester.enterText(phoneField, '9876543210');
    await tester.enterText(emergencyField, '3456789012');
    await tester.pump();
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Emergency contact must start with 5, 6, 7, 8, or 9'), findsOneWidget);
  });
}
