/// Dynamic token replacement engine for WhatsApp messages across HostelGrid.
class WhatsAppTemplateEngine {
  WhatsAppTemplateEngine._();

  static const String defaultDueReminder =
      'Hello {tenant_name}, your rent of ₹{amount} for Room {room_number} (Bed {bed_label}) at {hostel_name} is due on {due_date}. Please pay to UPI: {upi_id}. Thank you!';

  static const String defaultOverdueAlert =
      'Urgent: Hello {tenant_name}, your rent of ₹{amount} for Room {room_number} at {hostel_name} is past due date {due_date}. A daily late fine is applicable. Please pay to UPI: {upi_id} immediately.';

  static const String defaultReceipt =
      'Payment Received: Thank you {tenant_name}! We have received your rent payment of ₹{amount} for Room {room_number} (Bed {bed_label}). Payment mode: {payment_mode}. Receipt generated successfully.';

  static const String defaultVacatingNotice =
      'Notice Acknowledged: Hello {tenant_name}, your vacating notice for Room {room_number} has been recorded. Departure scheduled for {departure_date}. Deposit settlement scheduled on departure.';

  static const String defaultComplaintUpdate =
      'Hello {tenant_name},\nUpdate regarding your complaint for Room {room_number} ({issue_title}):\nStatus: {status}\n{action_note}\n\nHostel Management is actively handling this issue. Thank you for your patience!';

  static const String defaultBreachNotice =
      '🚨 URGENT NOTICE: Hello {tenant_name}, your unpaid stay at {hostel_name} (Room {room_number}) has reached {overdue_days} overdue days (Outstanding: ₹{amount}). As per hostel policy, immediate settlement is required today to avoid room lockout. Pay UPI: {upi_id}.';

  /// Replaces token placeholders like `{tenant_name}`, `{amount}`, `{room_number}`, etc.
  static String substitute(String template, Map<String, String> tokens) {
    var result = template;
    final upi = tokens['upi_id']?.trim() ?? '';
    if (upi.isEmpty) {
      result = result
          .replaceAll(' Please pay to UPI: {upi_id}.', '')
          .replaceAll(' Pay to: {upi_id}.', '')
          .replaceAll(' Pay UPI: {upi_id}.', '')
          .replaceAll(' Please pay via UPI to {upi_id}.', '')
          .replaceAll('{upi_id}', '');
    }
    tokens.forEach((key, value) {
      result = result.replaceAll('{$key}', value);
      // Support interchangeable tenant_name and resident_name
      if (key == 'resident_name') {
        result = result.replaceAll('{tenant_name}', value);
      } else if (key == 'tenant_name') {
        result = result.replaceAll('{resident_name}', value);
      }
    });
    return result;
  }
}
