import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/utils/whatsapp_template_engine.dart';

void main() {
  group('WhatsAppTemplateEngine Tests', () {
    test('substitutes basic tokens in template', () {
      const template =
          'Hello {tenant_name}, your rent of ₹{amount} for Room {room_number} is due on {due_date}. Pay UPI: {upi_id}.';
      final result = WhatsAppTemplateEngine.substitute(template, {
        'tenant_name': 'Rahul Sharma',
        'amount': '6,500',
        'room_number': '101',
        'due_date': '15-Oct-2026',
        'upi_id': 'hostel@okaxis',
      });

      expect(
        result,
        'Hello Rahul Sharma, your rent of ₹6,500 for Room 101 is due on 15-Oct-2026. Pay UPI: hostel@okaxis.',
      );
    });

    test('supports interchangeable resident_name and tenant_name tokens', () {
      const template1 = 'Hello {resident_name}, Room {room_number}';
      const template2 = 'Hello {tenant_name}, Room {room_number}';

      final res1 = WhatsAppTemplateEngine.substitute(template1, {
        'tenant_name': 'Venkatesh R',
        'room_number': '202',
      });
      final res2 = WhatsAppTemplateEngine.substitute(template2, {
        'resident_name': 'Venkatesh R',
        'room_number': '202',
      });

      expect(res1, 'Hello Venkatesh R, Room 202');
      expect(res2, 'Hello Venkatesh R, Room 202');
    });

    test('omits UPI payment prompt cleanly when upi_id is empty or null', () {
      const template =
          'Hello {tenant_name}, your rent of ₹{amount} for Room {room_number} is due on {due_date}. Please pay to UPI: {upi_id}. Thank you!';
      final result = WhatsAppTemplateEngine.substitute(template, {
        'tenant_name': 'Rahul Sharma',
        'amount': '6,500',
        'room_number': '101',
        'due_date': '15-Oct-2026',
        'upi_id': '',
      });

      expect(
        result,
        'Hello Rahul Sharma, your rent of ₹6,500 for Room 101 is due on 15-Oct-2026. Thank you!',
      );
      expect(result.contains('{upi_id}'), isFalse);
      expect(result.contains('UPI:'), isFalse);
    });

    test('substitutes complaint update tokens', () {
      const template = WhatsAppTemplateEngine.defaultComplaintUpdate;
      final result = WhatsAppTemplateEngine.substitute(template, {
        'tenant_name': 'Ananya Roy',
        'room_number': '305',
        'issue_title': 'Geyser water heater leaking',
        'status': 'In Progress',
        'action_note': 'Plumber scheduled for 3:00 PM today',
      });

      expect(result.contains('Ananya Roy'), isTrue);
      expect(result.contains('Room 305'), isTrue);
      expect(result.contains('Geyser water heater leaking'), isTrue);
      expect(result.contains('In Progress'), isTrue);
      expect(result.contains('Plumber scheduled for 3:00 PM today'), isTrue);
    });
  });
}
