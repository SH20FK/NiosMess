@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
    expect(NiosE2ee.isSupported, isTrue);
  });

  test('Ordinary E2EE matches Python known-answer vectors and batch decrypts',
      () async {
    final fixture = jsonDecode(
      File('../../pulse_flutter/test/fixtures/ordinary_e2ee_vectors.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final identities = fixture['identities'] as List<dynamic>;
    final aliceRec = identities[0] as Map<String, dynamic>;
    final bobRec = identities[1] as Map<String, dynamic>;

    final aliceSecret = NiosOrdinarySecretKeys.fromMap(
      aliceRec['secret'] as Map<String, dynamic>,
    );
    final bobSecret = NiosOrdinarySecretKeys.fromMap(
      bobRec['secret'] as Map<String, dynamic>,
    );
    final alicePubExpected = NiosOrdinaryIdentity.fromMap(
      aliceRec['public'] as Map<String, dynamic>,
    );
    final bobPubExpected = NiosOrdinaryIdentity.fromMap(
      bobRec['public'] as Map<String, dynamic>,
    );

    final alicePub = NiosE2ee.ordinaryPublicKeys(aliceSecret);
    final bobPub = NiosE2ee.ordinaryPublicKeys(bobSecret);
    expect(alicePub.toMap(), alicePubExpected.toMap());
    expect(bobPub.toMap(), bobPubExpected.toMap());

    // Restore from Python backup + recovery code
    final restored = NiosE2ee.ordinaryRestore(
      identity: alicePubExpected,
      encrypted: aliceRec['backup'] as String,
      code: aliceRec['recovery'] as String,
    );
    expect(restored.dhSeed, aliceSecret.dhSeed);
    expect(restored.edSeed, aliceSecret.edSeed);

    // Verify register_signature
    final regText =
        'niosmess-register-v1:${alicePub.userId}:${alicePub.epoch}:${alicePub.dh}:${alicePub.ed}:${aliceRec['backup']}';
    expect(
      NiosE2ee.ordinaryVerify(
        text: regText,
        signatureB64: aliceRec['register_signature'] as String,
        publicEdB64: alicePub.ed,
      ),
      isTrue,
    );

    // Decrypt Python-generated packet for both Bob and Alice
    final packet = fixture['packet'] as String;
    for (final own in [aliceSecret, bobSecret]) {
      final opened = jsonDecode(
        NiosE2ee.ordinaryDecrypt(
          own: own,
          sender: alicePub,
          packet: packet,
          chat: 11,
          fromUser: aliceSecret.userId,
        ),
      ) as Map<String, dynamic>;
      expect(opened['text'], 'Привет со второго устройства');
      expect(opened['name'], 'sample.txt');
    }

    // Encrypt + off-thread batch decrypt
    final sealed = NiosE2ee.ordinaryEncrypt(
      sender: aliceSecret,
      peer: bobPub,
      chat: 77,
      contentJson: jsonEncode({'text': 'rust-ordinary-roundtrip'}),
    );
    final batch = await NiosE2ee.ordinaryDecryptBatch([
      NiosOrdinaryDecryptJob(
        own: bobSecret,
        sender: alicePub,
        packet: sealed,
        chat: 77,
        fromUser: aliceSecret.userId,
      ),
      NiosOrdinaryDecryptJob(
        own: bobSecret,
        sender: alicePub,
        packet: 'not-valid-base64!!!',
        chat: 77,
        fromUser: aliceSecret.userId,
      ),
    ]);
    expect(batch.length, 2);
    expect(batch[0].ok, isTrue);
    expect(
      (jsonDecode(batch[0].bodyJson!) as Map<String, dynamic>)['text'],
      'rust-ordinary-roundtrip',
    );
    expect(batch[1].ok, isFalse);

    // Draft seal/open & fingerprint
    final draftPacket = NiosE2ee.ordinarySealDraft(
      keys: aliceSecret,
      chatId: 77,
      text: 'draft secret text',
    );
    expect(
      NiosE2ee.ordinaryOpenDraft(
        keys: aliceSecret,
        chatId: 77,
        packet: draftPacket,
      ),
      'draft secret text',
    );
    final fp = NiosE2ee.ordinaryFingerprint(alicePub);
    expect(fp.split(' ').length, 16);
  });

  test('Double Ratchet handshake, out-of-order skip, replay reject, safety words',
      () {
    final aliceStaticSeed = NiosE2ee.random32();
    final bobStaticSeed = NiosE2ee.random32();
    final aliceStaticPub = base64Decode(
      NiosE2ee.ordinaryPublicKeys(
        NiosOrdinarySecretKeys(
          userId: 1,
          epoch: 'e1',
          dhSeed: base64Encode(aliceStaticSeed),
          edSeed: base64Encode(NiosE2ee.random32()),
        ),
      ).dh,
    );
    final bobStaticPub = base64Decode(
      NiosE2ee.ordinaryPublicKeys(
        NiosOrdinarySecretKeys(
          userId: 2,
          epoch: 'e2',
          dhSeed: base64Encode(bobStaticSeed),
          edSeed: base64Encode(NiosE2ee.random32()),
        ),
      ).dh,
    );

    var aliceJson = NiosE2ee.drInitiateSession(
      ourStaticSeed: aliceStaticSeed,
      theirStaticPublic: bobStaticPub,
      peerStaticEdB64: 'bob_ed',
    );
    final aliceState = jsonDecode(aliceJson) as Map<String, dynamic>;
    final aliceEphPub = base64Decode(
      NiosE2ee.ordinaryPublicKeys(
        NiosOrdinarySecretKeys(
          userId: 1,
          epoch: 'e1',
          dhSeed: aliceState['dhsSeed'] as String,
          edSeed: base64Encode(NiosE2ee.random32()),
        ),
      ).dh,
    );
    var bobJson = NiosE2ee.drRespondSession(
      ourStaticSeed: bobStaticSeed,
      theirStaticPublic: aliceStaticPub,
      theirEphemeralPublic: aliceEphPub,
      peerStaticEdB64: 'alice_ed',
    );
    final bobState = jsonDecode(bobJson) as Map<String, dynamic>;
    expect(aliceState['keyVal'], bobState['keyVal']);

    final enc1 = NiosE2ee.drEncrypt(
      sessionJson: aliceJson,
      plaintext: 'first-msg',
      messageType: 'txt',
    );
    aliceJson = enc1.sessionJson;
    final enc2 = NiosE2ee.drEncrypt(
      sessionJson: aliceJson,
      plaintext: 'second-oob',
      messageType: 'txt',
    );
    aliceJson = enc2.sessionJson;

    // Out-of-order: decrypt #2 first, then #1
    final dec2 = NiosE2ee.drDecryptMetadata(
      sessionJson: bobJson,
      headerB64: enc2.headerB64,
      ciphertext: enc2.ciphertext,
    );
    expect(dec2.found, isTrue);
    expect(dec2.content, 'second-oob');
    bobJson = dec2.sessionJson;

    final dec1 = NiosE2ee.drDecryptMetadata(
      sessionJson: bobJson,
      headerB64: enc1.headerB64,
      ciphertext: enc1.ciphertext,
    );
    expect(dec1.found, isTrue);
    expect(dec1.content, 'first-msg');
    bobJson = dec1.sessionJson;

    // Replay must fail closed
    final replay = NiosE2ee.drDecryptMetadata(
      sessionJson: bobJson,
      headerB64: enc1.headerB64,
      ciphertext: enc1.ciphertext,
    );
    expect(replay.found, isFalse);

    // Visual words & symmetric safety number
    final words = NiosE2ee.drVisualWords(
      base64Decode(aliceState['keyVal'] as String),
    );
    expect(words.length, 12);
    expect(
      NiosE2ee.secretSafetyNumber(
        ownDhPubB64: 'dhA',
        ownEdPubB64: 'edA',
        peerDhPubB64: 'dhB',
        peerEdPubB64: 'edB',
      ),
      NiosE2ee.secretSafetyNumber(
        ownDhPubB64: 'dhB',
        ownEdPubB64: 'edB',
        peerDhPubB64: 'dhA',
        peerEdPubB64: 'edA',
      ),
    );
  });

  test('Account session fence isolates accounts and revokes synchronously on logout',
      () async {
    const uidA = 700001;
    const uidB = 700002;
    NiosE2ee.revokeAccount(uidA);
    NiosE2ee.revokeAccount(uidB);

    final keysA = NiosOrdinarySecretKeys(
      userId: uidA,
      epoch: 'ep-a',
      dhSeed: base64Encode(NiosE2ee.random32()),
      edSeed: base64Encode(NiosE2ee.random32()),
    );
    final keysB = NiosOrdinarySecretKeys(
      userId: uidB,
      epoch: 'ep-b',
      dhSeed: base64Encode(NiosE2ee.random32()),
      edSeed: base64Encode(NiosE2ee.random32()),
    );
    final pubB = NiosE2ee.ordinaryPublicKeys(keysB);

    final sessA = NiosE2ee.openSession(
      userId: uidA,
      ordinaryKeyring: [keysA],
      activeEpoch: 'ep-a',
      secretStaticSeed: NiosE2ee.random32(),
      secretIdentitySeed: NiosE2ee.random32(),
    );
    final sessB = NiosE2ee.openSession(
      userId: uidB,
      ordinaryKeyring: [keysB],
      activeEpoch: 'ep-b',
    );
    expect(sessA.isActive, isTrue);
    expect(sessA.hasSecretSeeds, isTrue);
    expect(sessB.isActive, isTrue);

    final packet = NiosE2ee.fencedOrdinaryEncrypt(
      session: sessA,
      peer: pubB,
      chat: 123,
      contentJson: '{"text":"hello-fenced"}',
    );
    expect(packet, isNotEmpty);

    // Synchronous logout of Account A
    expect(NiosE2ee.revokeAccount(uidA), greaterThanOrEqualTo(1));
    expect(sessA.isActive, isFalse);
    expect(sessA.hasSecretSeeds, isFalse);
    expect(sessB.isActive, isTrue);

    expect(
      () => NiosE2ee.fencedOrdinaryEncrypt(
        session: sessA,
        peer: pubB,
        chat: 123,
        contentJson: '{"text":"after-logout"}',
      ),
      throwsA(
        isA<NiosE2eeException>().having(
          (e) => e.code,
          'code',
          NiosE2eeErrorCode.sessionRevoked,
        ),
      ),
    );

    // Account B still decrypts unaffected
    final batchB = await NiosE2ee.fencedOrdinaryDecryptBatch(
      session: sessB,
      items: [
        NiosFencedOrdinaryDecryptItem(
          ownEpoch: 'ep-b',
          sender: NiosE2ee.ordinaryPublicKeys(keysA),
          packet: packet,
          chat: 123,
          fromUser: uidA,
        ),
      ],
    );
    expect(batchB.single.ok, isTrue);
    expect(
      (jsonDecode(batchB.single.bodyJson!) as Map<String, dynamic>)['text'],
      'hello-fenced',
    );
    NiosE2ee.revokeAccount(uidB);
  });
}
