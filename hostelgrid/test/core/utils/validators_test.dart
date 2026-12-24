import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/utils/validators.dart';

void main() {
  group('Validators.validatePhone', () {
    test('returns error when required and null/empty/whitespace', () {
      expect(Validators.validatePhone(null, isRequired: true), 'Phone number is required');
      expect(Validators.validatePhone('', isRequired: true), 'Phone number is required');
      expect(Validators.validatePhone('   ', isRequired: true), 'Phone number is required');
      expect(
        Validators.validatePhone('', isRequired: true, fieldName: 'Mobile number'),
        'Mobile number is required',
      );
    });

    test('returns null when optional and null/empty/whitespace', () {
      expect(Validators.validatePhone(null, isRequired: false), isNull);
      expect(Validators.validatePhone('', isRequired: false), isNull);
      expect(Validators.validatePhone('   ', isRequired: false), isNull);
    });

    test('rejects numbers with non-digits', () {
      expect(
        Validators.validatePhone('987abc1234'),
        'Phone number must contain only digits',
      );
      expect(
        Validators.validatePhone('+919876543210'),
        'Phone number must contain only digits',
      );
    });

    test('rejects numbers starting with 0, 1, 2, 3, or 4', () {
      expect(
        Validators.validatePhone('0123456789'),
        'Phone number must start with 5, 6, 7, 8, or 9',
      );
      expect(
        Validators.validatePhone('1234567890'),
        'Phone number must start with 5, 6, 7, 8, or 9',
      );
      expect(
        Validators.validatePhone('2345678901'),
        'Phone number must start with 5, 6, 7, 8, or 9',
      );
      expect(
        Validators.validatePhone('3456789012'),
        'Phone number must start with 5, 6, 7, 8, or 9',
      );
      expect(
        Validators.validatePhone('4567890123'),
        'Phone number must start with 5, 6, 7, 8, or 9',
      );
    });

    test('rejects numbers that start with 5, 6, 7, 8, or 9 but are not 10 digits', () {
      expect(
        Validators.validatePhone('98765'),
        'Phone number must be exactly 10 digits',
      );
      expect(
        Validators.validatePhone('987654321'),
        'Phone number must be exactly 10 digits',
      );
      expect(
        Validators.validatePhone('98765432100'),
        'Phone number must be exactly 10 digits',
      );
    });

    test('accepts valid 10-digit numbers starting with 5, 6, 7, 8, or 9', () {
      expect(Validators.validatePhone('5123456789'), isNull);
      expect(Validators.validatePhone('6123456789'), isNull);
      expect(Validators.validatePhone('7123456789'), isNull);
      expect(Validators.validatePhone('8123456789'), isNull);
      expect(Validators.validatePhone('9876543210'), isNull);
    });

    test('validates optional field when value is provided', () {
      expect(Validators.validatePhone('1234567890', isRequired: false), 'Phone number must start with 5, 6, 7, 8, or 9');
      expect(Validators.validatePhone('98765', isRequired: false), 'Phone number must be exactly 10 digits');
      expect(Validators.validatePhone('9876543210', isRequired: false), isNull);
    });
  });

  group('Validators.isValidPhone', () {
    test('returns false for invalid numbers', () {
      expect(Validators.isValidPhone(null), isFalse);
      expect(Validators.isValidPhone(''), isFalse);
      expect(Validators.isValidPhone('1234567890'), isFalse);
      expect(Validators.isValidPhone('0987654321'), isFalse);
      expect(Validators.isValidPhone('98765'), isFalse);
    });

    test('returns true for valid 10-digit numbers starting with 5, 6, 7, 8, 9', () {
      expect(Validators.isValidPhone('5987654321'), isTrue);
      expect(Validators.isValidPhone('6987654321'), isTrue);
      expect(Validators.isValidPhone('7987654321'), isTrue);
      expect(Validators.isValidPhone('8987654321'), isTrue);
      expect(Validators.isValidPhone('9876543210'), isTrue);
    });
  });
}
