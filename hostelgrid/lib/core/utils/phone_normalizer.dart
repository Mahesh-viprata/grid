/// Utility to clean and normalize phone numbers for WhatsApp universal URLs and deep-linking.
class PhoneNormalizer {
  PhoneNormalizer._();

  /// Normalizes a phone number to standard international format without `+` (e.g. `919876543210`).
  /// Handles standard 10-digit Indian numbers, leading zeros, and +91 prefixes.
  static String normalize(String? rawPhone) {
    if (rawPhone == null || rawPhone.trim().isEmpty) return '';

    // Strip all non-numeric characters
    final digitsOnly = rawPhone.replaceAll(RegExp(r'\D'), '');

    if (digitsOnly.isEmpty) return '';

    // Case 1: 10 digits starting with Indian mobile prefixes (5, 6, 7, 8, 9)
    if (digitsOnly.length == 10 && RegExp(r'^[5-9]').hasMatch(digitsOnly)) {
      return '91$digitsOnly';
    }

    // Case 2: 11 digits starting with 0 followed by 10-digit mobile
    if (digitsOnly.length == 11 && digitsOnly.startsWith('0')) {
      final stripped = digitsOnly.substring(1);
      if (RegExp(r'^[5-9]').hasMatch(stripped)) {
        return '91$stripped';
      }
    }

    // Case 3: 12 digits already starting with 91
    if (digitsOnly.length == 12 && digitsOnly.startsWith('91')) {
      return digitsOnly;
    }

    // Fallback: return digits if valid length or original digits
    return digitsOnly;
  }

  /// Checks if the normalized phone number is valid for sending a WhatsApp message.
  static bool isValid(String? rawPhone) {
    final normalized = normalize(rawPhone);
    // Standard Indian WhatsApp number should be 12 digits (91 + 10 digits)
    return normalized.length == 12 && normalized.startsWith('91');
  }
}
