import 'package:flutter/material.dart';
import 'app.dart';
import 'core/router/app_router.dart';
import 'core/di/injection_container.dart';

import 'core/services/notification_service.dart';
import 'core/services/database_service.dart';
import 'core/services/hostel_portfolio_service.dart';
import 'core/services/shared_prefs_service.dart';
import 'core/theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDependencies();

  if (sl.isRegistered<SharedPrefsService>()) {
    final prefs = sl<SharedPrefsService>();
    AppTheme.initThemeMode(prefs);
    if (sl.isRegistered<DatabaseService>()) {
      sl<DatabaseService>().setInitialDbFileName(
        HostelPortfolioService.activeDbFile(prefs),
      );
    }
  }

  try {
    final notifService = sl<NotificationService>();
    await notifService.initialize(
      onNotificationTap: (response) {
        AppRouter.handleNotificationPayload(response.payload);
      },
    );

    // Sync pending reminders if already logged in; OS permission prompt is deferred until Dashboard entry (P6)
    final sharedPrefs = sl.isRegistered<SharedPrefsService>() ? sl<SharedPrefsService>() : null;
    final isLoggedIn = sharedPrefs?.getBool('is_logged_in') ?? false;
    if (isLoggedIn) {
      await notifService.syncPendingDatabaseReminders(sl<DatabaseService>());
    }

    final launchPayload = await notifService.getNotificationAppLaunchPayload();
    if (launchPayload != null && launchPayload.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppRouter.handleNotificationPayload(launchPayload);
      });
    }
  } catch (_) {
    // Graceful fallback for non-mobile platforms / tests
  }

  runApp(const HostelGridApp());
}
