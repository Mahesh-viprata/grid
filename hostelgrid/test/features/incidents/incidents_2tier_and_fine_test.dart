import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
    if (sl.isRegistered<DatabaseService>()) {
      await sl<DatabaseService>().close();
    }
  });

  testWidgets('Feature 5: Incidents Fine Fix - fine tag displayed ONLY IF fine > 0; 0 fine badges for verbal warnings', (WidgetTester tester) async {
    await tester.runAsync(() async {
      final dbService = sl<DatabaseService>();

      // 1. Incident with fine entered by owner (₹500 for Property Damage)
      await dbService.insertIncident({
        'id': 'inc_fine_500',
        'resident_name': 'Sai Harshith',
        'room_number': '101',
        'category': 'Property Damage',
        'severity': 'Medium',
        'fine_amount': 500.0,
        'notes': 'Broken chair armrest',
        'action_taken': '₹500 Penalty Levied',
        'timestamp': '2026-10-04 14:00',
      });

      // 2. Incident with NO fine entered (Verbal Warning, fine = 0.0)
      await dbService.insertIncident({
        'id': 'inc_no_fine',
        'resident_name': 'Kiran Kumar',
        'room_number': '101',
        'category': 'Curfew Delay',
        'severity': 'Low',
        'fine_amount': 0.0,
        'notes': '10 min late entry past curfew',
        'action_taken': 'Verbal Warning',
        'timestamp': '2026-10-04 15:00',
      });

      await tester.pumpWidget(
        const MaterialApp(home: IncidentsDiaryPage(initialTab: 'incidents')),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Verify fine badge exists for the ₹500 fine incident
    expect(find.text('Fine: ₹500'), findsOneWidget);
    expect(find.byKey(const ValueKey('incidentFineBadge')), findsOneWidget);

    // Verify verbal warning does NOT display any fine badge (0 fine tags)
    expect(find.text('Fine: ₹0'), findsNothing);
    expect(find.text('Action: Verbal Warning'), findsOneWidget);
  });

  testWidgets('Feature 6: 2-Tier Log Architecture - toggle Incident Logs vs. User Logs with remainder tracking and filters', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      String now() => DateTime.now().toIso8601String();
      Map<String, dynamic> log(String id, String title, String roomId, String roomNo, int floor, String remainder) => {
            'id': id,
            'category': 'Fan & Geyser',
            'title': title,
            'floor_number': floor,
            'room_id': roomId,
            'room_number': roomNo,
            'resident_ids': '',
            'resident_name': 'No resident',
            'priority': 'High',
            'status': 'Open',
            'remainder': remainder,
            'remainder_text': remainder,
            'notes': '',
            'created_at': now(),
            'remainder_notified': 0,
          };
      await service.insertUserLog(log('f6_a', 'Room 101 Ceiling Fan', 'room_101', '101', 1, 'Electrician to replace capacitor today at 5:00 PM'));
      await service.insertUserLog(log('f6_b', 'Room 201 Housekeeping', 'room_201', '201', 2, 'Housekeeper assigned'));
      await tester.pumpWidget(
        const MaterialApp(home: IncidentsDiaryPage()),
      );
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();

    // Verify 2-Tier Segmented Control buttons
    expect(find.byKey(const ValueKey('tabBtnIncidentLogs')), findsOneWidget);
    expect(find.byKey(const ValueKey('tabBtnUserLogs')), findsOneWidget);

    // User Logs is the primary tab and opens first; Incident Logs is secondary
    expect(find.byKey(const ValueKey('containerUserLogsView')), findsOneWidget);
    expect(find.byKey(const ValueKey('containerIncidentLogsView')), findsNothing);
    expect(find.textContaining('User Logs'), findsOneWidget);
    expect(find.textContaining('Incident Logs'), findsOneWidget);
    final userTabX = tester.getCenter(find.byKey(const ValueKey('tabBtnUserLogs'))).dx;
    final incidentTabX = tester.getCenter(find.byKey(const ValueKey('tabBtnIncidentLogs'))).dx;
    expect(userTabX, lessThan(incidentTabX), reason: 'User Logs tab comes first');

    // Switch to Incident Logs (secondary) and back
    await tester.tap(find.byKey(const ValueKey('tabBtnIncidentLogs')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('containerIncidentLogsView')), findsOneWidget);
    expect(find.byKey(const ValueKey('containerUserLogsView')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tabBtnUserLogs')));
    await tester.pumpAndSettle();

    // Verify User Logs View is active
    expect(find.byKey(const ValueKey('containerUserLogsView')), findsOneWidget);
    expect(find.byKey(const ValueKey('containerIncidentLogsView')), findsNothing);

    // Only owner-created logs are shown (no dummy seed data)
    expect(find.text('Room 101 Ceiling Fan'), findsOneWidget);
    expect(find.text('Room 201 Housekeeping'), findsOneWidget);
    expect(find.text('Room 103 Geyser Issue'), findsNothing);
    expect(find.text('Common Mess Food Quality'), findsNothing);

    // Verify reminder tracking is rendered on cards
    expect(find.textContaining('Reminder:'), findsWidgets);
    expect(find.textContaining('Electrician to replace capacitor today at 5:00 PM'), findsOneWidget);

    // Verify Card Actions: Mark Resolved, Edit Reminder, WhatsApp
    expect(find.text('Mark Resolved'), findsWidgets);
    expect(find.text('Edit Reminder'), findsWidgets);
    expect(find.text('WhatsApp'), findsWidgets);

    // Test WhatsApp Update Dialog on User Log
    final whatsAppButtons = find.text('WhatsApp');
    await tester.tap(whatsAppButtons.first);
    await tester.pumpAndSettle();
    expect(find.text('WhatsApp Complaint Update'), findsOneWidget);
    expect(find.text('Send WhatsApp'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Test Edit Reminder Dialog
    final editRemainderButtons = find.text('Edit Reminder');
    await tester.tap(editRemainderButtons.first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Edit Reminder:'), findsOneWidget);
    expect(find.text('Save Reminder'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    // Location filter is dynamic: Floor -> Rooms -> Residents (replaces the old hardcoded chip)
    expect(find.text('Floor 1 (101/102)'), findsNothing);
    expect(find.byKey(const ValueKey('filterFloor_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterFloor_2')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filterFloor_1')));
    await tester.pumpAndSettle();
    // Floor 1 shows its rooms and only the complaints for rooms on that floor
    expect(find.byKey(const ValueKey('filterRoom_room_101')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterRoom_room_102')), findsOneWidget);
    expect(find.byKey(const ValueKey('filterRoom_room_201')), findsNothing);
    expect(find.text('Room 101 Ceiling Fan'), findsOneWidget);
    expect(find.text('Room 201 Housekeeping'), findsNothing);

    // Test Report User Issue Modal Button
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sheetLogUserIssue')), findsOneWidget);
    expect(find.text('Log User / Facility Complaint'), findsOneWidget);
    expect(find.text('Save User Complaint & Set Remainder'), findsOneWidget);

    // Close modal
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Log User / Facility Complaint'), findsNothing);
  });

  testWidgets('Narrow phone width: user log and incident cards do not overflow', (WidgetTester tester) async {
    // ~322px of card width, matching the overflow reported in flutter_logs.txt
    await tester.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async {
      final service = sl<DatabaseService>();
      await service.insertUserLog({
        'id': 'narrow_1',
        'category': 'Power & Water Supply',
        'title': 'Overflow check',
        'floor_number': 1,
        'room_id': 'room_101',
        'room_number': '101',
        'resident_ids': '',
        'resident_name': 'Rahul Sharma, Vikram Patel',
        'priority': 'Medium',
        'status': 'In Progress',
        'remainder': 'Electrician visit',
        'remainder_text': 'Electrician visit',
        'remainder_at': DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
        'notes': 'Long note to make the card tall enough',
        'created_at': DateTime.now().toIso8601String(),
        'remainder_notified': 0,
      });
      await service.insertIncident({
        'id': 'narrow_inc',
        'resident_name': 'Rahul Sharma With A Long Name',
        'room_number': '101',
        'category': 'Smoking / Liquor in Premises (₹1,000)',
        'severity': 'High',
        'fine_amount': 1000.0,
        'notes': 'x',
        'action_taken': '₹1,000 Penalty Levied after written warning',
        'timestamp': '2026-10-02 14:30',
      });
      await tester.pumpWidget(const MaterialApp(home: IncidentsDiaryPage(initialTab: 'incidents')));
      await Future.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
    expect(find.textContaining('Rahul Sharma With A Long Name'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tabBtnUserLogs')));
    await tester.pumpAndSettle();
    expect(find.text('Overflow check'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
