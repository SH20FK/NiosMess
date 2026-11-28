import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Custom NiosAuth TOTP implementation (`NIOS-AUTH-V1`), intentionally
/// incompatible with RFC 6238 / Google Authenticator.
class NiosAuthTotp {
  NiosAuthTotp._();

  static const int epochSeconds = 1767225600; // 2026-01-01T00:00:00Z
  static const int stepSeconds = 30;
  static final BigInt _mask = BigInt.parse('4E494F535F494431', radix: 16);
  static final BigInt _u63Max = BigInt.parse('7FFFFFFFFFFFFFFF', radix: 16);
  static final BigInt _mod1M = BigInt.from(1000000);

  static int currentStep([DateTime? now]) {
    final int ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    return (ts - epochSeconds) ~/ stepSeconds;
  }

  static int secondsRemaining([DateTime? now]) {
    final int ts = (now ?? DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    final int rem = (ts - epochSeconds) % stepSeconds;
    return stepSeconds - (rem < 0 ? rem + stepSeconds : rem);
  }

  static String computeCode({
    required String secretB64,
    required String identityId,
    required String deviceId,
    int? step,
  }) {
    final Uint8List secretBytes = base64Decode(secretB64);
    final int targetStep = step ?? currentStep();
    final List<int> msg = utf8.encode('NIOS-AUTH-V1|$identityId|$deviceId|$targetStep');
    final List<int> digest = Hmac(sha512, secretBytes).convert(msg).bytes;
    final int offset = (digest[0] ^ digest[63]) % 57;

    BigInt raw = BigInt.zero;
    for (int i = 0; i < 8; i++) {
      raw = (raw << 8) | BigInt.from(digest[offset + i]);
    }
    final BigInt value = (raw ^ _mask) & _u63Max;
    final int codeNum = (value % _mod1M).toInt();
    return codeNum.toString().padLeft(6, '0');
  }
}
