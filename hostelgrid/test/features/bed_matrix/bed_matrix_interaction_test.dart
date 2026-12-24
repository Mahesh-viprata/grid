import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/app.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';

void main() {
  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    SharedPreferences.setMockInitialValues({
      'is_setup_completed': true,
      'has_seen_walkthrough': true,
      'is_logged_in': true,
    });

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

  testWidgets('BedMatrix: opens occupied bed sheet with resident info and actions, and vacant bed sheet with admit walk-in', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const HostelGridApp(initialLocation: '/'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Navigate to Bed Matrix
    await tester.runAsync(() async {
      await tester.tap(find.text('Bed Matrix'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Verify Bed Matrix Screen renders Room 101 and Room 102
    expect(find.text('Room 101'), findsOneWidget);
    expect(find.text('101-A'), findsOneWidget);

    // Bed 101-A is seeded as Occupied by Rahul Sharma
    final occupiedBedChip = find.text('101-A');
    await tester.tap(occupiedBedChip);
    await tester.pumpAndSettle();

    // Verify Occupied Bed Details Bottom Sheet
    expect(find.text('Bed 101-A'), findsWidgets);
    expect(find.textContaining('Occupied by Rahul Sharma'), findsOneWidget);
    expect(find.text('Collect Rent'), findsOneWidget);
    expect(find.text('Vacate Bed'), findsOneWidget);

    // Close the sheet
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Bed 102-A is seeded as Available (Vacant) in Room 102
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pumpAndSettle();

    expect(find.text('102-A'), findsOneWidget);
    final vacantBedChip = find.text('102-A');
    await tester.tap(vacantBedChip);
    await tester.pumpAndSettle();

    // Verify Vacant Bed Details Bottom Sheet
    expect(find.textContaining('Vacant & Ready for Allocation'), findsOneWidget);
    expect(find.text('Admit Resident to this Bed'), findsOneWidget);

    // Tap Admit Resident to open Walk-in Admission dialog
    await tester.tap(find.text('Admit Resident to this Bed'));
    await tester.pumpAndSettle();

    expect(find.text('Admit to Bed 102-A'), findsOneWidget);
    expect(find.text('Already Amount Paid'), findsOneWidget);

    // Enter resident details
    await tester.enterText(find.widgetWithText(TextFormField, 'Resident Full Name *'), 'Sai Charan');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone Number (10 digits) *'), '9876543210');
    await tester.enterText(find.widgetWithText(TextFormField, 'Monthly Rent (₹) *'), '6500');

    // Submit admission
    await tester.runAsync(() async {
      await tester.tap(find.text('Admit Resident'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    // Verify bed is now occupied by Sai Charan in real-time
    expect(find.text('Sai Charan admitted to Bed 102-A!'), findsOneWidget);
    expect(find.text('Sai Charan'), findsOneWidget);

    // Dismiss SnackBar and tap the newly admitted bed 102-A
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).hideCurrentSnackBar();
    await tester.pumpAndSettle();

    await tester.tap(find.text('102-A'));
    await tester.pumpAndSettle();

    // Verify sheet now shows occupied by Sai Charan
    expect(find.textContaining('Occupied by Sai Charan'), findsOneWidget);

    // Tap Vacate Bed button (the dialog reads the hostel's notice period first).
    await tester.runAsync(() async {
      await tester.tap(find.text('Vacate Bed'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();

    // Vacate dialog: notice period or instant checkout. Nothing is freed yet.
    expect(find.byKey(const ValueKey('vacate_dialog')), findsOneWidget);
    expect(find.text('Vacate Bed?'), findsOneWidget);

    // Instant checkout always goes through the settlement sheet (deposit / dues).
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

    // Verify bed is freed and now vacant
    expect(find.textContaining('Bed 102-A is now Vacant'), findsOneWidget);
    expect(find.text('Sai Charan'), findsNothing);
  });
}
