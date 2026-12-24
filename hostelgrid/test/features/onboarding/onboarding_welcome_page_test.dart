import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/features/onboarding/presentation/pages/onboarding_welcome_page.dart';

void main() {
  setUpAll(() async {
    await sl.reset();
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'is_setup_completed': true});
    await initDependencies();
  });

  testWidgets('OnboardingWelcomePage: renders white theme, logo lockup, feature graphic, and architecture pillars', (WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: OnboardingWelcomePage(),
        ),
      );
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    // Verify AppBar with Skip button
    expect(find.text('Skip to App'), findsOneWidget);

    // Verify Images: Logo lockup, Feature Graphic, 3D Icon
    final imageFinders = find.byType(Image);
    expect(imageFinders, findsWidgets);

    // Verify Value Proposition Title
    expect(find.text('HostelGrid Platform'), findsOneWidget);
    expect(find.text('Next-Gen Property Operations for Indian Hostels & PGs'), findsOneWidget);

    // Verify 4 Architecture Pillars
    expect(find.text('RedBus-Style 2D Bed Matrix'), findsOneWidget);
    expect(find.text('1-Tap WhatsApp Rent Automation'), findsOneWidget);
    expect(find.text('60-Second Walk-in Admission'), findsOneWidget);
    expect(find.text('1-Tap Floor Template Cloner'), findsOneWidget);

    // Verify Action Buttons
    expect(find.text('Setup Your Property Now ➔'), findsOneWidget);
    expect(find.text('Explore Live Dashboard'), findsOneWidget);
  });
}
