import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/incidents/domain/incident_helpers.dart';
import 'package:hostelgrid/features/incidents/domain/record_archive.dart';
import 'package:hostelgrid/features/incidents/presentation/pages/incidents_diary_page.dart';
import 'package:hostelgrid/features/vacating/presentation/widgets/checkout_settlement.dart';

Map<String, dynamic> _inc(
  String id, {
  required String ts,
  double fine = 0,
  String? status,
  String? resolvedAt,
  String residentId = 'res_sai',
  String category = 'Smoking / Liquor in Premises (₹500)',
}) => {
  'id': id,
  'resident_id': residentId,
  'resident_name': 'Sai Harshith',
  'room_number': '101',
  'category': category,
  'severity': 'Medium',
  'fine_amount': fine,
  'notes': 'note $id',
  'action_taken': fine > 0 ? '₹${fine.toInt()} Penalty Levied' : 'Verbal Warning',
  'timestamp': ts,
  'status': ?status,
  'resolved_at': ?resolvedAt,
};

Map<String, dynamic> _log(
  String id, {
  required String title,
  required String createdAt,
  String status = 'Open',
  String? resolvedAt,
}) => {
  'id': id,
  'category': 'Plumbing',
  'title': title,
  'floor_number': 1,
  'room_id': 'room_101',
  'room_number': '101',
  'resident_ids': '',
  'resident_name': 'No resident',
  'priority': 'High',
  'status': status,
  'remainder': title,
  'remainder_text': title,
  'remainder_at': null,
  'notes': '',
  'created_at': createdAt,
  'remainder_notified': 0,
  'resolved_at': ?resolvedAt,
};

void main() {
  // ---------------------------------------------------------------------------
  // Pure helpers
  // ---------------------------------------------------------------------------
  group('IncidentStatus / IncidentHelpers', () {
    test('rows without a status (legacy) are Open, so their fine still counts', () {
      expect(IncidentStatus.of({'fine_amount': 100.0}), IncidentStatus.open);
      expect(IncidentStatus.of({'status': ''}), IncidentStatus.open);
      expect(IncidentStatus.of({'status': 'weird'}), IncidentStatus.open);
      expect(IncidentStatus.of({'status': 'resolved'}), IncidentStatus.resolved);
      expect(IncidentStatus.of({'status': 'In Progress'}), IncidentStatus.inProgress);
    });

    test('resolved incident carries NO fine; open and in-progress incidents do', () {
      expect(IncidentHelpers.outstandingFine({'fine_amount': 500.0, 'status': 'Open'}), 500.0);
      expect(IncidentHelpers.outstandingFine({'fine_amount': 500.0, 'status': 'In Progress'}), 500.0);
      expect(IncidentHelpers.outstandingFine({'fine_amount': 500.0, 'status': 'Resolved'}), 0.0);
      expect(IncidentHelpers.outstandingFine({'fine_amount': null}), 0.0);
      // The recorded amount is kept for history.
      expect(IncidentHelpers.recordedFine({'fine_amount': 500.0, 'status': 'Resolved'}), 500.0);
    });

    test('outstandingFineFor / activeCountFor sum only this resident\'s unresolved incidents', () {
      final list = [
        {'resident_id': 'a', 'fine_amount': 500.0, 'status': 'Open'},
        {'resident_id': 'a', 'fine_amount': 300.0, 'status': 'Resolved'},
        {'resident_id': 'a', 'fine_amount': 200.0, 'status': 'In Progress'},
        {'resident_id': 'b', 'fine_amount': 999.0, 'status': 'Open'},
      ];
      expect(IncidentHelpers.outstandingFineFor(list, 'a'), 700.0);
      expect(IncidentHelpers.activeCountFor(list, 'a'), 2);
      expect(IncidentHelpers.outstandingFineFor(list, 'nobody'), 0.0);
    });

    test('month keys / labels', () {
      expect(IncidentHelpers.monthKey('2026-10-02 14:30'), '2026-10');
      expect(IncidentHelpers.monthKey('garbage'), isNull);
      expect(IncidentHelpers.monthKey('2026-13-02 14:30'), isNull);
      expect(IncidentHelpers.monthKey(null), isNull);
      expect(IncidentHelpers.monthLabel('2026-10'), 'October 2026');
      expect(IncidentHelpers.monthLabel('2026-01'), 'January 2026');
      expect(IncidentHelpers.monthShortLabel('2026-09'), 'Sep 2026');
      expect(IncidentHelpers.currentMonthKey(DateTime(2027, 3, 9)), '2027-03');
    });

    test('monthKeys: newest first, always includes the current month', () {
      final list = [
        {'timestamp': '2026-08-02 10:00'},
        {'timestamp': '2026-10-02 10:00'},
        {'timestamp': '2026-10-04 10:00'},
      ];
      expect(
        IncidentHelpers.monthKeys(list, now: DateTime(2026, 11, 5)),
        ['2026-11', '2026-10', '2026-08'],
      );
      expect(IncidentHelpers.monthKeys(const [], now: DateTime(2026, 11, 5)), ['2026-11']);
    });

    test('defaultMonth lands on the newest month with data, else the current month', () {
      final list = [
        {'timestamp': '2026-08-02 10:00'},
        {'timestamp': '2026-09-02 10:00'},
      ];
      expect(IncidentHelpers.defaultMonth(list, now: DateTime(2026, 11, 5)), '2026-09');
      expect(IncidentHelpers.defaultMonth(const [], now: DateTime(2026, 11, 5)), '2026-11');
    });
  });

  group('RecordArchive (Active list vs monthly Resolved archive)', () {
    String? opened(Map<String, dynamic> r) => RecordArchive.openedMonth(r, 'timestamp');
    String? closed(Map<String, dynamic> r) => RecordArchive.closedMonth(r, 'timestamp');

    test('isResolvedStatus is case/space tolerant', () {
      expect(RecordArchive.isResolvedStatus('Resolved'), isTrue);
      expect(RecordArchive.isResolvedStatus(' resolved '), isTrue);
      expect(RecordArchive.isResolvedStatus('Open'), isFalse);
      expect(RecordArchive.isResolvedStatus(null), isFalse);
    });

    test('closed month uses resolved_at, falling back to the logged month for old rows', () {
      expect(closed({'timestamp': '2026-08-20 10:00', 'resolved_at': '2026-10-02 09:00'}), '2026-10');
      expect(closed({'timestamp': '2026-08-20 10:00'}), '2026-08');
      expect(opened({'timestamp': '2026-08-20 10:00', 'resolved_at': '2026-10-02 09:00'}), '2026-08');
    });

    test('archive months: newest first, current month offered, default = newest closed month', () {
      final rows = [
        {'timestamp': '2026-08-01 10:00', 'resolved_at': '2026-09-03 10:00'},
        {'timestamp': '2026-09-01 10:00', 'resolved_at': '2026-10-03 10:00'},
      ];
      final now = DateTime(2026, 11, 2);
      expect(RecordArchive.monthKeys(rows, closed, includeCurrent: true, now: now), ['2026-11', '2026-10', '2026-09']);
      expect(RecordArchive.defaultArchiveMonth(rows, closed, now: now), '2026-10');
      expect(RecordArchive.defaultArchiveMonth(const [], closed, now: now), '2026-11');
    });

    test('groupByMonth keeps order inside a month, newest month first, undated last', () {
      final rows = [
        {'id': 'a', 'timestamp': '2026-09-01 10:00'},
        {'id': 'b', 'timestamp': 'bad'},
        {'id': 'c', 'timestamp': '2026-10-05 10:00'},
        {'id': 'd', 'timestamp': '2026-10-01 10:00'},
      ];
      final groups = RecordArchive.groupByMonth(rows, opened);
      expect(groups.map((g) => g.key).toList(), ['2026-10', '2026-09', '']);
      expect(groups.first.value.map((r) => r['id']).toList(), ['c', 'd']);
      expect(RecordArchive.monthTitle('2026-10'), 'October 2026');
      expect(RecordArchive.monthTitle(''), 'Undated');
    });
  });

  // ---------------------------------------------------------------------------
  // Database + checkout (real in-memory SQLite)
  // ---------------------------------------------------------------------------
  group('Incident status in the database and at checkout', () {
    late Database raw;
    late DatabaseService db;

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      raw = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, v) async {
            await DatabaseService.createTables(d);
            await DatabaseService.seedInitialData(d);
          },
        ),
      );
      db = DatabaseService(database: raw);
    });

    tearDownAll(() async => db.close());

    setUp(() async {
      await raw.delete('incidents');
      await raw.delete('dues');
      await raw.delete('residents');
      await raw.update('beds', {'status': 'available', 'resident_id': null});
      await raw.insert('residents', {
        'id': 'res_sai',
        'name': 'Sai Harshith',
        'phone': '7013240357',
        'bed_id': 'bed_101_a',
        'room_id': 'room_101',
        'admission_date': '2026-01-01',
        'monthly_rent': 5500.0,
        'security_deposit': 3000.0,
        'balance_due': 0.0,
      });
      await raw.update('beds', {'status': 'occupied', 'resident_id': 'res_sai'},
          where: 'id = ?', whereArgs: ['bed_101_a']);
    });

    test('new incidents default to Open; legacy databases are upgraded in place', () async {
      await db.insertIncident(_inc('i1', ts: '2026-10-02 10:00', fine: 500));
      expect(IncidentStatus.of((await db.getIncidents()).single), IncidentStatus.open);

      final legacy = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false),
      );
      await legacy.execute('''
        CREATE TABLE incidents (
          id TEXT PRIMARY KEY, resident_id TEXT, resident_name TEXT NOT NULL,
          room_number TEXT NOT NULL, category TEXT NOT NULL, severity TEXT NOT NULL,
          fine_amount REAL DEFAULT 0.0, notes TEXT, action_taken TEXT, timestamp TEXT NOT NULL
        )
      ''');
      await legacy.insert('incidents', {
        'id': 'old',
        'resident_id': 'r',
        'resident_name': 'Old',
        'room_number': '1',
        'category': 'c',
        'severity': 'Low',
        'fine_amount': 250.0,
        'timestamp': '2026-05-01 10:00',
      });
      await DatabaseService.ensureIncidentsSchema(legacy);
      await DatabaseService.ensureIncidentsSchema(legacy); // idempotent
      final row = (await legacy.query('incidents')).single;
      expect(row['status'], 'Open', reason: 'old rows keep their fine until resolved');
      expect(row['resolved_at'], isNull);
      expect(row['fine_amount'], 250.0);
      await legacy.close();
    });

    test('setIncidentStatus: Resolved stamps resolved_at and keeps the fine amount; reopening clears it', () async {
      await db.insertIncident(_inc('i1', ts: '2026-10-02 10:00', fine: 500));

      await db.setIncidentStatus('i1', IncidentStatus.inProgress);
      var row = (await db.getIncidents()).single;
      expect(row['status'], 'In Progress');
      expect(row['resolved_at'], isNull);

      await db.setIncidentStatus('i1', IncidentStatus.resolved, now: DateTime(2026, 10, 9, 18, 45));
      row = (await db.getIncidents()).single;
      expect(row['status'], 'Resolved');
      expect(row['resolved_at'], '2026-10-09 18:45');
      expect(row['fine_amount'], 500.0, reason: 'history is kept');

      await db.setIncidentStatus('i1', IncidentStatus.open);
      row = (await db.getIncidents()).single;
      expect(row['status'], 'Open');
      expect(row['resolved_at'], isNull);
    });

    test('CHECKOUT: only unresolved incident fines are deducted; a resolved incident means no fine', () async {
      await db.insertIncident(_inc('open1', ts: '2026-10-02 10:00', fine: 500));
      await db.insertIncident(_inc('prog1', ts: '2026-10-03 10:00', fine: 200, status: 'In Progress'));
      await db.insertIncident(_inc('done1', ts: '2026-10-04 10:00', fine: 1000, status: 'Resolved'));
      await db.insertIncident(_inc('other', ts: '2026-10-04 10:00', fine: 777, residentId: 'someone_else'));

      var facts = await loadCheckoutFacts(db, 'res_sai');
      expect(facts!.fines, 700.0, reason: '500 open + 200 in progress; the resolved 1000 is waived');

      await db.setIncidentStatus('open1', IncidentStatus.resolved);
      facts = await loadCheckoutFacts(db, 'res_sai');
      expect(facts!.fines, 200.0);

      await db.setIncidentStatus('prog1', IncidentStatus.resolved);
      facts = await loadCheckoutFacts(db, 'res_sai');
      expect(facts!.fines, 0.0, reason: 'everything resolved -> clean record, no fine at checkout');

      // Reopening makes the fine apply again.
      await db.setIncidentStatus('done1', IncidentStatus.open);
      facts = await loadCheckoutFacts(db, 'res_sai');
      expect(facts!.fines, 1000.0);
    });

    test('user logs: resolving stamps resolved_at (kept on re-resolve), reopening clears it', () async {
      await raw.delete('user_logs');
      await db.insertUserLog(_log('ul1', title: 'Tap leak', createdAt: '2026-09-28 10:00'));
      Future<Map<String, Object?>> ul() async =>
          (await raw.query('user_logs', where: 'id = ?', whereArgs: ['ul1'])).single;

      expect((await ul())['resolved_at'], isNull);
      await db.updateUserLog('ul1', {'status': 'In Progress'});
      expect((await ul())['resolved_at'], isNull);

      await db.updateUserLog('ul1', {'status': 'Resolved'}, now: DateTime(2026, 10, 3, 9, 15));
      expect((await ul())['resolved_at'], '2026-10-03 09:15');

      await db.updateUserLog('ul1', {'status': 'Resolved', 'notes': 'checked'}, now: DateTime(2026, 11, 1, 8, 0));
      expect((await ul())['resolved_at'], '2026-10-03 09:15', reason: 'first close date is kept');

      await db.updateUserLog('ul1', {'status': 'Open'});
      expect((await ul())['resolved_at'], isNull);

      // Inserting an already-resolved log stamps it too.
      await db.insertUserLog(_log('ul2', title: 'Old', createdAt: '2026-09-01 10:00', status: 'Resolved'));
      final r2 = (await raw.query('user_logs', where: 'id = ?', whereArgs: ['ul2'])).single;
      expect(r2['resolved_at'], isNotNull);
    });
  });

  // ---------------------------------------------------------------------------
  // Incident Diary screen
  // ---------------------------------------------------------------------------
  group('Incident Diary screen', () {
    late Database raw;

    setUpAll(() async {
      await sl.reset();
      TestWidgetsFlutterBinding.ensureInitialized();
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      SharedPreferences.setMockInitialValues({'is_setup_completed': true});
      raw = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (d, v) async {
            await DatabaseService.createTables(d);
            await DatabaseService.seedInitialData(d);
          },
        ),
      );
      if (!sl.isRegistered<DatabaseService>()) {
        sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: raw));
      }
      await initDependencies();
    });

    tearDownAll(() async {
      if (sl.isRegistered<DatabaseService>()) await sl<DatabaseService>().close();
    });

    Future<void> seed(WidgetTester tester, List<Map<String, dynamic>> incidents) async {
      await tester.runAsync(() async {
        await raw.delete('incidents');
        await raw.delete('residents');
        await raw.insert('residents', {
          'id': 'res_sai',
          'name': 'Sai Harshith',
          'phone': '7013240357',
          'bed_id': 'bed_101_a',
          'room_id': 'room_101',
          'admission_date': '2026-01-01',
          'monthly_rent': 5500.0,
          'security_deposit': 3000.0,
          'balance_due': 0.0,
        });
        final svc = sl<DatabaseService>();
        for (final i in incidents) {
          await svc.insertIncident(i);
        }
      });
    }

    Future<void> pumpPage(WidgetTester tester, {String? initialTab}) async {
      await tester.binding.setSurfaceSize(const Size(800, 3000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(home: IncidentsDiaryPage(initialTab: initialTab)));
        await Future.delayed(const Duration(milliseconds: 600));
      });
      await tester.pump();
    }

    Future<void> pumpUntil(WidgetTester tester, bool Function() cond, {int maxMs = 6000}) async {
      var waited = 0;
      while (!cond() && waited < maxMs) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 50));
        waited += 200;
      }
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<Map<String, Object?>> row(WidgetTester tester, String id) async {
      late Map<String, Object?> r;
      await tester.runAsync(() async {
        r = (await raw.query('incidents', where: 'id = ?', whereArgs: [id])).single;
      });
      return r;
    }

    final seedThree = [
      _inc('inc_sep', ts: '2026-09-20 09:00', fine: 300, category: 'Noise After 10 PM (₹300)'),
      _inc('inc_oct1', ts: '2026-10-02 14:30', fine: 500),
      _inc('inc_oct2', ts: '2026-10-04 15:00', status: 'In Progress', category: 'Late Entry Past Curfew'),
    ];

    testWidgets('User Logs is the default tab; Incident Logs is the secondary tab', (tester) async {
      await seed(tester, seedThree);
      await pumpPage(tester);
      expect(find.byKey(const ValueKey('containerUserLogsView')), findsOneWidget);
      expect(find.byKey(const ValueKey('containerIncidentLogsView')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('tabBtnIncidentLogs')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('containerIncidentLogsView')), findsOneWidget);
    });

    testWidgets('deep link ?tab=incidents opens Incident Logs', (tester) async {
      await seed(tester, seedThree);
      await pumpPage(tester, initialTab: 'incidents');
      expect(find.byKey(const ValueKey('containerIncidentLogsView')), findsOneWidget);
    });

    // Requirement change (owner, 2026-10-11): the working list shows only records
    // that still need action (Open + In Progress) from every month; resolved
    // records move to a Resolved archive browsed by the month they were closed.
    // The earlier "one month at a time, all statuses" expectations were replaced.

    String textOf(WidgetTester tester, String key) => tester.widget<Text>(find.byKey(ValueKey(key))).data!;

    Finder card(String id) => find.byKey(ValueKey('incidentCard_$id'));

    final resolvedSeed = [
      _inc('inc_oct3', ts: '2026-10-06 11:00', fine: 100, status: 'Resolved', resolvedAt: '2026-10-07 10:00', category: 'Cleanliness'),
      _inc('inc_aug', ts: '2026-08-12 11:00', fine: 200, status: 'Resolved', resolvedAt: '2026-10-05 12:00', category: 'Damage'),
      _inc('inc_sepdone', ts: '2026-09-02 11:00', status: 'Resolved', resolvedAt: '2026-09-25 10:00', category: 'Late Entry Past Curfew'),
    ];

    testWidgets('ACTIVE list: only open / in-progress incidents from every month, grouped by month', (tester) async {
      await seed(tester, [...seedThree, ...resolvedSeed]);
      await pumpPage(tester, initialTab: 'incidents');

      expect(card('inc_sep'), findsOneWidget, reason: 'last month\'s open incident is never hidden');
      expect(card('inc_oct1'), findsOneWidget);
      expect(card('inc_oct2'), findsOneWidget);
      for (final id in ['inc_oct3', 'inc_aug', 'inc_sepdone']) {
        expect(card(id), findsNothing, reason: '$id is resolved and belongs to the archive');
      }
      expect(find.byKey(const ValueKey('incidentMonthHeader_2026-10')), findsOneWidget);
      expect(find.byKey(const ValueKey('incidentMonthHeader_2026-09')), findsOneWidget);
      expect(textOf(tester, 'incidentSummary'), '3 active • 2 open • 1 in progress');
      expect(textOf(tester, 'incidentFinesSummary'), 'Fines payable ₹800');
      expect(find.text('Active (3)'), findsOneWidget);
      expect(find.text('Resolved (3)'), findsOneWidget);
    });

    testWidgets('ACTIVE sub-filters: In Progress / Open / All active', (tester) async {
      await seed(tester, [...seedThree, ...resolvedSeed]);
      await pumpPage(tester, initialTab: 'incidents');

      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_In Progress')));
      await tester.pumpAndSettle();
      expect(card('inc_oct2'), findsOneWidget);
      expect(card('inc_oct1'), findsNothing);
      expect(card('inc_sep'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Open')));
      await tester.pumpAndSettle();
      expect(card('inc_oct1'), findsOneWidget);
      expect(card('inc_sep'), findsOneWidget);
      expect(card('inc_oct2'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('incidentActiveFilter_all')));
      await tester.pumpAndSettle();
      expect(card('inc_oct1'), findsOneWidget);
      expect(card('inc_oct2'), findsOneWidget);
      expect(card('inc_sep'), findsOneWidget);
    });

    testWidgets('RESOLVED archive: monthly by close date, newest month first, "All months" grouped', (tester) async {
      await seed(tester, [...seedThree, ...resolvedSeed]);
      await pumpPage(tester, initialTab: 'incidents');

      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Resolved')));
      await tester.pumpAndSettle();

      // Default = newest month with resolved records (closed in October 2026).
      expect(textOf(tester, 'incidentArchiveTitle'), 'October 2026');
      expect(card('inc_oct3'), findsOneWidget);
      expect(card('inc_aug'), findsOneWidget, reason: 'logged in August, closed in October -> October archive');
      expect(card('inc_sepdone'), findsNothing);
      expect(card('inc_oct1'), findsNothing, reason: 'open incidents are not in the archive');
      expect(textOf(tester, 'incidentArchiveSummary'), '2 resolved • Fines waived ₹300');

      await tester.tap(find.byKey(const ValueKey('incidentMonthChip_2026-09')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'incidentArchiveTitle'), 'September 2026');
      expect(card('inc_sepdone'), findsOneWidget);
      expect(card('inc_oct3'), findsNothing);
      expect(textOf(tester, 'incidentArchiveSummary'), '1 resolved');

      await tester.tap(find.byKey(const ValueKey('incidentMonthChip_all')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'incidentArchiveTitle'), 'All months');
      expect(find.byKey(const ValueKey('incidentMonthHeader_2026-10')), findsOneWidget);
      expect(find.byKey(const ValueKey('incidentMonthHeader_2026-09')), findsOneWidget);
      expect(card('inc_aug'), findsOneWidget);
      expect(card('inc_sepdone'), findsOneWidget);
      expect(card('inc_oct3'), findsOneWidget);

      // Back to Active: the working list is unchanged.
      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Active')));
      await tester.pumpAndSettle();
      expect(card('inc_oct1'), findsOneWidget);
      expect(card('inc_aug'), findsNothing);
    });

    testWidgets('empty states: all-clear Active list and an empty archive month', (tester) async {
      await seed(tester, [resolvedSeed.first]);
      await pumpPage(tester, initialTab: 'incidents');
      expect(find.byKey(const ValueKey('incidentEmptyFilter')), findsOneWidget);
      expect(find.text('No active incidents — all clear'), findsOneWidget);
    });

    testWidgets('empty state: nothing resolved yet -> archive opens on the current month and says so', (tester) async {
      await seed(tester, seedThree);
      await pumpPage(tester, initialTab: 'incidents');
      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Resolved')));
      await tester.pumpAndSettle();
      final current = IncidentHelpers.monthLabel(IncidentHelpers.currentMonthKey());
      expect(find.byKey(const ValueKey('incidentEmptyFilter')), findsOneWidget);
      expect(find.text('No resolved incidents in $current'), findsOneWidget);
    });

    testWidgets('cards show their status; In Progress can be started', (tester) async {
      await seed(tester, seedThree);
      await pumpPage(tester, initialTab: 'incidents');

      final badge1 = find.byKey(const ValueKey('incidentStatusBadge_inc_oct1'));
      final badge2 = find.byKey(const ValueKey('incidentStatusBadge_inc_oct2'));
      expect(find.descendant(of: badge1, matching: find.text('Open')), findsOneWidget);
      expect(find.descendant(of: badge2, matching: find.text('In Progress')), findsOneWidget);

      // Open incident offers Start Progress; one already in progress does not.
      expect(find.byKey(const ValueKey('progressIncident_inc_oct1')), findsOneWidget);
      expect(find.byKey(const ValueKey('progressIncident_inc_oct2')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('progressIncident_inc_oct1')));
      await pumpUntil(tester, () => find.descendant(of: badge1, matching: find.text('In Progress')).evaluate().isNotEmpty);
      expect((await row(tester, 'inc_oct1'))['status'], 'In Progress');
      expect(find.byKey(const ValueKey('progressIncident_inc_oct1')), findsNothing);
      expect(card('inc_oct1'), findsOneWidget, reason: 'In Progress stays in the Active list');
    });

    testWidgets('RESOLVE: confirm waives the fine and moves it to Resolved; cancel changes nothing; reopen restores the fine', (tester) async {
      await seed(tester, seedThree);
      await pumpPage(tester, initialTab: 'incidents');

      // Cancel keeps it open.
      await tester.tap(find.byKey(const ValueKey('resolveIncident_inc_oct1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('resolveIncidentDialog')), findsOneWidget);
      expect(find.textContaining('₹500 fine will be waived'), findsOneWidget);
      expect(find.textContaining('moves to Resolved'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('cancelResolveIncident')));
      await tester.pumpAndSettle();
      expect((await row(tester, 'inc_oct1'))['status'], 'Open');
      expect(find.byKey(const ValueKey('incidentFineBadge')), findsNWidgets(2), reason: 'Sep ₹300 + Oct ₹500');

      // Confirm resolves + closes -> leaves the Active list.
      await tester.tap(find.byKey(const ValueKey('resolveIncident_inc_oct1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('confirmResolveIncident')));
      await pumpUntil(tester, () => card('inc_oct1').evaluate().isEmpty);

      final r = await row(tester, 'inc_oct1');
      expect(r['status'], 'Resolved');
      expect(r['resolved_at'], isNotNull);
      expect(r['fine_amount'], 500.0, reason: 'recorded amount is kept for history');
      expect(card('inc_oct1'), findsNothing);
      expect(textOf(tester, 'incidentSummary'), '2 active • 1 open • 1 in progress');
      expect(textOf(tester, 'incidentFinesSummary'), 'Fines payable ₹300');

      // It is in the Resolved archive (closed this month).
      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Resolved')));
      await tester.pumpAndSettle();
      final badge = find.byKey(const ValueKey('incidentStatusBadge_inc_oct1'));
      expect(find.descendant(of: badge, matching: find.text('Resolved • Closed')), findsOneWidget);
      expect(find.byKey(const ValueKey('incidentFineBadge')), findsNothing, reason: 'no payable fine any more');
      expect(find.text('Fine waived (₹500)'), findsOneWidget);
      expect(find.textContaining('Fine waived (resolved)'), findsOneWidget);
      expect(find.byKey(const ValueKey('incidentClosedAt_inc_oct1')), findsOneWidget);
      expect(find.byKey(const ValueKey('resolveIncident_inc_oct1')), findsNothing);
      expect(find.byKey(const ValueKey('reopenIncident_inc_oct1')), findsOneWidget);
      expect(textOf(tester, 'incidentArchiveSummary'), '1 resolved • Fines waived ₹500');

      // The vacating/checkout evaluation no longer sees the resolved ₹500 fine; the
      // still-open September ₹300 fine of the same resident does apply.
      late CheckoutFacts? facts;
      await tester.runAsync(() async {
        facts = await loadCheckoutFacts(sl<DatabaseService>(), 'res_sai');
      });
      expect(facts!.fines, 300.0);

      // Reopen -> back to Active, fine applies again.
      await tester.tap(find.byKey(const ValueKey('reopenIncident_inc_oct1')));
      await pumpUntil(tester, () => card('inc_oct1').evaluate().isEmpty);
      final reopened = await row(tester, 'inc_oct1');
      expect(reopened['status'], 'Open');
      expect(reopened['resolved_at'], isNull);
      await tester.runAsync(() async {
        facts = await loadCheckoutFacts(sl<DatabaseService>(), 'res_sai');
      });
      expect(facts!.fines, 800.0, reason: '500 reopened + 300 still open');

      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Active')));
      await tester.pumpAndSettle();
      expect(card('inc_oct1'), findsOneWidget);
      expect(find.byKey(const ValueKey('incidentFineWaivedBadge')), findsNothing);
      expect(find.byKey(const ValueKey('incidentFineBadge')), findsNWidgets(2));
    });

    testWidgets('resolving an incident with no fine closes it without mentioning a waiver', (tester) async {
      await seed(tester, seedThree);
      await pumpPage(tester, initialTab: 'incidents');

      await tester.tap(find.byKey(const ValueKey('resolveIncident_inc_oct2')));
      await tester.pumpAndSettle();
      expect(find.text('This incident will be closed. You can reopen it later.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirmResolveIncident')));
      await pumpUntil(tester, () => card('inc_oct2').evaluate().isEmpty);
      expect((await row(tester, 'inc_oct2'))['status'], 'Resolved');

      await tester.tap(find.byKey(const ValueKey('incidentStatusChip_Resolved')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(const ValueKey('incidentStatusBadge_inc_oct2')), matching: find.text('Resolved • Closed')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('incidentFineWaivedBadge')), findsNothing);
    });

    // ------------------------------------------------------------ User Logs
    Future<void> seedLogs(WidgetTester tester) async {
      await tester.runAsync(() async {
        await raw.delete('user_logs');
        final svc = sl<DatabaseService>();
        await svc.insertUserLog(_log('ul_open', title: 'Tap leak in 101', createdAt: '2026-10-03 10:00'));
        await svc.insertUserLog(_log('ul_prog', title: 'Fan noise in 101', createdAt: '2026-09-28 10:00', status: 'In Progress'));
        await svc.insertUserLog(_log('ul_done_oct', title: 'Geyser fixed', createdAt: '2026-09-15 10:00',
            status: 'Resolved', resolvedAt: '2026-10-02 10:00'));
        await svc.insertUserLog(_log('ul_done_sep', title: 'Bulb replaced', createdAt: '2026-09-01 10:00',
            status: 'Resolved', resolvedAt: '2026-09-05 10:00'));
      });
    }

    Future<Map<String, Object?>> logRow(WidgetTester tester, String id) async {
      late Map<String, Object?> r;
      await tester.runAsync(() async {
        r = (await raw.query('user_logs', where: 'id = ?', whereArgs: [id])).single;
      });
      return r;
    }

    testWidgets('USER LOGS: list shows only active complaints; resolved ones are archived by close month', (tester) async {
      await seed(tester, const []);
      await seedLogs(tester);
      await pumpPage(tester);
      await pumpUntil(tester, () => find.byKey(const ValueKey('resolveUserLog_ul_open')).evaluate().isNotEmpty);

      expect(find.byKey(const ValueKey('resolveUserLog_ul_open')), findsOneWidget);
      expect(find.byKey(const ValueKey('resolveUserLog_ul_prog')), findsOneWidget);
      expect(find.text('Geyser fixed'), findsNothing);
      expect(find.text('Bulb replaced'), findsNothing);
      expect(find.byKey(const ValueKey('userLogMonthHeader_2026-10')), findsOneWidget);
      expect(find.byKey(const ValueKey('userLogMonthHeader_2026-09')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('userLogSection_resolved')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'userLogArchiveTitle'), 'October 2026');
      expect(textOf(tester, 'userLogArchiveSummary'), '1 resolved');
      expect(find.byKey(const ValueKey('reopenUserLog_ul_done_oct')), findsOneWidget);
      expect(find.byKey(const ValueKey('reopenUserLog_ul_done_sep')), findsNothing);
      expect(find.byKey(const ValueKey('resolveUserLog_ul_open')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('userLogMonthChip_2026-09')));
      await tester.pumpAndSettle();
      expect(textOf(tester, 'userLogArchiveTitle'), 'September 2026');
      expect(find.byKey(const ValueKey('reopenUserLog_ul_done_sep')), findsOneWidget);
      expect(find.byKey(const ValueKey('reopenUserLog_ul_done_oct')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('userLogMonthChip_all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reopenUserLog_ul_done_sep')), findsOneWidget);
      expect(find.byKey(const ValueKey('reopenUserLog_ul_done_oct')), findsOneWidget);
      expect(find.byKey(const ValueKey('userLogMonthHeader_2026-10')), findsOneWidget);
      expect(find.byKey(const ValueKey('userLogMonthHeader_2026-09')), findsOneWidget);
    });

    testWidgets('USER LOGS: Mark Resolved moves the complaint to Resolved; Reopen brings it back', (tester) async {
      await seed(tester, const []);
      await seedLogs(tester);
      await pumpPage(tester);
      await pumpUntil(tester, () => find.byKey(const ValueKey('resolveUserLog_ul_open')).evaluate().isNotEmpty);

      await tester.tap(find.byKey(const ValueKey('resolveUserLog_ul_open')));
      await pumpUntil(tester, () => find.byKey(const ValueKey('resolveUserLog_ul_open')).evaluate().isEmpty);
      var r = await logRow(tester, 'ul_open');
      expect(r['status'], 'Resolved');
      expect(r['resolved_at'], isNotNull);
      expect(find.text('Complaint resolved. Moved to Resolved.'), findsOneWidget);

      // Closed now -> newest archive month.
      await tester.tap(find.byKey(const ValueKey('userLogSection_resolved')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('reopenUserLog_ul_open')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('reopenUserLog_ul_open')));
      await pumpUntil(tester, () => find.byKey(const ValueKey('reopenUserLog_ul_open')).evaluate().isEmpty);
      r = await logRow(tester, 'ul_open');
      expect(r['status'], 'Open');
      expect(r['resolved_at'], isNull);

      await tester.tap(find.byKey(const ValueKey('userLogSection_active')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('resolveUserLog_ul_open')), findsOneWidget);
    });

    testWidgets('a newly logged incident is stored as Open', (tester) async {
      await seed(tester, const []);
      late List<Map<String, dynamic>> list;
      await tester.runAsync(() async {
        await sl<DatabaseService>().insertIncident(_inc('fresh', ts: '2026-10-09 10:00', fine: 50));
        list = await sl<DatabaseService>().getIncidents();
      });
      expect(IncidentStatus.of(list.single), IncidentStatus.open);
    });
  });
}
