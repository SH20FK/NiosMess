import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/services/security/nios_auth_totp.dart';

void main() {
  test('NiosAuthTotp generates deterministic 6-digit codes', () {
    const secret = 'MDEyMzQ1Njc4OWFiY2RlZjAxMjM0NTY3ODlhYmNkZWY=';
    final c1 = NiosAuthTotp.computeCode(
      secretB64: secret,
      identityId: 'nios_123',
      deviceId: 'dev_456',
      step: 100,
    );
    final c2 = NiosAuthTotp.computeCode(
      secretB64: secret,
      identityId: 'nios_123',
      deviceId: 'dev_456',
      step: 100,
    );
    final c3 = NiosAuthTotp.computeCode(
      secretB64: secret,
      identityId: 'nios_123',
      deviceId: 'dev_456',
      step: 101,
    );
    expect(c1.length, 6);
    expect(c1, equals('927356'));
    expect(c1, equals(c2));
    expect(c1, isNot(equals(c3)));
  });
}
