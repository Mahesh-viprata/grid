import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:hostelgrid/core/services/notification_service.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MockLocalNotificationsPlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final List<Map<String, dynamic>> scheduledNotifications = [];
  final List<Map<String, dynamic>> shownNotifications = [];
  final List<int> cancelledNotifications = [];
  final List<AndroidNotificationChannel> createdChannels = [];
  bool initializeCalled = false;
  int initializeCallCount = 0;

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    void Function(NotificationResponse)? onDidReceiveNotificationResponse,
    void Function(NotificationResponse)? onDidReceiveBackgroundNotificationResponse,
  }) async {
    initializeCalled = true;
    initializeCallCount++;
    return true;
  }

  bool throwOnShow = false;

  @override
  Future<void> show(
    int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails, {
    String? payload,
  }) async {
    if (throwOnShow) {
      throw Exception('Simulated notification dispatch failure');
    }
    shownNotifications.add({
      'id': id,
      'title': title,
      'body': body,
      'details': notificationDetails,
      'payload': payload,
    });
  }

  @override
  Future<void> zonedSchedule(
    int id,
    String? title,
    String? body,
    tz.TZDateTime scheduledDate,
    NotificationDetails notificationDetails, {
    required UILocalNotificationDateInterpretation uiLocalNotificationDateInterpretation,
    required AndroidScheduleMode androidScheduleMode,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    scheduledNotifications.add({
      'id': id,
      'title': title,
      'body': body,
      'scheduledDate': scheduledDate,
      'notificationDetails': notificationDetails,
      'payload': payload,
      'androidScheduleMode': androidScheduleMode,
    });
  }

  @override
  Future<void> cancel(int id, {String? tag}) async {
    cancelledNotifications.add(id);
    scheduledNotifications.removeWhere((n) => n['id'] == id);
    shownNotifications.removeWhere((n) => n['id'] == id);
  }

  @override
  Future<void> cancelAll() async {
    cancelledNotifications.addAll(scheduledNotifications.map((n) => n['id'] as int));
    scheduledNotifications.clear();
    shownNotifications.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('NotificationService Comprehensive Test Suite', () {
    late NotificationService notificationService;
    late DatabaseService databaseService;
    late MockLocalNotificationsPlugin mockPlugin;
    late Database db;

    setUp(() async {
      mockPlugin = MockLocalNotificationsPlugin();
      databaseFactory = databaseFactoryFfi;
      db = await databaseFactory.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (database, version) async {
            await DatabaseService.createTables(database);
          },
        ),
      );
      databaseService = DatabaseService(database: db);
      await DatabaseService.ensureUserLogsSchema(db);
      await db.delete('user_logs');
      notificationService = NotificationService(notificationsPlugin: mockPlugin);
    });

    tearDown(() async {
      await db.close();
    });

    test('initialization is idempotent and does not re-initialize on subsequent calls', () async {
      expect(notificationService.isInitialized, isFalse);

      await notificationService.initialize();
      expect(notificationService.isInitialized, isTrue);
      expect(mockPlugin.initializeCallCount, 1);

      // Second call must return early
      await notificationService.initialize();
      expect(mockPlugin.initializeCallCount, 1);
    });

    test('scheduleReminder accepts future dates and schedules with inexactAllowWhileIdle (no exact-alarm permission)', () async {
      await notificationService.initialize();

      final futureDate = DateTime.now().add(const Duration(hours: 4));
      await notificationService.scheduleReminder(
        id: 777,
        title: 'Geyser Maintenance',
        body: 'Room 203 - Electrician Scheduled',
        scheduledDate: futureDate,
        payload: 'user_log:log_777',
      );

      expect(mockPlugin.scheduledNotifications.length, 1);
      final scheduled = mockPlugin.scheduledNotifications.first;
      expect(scheduled['id'], 777);
      expect(scheduled['title'], 'Geyser Maintenance');
      expect(scheduled['body'], 'Room 203 - Electrician Scheduled');
      expect(scheduled['payload'], 'user_log:log_777');
      expect(scheduled['androidScheduleMode'], AndroidScheduleMode.inexactAllowWhileIdle);
    });

    test('scheduleReminder silently ignores past dates to prevent system crashes', () async {
      await notificationService.initialize();

      final pastDate = DateTime.now().subtract(const Duration(hours: 1));
      await notificationService.scheduleReminder(
        id: 888,
        title: 'Past Task',
        body: 'Should not schedule',
        scheduledDate: pastDate,
      );

      expect(mockPlugin.scheduledNotifications.isEmpty, isTrue);
    });

    test('showInstantNotification dispatches immediately to platform notification center', () async {
      await notificationService.initialize();

      await notificationService.showInstantNotification(
        id: 999,
        title: '⚠️ Immediate Urgent Breach Notice',
        body: 'Resident Karthik Reddy arrears exceed security deposit',
        payload: 'resident:res_7',
        channelId: NotificationService.channelDuesId,
      );

      expect(mockPlugin.shownNotifications.length, 1);
      final shown = mockPlugin.shownNotifications.first;
      expect(shown['id'], 999);
      expect(shown['title']!.contains('Urgent Breach Notice'), isTrue);
      expect(shown['payload'], 'resident:res_7');
    });

    test('cancelNotification cancels targeted notification without affecting others', () async {
      await notificationService.initialize();

      final futureDate = DateTime.now().add(const Duration(days: 2));
      await notificationService.scheduleReminder(
        id: 101,
        title: 'Task 1',
        body: 'Description 1',
        scheduledDate: futureDate,
      );
      await notificationService.scheduleReminder(
        id: 102,
        title: 'Task 2',
        body: 'Description 2',
        scheduledDate: futureDate,
      );

      expect(mockPlugin.scheduledNotifications.length, 2);

      await notificationService.cancelNotification(101);

      expect(mockPlugin.cancelledNotifications.contains(101), isTrue);
      expect(mockPlugin.scheduledNotifications.length, 1);
      expect(mockPlugin.scheduledNotifications.first['id'], 102);
    });

    test('syncPendingDatabaseReminders processes multiple overdue logs and avoids duplicates', () async {
      await notificationService.initialize();

      final overdueTime = DateTime.now().subtract(const Duration(hours: 3)).toIso8601String();
      final futureTime = DateTime.now().add(const Duration(hours: 5)).toIso8601String();

      // Log 1: Overdue unnotified -> Should trigger notification
      await databaseService.insertUserLog({
        'id': 'log_overdue_1',
        'category': 'Plumbing',
        'title': 'Bathroom leak tap',
        'room_number': '104',
        'resident_name': 'Karthik Reddy',
        'priority': 'High',
        'status': 'Open',
        'remainder': 'Plumber visit',
        'remainder_text': 'Plumber visit',
        'remainder_at': overdueTime,
        'remainder_notified': 0,
        'created_at': overdueTime,
      });

      // Log 2: Overdue unnotified -> Should trigger notification
      await databaseService.insertUserLog({
        'id': 'log_overdue_2',
        'category': 'WiFi',
        'title': 'Router reboot needed',
        'room_number': '201',
        'resident_name': 'Deepak Joshi',
        'priority': 'Medium',
        'status': 'Open',
        'remainder': 'Airtel technician',
        'remainder_text': 'Airtel technician',
        'remainder_at': overdueTime,
        'remainder_notified': 0,
        'created_at': overdueTime,
      });

      // Log 3: Overdue ALREADY notified -> Must NOT trigger notification
      await databaseService.insertUserLog({
        'id': 'log_already_notified',
        'category': 'Housekeeping',
        'title': 'Deep cleaning Room 105',
        'room_number': '105',
        'resident_name': 'Kiran Reddy',
        'priority': 'Low',
        'status': 'Open',
        'remainder': 'Staff follow-up',
        'remainder_text': 'Staff follow-up',
        'remainder_at': overdueTime,
        'remainder_notified': 1,
        'created_at': overdueTime,
      });

      // Log 4: Future reminder -> Must NOT trigger notification
      await databaseService.insertUserLog({
        'id': 'log_future',
        'category': 'Carpentry',
        'title': 'Wardrobe hinge fix',
        'room_number': '302',
        'resident_name': 'Vijay D',
        'priority': 'Low',
        'status': 'Open',
        'remainder': 'Carpenter scheduled',
        'remainder_text': 'Carpenter scheduled',
        'remainder_at': futureTime,
        'remainder_notified': 0,
        'created_at': overdueTime,
      });

      // Execute database sync
      await notificationService.syncPendingDatabaseReminders(databaseService);

      // Verify that exactly 2 overdue notifications were shown
      expect(mockPlugin.shownNotifications.length, 2);
      final titles = mockPlugin.shownNotifications.map((n) => n['title'] as String).toList();
      expect(titles.any((t) => t.contains('Bathroom leak tap')), isTrue);
      expect(titles.any((t) => t.contains('Router reboot needed')), isTrue);

      // Verify both are now marked remainder_notified = 1 in database
      final pendingAfter = await databaseService.getPendingUserLogReminders();
      expect(pendingAfter.isEmpty, isTrue);

      // Running sync a second time should trigger 0 notifications (no spam)
      mockPlugin.shownNotifications.clear();
      await notificationService.syncPendingDatabaseReminders(databaseService);
      expect(mockPlugin.shownNotifications.isEmpty, isTrue);
    });

    test('syncPendingDatabaseReminders handles null and missing fields gracefully', () async {
      await notificationService.initialize();

      final overdueTime = DateTime.now().subtract(const Duration(hours: 1)).toIso8601String();
      await databaseService.insertUserLog({
        'id': 'log_sparse',
        'category': 'General',
        'title': 'Task Reminder',
        'room_number': '101',
        'resident_name': 'Rahul S',
        'priority': 'Normal',
        'status': 'Open',
        'remainder': 'Quick check',
        'remainder_at': overdueTime,
        'remainder_notified': 0,
        'created_at': overdueTime,
      });

      // Must not throw NPE or crash
      await notificationService.syncPendingDatabaseReminders(databaseService);
      expect(mockPlugin.shownNotifications.length, 1);
      expect(mockPlugin.shownNotifications.first['title']!.contains('Task Reminder'), isTrue);
    });

    test('syncPendingDatabaseReminders fires overdue dues and PTP reminders on channelDuesId', () async {
      await notificationService.initialize();

      final overdueDate = DateTime.now().subtract(const Duration(days: 5)).toIso8601String().substring(0, 10);
      final overduePtp = DateTime.now().subtract(const Duration(hours: 4)).toIso8601String().replaceAll('T', ' ');
      final futurePtp = DateTime.now().add(const Duration(days: 3)).toIso8601String().replaceAll('T', ' ');

      // 1. Overdue rent due without PTP -> should trigger overdue rent notification
      await db.insert('dues', {
        'id': 'due_overdue_rent_1',
        'resident_id': 'res_1',
        'resident_name': 'Nikhil Rao',
        'room_number': '104',
        'bed_label': 'A',
        'amount': 13000.0,
        'due_date': overdueDate,
        'status': 'unpaid',
        'reminder_notified': 0,
      });

      // 2. Overdue PTP commitment -> should trigger PTP due notification
      await db.insert('dues', {
        'id': 'due_ptp_due_1',
        'resident_id': 'res_2',
        'resident_name': 'Gautam Mehta',
        'room_number': '105',
        'bed_label': 'E',
        'amount': 5700.0,
        'due_date': overdueDate,
        'ptp_date': overduePtp,
        'status': 'unpaid',
        'reminder_notified': 0,
      });

      // 3. Due with FUTURE PTP -> alerts are snoozed, must NOT trigger
      await db.insert('dues', {
        'id': 'due_future_ptp',
        'resident_id': 'res_3',
        'resident_name': 'Saurabh Mishra',
        'room_number': '303',
        'bed_label': 'B',
        'amount': 8200.0,
        'due_date': overdueDate,
        'ptp_date': futurePtp,
        'status': 'unpaid',
        'reminder_notified': 0,
      });

      // 4. Already paid due -> must NOT trigger
      await db.insert('dues', {
        'id': 'due_paid',
        'resident_id': 'res_4',
        'resident_name': 'Rahul Verma',
        'room_number': '101',
        'bed_label': 'A',
        'amount': 6500.0,
        'due_date': overdueDate,
        'status': 'paid',
        'reminder_notified': 0,
      });

      await notificationService.syncPendingDatabaseReminders(databaseService);

      // Verify that exactly 2 dues notifications were shown (overdue rent & overdue PTP)
      expect(mockPlugin.shownNotifications.length, 2);

      final ptpNotif = mockPlugin.shownNotifications.firstWhere(
        (n) => (n['title'] as String).contains('PTP Commitment Due'),
      );
      expect(ptpNotif['title'], contains('Gautam Mehta'));
      expect(ptpNotif['body'], contains('5700'));

      final overdueNotif = mockPlugin.shownNotifications.firstWhere(
        (n) => (n['title'] as String).contains('Rent Overdue Alert'),
      );
      expect(overdueNotif['title'], contains('Nikhil Rao'));
      expect(overdueNotif['body'], contains('13000'));

      // Both must be marked reminder_notified = 1
      final pendingDues = await databaseService.getPendingDuesReminders();
      expect(pendingDues.isEmpty, isTrue);

      // Second sync triggers 0 notifications (no duplicate alerts)
      mockPlugin.shownNotifications.clear();
      await notificationService.syncPendingDatabaseReminders(databaseService);
      expect(mockPlugin.shownNotifications.isEmpty, isTrue);
    });

    test('showInstantNotification returns true on success and false on failure', () async {
      await notificationService.initialize();

      // Successful dispatch
      mockPlugin.throwOnShow = false;
      final success = await notificationService.showInstantNotification(
        id: 777,
        title: 'Success Test',
        body: 'Body',
      );
      expect(success, isTrue);
      expect(mockPlugin.shownNotifications.length, 1);

      // Failed dispatch
      mockPlugin.throwOnShow = true;
      final failure = await notificationService.showInstantNotification(
        id: 778,
        title: 'Failure Test',
        body: 'Body',
      );
      expect(failure, isFalse);
    });

    test('syncPendingDatabaseReminders preserves un-notified state if notification dispatch throws', () async {
      await notificationService.initialize();

      final overdueDate = DateTime.now().subtract(const Duration(days: 2)).toIso8601String().substring(0, 10);
      await db.insert('dues', {
        'id': 'due_retry_test',
        'resident_id': 'res_retry',
        'resident_name': 'Retry Resident',
        'room_number': '201',
        'bed_label': 'A',
        'amount': 4500.0,
        'due_date': overdueDate,
        'status': 'unpaid',
        'reminder_notified': 0,
      });

      // Simulate notification failure
      mockPlugin.throwOnShow = true;
      await notificationService.syncPendingDatabaseReminders(databaseService);

      // Because dispatch failed, reminder_notified must NOT be marked as 1
      final stillPending = await databaseService.getPendingDuesReminders();
      expect(stillPending.any((d) => d['id'] == 'due_retry_test'), isTrue);

      // Now dispatch succeeds (e.g. permission granted / device recovered)
      mockPlugin.throwOnShow = false;
      await notificationService.syncPendingDatabaseReminders(databaseService);

      // Notification shown and reminder marked as notified
      expect(mockPlugin.shownNotifications.any((n) => (n['title'] as String).contains('Retry Resident')), isTrue);
      final pendingAfter = await databaseService.getPendingDuesReminders();
      expect(pendingAfter.any((d) => d['id'] == 'due_retry_test'), isFalse);
    });
  });
}
