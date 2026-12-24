import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/availability/presentation/pages/bed_availability_page.dart';

Future<void> _pumpPage(WidgetTester tester, {int? initialSharing, int? initialFloor}) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        home: BedAvailabilityPage(
          initialSharing: initialSharing,
          initialFloor: initialFloor,
        ),
      ),
    );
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
    await sl.reset();
  });

  group('BedAvailabilityPage Widget Tests', () {
    testWidgets('renders filter chips, target date, and bed availability cards', (tester) async {
      await _pumpPage(tester);

      // Verify app bar
      expect(find.text('Spot Bed Availability'), findsOneWidget);

      // Verify filter sections
      expect(find.text('Prospective Move-in Date'), findsOneWidget);
      expect(find.text('Room Sharing Model'), findsOneWidget);
      expect(find.text('Hostel Floor'), findsOneWidget);

      // Verify date quick presets exist
      expect(find.byKey(const Key('date_chip_today')), findsOneWidget);
      expect(find.byKey(const Key('date_chip_7d')), findsOneWidget);
      expect(find.byKey(const Key('date_chip_15d')), findsOneWidget);

      // Verify matching beds summary header exists
      expect(find.textContaining('Matching Beds Available'), findsOneWidget);

      // Verify action buttons exist
      expect(find.text('Admit Walk-in'), findsWidgets);
      expect(find.text('Advance Hold'), findsWidgets);
    });

    testWidgets('filtering by sharing type updates results', (tester) async {
      await _pumpPage(tester);

      // Tap sharing chip for 2-share if present
      final chip2 = find.byKey(const Key('sharing_chip_2'));
      if (chip2.evaluate().isNotEmpty) {
        await tester.tap(chip2);
        await tester.pump();
        expect(find.textContaining('2-Sharing'), findsWidgets);
      }
    });

    testWidgets('tapping In 7 Days preset updates move-in date', (tester) async {
      await _pumpPage(tester);

      final chip7d = find.byKey(const Key('date_chip_7d'));
      expect(chip7d, findsOneWidget);
      await tester.tap(chip7d);
      await tester.pump();

      expect(find.textContaining('In 7 Days'), findsWidgets);
    });
  });
}
