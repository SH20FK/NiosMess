@TestOn('browser')
library;

import 'dart:convert';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
    expect(NiosE2ee.isSupported, isTrue);
  });

  test('Ordinary E2EE encrypt, batch decrypt, draft and session fence work on Web-2 WASM',
      () async {
    final alice = NiosOrdinarySecretKeys(
      userId: 101,
      epoch: 'web-a',
      dhSeed: base64Encode(NiosE2ee.random32()),
      edSeed: base64Encode(NiosE2ee.random32()),
    );
    final bob = NiosOrdinarySecretKeys(
      userId: 202,
      epoch: 'web-b',
      dhSeed: base64Encode(NiosE2ee.random32()),
      edSeed: base64Encode(NiosE2ee.random32()),
    );
    final alicePub = NiosE2ee.ordinaryPublicKeys(alice);
    final bobPub = NiosE2ee.ordinaryPublicKeys(bob);

    final sessA = NiosE2ee.openSession(
      userId: 101,
      ordinaryKeyring: [alice],
      activeEpoch: 'web-a',
    );
    final packet = NiosE2ee.fencedOrdinaryEncrypt(
      session: sessA,
      peer: bobPub,
      chat: 55,
      contentJson: jsonEncode({'text': 'hello-wasm-e2ee'}),
    );
    final batch = await NiosE2ee.ordinaryDecryptBatch([
      NiosOrdinaryDecryptJob(
        own: bob,
        sender: alicePub,
        packet: packet,
        chat: 55,
        fromUser: 101,
      ),
    ]);
    expect(batch.single.ok, isTrue);
    expect(
      (jsonDecode(batch.single.bodyJson!) as Map<String, dynamic>)['text'],
      'hello-wasm-e2ee',
    );

    NiosE2ee.revokeAccount(101);
    expect(sessA.isActive, isFalse);
    expect(
      () => NiosE2ee.fencedOrdinarySealDraft(
        session: sessA,
        chatId: 55,
        text: 'blocked',
      ),
      throwsA(
        isA<NiosE2eeException>().having(
          (e) => e.code,
          'code',
          NiosE2eeErrorCode.sessionRevoked,
        ),
      ),
    );
  });

  test('Double Ratchet handshake and visual words work on Web-2 WASM', () {
    final aSeed = NiosE2ee.random32();
    final bSeed = NiosE2ee.random32();
    final aPub = base64Decode(
      NiosE2ee.ordinaryPublicKeys(
        NiosOrdinarySecretKeys(
          userId: 1,
          epoch: 'w1',
          dhSeed: base64Encode(aSeed),
          edSeed: base64Encode(NiosE2ee.random32()),
        ),
      ).dh,
    );
    final bPub = base64Decode(
      NiosE2ee.ordinaryPublicKeys(
        NiosOrdinarySecretKeys(
          userId: 2,
          epoch: 'w2',
          dhSeed: base64Encode(bSeed),
          edSeed: base64Encode(NiosE2ee.random32()),
        ),
      ).dh,
    );
    final aJson = NiosE2ee.drInitiateSession(
      ourStaticSeed: aSeed,
      theirStaticPublic: bPub,
      peerStaticEdB64: 'b_ed',
    );
    final aState = jsonDecode(aJson) as Map<String, dynamic>;
    final aEph = base64Decode(
      NiosE2ee.ordinaryPublicKeys(
        NiosOrdinarySecretKeys(
          userId: 1,
          epoch: 'w1',
          dhSeed: aState['dhsSeed'] as String,
          edSeed: base64Encode(NiosE2ee.random32()),
        ),
      ).dh,
    );
    final bJson = NiosE2ee.drRespondSession(
      ourStaticSeed: bSeed,
      theirStaticPublic: aPub,
      theirEphemeralPublic: aEph,
      peerStaticEdB64: 'a_ed',
    );
    final enc = NiosE2ee.drEncrypt(
      sessionJson: aJson,
      plaintext: 'wasm-dr-msg',
      messageType: 'txt',
    );
    final dec = NiosE2ee.drDecryptMetadata(
      sessionJson: bJson,
      headerB64: enc.headerB64,
      ciphertext: enc.ciphertext,
    );
    expect(dec.found, isTrue);
    expect(dec.content, 'wasm-dr-msg');
    expect(
      NiosE2ee.drVisualWords(base64Decode(aState['keyVal'] as String)).length,
      12,
    );
  });
}
