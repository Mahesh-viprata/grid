import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/vacating/presentation/pages/vacating_pipeline_page.dart';

Future<void> _pumpPage(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(const MaterialApp(home: VacatingPipelinePage()));
    await Future.delayed(const Duration(milliseconds: 500));
  });
  await tester.pump();
}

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

  group('Vacating Turnover Projection UI Tests', () {
    testWidgets('renders turnover projection card with 7d, 15d, 30d horizon chips and stats', (tester) async {
      final db = sl<DatabaseService>();
      final now = DateTime.now();

      // Seed 1 vacating bed departing in 5 days
      await tester.runAsync(() async {
        await db.startVacatingNotice(
          residentId: 'res_2',
          bedId: 'bed_101_b',
          noticeDate: now,
          departureDate: now.add(const Duration(days: 5)),
        );

        // Seed 1 advance hold arriving in 3 days
        final database = await db.database;
        await database.update(
          'beds',
          {
            'status': 'advance hold',
            'hold_name': 'Karthik Rao',
            'hold_phone': '9123456789',
            'hold_date': now.add(const Duration(days: 3)).toIso8601String(),
            'hold_token': 2500.0,
          },
          where: 'id = ?',
          whereArgs: ['bed_102_b'],
        );
      });

      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      // Verify header and horizon chips
      expect(find.text('Turnover Projection'), findsOneWidget);
      expect(find.byKey(const ValueKey('turnover-chip-7d')), findsOneWidget);
      expect(find.byKey(const ValueKey('turnover-chip-15d')), findsOneWidget);
      expect(find.byKey(const ValueKey('turnover-chip-30d')), findsOneWidget);

      // Verify 3-stat container displays exits, move-ins, and net inventory
      expect(find.text('Exits (Outflows)'), findsOneWidget);
      expect(find.text('Move-Ins (Inflows)'), findsOneWidget);
      expect(find.text('Net Change'), findsOneWidget);
      expect(find.text('1 Beds'), findsWidgets); // 1 exit and 1 move-in
      expect(find.text('0 Beds'), findsOneWidget); // Net change: 1 - 1 = 0

      // Verify detailed rows
      expect(find.textContaining('Upcoming Vacancies'), findsOneWidget);
      expect(find.textContaining('Vikram Patel'), findsWidgets);
      expect(find.textContaining('Scheduled Advance Move-Ins'), findsOneWidget);
      expect(find.textContaining('Karthik Rao'), findsOneWidget);
      expect(find.textContaining('₹2500 secured'), findsOneWidget);

      // Test horizon chip tap
      await tester.tap(find.byKey(const ValueKey('turnover-chip-7d')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
    });
  });
}
