import 'package:flutter_test/flutter_test.dart';
import 'package:nir_academy_ai/features/niras/niras_auth_validation.dart';
import 'package:nir_academy_ai/services/niras_service.dart';

void main() {
  group('NIRAS authentication validation', () {
    test('accepts valid email and trims whitespace', () => expect(NirasAuthValidation.email('  teacher@example.com  '), isNull));
    test('rejects missing and malformed email', () {
      expect(NirasAuthValidation.email(''), isNotNull);
      expect(NirasAuthValidation.email('teacher@'), isNotNull);
      expect(NirasAuthValidation.email('teacher.example.com'), isNotNull);
    });
    test('does not impose new-password policy on existing sign-ins', () {
      expect(NirasAuthValidation.signInPassword('x'), isNull);
      expect(NirasAuthValidation.signInPassword(''), isNotNull);
    });
    test('requires a full name and eight-character new password', () {
      expect(NirasAuthValidation.fullName(' '), isNotNull);
      expect(NirasAuthValidation.fullName('Reza'), isNull);
      expect(NirasAuthValidation.newPassword('1234567'), isNotNull);
      expect(NirasAuthValidation.newPassword('12345678'), isNull);
    });
    test('parses recovery fragments and rejects malformed encoding', () {
      expect(NirasService.parseRecoveryFragment('access_token=abc&refresh_token=xyz&type=recovery'), containsPair('type', 'recovery'));
      expect(NirasService.parseRecoveryFragment('broken=%ZZ'), isEmpty);
    });
  });
}
