import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'database_service.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _notificationsPlugin;
  bool _isInitialized = false;

  NotificationService({FlutterLocalNotificationsPlugin? notificationsPlugin})
      : _notificationsPlugin = notificationsPlugin ?? FlutterLocalNotificationsPlugin();

  static const String channelRemindersId = 'hostelgrid_reminders';
  static const String channelDuesId = 'hostelgrid_dues';

  bool get isInitialized => _isInitialized;

  /// Returns the notification payload if the app was launched by tapping a notification (HG-06).
  Future<String?> getNotificationAppLaunchPayload() async {
    if (kIsWeb) return null;
    try {
      final details = await _notificationsPlugin.getNotificationAppLaunchDetails();
      if (details != null && details.didNotificationLaunchApp) {
        return details.notificationResponse?.payload;
      }
    } catch (_) {
      // Graceful fallback for non-mobile platforms / tests
    }
    return null;
  }

  /// Initializes timezone data, notification channels, and platform settings.
  Future<void> initialize({void Function(NotificationResponse)? onNotificationTap}) async {
    if (_isInitialized) return;

    // 1. Initialize timezones
    tz.initializeTimeZones();

    // 2. Platform initialization settings
    const androidSettings = AndroidInitializationSettings('@drawable/ic_stat_hostelgrid');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(defaultActionName: 'Open notification');

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
    );

    // 3. Initialize plugin
    await _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: onNotificationTap,
    );

    // 4. Create Android notification channels if on Android
    if (!kIsWeb && Platform.isAndroid) {
      final androidPlatform = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      if (androidPlatform != null) {
        const remindersChannel = AndroidNotificationChannel(
          channelRemindersId,
          'Maintenance & Reminders',
          description: 'Scheduled reminders for complaints, facility repairs, and tasks',
          importance: Importance.high,
          enableVibration: true,
          playSound: true,
        );

        const duesChannel = AndroidNotificationChannel(
          channelDuesId,
          'Rent Dues & PTP Alerts',
          description: 'Notifications for tenant dues and Promise-To-Pay follow-ups',
          importance: Importance.high,
          enableVibration: true,
          playSound: true,
        );

        await androidPlatform.createNotificationChannel(remindersChannel);
        await androidPlatform.createNotificationChannel(duesChannel);
      }
    }

    _isInitialized = true;
  }

  /// Requests notification permissions for Android 13+ (API 33+) and iOS.
  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;

    if (Platform.isAndroid) {
      final androidPlatform = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlatform != null) {
        final granted = await androidPlatform.requestNotificationsPermission();
        return granted ?? false;
      }
    } else if (Platform.isIOS) {
      final iosPlatform = _notificationsPlugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (iosPlatform != null) {
        final granted = await iosPlatform.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
    }
    return true;
  }

  /// Schedules a local push notification at [scheduledDate].
  ///
  /// Uses inexact-while-idle delivery (may arrive a few minutes late under Doze)
  /// so no exact-alarm permission is needed: SCHEDULE_EXACT_ALARM is denied by
  /// default on Android 14+, and USE_EXACT_ALARM is restricted by Google Play to
  /// alarm/calendar apps.
  Future<void> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
    String channelId = channelRemindersId,
  }) async {
    // If the scheduled date is already in the past, do not schedule
    if (scheduledDate.isBefore(DateTime.now())) return;

    try {
      final tzDateTime = tz.TZDateTime.from(scheduledDate, tz.local);

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelId == channelRemindersId ? 'Maintenance & Reminders' : 'Rent Dues & PTP Alerts',
        channelDescription: 'Scheduled HostelGrid notification',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_stat_hostelgrid',
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tzDateTime,
        notificationDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } catch (_) {
      // Graceful fallback for non-mobile platforms or headless environments
    }
  }

  /// Cancels a scheduled or active notification by ID.
  Future<void> cancelNotification(int id) async {
    try {
      await _notificationsPlugin.cancel(id);
    } catch (_) {
      // Graceful fallback
    }
  }

  /// Cancels all scheduled and displayed notifications (used on Wipe All Local Data).
  Future<void> cancelAllNotifications() async {
    try {
      await _notificationsPlugin.cancelAll();
    } catch (_) {
      // Graceful fallback
    }
  }

  /// Shows an instant heads-up notification immediately.
  /// Returns true if successfully delivered, false otherwise.
  Future<bool> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String channelId = channelRemindersId,
  }) async {
    try {
      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelId == channelRemindersId ? 'Maintenance & Reminders' : 'Rent Dues & PTP Alerts',
        channelDescription: 'Immediate HostelGrid alert',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_stat_hostelgrid',
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.show(
        id,
        title,
        body,
        notificationDetails,
        payload: payload,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Queries the local SQLite database for overdue unresolved reminders
  /// and overdue dues / PTP commitments, firing immediate notifications.
  Future<void> syncPendingDatabaseReminders(DatabaseService db) async {
    try {
      // 1. Maintenance & Incidents reminders
      final pendingLogs = await db.getPendingUserLogReminders(now: DateTime.now());
      for (final log in pendingLogs) {
        final idStr = log['id'] as String;
        final notifId = idStr.hashCode.abs() % 2147483647;
        final issueTitle = (log['title'] as String? ?? 'Task Reminder').trim();
        final room = log['room_number'] as String? ?? '';
        final resident = log['resident_name'] as String? ?? '';

        final sent = await showInstantNotification(
          id: notifId,
          title: '⚠️ Reminder Overdue: $issueTitle',
          body: 'Room $room • $resident — Follow-up required',
          payload: 'user_log:$idStr',
          channelId: channelRemindersId,
        );

        if (sent) {
          await db.markUserLogReminderNotified(idStr);
        }
      }

      // 2. Rent Dues & PTP alerts
      final pendingDues = await db.getPendingDuesReminders(now: DateTime.now());
      for (final due in pendingDues) {
        final idStr = due['id'] as String;
        final notifId = idStr.hashCode.abs() % 2147483647;
        final resident = (due['resident_name'] as String? ?? 'Resident').trim();
        final room = due['room_number'] as String? ?? '';
        final amt = (due['amount'] as num?)?.toDouble() ?? 0.0;
        final ptpDate = due['ptp_date'] as String?;
        final dueDate = due['due_date'] as String? ?? '';

        final bool isPtp = ptpDate != null && ptpDate.trim().isNotEmpty;
        final title = isPtp
            ? '⏰ PTP Commitment Due: $resident'
            : '🚨 Rent Overdue Alert: $resident';
        final body = isPtp
            ? 'Room $room • Promised payment of ₹${amt.toInt()} (PTP: $ptpDate)'
            : 'Room $room • Pending due ₹${amt.toInt()} is overdue since $dueDate';

        final sent = await showInstantNotification(
          id: notifId,
          title: title,
          body: body,
          payload: 'due:$idStr',
          channelId: channelDuesId,
        );

        if (sent) {
          await db.markDueReminderNotified(idStr);
        }
      }
    } catch (_) {
      // Defensive: database sync must never crash the caller
    }
  }
}
