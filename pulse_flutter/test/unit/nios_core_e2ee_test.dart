import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/services/double_ratchet_service.dart';
import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_codec.dart';

void main() {
  group('nios_core Phase 4 E2EE integration', () {
    setUpAll(() async {
      await NiosCore.init();
    });

    test('OrdinaryCodec & batch decrypt match Python vectors via nios_core',
        () async {
      final fixtureFile = File('test/fixtures/ordinary_e2ee_vectors.json');
      if (!fixtureFile.existsSync()) return;
      final fixture =
          jsonDecode(fixtureFile.readAsStringSync()) as Map<String, dynamic>;
      final identities = fixture['identities'] as List<dynamic>;
      final alice = OrdinaryKeys.fromJson(
        (identities[0] as Map<String, dynamic>)['secret']
            as Map<String, dynamic>,
      );
      final bob = OrdinaryKeys.fromJson(
        (identities[1] as Map<String, dynamic>)['secret']
            as Map<String, dynamic>,
      );
      final alicePub = await alice.public();
      final bobPub = await bob.public();

      // Decrypt Python vector on both devices
      for (final own in [alice, bob]) {
        final body = await OrdinaryCodec.decrypt(
          own,
          alicePub,
          fixture['packet'] as String,
          11,
          1,
        );
        expect(body['text'], 'Привет со второго устройства');
      }

      // Encrypt + batch decrypt + VerifiedSignature skip counter
      final packet = await OrdinaryCodec.encrypt(
        alice,
        bobPub,
        77,
        {'text': 'phase4-rust-ordinary'},
      );
      final parsed = OrdinaryCodec.packet(packet);
      final before = OrdinaryCodec.verifications;
      final proof = await VerifiedSignature.mint(
        alicePub['ed'] as String,
        parsed['body'] as String,
        parsed['signature'] as String,
      );
      expect(proof, isNotNull);
      expect(OrdinaryCodec.verifications, before + 1);

      final opened = await OrdinaryCodec.decrypt(
        bob,
        alicePub,
        packet,
        77,
        alice.userId,
        authenticated: proof,
      );
      expect(opened['text'], 'phase4-rust-ordinary');
      expect(OrdinaryCodec.verifications, before + 1);

      final batch = await decryptOrdinaryBatch([
        {
          'own': bob.secret(),
          'sender': alicePub,
          'packet': packet,
          'chat': 77,
          'from': alice.userId,
        },
      ]);
      expect(batch.single['ok'], isTrue);
      expect(
        (batch.single['body'] as Map<String, dynamic>)['text'],
        'phase4-rust-ordinary',
      );

      // Draft round-trip
      final sealedDraft = await OrdinaryCodec.sealDraft(alice, 77, 'draft-4');
      expect(
        await OrdinaryCodec.openDraft(alice, 77, sealedDraft),
        'draft-4',
      );
    });

    test('DoubleRatchetService handshake, OOB skip, replay & visual words',
        () async {
      final dr = DoubleRatchetService();
      final x = X25519();
      final aSeed = (await (await x.newKeyPair()).extract()).bytes;
      final bSeed = (await (await x.newKeyPair()).extract()).bytes;
      final aPub = await (await x.newKeyPairFromSeed(aSeed)).extractPublicKey();
      final bPub = await (await x.newKeyPairFromSeed(bSeed)).extractPublicKey();

      final alice = await dr.initiateSession(
        ourStaticSeed: aSeed,
        theirStaticPublic: bPub,
        peerStaticEdB64: 'bob-ed',
      );
      final aEph = await (await x.newKeyPairFromSeed(alice.dhsSeed!))
          .extractPublicKey();
      final bob = await dr.respondSession(
        ourStaticSeed: bSeed,
        theirStaticPublic: aPub,
        theirEphemeralPublic: aEph,
        peerStaticEdB64: 'alice-ed',
      );

      final m1 = await dr.encrypt(
        session: alice,
        plaintext: 'first-dr',
        messageType: 'txt',
      );
      final m2 = await dr.encrypt(
        session: alice,
        plaintext: 'second-dr-oob',
        messageType: 'txt',
      );

      final d2 = await dr.decryptMessageMetadata(
        session: bob,
        headerB64: m2.headerB64,
        ciphertext: m2.ciphertext,
      );
      expect(d2?.content, 'second-dr-oob');

      final d1 = await dr.decryptMessageMetadata(
        session: bob,
        headerB64: m1.headerB64,
        ciphertext: m1.ciphertext,
      );
      expect(d1?.content, 'first-dr');

      // Replay must fail closed
      final replay = await dr.decryptMessageMetadata(
        session: bob,
        headerB64: m1.headerB64,
        ciphertext: m1.ciphertext,
      );
      expect(replay, isNull);

      final wordsA = await dr.getVisualWords(alice.keyVal);
      final wordsB = await dr.getVisualWords(bob.keyVal);
      expect(wordsA.length, 12);
      expect(wordsA, wordsB);
    });

    test('Multi-subsystem account fence revokes cleanly on logout', () {
      if (!NiosE2ee.isSupported) return;
      const uidA = 810001;
      const uidB = 810002;
      NiosE2ee.revokeAccount(uidA);
      NiosE2ee.revokeAccount(uidB);

      final keysA = OrdinaryKeys.create(uidA);
      final keysB = OrdinaryKeys.create(uidB);

      final ordinaryA = NiosE2ee.openSession(
        userId: uidA,
        ordinaryKeyring: [keysA.toNiosSecret()],
        activeEpoch: keysA.epoch,
      );
      final secretA = NiosE2ee.openSession(
        userId: uidA,
        secretStaticSeed: randomE2eBytes(),
        secretIdentitySeed: randomE2eBytes(),
      );
      final ordinaryB = NiosE2ee.openSession(
        userId: uidB,
        ordinaryKeyring: [keysB.toNiosSecret()],
        activeEpoch: keysB.epoch,
      );

      // Both handles of Account A coexist in the same epoch
      expect(ordinaryA.isActive, isTrue);
      expect(secretA.isActive, isTrue);
      expect(ordinaryA.accountEpoch, secretA.accountEpoch);

      // Revoking only secretA handle does not kill ordinaryA
      expect(secretA.revoke(), isTrue);
      expect(secretA.isActive, isFalse);
      expect(ordinaryA.isActive, isTrue);

      // Logout revokes Account A completely without touching Account B
      NiosE2ee.revokeAccount(uidA);
      expect(ordinaryA.isActive, isFalse);
      expect(ordinaryB.isActive, isTrue);
      NiosE2ee.revokeAccount(uidB);
    });
  });
}
