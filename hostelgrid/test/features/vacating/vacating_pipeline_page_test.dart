import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/vacating/domain/vacating_eligibility.dart';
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

  group('VacatingEligibility rules', () {
    final today = DateTime(2026, 10, 5);

    test('under 15 days is not eligible', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 9, 28),
        today: today,
        deposit: 10000,
        dues: 0,
      );
      expect(r.verdict, VacatingVerdict.notEligible);
      expect(r.tenureDays, 7);
    });

    test('15+ days with no dues is eligible with full refund', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 9, 20),
        today: today,
        deposit: 10000,
        dues: 0,
      );
      expect(r.verdict, VacatingVerdict.eligible);
      expect(r.netRefund, 10000);
    });

    test('pending dues make it conditional and reduce refund', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 1, 1),
        today: today,
        deposit: 10000,
        dues: 6500,
      );
      expect(r.verdict, VacatingVerdict.conditional);
      expect(r.netRefund, 3500);
    });

    test('short running notice makes it conditional', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 1, 1),
        today: today,
        deposit: 10000,
        dues: 0,
        noticeDate: today,
        departureDate: today.add(const Duration(days: 8)),
      );
      expect(r.verdict, VacatingVerdict.conditional);
    });

    test('owner override makes short notice eligible for full refund when no dues', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 1, 1),
        today: today,
        deposit: 10000,
        dues: 0,
        noticeDate: today,
        departureDate: today.add(const Duration(days: 5)), // short notice
        isOwnerOverride: true,
      );
      expect(r.verdict, VacatingVerdict.eligible);
      expect(r.headline, 'Eligible (Owner Override Approved)');
      expect(r.netRefund, 10000);
    });

    test('incident fines are deducted from net refund and make verdict conditional', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 1, 1),
        today: today,
        deposit: 10000,
        dues: 0,
        noticeDate: today,
        departureDate: today.add(const Duration(days: 15)),
        incidentFines: 1200,
      );
      expect(r.verdict, VacatingVerdict.conditional);
      expect(r.netRefund, 8800); // 10000 - 1200
    });
    test('no notice period (0 days): short stay and any notice length are fully eligible', () {
      final r = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 10, 3),
        today: today,
        deposit: 10000,
        dues: 0,
        lockInDays: 0,
        noticePeriodDays: 0,
        noticeDate: today,
        departureDate: today.add(const Duration(days: 1)),
      );
      expect(r.verdict, VacatingVerdict.eligible);
      expect(r.netRefund, 10000);
      expect(r.checks.any((c) => c.label == 'Notice period' && c.passed == true), isTrue);
      expect(r.checks.any((c) => c.label.contains('lock-in') && c.passed == false), isFalse);
    });

    test('custom 5-day notice: 5 days is enough, 3 days is conditional', () {
      final ok = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 1, 1),
        today: today,
        deposit: 10000,
        dues: 0,
        lockInDays: 5,
        noticePeriodDays: 5,
        noticeDate: today,
        departureDate: today.add(const Duration(days: 5)),
      );
      expect(ok.verdict, VacatingVerdict.eligible);

      final short = VacatingEligibility.evaluate(
        joinDate: DateTime(2026, 1, 1),
        today: today,
        deposit: 10000,
        dues: 0,
        lockInDays: 5,
        noticePeriodDays: 5,
        noticeDate: today,
        departureDate: today.add(const Duration(days: 3)),
      );
      expect(short.verdict, VacatingVerdict.conditional);
    });
  });

  group('VacatingPipelinePage', () {
    testWidgets('default list is empty-state when nobody is on notice (no fake demo data)', (tester) async {
      await _pumpPage(tester);

      expect(find.text('15-Day Vacating Pipeline'), findsOneWidget);
      expect(find.text('Zero Residents Currently on Notice'), findsOneWidget);
      expect(find.text('Complete Vacate'), findsNothing);
    });

    testWidgets('default list shows only active vacating residents, no overflow on narrow screen', (tester) async {
      await tester.runAsync(() async {
        await sl<DatabaseService>().startVacatingNotice(
          residentId: 'res_2',
          bedId: 'bed_101_b',
          noticeDate: DateTime.now(),
          departureDate: DateTime.now().add(const Duration(days: 15)),
        );
      });

      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      expect(find.text('Actively Serving 15-Day Notice'), findsOneWidget);
      expect(find.text('1 in Pipeline'), findsOneWidget);
      expect(find.text('Vikram Patel'), findsOneWidget);
      expect(find.text('Rahul Sharma'), findsNothing); // not vacating -> not in default list
      expect(find.text('Eligible (Full Notice Served)'), findsWidgets);
      expect(find.text('Deposit Held'), findsWidgets);
      expect(find.text('Pending Dues'), findsWidgets);
      expect(find.text('Net Refundable'), findsWidgets);
      expect(find.text('Complete Vacate'), findsWidgets);
      expect(find.text('Cancel Notice'), findsWidgets);
      expect(find.text('Clean Record (0 Incident Fines)'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('floor / room / member filters narrow the list and show eligibility', (tester) async {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      // Floor 2 has nobody vacating.
      await tester.tap(find.text('All Floors'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Floor 2').last);
      await tester.pumpAndSettle();
      expect(find.text('No Vacating Residents Match'), findsOneWidget);
      expect(find.text('Sneha Reddy'), findsWidgets); // listed under other residents

      // Floor 1 -> Rahul Sharma (serving no notice, has dues) is eligible w/ conditions.
      await tester.tap(find.text('Floor 2').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Floor 1').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Members'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Rahul Sharma').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('vacating-eligibility-card')), findsOneWidget);
      expect(find.textContaining('Rahul Sharma: Eligible with Conditions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('owner override checkbox updates badge to Eligible (Owner Override Approved)', (tester) async {
      await tester.runAsync(() async {
        await sl<DatabaseService>().startVacatingNotice(
          residentId: 'res_2',
          bedId: 'bed_101_b',
          noticeDate: DateTime.now(),
          departureDate: DateTime.now().add(const Duration(days: 5)), // short notice (5 days)
          isNoticeOverridden: true,
        );
      });

      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      expect(find.text('Eligible (Owner Override Approved)'), findsWidgets);
    });

    testWidgets('unresolved incident fines display audit warning and deduct from advance', (tester) async {
      await tester.runAsync(() async {
        final db = sl<DatabaseService>();
        await db.insertIncident({
          'id': 'inc_test_1',
          'resident_id': 'res_2',
          'resident_name': 'Vikram Patel',
          'room_number': '101',
          'category': 'Damage',
          'severity': 'High',
          'fine_amount': 500.0,
          'notes': 'Broken mirror in bathroom',
          'action_taken': 'Fine Charged',
          'timestamp': DateTime.now().toIso8601String(),
        });
      });

      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      expect(find.textContaining('Unresolved Fines: ₹500 (Deduct from Advance)'), findsWidgets);
      expect(find.text('Unresolved Fines'), findsWidgets);
      expect(find.text('₹500'), findsWidgets);
    });

    testWidgets('dynamic notice_period_days from properties updates appbar and headings', (tester) async {
      await tester.runAsync(() async {
        final db = await sl<DatabaseService>().database;
        await db.update('properties', {'notice_period_days': 10});
      });

      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      expect(find.text('10-Day Vacating Pipeline'), findsOneWidget);
      expect(find.text('Actively Serving 10-Day Notice'), findsOneWidget);
    });

    testWidgets('no notice period (0 days) drops the N-Day wording from the pipeline', (tester) async {
      await tester.runAsync(() async {
        final db = await sl<DatabaseService>().database;
        await db.update('properties', {'notice_period_days': 0});
      });

      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      expect(find.text('Vacating Pipeline'), findsOneWidget);
      expect(find.text('Actively Serving Notice'), findsOneWidget);
      expect(find.textContaining('-Day'), findsNothing);
      expect(find.textContaining('Short Notice Warning'), findsNothing);

      // Restore the 10-day policy the following tests were written against.
      await tester.runAsync(() async {
        final db = await sl<DatabaseService>().database;
        await db.update('properties', {'notice_period_days': 10});
      });
    });

    testWidgets('checkout settlement sheet displays reconciliation ledger and settles bed to available on confirm', (tester) async {
      await tester.runAsync(() async {
        final db = sl<DatabaseService>();
        // Put Vikram Patel back on notice
        await db.startVacatingNotice(
          residentId: 'res_2',
          bedId: 'bed_101_b',
          noticeDate: DateTime.now(),
          departureDate: DateTime.now().add(const Duration(days: 15)),
        );
      });

      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      final vacateBtn2 = find.byKey(const ValueKey('complete-vacate-res_2'));
      expect(vacateBtn2, findsOneWidget);
      await tester.ensureVisible(vacateBtn2);
      await tester.pumpAndSettle();

      // Tap Complete Vacate to open settlement sheet
      await tester.tap(vacateBtn2);
      await tester.pumpAndSettle();

      // Verify settlement sheet contents
      expect(find.text('Checkout & Settlement Sheet'), findsOneWidget);
      expect(find.text('Financial reconciliation & bed release'), findsOneWidget);
      expect(find.text('Vikram Patel'), findsWidgets);
      expect(find.text('Reconciliation Ledger'), findsOneWidget);
      expect(find.text('Security Deposit Held'), findsOneWidget);
      expect(find.text('Pending Rental Dues'), findsOneWidget);
      expect(find.text('Incident Fines / Breaches'), findsOneWidget);
      expect(find.text('Net Refund to Resident'), findsOneWidget);
      expect(find.text('Refund Payment Mode'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Bank Transfer'), findsOneWidget);

      // Select Cash payment mode
      await tester.tap(find.text('Cash'));
      await tester.pumpAndSettle();

      // Tap Complete Checkout & Settle
      await tester.tap(find.byKey(const ValueKey('confirm-settlement-btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.runAsync(() async {
        await Future.delayed(const Duration(milliseconds: 2000));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Verify dialog dismissed and vacating card is removed
      expect(find.text('Checkout & Settlement Sheet'), findsNothing);
      expect(find.text('Complete Vacate'), findsNothing);

      // Verify database state: bed is available, resident balance is 0
      await tester.runAsync(() async {
        final db = await sl<DatabaseService>().database;
        final beds = await db.query('beds', where: 'id = ?', whereArgs: ['bed_101_b']);
        expect(beds.first['status'], 'available');
        expect(beds.first['resident_id'], isNull);

        final res = await db.query('residents', where: 'id = ?', whereArgs: ['res_2']);
        expect(res.first['balance_due'], 0.0);
        expect(res.first['bed_id'], isNull);
        expect(res.first['departure_date'], isNotNull);

        final incidents = await db.query('incidents', where: 'resident_id = ?', whereArgs: ['res_2']);
        for (final inc in incidents) {
          expect(inc['action_taken'], 'Deducted from Deposit at Checkout');
        }
      });
    });

    testWidgets('checkout settlement sheet displays balance to collect when dues exceed deposit', (tester) async {
      await tester.runAsync(() async {
        final db = await sl<DatabaseService>().database;
        // Seed resident with dues > deposit
        await db.update('residents', {
          'security_deposit': 2000.0,
          'balance_due': 5000.0,
          'bed_id': 'bed_101_a',
        }, where: 'id = ?', whereArgs: ['res_1']);
        await sl<DatabaseService>().startVacatingNotice(
          residentId: 'res_1',
          bedId: 'bed_101_a',
          noticeDate: DateTime.now(),
          departureDate: DateTime.now().add(const Duration(days: 15)),
        );
      });

      tester.view.physicalSize = const Size(360, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await _pumpPage(tester);

      final vacateBtn1 = find.byKey(const ValueKey('complete-vacate-res_1'));
      expect(vacateBtn1, findsOneWidget);
      await tester.ensureVisible(vacateBtn1);
      await tester.pumpAndSettle();

      // Open settlement sheet
      await tester.tap(vacateBtn1);
      await tester.pumpAndSettle();

      // Verify Balance to Collect is displayed instead of Refund
      expect(find.text('Balance to Collect from Resident'), findsOneWidget);
      expect(find.text('Collection Payment Mode'), findsOneWidget);
      expect(find.text('₹3000'), findsOneWidget); // 5000 - 2000

      // Complete checkout inside runAsync
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('confirm-settlement-btn')));
        await Future.delayed(const Duration(milliseconds: 800));
      });
      await tester.pump();

      // Verify bed is released to available
      await tester.runAsync(() async {
        final db = await sl<DatabaseService>().database;
        final beds = await db.query('beds', where: 'id = ?', whereArgs: ['bed_101_a']);
        expect(beds.first['status'], 'available');
        expect(beds.first['resident_id'], isNull);
      });
    });
  });
}
