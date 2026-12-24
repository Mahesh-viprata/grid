import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/features/incidents/presentation/pages/incidents_diary_page.dart';

void main() {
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

  tearDownAll(() async {
    if (sl.isRegistered<DatabaseService>()) await sl<DatabaseService>().close();
  });

  /// Lets real sqflite futures complete, then settles animations.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
  }

  Future<void> openUserLogs(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: IncidentsDiaryPage()));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('tabBtnUserLogs')));
    await tester.pumpAndSettle();
  }

  Finder inFilter(Finder f) => find.descendant(of: find.byKey(const ValueKey('userLogLocationFilter')), matching: f);

  Future<Map<String, dynamic>> residentNamed(String name) async {
    final residents = await sl<DatabaseService>().getResidents();
    return residents.firstWhere((r) => r['name'] == name);
  }

  Map<String, dynamic> newLog(String id, String title, {String roomId = 'room_101', String roomNumber = '101', int floor = 1, String ids = '', String names = 'No resident', String? note, String? at}) => {
        'id': id,
        'category': 'Plumbing',
        'title': title,
        'floor_number': floor,
        'room_id': roomId,
        'room_number': roomNumber,
        'resident_ids': ids,
        'resident_name': names,
        'priority': 'High',
        'status': 'Open',
        'remainder': note ?? 'Follow-up pending',
        'remainder_text': note ?? '',
        'remainder_at': at,
        'notes': '',
        'created_at': DateTime.now().toIso8601String(),
        'remainder_notified': 0,
      };

  Future<void> pickFloorAndRoom(WidgetTester tester, String floorText, String roomText) async {
    await tester.tap(find.byKey(const ValueKey('formFloorDropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(floorText).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w.key is ValueKey && (w.key as ValueKey).value.toString().startsWith('formRoomDropdown_')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(roomText).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester, String label) async {
    final btn = find.text(label);
    await tester.ensureVisible(btn);
    await tester.pumpAndSettle();
    await tester.tap(btn);
    await tester.pump();
  }

  testWidgets('Floor -> Room -> Residents filter works on floor 1 and floor 2', (tester) async {
    await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      await service.insertUserLog(newLog('t_f1', 'Room 101 Ceiling Fan'));
      await service.insertUserLog(newLog('t_f2', 'Room 201 Housekeeping', roomId: 'room_201', roomNumber: '201', floor: 2));
    });
    await openUserLogs(tester);

    // Nothing is selected: floors only, no rooms yet.
    expect(find.byKey(const ValueKey('filterFloor_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterFloor_2')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterRoomAll')), findsNothing);

    // Floor 1 -> its rooms -> Room 101 -> its residents
    await tester.tap(find.byKey(const ValueKey('filterFloor_1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filterRoom_room_101')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterRoom_room_201')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('filterRoom_room_101')));
    await tester.pumpAndSettle();
    expect(inFilter(find.text('Rahul Sharma')), findsOneWidget);
    expect(inFilter(find.text('Vikram Patel')), findsOneWidget);
    expect(inFilter(find.text('Sneha Reddy')), findsNothing);

    // Room 102 has nobody staying
    await tester.tap(find.byKey(const ValueKey('filterRoom_room_102')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filterNoResidents')), findsOneWidget);

    // Floor 2 resets the room and works the same way
    await tester.tap(find.byKey(const ValueKey('filterFloor_2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filterRoom_room_101')), findsNothing);
    expect(find.byKey(const ValueKey('filterRoom_room_201')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filterRoom_room_201')));
    await tester.pumpAndSettle();
    expect(inFilter(find.text('Sneha Reddy')), findsOneWidget);
    expect(inFilter(find.text('Rahul Sharma')), findsNothing);
    expect(find.text('Room 201 Housekeeping'), findsOneWidget);
    expect(find.text('Room 101 Ceiling Fan'), findsNothing);

    // Clear resets everything
    await tester.tap(find.byKey(const ValueKey('filterClearLocation')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filterRoomAll')), findsNothing);
    expect(find.text('Room 101 Ceiling Fan'), findsOneWidget);
  });

  testWidgets('Resident filter narrows to the logs that resident is part of (single or multiple)', (tester) async {
    final rahul = await tester.runAsync(() => residentNamed('Rahul Sharma'));
    final vikram = await tester.runAsync(() => residentNamed('Vikram Patel'));
    await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      await service.insertUserLog(newLog('t_single', 'Single resident leak', ids: rahul!['id'] as String, names: 'Rahul Sharma'));
      await service.insertUserLog(newLog('t_both', 'Both residents no water', ids: '${rahul['id']},${vikram!['id']}', names: 'Rahul Sharma, Vikram Patel'));
    });

    await openUserLogs(tester);
    await tester.tap(find.byKey(const ValueKey('filterFloor_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('filterRoom_room_101')));
    await tester.pumpAndSettle();
    expect(find.text('Single resident leak'), findsOneWidget);
    expect(find.text('Both residents no water'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey('filterResident_${vikram!['id']}')));
    await tester.pumpAndSettle();
    expect(find.text('Both residents no water'), findsOneWidget);
    expect(find.text('Single resident leak'), findsNothing);

    await tester.tap(find.byKey(ValueKey('filterResident_${rahul!['id']}')));
    await tester.pumpAndSettle();
    expect(find.text('Both residents no water'), findsOneWidget);
    expect(find.text('Single resident leak'), findsOneWidget);
  });

  /// Picks a date and a time with the two picker tiles (accepting the defaults).
  Future<void> pickReminder(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('reminderDateTile')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reminderDateTile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reminderTimeTile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('Card shows the issue as the reminder content and the time separately', (tester) async {
    final at = DateTime.now().add(const Duration(days: 1));
    await tester.runAsync(() => sl<DatabaseService>().insertUserLog(newLog('t_rem', 'Reminder card check', note: 'Reminder card check', at: at.toIso8601String())));
    await openUserLogs(tester);
    expect(find.text('Reminder: Reminder card check'), findsOneWidget);
    final timeRow = find.byKey(const ValueKey('reminderTime_t_rem'));
    expect(timeRow, findsOneWidget);
    expect(find.descendant(of: timeRow, matching: find.textContaining('At ')), findsOneWidget);
    expect(find.descendant(of: timeRow, matching: find.text('Overdue')), findsNothing);
  });

  testWidgets('Card without a reminder says so; legacy note text is still shown', (tester) async {
    await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      await service.insertUserLog(newLog('t_none', 'No reminder log'));
      await service.insertUserLog(newLog('t_legacy', 'Legacy note log', note: 'Old plumber note'));
    });
    await openUserLogs(tester);
    expect(find.text('No reminder set'), findsWidgets);
    expect(find.text('Reminder: Old plumber note'), findsOneWidget);
  });

  testWidgets('Create form validates location and residents; reminder is a date/time picker with no note field', (tester) async {
    await openUserLogs(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    // The separate reminder note field is gone; date and time are picker tiles
    expect(find.widgetWithText(TextFormField, 'Reminder note'), findsNothing);
    expect(find.byKey(const ValueKey('reminderDateTile')), findsOneWidget);
    expect(find.byKey(const ValueKey('reminderTimeTile')), findsOneWidget);
    expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);
    expect(find.byIcon(Icons.access_time_rounded), findsOneWidget);
    expect(find.text('Select date'), findsOneWidget);
    expect(find.text('Select time'), findsOneWidget);

    await tapSave(tester, 'Save User Complaint & Set Remainder');
    await tester.pumpAndSettle();
    expect(find.text('Issue title is required'), findsOneWidget);
    expect(find.text('Select a floor'), findsOneWidget);
    expect(find.text('Select a room'), findsOneWidget);

    // Room with residents requires at least one resident
    await tester.enterText(find.widgetWithText(TextFormField, 'Issue Title *'), 'Validation check');
    await pickFloorAndRoom(tester, 'Floor 1', 'Room 101');
    await tapSave(tester, 'Save User Complaint & Set Remainder');
    await tester.pumpAndSettle();
    expect(find.text('Select at least one resident'), findsOneWidget);

    // Nothing was saved
    final logs = await tester.runAsync(() => sl<DatabaseService>().getUserLogs());
    expect(logs!.any((l) => l['title'] == 'Validation check'), isFalse);
  });

  testWidgets('Picking a reminder fills the date and time tiles and can be cleared', (tester) async {
    await openUserLogs(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    await pickReminder(tester);
    expect(find.text('Select date'), findsNothing);
    expect(find.text('Select time'), findsNothing);
    final clear = find.byKey(const ValueKey('reminderTimeClear'));
    expect(clear, findsOneWidget);

    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('Select date'), findsOneWidget);
    expect(find.text('Select time'), findsOneWidget);
  });

  testWidgets('Create a log for two residents; reminder uses the issue title and a picked date/time', (tester) async {
    await openUserLogs(tester);
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Issue Title *'), 'Shared geyser fault');
    await pickFloorAndRoom(tester, 'Floor 1', 'Room 101');
    await tester.tap(find.byKey(const ValueKey('formSelectAllResidents')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Detailed Notes'), 'MCB trips when geyser is on');
    await pickReminder(tester);

    await tapSave(tester, 'Save User Complaint & Set Remainder');
    await settle(tester);

    final logs = await tester.runAsync(() => sl<DatabaseService>().getUserLogs());
    final saved = logs!.firstWhere((l) => l['title'] == 'Shared geyser fault');
    expect(saved['room_id'], 'room_101');
    expect(saved['floor_number'], 1);
    expect((saved['resident_ids'] as String).split(',').length, 2);
    expect(saved['resident_name'], 'Rahul Sharma, Vikram Patel');
    expect(saved['notes'], 'MCB trips when geyser is on');
    // Reminder content is the issue title (no separate note); time is stored on its own
    expect(saved['remainder_text'], 'Shared geyser fault');
    final at = DateTime.parse(saved['remainder_at'] as String);
    expect(at.isAfter(DateTime.now()), isTrue);
    expect(saved['remainder'], contains('Shared geyser fault'));
    expect(find.text('Shared geyser fault'), findsOneWidget);
  });

  testWidgets('Owner can edit a saved log: title, residents and reminder', (tester) async {
    final rahul = await tester.runAsync(() => residentNamed('Rahul Sharma'));
    final vikram = await tester.runAsync(() => residentNamed('Vikram Patel'));
    final old = DateTime.now().add(const Duration(days: 2)).toIso8601String();
    await tester.runAsync(() => sl<DatabaseService>().insertUserLog(newLog('t_edit', 'Editable fan issue', ids: rahul!['id'] as String, names: 'Rahul Sharma', note: 'Electrician', at: old)));

    await openUserLogs(tester);
    final editBtn = find.byKey(const ValueKey('editUserLog_t_edit'));
    await tester.ensureVisible(editBtn);
    await tester.pumpAndSettle();
    await tester.tap(editBtn);
    await tester.pumpAndSettle();

    // Pre-filled from the saved record; no separate reminder note field
    expect(find.text('Edit User Complaint'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Editable fan issue'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Reminder note'), findsNothing);
    expect(find.text('Select date'), findsNothing);
    final field = tester.widget<FilterChip>(find.byKey(ValueKey('formResident_${rahul!['id']}')));
    expect(field.selected, isTrue);

    await tester.enterText(find.widgetWithText(TextFormField, 'Editable fan issue'), 'Fan replaced');
    await tester.tap(find.byKey(ValueKey('formResident_${vikram!['id']}')));
    await tester.pumpAndSettle();

    // The saved (unchanged) reminder time is still accepted
    await tapSave(tester, 'Update Complaint');
    await settle(tester);

    final logs = await tester.runAsync(() => sl<DatabaseService>().getUserLogs());
    final saved = logs!.firstWhere((l) => l['id'] == 't_edit');
    expect(saved['title'], 'Fan replaced');
    expect(saved['remainder_text'], 'Fan replaced');
    expect((saved['resident_ids'] as String).split(',').toSet(), {rahul['id'], vikram['id']});
    expect(saved['resident_name'], 'Rahul Sharma, Vikram Patel');
    expect(saved['remainder_at'], old);
    expect(find.text('Fan replaced'), findsOneWidget);
  });
}
