import 'package:flutter/services.dart';

/// Common validation utilities for HostelGrid forms and inputs.
class Validators {
  /// Regular expression for valid 10-digit Indian phone numbers starting with 5, 6, 7, 8, or 9.
  static final RegExp phoneRegex = RegExp(r'^[5-9]\d{9}$');

  /// Allowed starting digits for Indian phone numbers (5, 6, 7, 8, 9).
  static const List<String> allowedStartingDigits = ['5', '6', '7', '8', '9'];

  /// Validates a 10-digit phone number.
  ///
  /// Rules:
  /// 1. If [isRequired] is true and input is empty or null, returns a required message.
  /// 2. If [isRequired] is false and input is empty or null, returns null (valid).
  /// 3. Input must contain only numeric digits.
  /// 4. Input must start with one of the allowed starting digits: 5, 6, 7, 8, or 9.
  /// 5. Input must have exactly 10 digits.
  ///
  /// Returns null if valid, or a descriptive error message String if invalid.
  static String? validatePhone(
    String? value, {
    bool isRequired = true,
    String? fieldName,
  }) {
    final label = fieldName ?? 'Phone number';
    final trimmed = value?.trim() ?? '';

    if (trimmed.isEmpty) {
      if (!isRequired) return null;
      return '$label is required';
    }

    // Must be numeric
    if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
      return '$label must contain only digits';
    }

    // Must start with 5, 6, 7, 8, or 9
    final firstChar = trimmed[0];
    if (!allowedStartingDigits.contains(firstChar)) {
      return '$label must start with 5, 6, 7, 8, or 9';
    }

    // Must be exactly 10 digits
    if (trimmed.length != 10) {
      return '$label must be exactly 10 digits';
    }

    return null;
  }

  /// Returns true if [value] is a valid 10-digit phone number starting with 5, 6, 7, 8, or 9.
  static bool isValidPhone(String? value) {
    if (value == null) return false;
    return phoneRegex.hasMatch(value.trim());
  }

  /// Standard input formatters for phone fields: restricts to digits only with max length 10.
  static List<TextInputFormatter> get phoneInputFormatters => [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ];
}
