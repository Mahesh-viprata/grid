import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/core/services/whatsapp_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WhatsAppService Tests', () {
    late SharedPrefsService prefsService;
    late WhatsAppService whatsAppService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      prefsService = SharedPrefsService(prefs);
      whatsAppService = WhatsAppService(prefsService);
    });

    test('loads default templates when no preferences saved', () {
      expect(whatsAppService.dueTemplate.contains('{tenant_name}'), isTrue);
      expect(whatsAppService.overdueTemplate.contains('{amount}'), isTrue);
      expect(whatsAppService.receiptTemplate.contains('{payment_mode}'), isTrue);
      expect(whatsAppService.vacatingTemplate.contains('vacating notice'), isTrue);
      expect(whatsAppService.complaintTemplate.contains('{issue_title}'), isTrue);
    });

    test('saves and loads customized templates', () async {
      const customDue = 'Hey {tenant_name}! Rent of ₹{amount} is due on {due_date}. Please pay soon!';
      await whatsAppService.saveTemplate(WhatsAppService.keyPrefDue, customDue);

      expect(whatsAppService.dueTemplate, customDue);
    });

    test('sendDirect returns false when phone is null or empty', () async {
      final res1 = await whatsAppService.sendDirect(rawPhone: null, message: 'Test message');
      final res2 = await whatsAppService.sendDirect(rawPhone: '', message: 'Test message');
      final res3 = await whatsAppService.sendDirect(rawPhone: 'abc', message: 'Test message');

      expect(res1, isFalse);
      expect(res2, isFalse);
      expect(res3, isFalse);
    });
  });
}
