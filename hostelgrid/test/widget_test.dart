import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/app.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/router/scaffold_with_nav_bar.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/theme/hg_icons.dart';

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

  testWidgets('HostelGrid app smoke test: renders dashboard, bottom nav bar, and navigates', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const HostelGridApp(initialLocation: '/'));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify Dashboard AppBar
    expect(find.text('HostelGrid'), findsOneWidget);

    // Verify Persistent Floating Modern Dock & 5 Destinations
    expect(find.byType(ScaffoldWithNavBar), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Bed Matrix'), findsOneWidget);
    expect(find.text('Dues'), findsOneWidget);
    expect(find.text('Incidents'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Verify KPI Cards & Quick Actions
    expect(find.text('Total Residents'), findsOneWidget);
    expect(find.text('60s Intake'), findsOneWidget);
    expect(find.text('1-Tap Walk-in Form'), findsOneWidget);
    expect(find.text('Pending Dues'), findsOneWidget);
    expect(find.text('Notice Pipeline'), findsWidgets);

    // Verify Bed Matrix uses Phosphor bed icon
    expect(find.byIcon(HgIcons.bed), findsWidgets);

    // Tap Bed Matrix on Bottom Navigation Bar
    await tester.runAsync(() async {
      await tester.tap(find.text('Bed Matrix'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Verify Bed Matrix Screen
    expect(find.text('Room 101'), findsOneWidget);
    expect(find.text('Room 102'), findsOneWidget);

    // Verify Bed Chips
    expect(find.text('101-A'), findsOneWidget);
    expect(find.text('101-B'), findsOneWidget);

    // Verify Floor Filter Chips
    expect(find.text('Floor 1'), findsOneWidget);
    expect(find.text('Floor 2'), findsOneWidget);
  });
}
