import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/database_service.dart';
import 'package:hostelgrid/core/services/notification_service.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/core/theme/app_colors.dart';
import 'package:hostelgrid/core/theme/app_theme.dart';
import 'package:hostelgrid/features/auth/presentation/pages/login_page.dart';
import 'package:hostelgrid/features/setup_wizard/presentation/pages/setup_wizard_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(prefs));

    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await DatabaseService.createTables(db);
    await DatabaseService.seedInitialData(db);
    sl.registerLazySingleton<DatabaseService>(() => DatabaseService(database: db));
    sl.registerLazySingleton<NotificationService>(() => NotificationService());
    AppTheme.themeModeNotifier.value = ThemeMode.system;
  });

  tearDown(() async {
    await sl.reset();
  });

  group('Issue 1: Fresh Install Notification Suppression & Seed Protection', () {
    test('fresh install seed data does not produce unnotified overdue dues', () async {
      final db = sl<DatabaseService>();
      final pendingReminders = await db.getPendingDuesReminders(now: DateTime.now());

      // Seed dues must be marked reminder_notified = 1, so pending reminders for unauthenticated user is empty!
      expect(pendingReminders.isEmpty, isTrue);
    });

    test('fresh install has is_logged_in false by default', () async {
      final prefs = sl<SharedPrefsService>();
      final isLoggedIn = prefs.getBool('is_logged_in') ?? false;
      expect(isLoggedIn, isFalse);
    });
  });

  group('Issue 2: Dark and Light Mode Theme Verification', () {
    test('AppTheme defines complete light and dark themes with matching contrast', () {
      final light = AppTheme.lightTheme;
      final dark = AppTheme.darkTheme;

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);

      // Scaffold background colors
      expect(light.scaffoldBackgroundColor, AppColors.background);
      expect(dark.scaffoldBackgroundColor, AppColors.darkBackground);

      // Card themes
      expect(light.cardTheme.color, AppColors.surface);
      expect(dark.cardTheme.color, AppColors.darkSurface);

      // AppBar themes (Porcelain Mist canvas & Deep Slate Ink canvas)
      expect(light.appBarTheme.backgroundColor, AppColors.background);
      expect(light.appBarTheme.foregroundColor, AppColors.textMain);
      expect(dark.appBarTheme.backgroundColor, AppColors.darkBackground);
      expect(dark.appBarTheme.foregroundColor, AppColors.darkTextMain);

      // Buttons
      expect(light.elevatedButtonTheme.style?.backgroundColor?.resolve({}), HgColors.light.brand);
      expect(dark.elevatedButtonTheme.style?.backgroundColor?.resolve({}), HgColors.dark.brand);
    });

    test('AppTheme themeModeNotifier toggles between System, Light, and Dark', () async {
      final prefs = sl<SharedPrefsService>();
      expect(AppTheme.themeModeNotifier.value, ThemeMode.system);

      await AppTheme.setThemeMode(ThemeMode.dark, prefs);
      expect(AppTheme.themeModeNotifier.value, ThemeMode.dark);
      expect(prefs.getString('theme_mode'), 'dark');

      await AppTheme.setThemeMode(ThemeMode.light, prefs);
      expect(AppTheme.themeModeNotifier.value, ThemeMode.light);
      expect(prefs.getString('theme_mode'), 'light');

      await AppTheme.setThemeMode(ThemeMode.system, prefs);
      expect(AppTheme.themeModeNotifier.value, ThemeMode.system);
      expect(prefs.getString('theme_mode'), 'system');
    });

    testWidgets('SetupWizardPage renders dark theme without white-on-white text in Dark Mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const SetupWizardPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Find AppBar title "HostelGrid Onboarding"
      final titleFinder = find.text('HostelGrid Onboarding');
      expect(titleFinder, findsOneWidget);

      final titleWidget = tester.widget<Text>(titleFinder);
      // In dark mode, title text color must be darkTextMain (#F8FAFC) - NOT black or invisible
      expect(titleWidget.style?.color, AppColors.darkTextMain);

      // Find the Scaffold
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.darkBackground);

      // Find heading "Hostel Identity & Rules"
      final headingFinder = find.text('Hostel Identity & Rules');
      expect(headingFinder, findsOneWidget);
      final headingWidget = tester.widget<Text>(headingFinder);
      expect(headingWidget.style?.color, AppColors.darkTextMain);

      // Find "Next: Rooms & Beds →" button and verify it has solid white text on primary teal
      final nextBtnFinder = find.byKey(const ValueKey('setup_wizard_next_btn'));
      expect(nextBtnFinder, findsOneWidget);
      final btnText = find.descendant(of: nextBtnFinder, matching: find.byType(Text));
      expect(btnText, findsOneWidget);
      final btnTextWidget = tester.widget<Text>(btnText);
      expect(btnTextWidget.style?.color, Colors.white);
    });

    testWidgets('SetupWizardPage renders light theme with black text on light background in Light Mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
          home: const SetupWizardPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Find AppBar title "HostelGrid Onboarding"
      final titleFinder = find.text('HostelGrid Onboarding');
      expect(titleFinder, findsOneWidget);

      final titleWidget = tester.widget<Text>(titleFinder);
      expect(titleWidget.style?.color, AppColors.textMain);

      // Find the Scaffold
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, AppColors.background);

      // Find heading "Hostel Identity & Rules"
      final headingFinder = find.text('Hostel Identity & Rules');
      expect(headingFinder, findsOneWidget);
      final headingWidget = tester.widget<Text>(headingFinder);
      expect(headingWidget.style?.color, AppColors.textMain);
    });

    testWidgets('LoginPage renders cleanly in both Dark and Light modes', (tester) async {
      // Dark Mode
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const LoginPage(),
        ),
      );
      await tester.pumpAndSettle();

      final darkScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(darkScaffold.backgroundColor, AppColors.darkBackground);

      final darkEmailLabel = tester.widget<Text>(find.text('Email Address'));
      expect(darkEmailLabel.style?.color, AppColors.darkTextMain);

      // Light Mode
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
          home: const LoginPage(),
        ),
      );
      await tester.pumpAndSettle();

      final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(lightScaffold.backgroundColor, AppColors.background);

      final lightEmailLabel = tester.widget<Text>(find.text('Email Address'));
      expect(lightEmailLabel.style?.color, AppColors.textMain);
    });
  });
}
