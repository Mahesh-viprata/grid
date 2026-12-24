import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/features/auth/presentation/pages/login_page.dart';

void main() {
  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(prefs));
  });

  tearDown(() async {
    await sl.reset();
  });

  Widget createTestWidget({GoRouter? router}) {
    final testRouter = router ??
        GoRouter(
          initialLocation: '/login',
          routes: [
            GoRoute(
              path: '/login',
              builder: (context, state) => const LoginPage(),
            ),
            GoRoute(
              path: '/setup',
              builder: (context, state) => const Scaffold(body: Text('Setup Wizard Screen')),
            ),
            GoRoute(
              path: '/',
              builder: (context, state) => const Scaffold(body: Text('Dashboard Screen')),
            ),
            GoRoute(
              path: '/terms',
              builder: (context, state) => const Scaffold(body: Text('Terms Page')),
            ),
            GoRoute(
              path: '/privacy',
              builder: (context, state) => const Scaffold(body: Text('Privacy Page')),
            ),
          ],
        );

    return MaterialApp.router(
      routerConfig: testRouter,
    );
  }

  testWidgets('LoginPage: renders email field initially empty', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('email_field')), findsOneWidget);
    final emailField = tester.widget<TextField>(find.byKey(const Key('email_field')));
    expect(emailField.controller?.text, isEmpty);
  });

  testWidgets('LoginPage: renders password field initially empty', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('password_field')), findsOneWidget);
    final passwordField = tester.widget<TextField>(find.byKey(const Key('password_field')));
    expect(passwordField.controller?.text, isEmpty);
  });

  testWidgets('LoginPage: login button is disabled until T&C box is checked AND email/password are filled', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    final loginBtnFinder = find.widgetWithText(ElevatedButton, 'Login');
    expect(loginBtnFinder, findsOneWidget);

    // Verify button is disabled initially (T&C unchecked, fields empty)
    ElevatedButton btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNull);

    // Tap checkbox to accept terms
    final checkboxFinder = find.byType(Checkbox);
    expect(checkboxFinder, findsOneWidget);
    await tester.tap(checkboxFinder);
    await tester.pumpAndSettle();

    // Still disabled because email & password are empty
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNull);

    // Enter email only -> still disabled
    await tester.enterText(find.byKey(const Key('email_field')), 'admin@hostelgrid.com');
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNull);

    // Enter password -> button is now enabled
    await tester.enterText(find.byKey(const Key('password_field')), 'HostelGridDemo@2026');
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNotNull);

    // Clear email -> verify button becomes disabled
    await tester.enterText(find.byKey(const Key('email_field')), '');
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNull);

    // Re-enter email -> verify button becomes enabled again
    await tester.enterText(find.byKey(const Key('email_field')), 'admin@hostelgrid.com');
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNotNull);

    // Clear password -> verify button becomes disabled
    await tester.enterText(find.byKey(const Key('password_field')), '');
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNull);

    // Re-enter password -> verify button becomes enabled again
    await tester.enterText(find.byKey(const Key('password_field')), 'HostelGridDemo@2026');
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNotNull);

    // Uncheck T&C -> verify button is disabled again
    await tester.tap(checkboxFinder);
    await tester.pumpAndSettle();
    btn = tester.widget<ElevatedButton>(loginBtnFinder);
    expect(btn.onPressed, isNull);
  });

  testWidgets('LoginPage: navigates to /setup when setup incomplete', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    // Enter credentials
    await tester.enterText(find.byKey(const Key('email_field')), 'admin@hostelgrid.com');
    await tester.enterText(find.byKey(const Key('password_field')), 'HostelGridDemo@2026');

    final checkboxFinder = find.byType(Checkbox);
    await tester.tap(checkboxFinder);
    await tester.pump();

    final loginBtn = find.widgetWithText(ElevatedButton, 'Login');
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    // Verify navigated to setup wizard
    expect(find.text('Setup Wizard Screen'), findsOneWidget);

    // Verify SharedPreferences updated
    final prefs = sl<SharedPrefsService>();
    expect(prefs.getBool('is_logged_in'), isTrue);
  });

  testWidgets('LoginPage: navigates to / (Dashboard) when setup already completed', (WidgetTester tester) async {
    final prefs = sl<SharedPrefsService>();
    await prefs.setBool('is_setup_completed', true);

    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    // Enter credentials
    await tester.enterText(find.byKey(const Key('email_field')), 'admin@hostelgrid.com');
    await tester.enterText(find.byKey(const Key('password_field')), 'HostelGridDemo@2026');

    final checkboxFinder = find.byType(Checkbox);
    await tester.tap(checkboxFinder);
    await tester.pump();

    final loginBtn = find.widgetWithText(ElevatedButton, 'Login');
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    // Verify navigated to dashboard
    expect(find.text('Dashboard Screen'), findsOneWidget);
    expect(prefs.getBool('is_logged_in'), isTrue);
  });

  testWidgets('LoginPage: navigates to /terms when Terms & Conditions is tapped', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    final termsText = find.text('Terms & Conditions');
    expect(termsText, findsOneWidget);

    await tester.tap(termsText);
    await tester.pumpAndSettle();

    expect(find.text('Terms Page'), findsOneWidget);
  });

  testWidgets('LoginPage: navigates to /privacy when Privacy Policy is tapped', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    final privacyText = find.text('Privacy Policy');
    expect(privacyText, findsOneWidget);

    await tester.tap(privacyText);
    await tester.pumpAndSettle();

    expect(find.text('Privacy Page'), findsOneWidget);
  });

  testWidgets('LoginPage: toggles password visibility when icon tapped', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    final toggleBtn = find.byKey(const Key('password_visibility_toggle'));
    expect(toggleBtn, findsOneWidget);

    // Initial state is obscured
    TextField passwordField = tester.widget(find.byKey(const Key('password_field')));
    expect(passwordField.obscureText, isTrue);

    // Tap to show password
    await tester.tap(toggleBtn);
    await tester.pump();

    passwordField = tester.widget(find.byKey(const Key('password_field')));
    expect(passwordField.obscureText, isFalse);

    // Tap to hide password again
    await tester.tap(toggleBtn);
    await tester.pump();

    passwordField = tester.widget(find.byKey(const Key('password_field')));
    expect(passwordField.obscureText, isTrue);
  });

  testWidgets('LoginPage: rejects unauthorized credentials and shows error snackbar', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('email_field')), 'unauthorized@example.com');
    await tester.enterText(find.byKey(const Key('password_field')), 'WrongPassword123');

    final checkboxFinder = find.byType(Checkbox);
    await tester.tap(checkboxFinder);
    await tester.pump();

    final loginBtn = find.widgetWithText(ElevatedButton, 'Login');
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    expect(find.text('Invalid email or password. Please try again.'), findsOneWidget);
    expect(find.text('Setup Wizard Screen'), findsNothing);
  });

  testWidgets('LoginPage: shows no demo credentials, no auto-fill, and fields start empty', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('autofill_credentials_button')), findsNothing);
    expect(find.text('Auto-Fill'), findsNothing);
    expect(find.textContaining('HostelGridDemo@2026'), findsNothing);
    expect(find.textContaining('admin@hostelgrid.com'), findsNothing);

    final emailField = tester.widget<TextField>(find.byKey(const Key('email_field')));
    expect(emailField.controller?.text, isEmpty);
    final passwordField = tester.widget<TextField>(find.byKey(const Key('password_field')));
    expect(passwordField.controller?.text, isEmpty);

    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(checkbox.value, isFalse);
    final loginBtn = tester.widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Login'));
    expect(loginBtn.onPressed, isNull);
  });
}
