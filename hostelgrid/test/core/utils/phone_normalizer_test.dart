import 'package:flutter_test/flutter_test.dart';
import 'package:hostelgrid/core/utils/phone_normalizer.dart';

void main() {
  group('PhoneNormalizer Tests', () {
    test('normalizes standard 10-digit Indian mobile number', () {
      expect(PhoneNormalizer.normalize('9876543210'), '919876543210');
      expect(PhoneNormalizer.normalize('8123456789'), '918123456789');
      expect(PhoneNormalizer.normalize('7000012345'), '917000012345');
      expect(PhoneNormalizer.normalize('6300098765'), '916300098765');
      expect(PhoneNormalizer.normalize('5555512345'), '915555512345');
    });

    test('normalizes 11-digit number with leading zero', () {
      expect(PhoneNormalizer.normalize('09876543210'), '919876543210');
      expect(PhoneNormalizer.normalize('08123456789'), '918123456789');
    });

    test('normalizes formatted string with +91, spaces, and dashes', () {
      expect(PhoneNormalizer.normalize('+91 98765 43210'), '919876543210');
      expect(PhoneNormalizer.normalize('+91-98765-43210'), '919876543210');
      expect(PhoneNormalizer.normalize('(91) 9876543210'), '919876543210');
    });

    test('preserves 12-digit number already prefixed with 91', () {
      expect(PhoneNormalizer.normalize('919876543210'), '919876543210');
    });

    test('handles empty and null safely', () {
      expect(PhoneNormalizer.normalize(null), '');
      expect(PhoneNormalizer.normalize(''), '');
      expect(PhoneNormalizer.normalize('   '), '');
    });

    test('isValid validates proper 10-digit Indian WhatsApp numbers', () {
      expect(PhoneNormalizer.isValid('9876543210'), isTrue);
      expect(PhoneNormalizer.isValid('+91 98765 43210'), isTrue);
      expect(PhoneNormalizer.isValid('09876543210'), isTrue);
      expect(PhoneNormalizer.isValid('12345'), isFalse);
      expect(PhoneNormalizer.isValid(''), isFalse);
      expect(PhoneNormalizer.isValid(null), isFalse);
    });
  });
}
