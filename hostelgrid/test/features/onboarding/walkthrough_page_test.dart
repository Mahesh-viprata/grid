import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/features/onboarding/presentation/pages/walkthrough_page.dart';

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

  Widget createTestWidget() {
    final testRouter = GoRouter(
      initialLocation: '/walkthrough',
      routes: [
        GoRoute(
          path: '/walkthrough',
          builder: (context, state) => const WalkthroughPage(),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const Scaffold(body: Text('Login Screen')),
        ),
      ],
    );

    return MaterialApp.router(
      routerConfig: testRouter,
    );
  }

  testWidgets('WalkthroughPage: renders slide 1 with title and Next button', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    expect(find.text('Visual 2D Bed Matrix'), findsOneWidget);
    expect(find.text('Spatial Inventory'), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_next_button')), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_skip_button')), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_dot_0')), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_dot_1')), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_dot_2')), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_dot_3')), findsOneWidget);
  });

  testWidgets('WalkthroughPage: tapping Next advances slides and transitions to Get Started on last slide', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    // Slide 1
    expect(find.text('Visual 2D Bed Matrix'), findsOneWidget);

    // Tap Next -> Slide 2
    await tester.tap(find.byKey(const Key('walkthrough_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('Smart Rent & Collections'), findsOneWidget);

    // Tap Next -> Slide 3
    await tester.tap(find.byKey(const Key('walkthrough_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('60-Second Walk-In Intake'), findsOneWidget);

    // Tap Next -> Slide 4 (Last Slide)
    await tester.tap(find.byKey(const Key('walkthrough_next_button')));
    await tester.pumpAndSettle();
    expect(find.text('Smart Notice & Vacate Pipeline'), findsOneWidget);
    expect(find.byKey(const Key('walkthrough_get_started_button')), findsOneWidget);
  });

  testWidgets('WalkthroughPage: tapping Get Started sets has_seen_walkthrough and navigates to /login', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    // Advance to last slide
    await tester.tap(find.byKey(const Key('walkthrough_next_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('walkthrough_next_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('walkthrough_next_button')));
    await tester.pumpAndSettle();

    // Tap Get Started
    final getStartedBtn = find.byKey(const Key('walkthrough_get_started_button'));
    expect(getStartedBtn, findsOneWidget);
    await tester.tap(getStartedBtn);
    await tester.pumpAndSettle();

    // Assert navigated to Login
    expect(find.text('Login Screen'), findsOneWidget);

    // Assert SharedPreferences persisted has_seen_walkthrough = true
    final prefs = sl<SharedPrefsService>();
    expect(prefs.getBool('has_seen_walkthrough'), isTrue);
  });

  testWidgets('WalkthroughPage: tapping Skip immediately sets has_seen_walkthrough and navigates to /login', (WidgetTester tester) async {
    await tester.pumpWidget(createTestWidget());
    await tester.pumpAndSettle();

    final skipBtn = find.byKey(const Key('walkthrough_skip_button'));
    expect(skipBtn, findsOneWidget);

    await tester.tap(skipBtn);
    await tester.pumpAndSettle();

    expect(find.text('Login Screen'), findsOneWidget);

    final prefs = sl<SharedPrefsService>();
    expect(prefs.getBool('has_seen_walkthrough'), isTrue);
  });
}
