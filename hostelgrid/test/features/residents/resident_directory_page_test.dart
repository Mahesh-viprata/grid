import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/residents/presentation/pages/resident_directory_page.dart';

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

  testWidgets('ResidentDirectoryPage: lists seeded residents with search and WhatsApp action', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: ResidentDirectoryPage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify AppBar and Counts
    expect(find.text('Resident Directory'), findsOneWidget);
    expect(find.textContaining('Active Residents'), findsOneWidget);

    // Verify Seeded Residents are displayed: Rahul Sharma, Vikram Patel, Sneha Reddy
    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('Vikram Patel'), findsOneWidget);
    expect(find.text('Sneha Reddy'), findsOneWidget);

    // Verify WhatsApp button is present
    expect(find.text('WhatsApp'), findsWidgets);

    // Test Search input filtering
    final searchField = find.byType(TextField);
    await tester.enterText(searchField, 'Rahul');
    await tester.pump();

    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('Sneha Reddy'), findsNothing);

    // Clear search
    await tester.enterText(searchField, '');
    await tester.pump();

    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('Sneha Reddy'), findsOneWidget);
  });
}
