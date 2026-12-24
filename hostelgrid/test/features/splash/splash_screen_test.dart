import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/features/splash/presentation/pages/splash_screen.dart';

void main() {
  setUp(() async {
    await sl.reset();
    SharedPreferences.setMockInitialValues({'is_setup_completed': true});
    final prefs = await SharedPreferences.getInstance();
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(prefs));
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets('SplashScreen: renders logo lockup, tagline, and Made in India badge', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(splashDurationMs: 5000),
      ),
    );

    // Initial pump
    await tester.pump();

    // Verify Made in India badge
    expect(find.text('Made in India 🇮🇳'), findsOneWidget);
    expect(find.text('The Visual Bed & Room Management Platform'), findsOneWidget);

    // Advance animation partially
    await tester.pump(const Duration(milliseconds: 600));

    // Verify still mounted and visible
    expect(find.text('Made in India 🇮🇳'), findsOneWidget);
  });

  testWidgets('SplashScreen: navigates to walkthrough on fresh install', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'has_seen_walkthrough': false});
    final prefs = await SharedPreferences.getInstance();
    await sl.reset();
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(prefs));

    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(splashDurationMs: 100),
        ),
        GoRoute(
          path: '/walkthrough',
          builder: (context, state) => const Scaffold(body: Text('Walkthrough Screen')),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('Login Screen')),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Dashboard Screen')),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('Made in India 🇮🇳'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(find.text('Walkthrough Screen'), findsOneWidget);
  });

  testWidgets('SplashScreen: navigates to login when walkthrough seen but not logged in', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'has_seen_walkthrough': true,
      'is_logged_in': false,
    });
    final prefs = await SharedPreferences.getInstance();
    await sl.reset();
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(prefs));

    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(splashDurationMs: 100),
        ),
        GoRoute(
          path: '/walkthrough',
          builder: (context, state) => const Scaffold(body: Text('Walkthrough Screen')),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('Login Screen')),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Dashboard Screen')),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('Made in India 🇮🇳'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(find.text('Login Screen'), findsOneWidget);
  });

  testWidgets('SplashScreen: navigates to dashboard when logged in and setup completed', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'has_seen_walkthrough': true,
      'is_logged_in': true,
      'is_setup_completed': true,
    });
    final prefs = await SharedPreferences.getInstance();
    await sl.reset();
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(prefs));

    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const SplashScreen(splashDurationMs: 100),
        ),
        GoRoute(
          path: '/walkthrough',
          builder: (context, state) => const Scaffold(body: Text('Walkthrough Screen')),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('Login Screen')),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Dashboard Screen')),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('Made in India 🇮🇳'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Screen'), findsOneWidget);
  });
}
