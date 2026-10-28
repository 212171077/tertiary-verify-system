import 'package:flutter_test/flutter_test.dart';
import 'package:tertiary_verify/validator/common_validator.dart';

void main() {
  group('validateCellNumber', () {
    test('accepts a valid number with surrounding whitespace', () {
      expect(CommonValidator.validateCellNumber(' \t0821234567\n '), isNull);
    });

    test('accepts a valid number without whitespace', () {
      expect(CommonValidator.validateCellNumber('0821234567'), isNull);
    });

    test('rejects missing and whitespace-only numbers', () {
      for (final value in <String?>[null, '', ' \t\n ']) {
        expect(
          CommonValidator.validateCellNumber(value),
          'Please enter cell number',
        );
      }
    });

    test('continues to reject invalid numbers and internal spaces', () {
      for (final value in ['invalid', '082123456', '082 123 4567']) {
        expect(
          CommonValidator.validateCellNumber(value),
          'Please enter a valid South African cell number',
        );
      }
    });
  });
}
