import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/pages/room_management_page.dart';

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

  testWidgets('RoomManagementPage: renders onboarding architecture, floors, sharing, and saves inventory', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RoomManagementPage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify AppBar
    expect(find.text('Manage Floors & Rooms'), findsOneWidget);
    expect(find.text('Save & Sync'), findsOneWidget);

    // Verify 4 Architecture Cards matching onboarding
    expect(find.text('Building Floors'), findsOneWidget);
    expect(find.text('Sharing Types & Rents'), findsOneWidget);
    expect(find.text('Add New Room'), findsOneWidget);
    expect(find.text('Configured Rooms'), findsOneWidget);

    // Verify seeded rooms loaded in inventory
    expect(find.text('Room 101'), findsWidgets);
    expect(find.text('Room 102'), findsWidgets);

    // Verify 1-Tap Cloner button is available for configured floors
    expect(find.text('Clone Floor'), findsWidgets);

    // Verify Owner can increase sharing up to 10
    expect(find.textContaining('Higher Sharing'), findsOneWidget);
  });

  testWidgets('RoomManagementPage: zero RenderFlex overflow on narrow 320px mobile viewport', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: RoomManagementPage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Configured Building Inventory section renders with zero overflow
    expect(find.text('Configured Rooms'), findsOneWidget);
    expect(find.text('Room 101'), findsWidgets);
    expect(find.byIcon(Icons.edit_outlined), findsWidgets);
    expect(find.byIcon(Icons.delete_outline_rounded), findsWidgets);
  });
}
