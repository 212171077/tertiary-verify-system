import 'package:flutter_test/flutter_test.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'package:tertiary_verify/validator/common_validator.dart';

void main() {
  test('valid and invalid personal details', () {
    expect(CommonValidator.validateFullName('Synthetic Reporter'), isNull);
    expect(CommonValidator.validateFullName('123'), isNotNull);
    expect(CommonValidator.validateName('  '), isNotNull);
    expect(CommonValidator.validateSurname('Reporter'), isNull);
    expect(CommonValidator.validateEmail('test@example.invalid'), isNull);
    expect(CommonValidator.validateEmail('not-an-email'), isNotNull);
    expect(CommonValidator.validateCellNumber('0710000000'), isNull);
    expect(CommonValidator.validateCellNumber('+27710000000'), isNull);
    expect(CommonValidator.validateCellNumber(' 0710000000 '), isNull);
    for (final value in ['', '071000000', '07100000000', '0510000000']) {
      expect(CommonValidator.validateCellNumber(value), isNotNull);
    }
  });
  test('postal code must be exactly four digits', () {
    expect(CommonValidator.validatePostalCode('0123'), isNull);
    for (final value in ['', '12345', 'a1234', '123', '1234x']) {
      expect(CommonValidator.validatePostalCode(value), isNotNull);
    }
  });
  test('message length and required value', () {
    expect(CommonValidator.validateMessage(''), isNotNull);
    expect(CommonValidator.validateMessage('x' * 500), isNull);
    expect(CommonValidator.validateMessage('x' * 501), isNotNull);
  });
  test('relative backend image paths use the bundled image', () {
    for (final path in [null, '', '/assets/images/profile.png', 'bad']) {
      expect(
        TertiaryVerifyService.institutionImage(path),
        'assets/images/institution.png',
      );
    }
    expect(
      TertiaryVerifyService.institutionImage(
        'https://example.invalid/image.png',
      ),
      'https://example.invalid/image.png',
    );
  });
  test('session ID is nonempty and regenerates', () {
    final provider = SessionProvider();
    final original = provider.sessionId;
    expect(original, isNotEmpty);
    var notified = false;
    provider.addListener(() => notified = true);
    provider.regenerateSessionID();
    expect(provider.sessionId, isNot(original));
    expect(notified, isTrue);
    provider.dispose();
  });
}
