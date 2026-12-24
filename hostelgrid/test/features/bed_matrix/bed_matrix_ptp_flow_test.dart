import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/bed_matrix/domain/entities/bed.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import 'package:hostelgrid/features/bed_matrix/presentation/pages/bed_matrix_page.dart';

String _two(int n) => n.toString().padLeft(2, '0');
String _stamp(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)} ${_two(d.hour)}:${_two(d.minute)}';

void main() {
  group('Bed.isPtpSnoozedAt', () {
    Bed bedWith(String? ptp) => Bed(
          id: 'b',
          roomId: 'r',
          bedLabel: '1-A',
          status: 'occupied',
          residentName: 'X',
          balanceDue: 1000,
          ptpDate: ptp,
        );

    final now = DateTime(2026, 10, 10, 12, 0);

    test('a promise later today / in the future snoozes the alert', () {
      expect(bedWith(_stamp(DateTime(2026, 10, 10, 17, 0))).isPtpSnoozedAt(now), isTrue);
      expect(bedWith(_stamp(DateTime(2026, 10, 15, 9, 0))).isPtpSnoozedAt(now), isTrue);
    });

    test('a lapsed promise no longer mutes the alert', () {
      expect(bedWith(_stamp(DateTime(2026, 10, 10, 11, 59))).isPtpSnoozedAt(now), isFalse);
      expect(bedWith(_stamp(DateTime(2026, 10, 1, 17, 0))).isPtpSnoozedAt(now), isFalse);
    });

    test('a date-only promise counts until the end of that day', () {
      expect(bedWith('2026-10-10').isPtpSnoozedAt(now), isTrue);
      expect(bedWith('2026-10-09').isPtpSnoozedAt(now), isFalse);
    });

    test('empty, missing or garbage values are not a promise', () {
      expect(bedWith(null).isPtpSnoozedAt(now), isFalse);
      expect(bedWith('').isPtpSnoozedAt(now), isFalse);
      expect(bedWith('   ').isPtpSnoozedAt(now), isFalse);
      expect(bedWith('next friday').isPtpSnoozedAt(now), isFalse);
    });
  });

  group('Bed Matrix PTP flow (real pages + in-memory SQLite)', () {
    late Database db;

    setUpAll(() async {
      await sl.reset();
      TestWidgetsFlutterBinding.ensureInitialized();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'is_setup_completed': true});

      db = await databaseFactory.openDatabase(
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

    setUp(() {
      if (sl.isRegistered<BedMatrixBloc>()) sl.unregister<BedMatrixBloc>();
      sl.registerLazySingleton<BedMatrixBloc>(
        () => BedMatrixBloc(getRoomsWithBeds: sl(), updateBedStatus: sl()),
      );
    });

    tearDownAll(() async {
      if (sl.isRegistered<DatabaseService>()) await sl<DatabaseService>().close();
    });

    /// Sai (101-A) owes two unpaid bills; Venkat (101-B) owes nothing.
    /// [ptp] optionally pre-sets a promise on Sai's bills.
    Future<void> seed(WidgetTester tester, {String? ptp}) async {
      await tester.runAsync(() async {
        await db.delete('dues');
        await db.delete('residents');
        await db.update('beds', {'status': 'vacant', 'resident_id': null});
        await db.insert('residents', {
          'id': 'res_sai',
          'name': 'Sai Harshith',
          'phone': '7013240357',
          'bed_id': 'bed_101_a',
          'room_id': 'room_101',
          'admission_date': '2026-08-12',
          'monthly_rent': 5500.0,
          'security_deposit': 0.0,
          'balance_due': 7500.0,
        });
        await db.update('beds', {'status': 'occupied', 'resident_id': 'res_sai'},
            where: 'id = ?', whereArgs: ['bed_101_a']);
        await db.insert('residents', {
          'id': 'res_venkat',
          'name': 'Venkatesh R',
          'phone': '9123456781',
          'bed_id': 'bed_101_b',
          'room_id': 'room_101',
          'admission_date': '2026-07-01',
          'monthly_rent': 7000.0,
          'security_deposit': 0.0,
          'balance_due': 0.0,
        });
        await db.update('beds', {'status': 'occupied', 'resident_id': 'res_venkat'},
            where: 'id = ?', whereArgs: ['bed_101_b']);
        for (final (id, amount) in [('due_sai_1', 5500.0), ('due_sai_2', 2000.0)]) {
          await db.insert('dues', {
            'id': id,
            'resident_id': 'res_sai',
            'resident_name': 'Sai Harshith',
            'room_number': '101',
            'bed_label': '101-A',
            'amount': amount,
            'due_date': '2026-08-14',
            'status': 'pending',
            'bill_type': 'custom',
            'ptp_date': ptp,
            'ptp_notes': ptp == null ? null : 'Salary on Friday',
          });
        }
      });
    }

    Future<void> pumpMatrix(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 2600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() async {
        await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BedMatrixPage())));
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pump();
    }

    Future<void> openPtp(WidgetTester tester, String bedLabel, Finder button) async {
      await tester.tap(find.text(bedLabel));
      await tester.pumpAndSettle();
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    Future<List<Map<String, Object?>>> duesOf(WidgetTester tester, String residentId) async {
      late List<Map<String, Object?>> rows;
      await tester.runAsync(() async {
        rows = await db.query('dues', where: 'resident_id = ?', whereArgs: [residentId]);
      });
      return rows;
    }

    testWidgets('Resident with no pending dues: no dialog, no phantom due is invented', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openPtp(tester, '101-B', find.textContaining('Set PTP Promise'));

      expect(find.textContaining('Set PTP: Venkatesh R'), findsNothing);
      expect(find.textContaining('has no pending dues'), findsOneWidget);
      expect((await duesOf(tester, 'res_venkat')).isEmpty, isTrue);
    });

    testWidgets('Confirm saves the promise on every unpaid bill, with no pre-filled notes', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openPtp(tester, '101-A', find.textContaining('Set PTP Promise'));

      expect(find.textContaining('Set PTP: Sai Harshith'), findsOneWidget);
      expect(find.byKey(const Key('ptp_past_warning')), findsNothing);
      expect(find.byKey(const Key('ptp_clear_button')), findsNothing);
      // Notes start empty (no fabricated "Salary credit..." text).
      final notes = tester.widget<TextField>(find.widgetWithText(TextField, 'PTP Reason / Notes'));
      expect(notes.controller!.text, isEmpty);

      await tester.enterText(find.widgetWithText(TextField, 'PTP Reason / Notes'), 'Salary on Friday');
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('ptp_confirm_button')));
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pumpAndSettle();

      final rows = await duesOf(tester, 'res_sai');
      expect(rows.length, 2);
      for (final r in rows) {
        final when = DateTime.parse((r['ptp_date'] as String).replaceFirst(' ', 'T'));
        expect(when.isAfter(DateTime.now()), isTrue, reason: 'promise is in the future');
        expect(r['ptp_notes'], 'Salary on Friday');
        expect(r['reminder_notified'], 0);
        expect(r['status'], 'pending');
      }
      expect(find.textContaining('PTP scheduled for Sai Harshith'), findsOneWidget);
    });

    testWidgets('Quick-pick chips change the date and a live promise can be edited', (tester) async {
      await seed(tester);
      await pumpMatrix(tester);

      await openPtp(tester, '101-A', find.textContaining('Set PTP Promise'));
      await tester.tap(find.text('+3 Days (5 PM)'));
      await tester.pump();
      final expected = DateTime.now().add(const Duration(days: 3));
      expect(
        find.textContaining('${_two(expected.day)}-${_two(expected.month)}-${expected.year}'),
        findsWidgets,
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('ptp_confirm_button')));
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pumpAndSettle();

      final stamp = '${expected.year}-${_two(expected.month)}-${_two(expected.day)} 17:00';
      for (final r in await duesOf(tester, 'res_sai')) {
        expect(r['ptp_date'], stamp);
      }
    });

    testWidgets('A live promise shows "PTP Active", offers Update and Clear, and Clear removes it everywhere', (tester) async {
      final future = DateTime.now().add(const Duration(days: 2));
      await seed(tester, ptp: _stamp(DateTime(future.year, future.month, future.day, 17)));
      await pumpMatrix(tester);

      await openPtp(tester, '101-A', find.textContaining('PTP Active'));

      expect(find.text('Update PTP & Snooze Alert'), findsOneWidget);
      expect(find.byKey(const Key('ptp_clear_button')), findsOneWidget);
      // Existing notes are kept for editing.
      final notes = tester.widget<TextField>(find.widgetWithText(TextField, 'PTP Reason / Notes'));
      expect(notes.controller!.text, 'Salary on Friday');

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('ptp_clear_button')));
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pumpAndSettle();

      for (final r in await duesOf(tester, 'res_sai')) {
        expect((r['ptp_date'] as String?) ?? '', isEmpty);
        expect((r['ptp_notes'] as String?) ?? '', isEmpty);
      }
      expect(find.textContaining('PTP cleared for Sai Harshith'), findsOneWidget);
    });

    testWidgets('A lapsed promise no longer hides the due alert dot or shows PTP Active', (tester) async {
      await seed(tester, ptp: '2026-01-01 17:00');
      await pumpMatrix(tester);

      expect(find.byKey(const ValueKey('bed-due-alert-dot')), findsWidgets);

      await tester.tap(find.text('101-A'));
      await tester.pumpAndSettle();
      expect(find.textContaining('PTP Active'), findsNothing);
      expect(find.textContaining('Set PTP Promise'), findsOneWidget);
    });
  });
}
