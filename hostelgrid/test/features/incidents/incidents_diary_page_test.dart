import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/incidents/domain/user_log_helpers.dart';
import 'package:hostelgrid/features/incidents/presentation/pages/incidents_diary_page.dart';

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
    await initDependencies();
  });

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('IncidentsDiaryPage: shows only incident records (no standard rules list) and logs incident to diary', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: IncidentsDiaryPage(initialTab: 'incidents'),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify AppBar and that the 13 standard rules list is gone
    expect(find.text('Incident Diary'), findsWidgets);
    expect(find.textContaining('13 Standard House Rules'), findsNothing);
    expect(find.text('Linen & Bed Damage'), findsNothing);
    expect(find.text('Smoking / Liquor Ban'), findsNothing);
    expect(find.byIcon(Icons.add_circle_outline_rounded), findsNothing);

    // Empty state until an incident is logged
    expect(find.text('Clean Record: Zero Infractions Logged'), findsOneWidget);

    // Verify Log Incident button
    final logButton = find.text('Log');
    expect(logButton, findsOneWidget);

    // Log an incident via SQLite inside runAsync
    await tester.runAsync(() async {
      final db = sl<DatabaseService>();
      await db.insertIncident({
        'id': 'inc_test_1',
        'resident_name': 'Rahul Sharma',
        'room_number': '101',
        'category': 'Linen & Bed Damage (₹500)',
        'severity': 'Medium',
        'fine_amount': 500.0,
        'notes': 'Stained bed linen during inspection',
        'action_taken': '₹500 Penalty Levied',
        'timestamp': '2026-10-02 14:30',
      });

      await tester.tap(find.byIcon(Icons.refresh_rounded));
      for (int i = 0; i < 10; i++) {
        await tester.pump();
        await Future.delayed(const Duration(milliseconds: 150));
        if (find.text('Rahul Sharma').evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();

    // Verify logged incident appears in roster
    // Card mirrors the User Log card: rule as title, Floor - Room and resident name\r\n    expect(find.text('Linen & Bed Damage (₹500)'), findsOneWidget);\r\n    expect(find.text('Floor 1 • Room 101'), findsOneWidget);\r\n    expect(find.text('Rahul Sharma'), findsOneWidget);\r\n    expect(find.byKey(const ValueKey('editIncident_inc_test_1')), findsOneWidget);\r\n    expect(find.byKey(const ValueKey('deleteIncident_inc_test_1')), findsOneWidget);
    expect(find.text('Stained bed linen during inspection'), findsOneWidget);
    expect(find.textContaining('₹500 Fine'), findsOneWidget);
  });

  testWidgets('IncidentsDiaryPage: Log button opens infraction form with rule categories without dropdown crash', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: IncidentsDiaryPage(initialTab: 'incidents'),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Rules only show up inside the log form
    await tester.tap(find.text('Log'));
    await tester.pumpAndSettle();

    // Verify modal is open without dropdown assertion failure
    expect(find.text('Log Rule Infraction'), findsOneWidget);
    expect(find.text('Infraction Category *'), findsOneWidget);
    expect(find.text('Infraction Notes & Evidence'), findsOneWidget);

    // Close modal
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Log Rule Infraction'), findsNothing);
  });

  Future<void> settleUi(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> openInfractionSheet(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: IncidentsDiaryPage(initialTab: 'incidents')));
    await settleUi(tester);
    await tester.tap(find.text('Log'));
    await tester.pumpAndSettle();
  }

  Future<void> pickFloor1Room101(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('incFloorDropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Floor 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w.key is ValueKey && (w.key as ValueKey).value.toString().startsWith('incRoomDropdown_')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Room 101').last);
    await tester.pumpAndSettle();
  }

  testWidgets('Infraction form uses Floor -> Room -> Residents instead of free-text name and room', (tester) async {
    await openInfractionSheet(tester);

    expect(find.byKey(const ValueKey('incFloorDropdown')), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey && (w.key as ValueKey).value.toString().startsWith('incRoomDropdown_')), findsOneWidget);
    expect(find.text('Resident Name *'), findsNothing);
    expect(find.text('Room/Bed *'), findsNothing);
    expect(find.text('Quick Select Resident'), findsNothing);

    // Residents only appear once a room is chosen
    expect(find.text('Residents involved *'), findsNothing);
    await pickFloor1Room101(tester);
    expect(find.text('Residents involved *'), findsOneWidget);
  });

  testWidgets('Infraction form validates floor, room and resident before saving', (tester) async {
    await openInfractionSheet(tester);
    final before = await tester.runAsync(() => sl<DatabaseService>().getIncidents());

    Future<void> save() async {
      final btn = find.text('Save Incident to Official Diary');
      await tester.ensureVisible(btn);
      await tester.pumpAndSettle();
      await tester.tap(btn);
      await tester.pumpAndSettle();
    }

    await save();
    expect(find.text('Select a floor'), findsOneWidget);
    expect(find.text('Select a room'), findsOneWidget);

    await pickFloor1Room101(tester);
    await save();
    expect(find.text('Select at least one resident'), findsOneWidget);

    final after = await tester.runAsync(() => sl<DatabaseService>().getIncidents());
    expect(after!.length, before!.length, reason: 'nothing may be saved while the form is invalid');
  });

  testWidgets('Saving with several residents creates one incident per resident with the room number', (tester) async {
    await openInfractionSheet(tester);

    final roomResidents = await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      final residents = await service.getResidents();
      final beds = await service.getBeds();
      return UserLogHelpers.residentsByRoom(residents, beds)['room_101'] ?? <Map<String, dynamic>>[];
    });
    expect(roomResidents, isNotEmpty, reason: 'seed data must have residents in room 101');
    final before = (await tester.runAsync(() => sl<DatabaseService>().getIncidents()))!.map((e) => e['id']).toSet();

    await pickFloor1Room101(tester);
    if (roomResidents!.length > 1) {
      await tester.tap(find.byKey(const ValueKey('incSelectAllResidents')));
      await tester.pumpAndSettle();
      expect(find.textContaining('separate record'), findsOneWidget);
    } else {
      await tester.tap(find.byKey(ValueKey('incResident_${roomResidents.first['id']}')));
      await tester.pumpAndSettle();
    }

    final btn = find.text('Save Incident to Official Diary');
    await tester.ensureVisible(btn);
    await tester.pumpAndSettle();
    await tester.tap(btn);
    // The sheet closes only after the (real) database writes complete.
    for (var i = 0; i < 25 && find.text('Log Rule Infraction').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settleUi(tester);

    final created = (await tester.runAsync(() => sl<DatabaseService>().getIncidents()))!.where((e) => !before.contains(e['id'])).toList();
    expect(created.length, roomResidents.length);
    expect(created.map((e) => e['resident_id']).toSet(), roomResidents.map((r) => r['id']).toSet());
    expect(created.every((e) => e['room_number'] == '101'), isTrue);
    expect(find.text('Log Rule Infraction'), findsNothing);
  });

  testWidgets('Incident card keeps edit and delete icons together in the header, away from the name and notes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => sl<DatabaseService>().insertIncident({
          'id': 'inc_layout_1',
          'resident_name': 'Layout Tester',
          'room_number': '101',
          'category': 'Noise / Roommate Dispute',
          'severity': 'High',
          'fine_amount': 0.0,
          'notes': 'Layout check note',
          'action_taken': 'Verbal Warning',
          'timestamp': '2026-10-03 09:00',
        }));
    await tester.pumpWidget(const MaterialApp(home: IncidentsDiaryPage(initialTab: 'incidents')));
    await settleUi(tester);

    final edit = tester.getCenter(find.byKey(const ValueKey('editIncident_inc_layout_1')));
    final del = tester.getCenter(find.byKey(const ValueKey('deleteIncident_inc_layout_1')));
    final title = tester.getTopLeft(find.text('Noise / Roommate Dispute'));
    final note = tester.getTopLeft(find.text('Layout check note'));
    // Edit and delete sit side by side on the card's top row, above the title and the note.
    expect((edit.dy - del.dy).abs(), lessThan(1));
    expect(edit.dx, lessThan(del.dx));
    expect(del.dy, lessThan(title.dy));
    expect(title.dy, lessThan(note.dy));
    expect(find.text('Floor 1 • Room 101'), findsWidgets);
    expect(find.text('Layout Tester'), findsOneWidget);
  });

  testWidgets('Owner can edit a logged incident: location, resident, fine and notes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final resident = (await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      final byRoom = UserLogHelpers.residentsByRoom(await service.getResidents(), await service.getBeds());
      final r = (byRoom['room_101'] ?? <Map<String, dynamic>>[]).first;
      await service.insertIncident({
        'id': 'inc_edit_1',
        'resident_id': r['id'],
        'resident_name': r['name'],
        'room_number': '101',
        'category': 'Property / Wall Damage',
        'severity': 'Low',
        'fine_amount': 0.0,
        'notes': 'Original note',
        'action_taken': 'Verbal Warning',
        'timestamp': '2026-10-04 10:15',
      });
      return r;
    }))!;

    await tester.pumpWidget(const MaterialApp(home: IncidentsDiaryPage(initialTab: 'incidents')));
    await settleUi(tester);
    final before = (await tester.runAsync(() => sl<DatabaseService>().getIncidents()))!.length;

    await tester.ensureVisible(find.byKey(const ValueKey('editIncident_inc_edit_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('editIncident_inc_edit_1')));
    await tester.pumpAndSettle();

    // Prefilled from the saved record
    expect(find.text('Edit Rule Infraction'), findsOneWidget);
    expect(find.text('Update Incident'), findsOneWidget);
    expect(find.text('Resident *'), findsOneWidget);
    expect(tester.widget<FilterChip>(find.byKey(ValueKey('incResident_${resident['id']}'))).selected, isTrue);
    expect(find.text('Original note'), findsWidgets);

    await tester.enterText(find.byKey(const ValueKey('incFine')), '300');
    await tester.pumpAndSettle();
    final noteField = find.widgetWithText(TextFormField, 'Original note');
    await tester.enterText(noteField, 'Updated note');
    await tester.pumpAndSettle();

    final btn = find.text('Update Incident');
    await tester.ensureVisible(btn);
    await tester.pumpAndSettle();
    await tester.tap(btn);
    for (var i = 0; i < 25 && find.text('Edit Rule Infraction').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settleUi(tester);

    final rows = (await tester.runAsync(() => sl<DatabaseService>().getIncidents()))!;
    expect(rows.length, before, reason: 'editing must not create a new record');
    final row = rows.firstWhere((e) => e['id'] == 'inc_edit_1');
    expect(row['fine_amount'], 300.0);
    expect(row['notes'], 'Updated note');
    expect(row['resident_id'], resident['id']);
    expect(row['room_number'], '101');
    expect(row['timestamp'], '2026-10-04 10:15', reason: 'original log time is kept');
    expect(find.text('Fine: ₹300'), findsWidgets);
  });}
