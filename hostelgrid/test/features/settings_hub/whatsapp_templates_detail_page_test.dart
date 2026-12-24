import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/di/injection_container.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/core/services/whatsapp_service.dart';
import 'package:hostelgrid/features/settings_hub/presentation/pages/whatsapp_templates_detail_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WhatsAppTemplatesDetailPage Widget Tests', () {
    late SharedPrefsService prefsService;
    late WhatsAppService whatsAppService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      prefsService = SharedPrefsService(prefs);
      whatsAppService = WhatsAppService(prefsService);

      if (sl.isRegistered<WhatsAppService>()) {
        sl.unregister<WhatsAppService>();
      }
      sl.registerSingleton<WhatsAppService>(whatsAppService);
    });

    tearDown(() {
      if (sl.isRegistered<WhatsAppService>()) {
        sl.unregister<WhatsAppService>();
      }
    });

    testWidgets('renders all 4 template selector tabs and live preview card', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WhatsAppTemplatesDetailPage(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('WhatsApp Reminder Templates'), findsOneWidget);
      expect(find.text('Live WhatsApp Preview'), findsOneWidget);
      expect(find.text('Pre-Due Reminder'), findsOneWidget);
      expect(find.text('Overdue Alert'), findsOneWidget);
      expect(find.text('Payment Receipt'), findsOneWidget);
      expect(find.text('Vacating Notice'), findsOneWidget);
      expect(find.text('Save WhatsApp Templates'), findsOneWidget);
    });

    testWidgets('switches template tab and updates active preview', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WhatsAppTemplatesDetailPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'Overdue Alert' tab
      await tester.tap(find.text('Overdue Alert'));
      await tester.pumpAndSettle();

      // Preview should now reflect overdue alert text
      expect(find.textContaining('past due date'), findsWidgets);

      // Tap 'Payment Receipt' tab
      await tester.tap(find.text('Payment Receipt'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Payment Received'), findsWidgets);

      // Tap 'Vacating Notice' tab
      await tester.tap(find.text('Vacating Notice'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Notice Acknowledged'), findsWidgets);
    });

    testWidgets('taps token pill to insert into editor and saves successfully', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: WhatsAppTemplatesDetailPage(),
        ),
      );
      await tester.pumpAndSettle();

      // Tap '{hostel_name}' token chip
      final hostelTokenFinder = find.text('{hostel_name}');
      if (hostelTokenFinder.evaluate().isNotEmpty) {
        await tester.tap(hostelTokenFinder.first);
        await tester.pumpAndSettle();
      }

      // Scroll to 'Save WhatsApp Templates' button and tap
      final saveBtnFinder = find.text('Save WhatsApp Templates');
      await tester.ensureVisible(saveBtnFinder);
      await tester.pumpAndSettle();
      await tester.tap(saveBtnFinder);
      await tester.pumpAndSettle();

      // Verify success SnackBar
      expect(find.text('WhatsApp reminder templates saved.'), findsOneWidget);
    });
  });
}
