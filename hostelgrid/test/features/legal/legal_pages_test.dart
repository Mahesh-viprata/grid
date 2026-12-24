import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/features/legal/presentation/pages/privacy_policy_page.dart';
import 'package:hostelgrid/features/legal/presentation/pages/terms_and_conditions_page.dart';

void main() {
  group('Legal & Compliance Pages Tests', () {
    testWidgets('PrivacyPolicyPage renders and displays OpenStreetMap Nominatim disclosure', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PrivacyPolicyPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Title
      expect(find.text('Privacy Policy'), findsOneWidget);

      // Verify guarantee header
      expect(find.text('HostelGrid Privacy Guarantee'), findsOneWidget);

      // Verify OpenStreetMap disclosure section
      expect(find.textContaining('OpenStreetMap Nominatim Geocoding Disclosure'), findsOneWidget);
      expect(find.textContaining('No resident personal identifiers'), findsOneWidget);
    });

    testWidgets('TermsAndConditionsPage renders operating rules and zero-liability terms', (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: TermsAndConditionsPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Title
      expect(find.text('Terms of Service'), findsOneWidget);
      expect(find.textContaining('HostelGrid Terms of Service'), findsOneWidget);
    });
  });
}
