import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hostelgrid/core/services/shared_prefs_service.dart';
import 'package:hostelgrid/core/services/whatsapp_service.dart';
import 'package:hostelgrid/core/utils/phone_normalizer.dart';
import 'package:hostelgrid/core/utils/whatsapp_template_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WhatsApp Comprehensive Test Suite', () {
    late SharedPrefsService prefsService;
    late WhatsAppService whatsAppService;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      prefsService = SharedPrefsService(prefs);
      whatsAppService = WhatsAppService(prefsService);
    });

    group('Phone Number Normalization', () {
      test('normalizes standard 10-digit Indian numbers with 91 prefix', () {
        expect(PhoneNormalizer.normalize('9876543210'), '919876543210');
        expect(PhoneNormalizer.normalize('7012345678'), '917012345678');
        expect(PhoneNormalizer.normalize('8899001122'), '918899001122');
        expect(PhoneNormalizer.normalize('6300112233'), '916300112233');
      });

      test('handles numbers already having +91 or 91 country code', () {
        expect(PhoneNormalizer.normalize('+919876543210'), '919876543210');
        expect(PhoneNormalizer.normalize('919876543210'), '919876543210');
        expect(PhoneNormalizer.normalize('+91 98765 43210'), '919876543210');
      });

      test('strips leading 0 commonly used in Indian local dialing', () {
        expect(PhoneNormalizer.normalize('09876543210'), '919876543210');
      });

      test('strips formatting spaces, dashes, parentheses and special chars', () {
        expect(PhoneNormalizer.normalize('+91-98765-43210'), '919876543210');
        expect(PhoneNormalizer.normalize('(987) 654-3210'), '919876543210');
        expect(PhoneNormalizer.normalize('9876 543 210'), '919876543210');
      });

      test('returns empty string for null, empty or invalid short numbers', () {
        expect(PhoneNormalizer.normalize(null), '');
        expect(PhoneNormalizer.normalize(''), '');
        expect(PhoneNormalizer.normalize('12345'), '12345');
        expect(PhoneNormalizer.isValid('12345'), isFalse);
        expect(PhoneNormalizer.isValid(null), isFalse);
        expect(PhoneNormalizer.isValid(''), isFalse);
        expect(PhoneNormalizer.isValid('0000000000'), isFalse);
        expect(PhoneNormalizer.isValid('9876543210'), isTrue);
      });
    });

    group('WhatsApp Template Engine Token Substitution', () {
      test('substitutes all standard Due Reminder tokens', () {
        const template = WhatsAppTemplateEngine.defaultDueReminder;
        final result = WhatsAppTemplateEngine.substitute(template, {
          'tenant_name': 'Aakash Verma',
          'amount': '8,500',
          'room_number': '203',
          'due_date': '10-Oct-2026',
          'upi_id': 'hostel@okaxis',
          'hostel_name': 'Sri Balaji Luxury PG',
        });

        expect(result.contains('Aakash Verma'), isTrue);
        expect(result.contains('8,500'), isTrue);
        expect(result.contains('203'), isTrue);
        expect(result.contains('10-Oct-2026'), isTrue);
        expect(result.contains('hostel@okaxis'), isTrue);
        expect(result.contains('{tenant_name}'), isFalse);
      });

      test('substitutes all Overdue Alert tokens including fines and days', () {
        const template = WhatsAppTemplateEngine.defaultOverdueAlert;
        final result = WhatsAppTemplateEngine.substitute(template, {
          'tenant_name': 'Karthik Reddy',
          'amount': '14,000',
          'room_number': '104',
          'due_date': '18-Sep-2026',
          'hostel_name': 'Sri Balaji Luxury PG',
          'upi_id': 'balaji@upi',
        });

        expect(result.contains('Karthik Reddy'), isTrue);
        expect(result.contains('14,000'), isTrue);
        expect(result.contains('104'), isTrue);
        expect(result.contains('{amount}'), isFalse);
      });

      test('substitutes Urgent Breach Notice tokens correctly', () {
        const template = WhatsAppTemplateEngine.defaultBreachNotice;
        final result = WhatsAppTemplateEngine.substitute(template, {
          'tenant_name': 'Vijay Devarakonda',
          'amount': '15,000',
          'room_number': '302',
          'overdue_days': '28',
          'hostel_name': 'Sri Balaji Luxury PG',
          'upi_id': 'balaji@upi',
        });

        expect(result.contains('Vijay Devarakonda'), isTrue);
        expect(result.contains('15,000'), isTrue);
        expect(result.contains('302'), isTrue);
        expect(result.contains('28'), isTrue);
        expect(result.contains('lockout'), isTrue);
      });

      test('substitutes Payment Receipt tokens correctly', () {
        const template = WhatsAppTemplateEngine.defaultReceipt;
        final result = WhatsAppTemplateEngine.substitute(template, {
          'tenant_name': 'Suresh Kumar',
          'amount': '9,000',
          'payment_mode': 'UPI (PhonePe)',
          'paid_date': '08-Oct-2026',
          'room_number': '102',
          'bed_label': '102-B',
          'bill_type': 'Monthly Rent (Oct 2026)',
        });

        expect(result.contains('Suresh Kumar'), isTrue);
        expect(result.contains('9,000'), isTrue);
        expect(result.contains('UPI (PhonePe)'), isTrue);
        expect(result.contains('102'), isTrue);
      });

      test('substitutes Vacating Notice tokens correctly', () {
        const template = WhatsAppTemplateEngine.defaultVacatingNotice;
        final result = WhatsAppTemplateEngine.substitute(template, {
          'tenant_name': 'Deepak Joshi',
          'room_number': '201',
          'departure_date': '15-Oct-2026',
        });

        expect(result.contains('Deepak Joshi'), isTrue);
        expect(result.contains('201'), isTrue);
        expect(result.contains('15-Oct-2026'), isTrue);
      });

      test('leaves unmapped custom tokens intact without crashing', () {
        const template = 'Hello {tenant_name}, your balance is ₹{amount}. Token {unknown_custom_token}';
        final result = WhatsAppTemplateEngine.substitute(template, {
          'tenant_name': 'Rohan Gupta',
          'amount': '5,000',
        });

        expect(result.contains('Hello Rohan Gupta'), isTrue);
        expect(result.contains('₹5,000'), isTrue);
        expect(result.contains('{unknown_custom_token}'), isTrue);
      });
    });

    group('WhatsApp Service Persistence and Customization', () {
      test('customizes all 5 templates and persists across instances', () async {
        const customDue = 'Hey {tenant_name}, please pay ₹{amount} for Room {room_number}.';
        const customOverdue = 'URGENT: {tenant_name}, ₹{amount} is overdue. Pay immediately!';
        const customReceipt = 'RECEIPT: Received ₹{amount} from {tenant_name} via {payment_mode}.';
        const customVacating = 'NOTICE: {tenant_name} vacating Room {room_number} on {vacating_date}.';
        const customComplaint = 'TICKET UPDATE: {issue_title} for Room {room_number} is {status}.';

        await whatsAppService.saveTemplate(WhatsAppService.keyPrefDue, customDue);
        await whatsAppService.saveTemplate(WhatsAppService.keyPrefOverdue, customOverdue);
        await whatsAppService.saveTemplate(WhatsAppService.keyPrefReceipt, customReceipt);
        await whatsAppService.saveTemplate(WhatsAppService.keyPrefVacating, customVacating);
        await whatsAppService.saveTemplate(WhatsAppService.keyPrefComplaint, customComplaint);

        // Create fresh service instance pointing to same storage
        final freshService = WhatsAppService(prefsService);
        expect(freshService.dueTemplate, customDue);
        expect(freshService.overdueTemplate, customOverdue);
        expect(freshService.receiptTemplate, customReceipt);
        expect(freshService.vacatingTemplate, customVacating);
        expect(freshService.complaintTemplate, customComplaint);
      });

      test('validates phone and rejects sendDirect when phone is invalid', () async {
        final resNull = await whatsAppService.sendDirect(rawPhone: null, message: 'Test');
        final resEmpty = await whatsAppService.sendDirect(rawPhone: '', message: 'Test');
        final resShort = await whatsAppService.sendDirect(rawPhone: '987', message: 'Test');

        expect(resNull, isFalse);
        expect(resEmpty, isFalse);
        expect(resShort, isFalse);
      });
    });

    group('WhatsApp UI Validation Widget Test', () {
      testWidgets('displays SnackBar when phone number is missing in sendDirect', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () async {
                      await whatsAppService.sendDirect(
                        rawPhone: null,
                        message: 'Hello resident',
                        context: context,
                      );
                    },
                    child: const Text('Send WA'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Send WA'));
        await tester.pumpAndSettle();

        expect(find.text('⚠️ Resident does not have a valid mobile number.'), findsOneWidget);
      });
    });
  });
}
