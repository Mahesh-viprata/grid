import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:hostelgrid/core/services/notification_service.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeFlutterLocalNotificationsPlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final List<Map<String, dynamic>> scheduledNotifications = [];
  final List<Map<String, dynamic>> shownNotifications = [];
  final List<int> cancelledNotifications = [];

  NotificationAppLaunchDetails? launchDetails;

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async {
    return launchDetails;
  }

  @override
  Future<bool?> initialize(
    InitializationSettings initializationSettings, {
    void Function(NotificationResponse)? onDidReceiveNotificationResponse,
    void Function(NotificationResponse)? onDidReceiveBackgroundNotificationResponse,
  }) async {
    return true;
  }

  @override
  Future<void> show(
    int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails, {
    String? payload,
  }) async {
    shownNotifications.add({
      'id': id,
      'title': title,
      'body': body,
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
      'payload': payload,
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
    scheduledNotifications.clear();
    shownNotifications.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('NotificationService Tests', () {
    late NotificationService notificationService;
    late DatabaseService databaseService;
    late FakeFlutterLocalNotificationsPlugin fakePlugin;
    late Database db;

    setUp(() async {
      fakePlugin = FakeFlutterLocalNotificationsPlugin();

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
      notificationService = NotificationService(notificationsPlugin: fakePlugin);
    });

    tearDown(() async {
      await db.close();
    });

    test('initializes without throwing', () async {
      await notificationService.initialize();
      expect(notificationService.isInitialized, isTrue);
    });

    test('syncPendingDatabaseReminders notifies and marks notified in database', () async {
      await notificationService.initialize();

      // Insert an overdue reminder in user_logs
      final overdueTime = DateTime.now().subtract(const Duration(hours: 2)).toIso8601String();
      await databaseService.insertUserLog({
        'id': 'test_log_overdue_1',
        'category': 'Maintenance',
        'title': 'Electrician visit geyser',
        'room_number': '101',
        'resident_name': 'Rahul Sharma',
        'priority': 'High',
        'status': 'Open',
        'remainder': 'Electrician visit geyser',
        'remainder_text': 'Electrician visit geyser',
        'remainder_at': overdueTime,
        'remainder_notified': 0,
        'created_at': overdueTime,
      });

      // Verify pending count is 1
      final pendingBefore = await databaseService.getPendingUserLogReminders();
      expect(pendingBefore.length, 1);

      // Run sync
      await notificationService.syncPendingDatabaseReminders(databaseService);

      // Verify shown notification in fake plugin
      expect(fakePlugin.shownNotifications.length, 1);
      expect(fakePlugin.shownNotifications.first['title']!.contains('Electrician visit geyser'), isTrue);

      // Verify pending count is now 0 (marked as notified)
      final pendingAfter = await databaseService.getPendingUserLogReminders();
      expect(pendingAfter.isEmpty, isTrue);
    });

    test('schedules future reminder into platform', () async {
      await notificationService.initialize();

      final futureDate = DateTime.now().add(const Duration(days: 1));
      await notificationService.scheduleReminder(
        id: 12345,
        title: 'Geyser Repair',
        body: 'Room 101',
        scheduledDate: futureDate,
        payload: 'user_log:123',
      );

      expect(fakePlugin.scheduledNotifications.length, 1);
      expect(fakePlugin.scheduledNotifications.first['id'], 12345);
      expect(fakePlugin.scheduledNotifications.first['title'], 'Geyser Repair');
    });

    test('getNotificationAppLaunchPayload returns null when app launched normally', () async {
      await notificationService.initialize();
      final payload = await notificationService.getNotificationAppLaunchPayload();
      expect(payload, isNull);
    });

    test('getNotificationAppLaunchPayload returns payload when launched from notification', () async {
      await notificationService.initialize();
      fakePlugin.launchDetails = const NotificationAppLaunchDetails(
        true,
        notificationResponse: NotificationResponse(
          notificationResponseType: NotificationResponseType.selectedNotification,
          payload: 'due:test_due_uuid',
        ),
      );
      final payload = await notificationService.getNotificationAppLaunchPayload();
      expect(payload, 'due:test_due_uuid');
    });
    test('cancels scheduled notification from platform', () async {
      await notificationService.initialize();

      final futureDate = DateTime.now().add(const Duration(days: 1));
      await notificationService.scheduleReminder(
        id: 12345,
        title: 'Geyser Repair',
        body: 'Room 101',
        scheduledDate: futureDate,
      );
      expect(fakePlugin.scheduledNotifications.length, 1);

      await notificationService.cancelNotification(12345);
      expect(fakePlugin.scheduledNotifications.isEmpty, isTrue);
      expect(fakePlugin.cancelledNotifications.contains(12345), isTrue);
    });
  });
}
