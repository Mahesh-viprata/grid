import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/app.dart';
import 'package:hostelgrid/core/router/app_router.dart';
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

  setUp(() async {
    AppRouter.router.go('/');
  });

  Future<void> pumpDashboard(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const HostelGridApp(initialLocation: '/'));
      for (int i = 0; i < 15; i++) {
        await tester.pump();
        await Future.delayed(const Duration(milliseconds: 200));
        if (find.text('Total Residents').evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();
  }

  testWidgets('Dashboard: tapping Total Residents card opens Resident Directory screen', (WidgetTester tester) async {
    await pumpDashboard(tester);

    // Verify on Dashboard
    expect(find.text('HostelGrid'), findsOneWidget);
    expect(find.text('Total Residents'), findsOneWidget);

    // Tap Total Residents Card
    await tester.tap(find.text('Total Residents'));
    await tester.pump();

    await tester.runAsync(() async {
      for (int i = 0; i < 8; i++) {
        await tester.pump();
        await Future.delayed(const Duration(milliseconds: 150));
        if (find.text('Rahul Sharma').evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();

    // Expect Resident Directory Page opened
    expect(find.text('Resident Directory'), findsWidgets);
    expect(find.text('Rahul Sharma'), findsOneWidget);

    // Pop back to Dashboard
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(find.text('HostelGrid'), findsOneWidget);
  });

  testWidgets('Dashboard: tapping 60s Intake card opens Walk-in Admission screen', (WidgetTester tester) async {
    await pumpDashboard(tester);

    // Tap 60s Intake card
    expect(find.text('60s Intake'), findsOneWidget);
    expect(find.text('1-Tap Walk-in Form'), findsOneWidget);

    await tester.ensureVisible(find.text('60s Intake'));
    await tester.pump();
    await tester.tap(find.text('60s Intake'));
    await tester.pump();

    await tester.runAsync(() async {
      for (int i = 0; i < 8; i++) {
        await tester.pump();
        await Future.delayed(const Duration(milliseconds: 150));
        if (find.text('1. Bed Allotment').evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();

    // Expect 60s Walk-in Admission Page opened
    expect(find.text('60s Walk-in Admission'), findsWidgets);
    expect(find.text('1. Bed Allotment'), findsOneWidget);

    // Pop back to Dashboard
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(find.text('HostelGrid'), findsOneWidget);
  });

  testWidgets('Dashboard: tapping Notice Pipeline card opens Vacating Pipeline screen', (WidgetTester tester) async {
    await pumpDashboard(tester);

    // Find the Notice Pipeline card
    final noticePipelineCards = find.text('Notice Pipeline');
    expect(noticePipelineCards, findsWidgets);

    // Tap the Notice Pipeline KPI Card
    await tester.ensureVisible(noticePipelineCards.last);
    await tester.pump();
    await tester.tap(noticePipelineCards.last);
    await tester.pump();

    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Expect Vacating Pipeline Page opened
    expect(find.text('15-Day Vacating Pipeline'), findsWidgets);

    // Pop back to Dashboard
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(find.text('HostelGrid'), findsOneWidget);
  });

  testWidgets('Dashboard: tapping Spot Availability quick action opens Bed Availability screen', (WidgetTester tester) async {
    await pumpDashboard(tester);

    final spotBtn = find.text('Spot Availability');
    expect(spotBtn, findsOneWidget);

    await tester.tap(spotBtn);
    await tester.pump();

    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Spot Bed Availability'), findsOneWidget);
  });
}
