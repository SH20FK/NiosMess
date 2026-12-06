import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:uuid/uuid.dart';

typedef E2eJson = Map<String, dynamic>;
List<int> randomE2eBytes() {
  final r = Random.secure();
  return List.generate(32, (_) => r.nextInt(256));
}

List<int> decodeE2e(dynamic value, [int? size]) {
  if (value is! String || value.length > 2097152) {
    throw const FormatException('Invalid E2E packet');
  }
  final bytes = base64Decode(value);
  if (size != null && bytes.length != size) {
    throw const FormatException('Invalid E2E key');
  }
  return bytes;
}

class OrdinaryKeys {
  const OrdinaryKeys(this.userId, this.epoch, this.dhSeed, this.edSeed);
  final int userId;
  final String epoch;
  final List<int> dhSeed, edSeed;
  static OrdinaryKeys create(int userId) => OrdinaryKeys(
    userId,
    const Uuid().v4(),
    randomE2eBytes(),
    randomE2eBytes(),
  );
  Future<SimpleKeyPair> get dh => X25519().newKeyPairFromSeed(dhSeed);
  Future<SimpleKeyPair> get ed => Ed25519().newKeyPairFromSeed(edSeed);
  E2eJson secret() => {
    'user_id': userId,
    'epoch': epoch,
    'dh_seed': base64Encode(dhSeed),
    'ed_seed': base64Encode(edSeed),
  };
  NiosOrdinarySecretKeys toNiosSecret() => NiosOrdinarySecretKeys(
    userId: userId,
    epoch: epoch,
    dhSeed: base64Encode(dhSeed),
    edSeed: base64Encode(edSeed),
  );
  static OrdinaryKeys fromJson(E2eJson data) => OrdinaryKeys(
    data['user_id'] as int,
    data['epoch'] as String,
    decodeE2e(data['dh_seed'], 32),
    decodeE2e(data['ed_seed'], 32),
  );
  Future<E2eJson> public() async {
    if (NiosE2ee.isSupported) {
      return NiosE2ee.ordinaryPublicKeys(toNiosSecret()).toMap();
    }
    return {
      'user_id': userId,
      'epoch': epoch,
      'dh': base64Encode((await (await dh).extractPublicKey()).bytes),
      'ed': base64Encode((await (await ed).extractPublicKey()).bytes),
    };
  }
  Future<String> sign(String text) async {
    if (NiosE2ee.isSupported) {
      return NiosE2ee.ordinarySign(
        edSeedB64: base64Encode(edSeed),
        text: text,
      );
    }
    return base64Encode(
      (await Ed25519().sign(utf8.encode(text), keyPair: await ed)).bytes,
    );
  }
}

/// Experimental account-based E2E; standard primitives, no Signal code.
/// Static account keys permit offline device sync; this does not provide FS/PCS.
class OrdinaryCodec {
  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  static Future<SecretKey> _draftKey(OrdinaryKeys keys) => _hkdf.deriveKey(
    secretKey: SecretKey(keys.dhSeed),
    nonce: utf8.encode('niosmess-draft-v1:${keys.epoch}'),
    info: utf8.encode('account:${keys.userId}'),
  );

  static Future<String> sealDraft(
    OrdinaryKeys keys,
    int chatId,
    String text,
  ) async {
    if (chatId <= 0 || utf8.encode(text).length > 32000) {
      throw const FormatException('Invalid draft');
    }
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinarySealDraft(
          keys: keys.toNiosSecret(),
          chatId: chatId,
          text: text,
        );
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    return seal(
      utf8.encode(text),
      await _draftKey(keys),
      'niosmess-draft-v1:${keys.userId}:$chatId:${keys.epoch}',
    );
  }

  static Future<String> openDraft(
    OrdinaryKeys keys,
    int chatId,
    String packet,
  ) async {
    if (chatId <= 0) throw const FormatException('Invalid draft');
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinaryOpenDraft(
          keys: keys.toNiosSecret(),
          chatId: chatId,
          packet: packet,
        );
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final plain = await open(
      packet,
      await _draftKey(keys),
      'niosmess-draft-v1:${keys.userId}:$chatId:${keys.epoch}',
    );
    return utf8.decode(plain);
  }

  static Future<String> seal(List<int> clear, SecretKey key, String aad) async {
    final box = await _aes.encrypt(
      clear,
      secretKey: key,
      aad: utf8.encode(aad),
    );
    return base64Encode([...box.nonce, ...box.cipherText, ...box.mac.bytes]);
  }

  static Future<List<int>> open(
    String encoded,
    SecretKey key,
    String aad,
  ) async {
    final b = decodeE2e(encoded);
    if (b.length < 28) throw const FormatException('Truncated E2E packet');
    return _aes.decrypt(
      SecretBox(
        b.sublist(12, b.length - 16),
        nonce: b.sublist(0, 12),
        mac: Mac(b.sublist(b.length - 16)),
      ),
      secretKey: key,
      aad: utf8.encode(aad),
    );
  }

  /// Ed25519 verification attempts made by [verify]. Diagnostics only: tests
  /// assert a Bluetooth mesh packet is authenticated exactly twice — the
  /// transport device signature and the inner message signature — never a third
  /// time. Never used for any security decision.
  static int verifications = 0;

  static Future<bool> verify(
    String text,
    String signature,
    String public,
  ) async {
    verifications++;
    if (NiosE2ee.isSupported) {
      return NiosE2ee.ordinaryVerify(
        text: text,
        signatureB64: signature,
        publicEdB64: public,
      );
    }
    try {
      return await Ed25519().verify(
        utf8.encode(text),
        signature: Signature(
          decodeE2e(signature, 64),
          publicKey: SimplePublicKey(
            decodeE2e(public, 32),
            type: KeyPairType.ed25519,
          ),
        ),
      );
    } catch (_) {
      return false;
    }
  }

  static String recoveryCode(List<int> key) {
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinaryRecoveryCode(key);
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    return base64UrlEncode(key).replaceAll('=', '');
  }

  static List<int> recoveryBytes(String code) {
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinaryRecoveryBytes(code);
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final b = base64Url.decode(base64Url.normalize(code.trim()));
    if (b.length != 32) {
      throw const FormatException('Неверный ключ восстановления');
    }
    return b;
  }

  static E2eJson canonical(E2eJson p) => {
    'user_id': p['user_id'],
    'epoch': p['epoch'],
    'dh': p['dh'],
    'ed': p['ed'],
  };
  static Future<String> backup(OrdinaryKeys keys, List<int> secret) async {
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinaryBackup(
          keys: keys.toNiosSecret(),
          secret: secret,
        );
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    return seal(
      utf8.encode(jsonEncode(keys.secret())),
      SecretKey(secret),
      'niosmess-backup-v1:${jsonEncode(await keys.public())}',
    );
  }

  static Future<OrdinaryKeys> restore(
    E2eJson identity,
    String encrypted,
    String code,
  ) async {
    if (NiosE2ee.isSupported) {
      try {
        final restored = NiosE2ee.ordinaryRestore(
          identity: NiosOrdinaryIdentity.fromMap(canonical(identity)),
          encrypted: encrypted,
          code: code,
        );
        return OrdinaryKeys.fromJson(restored.toMap());
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final raw = await open(
      encrypted,
      SecretKey(recoveryBytes(code)),
      'niosmess-backup-v1:${jsonEncode(canonical(identity))}',
    );
    final keys = OrdinaryKeys.fromJson(jsonDecode(utf8.decode(raw)) as E2eJson);
    if (jsonEncode(await keys.public()) != jsonEncode(canonical(identity))) {
      throw const FormatException('Recovery identity mismatch');
    }
    return keys;
  }

  static String _aad(E2eJson p) => jsonEncode([
    'niosmess-message-v1',
    p['chat'],
    p['sender'],
    p['epoch'],
    p['id'],
    p['reply'],
    p['edit'],
    p['ephemeral'],
  ]);
  static Future<SecretKey> _wrap(
    SimpleKeyPair private,
    String public,
    String aad, {
    List<int>? pairingSecret,
  }) async {
    final shared = await X25519().sharedSecretKey(
      keyPair: private,
      remotePublicKey: SimplePublicKey(
        decodeE2e(public, 32),
        type: KeyPairType.x25519,
      ),
    );
    if ((await shared.extractBytes()).every((b) => b == 0)) {
      throw const FormatException('Invalid DH point');
    }
    return _hkdf.deriveKey(
      secretKey: shared,
      nonce: pairingSecret ?? utf8.encode('niosmess-ordinary-v1'),
      info: utf8.encode(aad),
    );
  }

  static E2eJson packet(String encoded) =>
      jsonDecode(utf8.decode(decodeE2e(encoded))) as E2eJson;
  static E2eJson header(String encoded) =>
      jsonDecode(packet(encoded)['body'] as String) as E2eJson;
  static bool recognises(String encoded) {
    try {
      return header(encoded)['v'] == 1;
    } catch (_) {
      return false;
    }
  }

  static Future<String> encrypt(
    OrdinaryKeys sender,
    E2eJson peer,
    int chat,
    E2eJson content, {
    int? reply,
    int? edit,
  }) async {
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinaryEncrypt(
          sender: sender.toNiosSecret(),
          peer: NiosOrdinaryIdentity.fromMap(canonical(peer)),
          chat: chat,
          contentJson: jsonEncode(content),
          reply: reply,
          edit: edit,
        );
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final ephemeral = await X25519().newKeyPair();
    final h = <String, dynamic>{
      'v': 1,
      'chat': chat,
      'sender': sender.userId,
      'epoch': sender.epoch,
      'id': const Uuid().v4(),
      'reply': reply,
      'edit': edit,
      'ephemeral': base64Encode((await ephemeral.extractPublicKey()).bytes),
    };
    final aad = _aad(h), key = randomE2eBytes();
    final boxes = <String, dynamic>{};
    for (final p in [await sender.public(), peer]) {
      final binding = '$aad:${p['user_id']}:${p['epoch']}';
      boxes['${p['user_id']}'] = {
        'epoch': p['epoch'],
        'box': await seal(
          key,
          await _wrap(ephemeral, p['dh'] as String, binding),
          binding,
        ),
      };
    }
    final body = jsonEncode({
      ...h,
      'boxes': boxes,
      'cipher': await seal(
        utf8.encode(jsonEncode(content)),
        SecretKey(key),
        aad,
      ),
    });
    return base64Encode(
      utf8.encode(
        jsonEncode({'body': body, 'signature': await sender.sign(body)}),
      ),
    );
  }

  /// Opens a message. [authenticated] is the proof produced by
  /// [VerifiedSignature.mint]: when it seals exactly this body, signature and
  /// author key, the Ed25519 check is skipped because that identical triple was
  /// already verified for this very packet by `MeshPacket.parse`. Any mismatch
  /// falls back to a fresh verification, so the check can never be bypassed.
  static Future<E2eJson> decrypt(
    OrdinaryKeys own,
    E2eJson sender,
    String encoded,
    int chat,
    int from, {
    int? reply,
    int? edit,
    VerifiedSignature? authenticated,
  }) async {
    if (NiosE2ee.isSupported) {
      var skipVerify = false;
      if (authenticated != null) {
        try {
          final p = packet(encoded);
          final body = p['body'];
          final sig = p['signature'];
          final author = sender['ed'];
          if (body is String && sig is String && author is String) {
            skipVerify = authenticated.seals(author, body, sig);
          }
        } catch (_) {
          skipVerify = false;
        }
      }
      if (!skipVerify) verifications++;
      try {
        final rawJson = NiosE2ee.ordinaryDecrypt(
          own: own.toNiosSecret(),
          sender: NiosOrdinaryIdentity.fromMap(canonical(sender)),
          packet: encoded,
          chat: chat,
          fromUser: from,
          reply: reply,
          edit: edit,
          skipEdVerify: skipVerify,
        );
        return jsonDecode(rawJson) as E2eJson;
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final p = packet(encoded), h = header(encoded);
    if (h['v'] != 1 ||
        h['chat'] != chat ||
        h['sender'] != from ||
        h['epoch'] != sender['epoch'] ||
        sender['user_id'] != from ||
        h['reply'] != reply ||
        h['edit'] != edit) {
      throw const FormatException('E2E authentication failed');
    }
    final body = p['body'] as String,
        signature = p['signature'] as String,
        author = sender['ed'] as String;
    if (authenticated?.seals(author, body, signature) != true &&
        !await verify(body, signature, author)) {
      throw const FormatException('E2E authentication failed');
    }
    final boxes = h['boxes'] as E2eJson;
    final selfRecipient =
        boxes.length == 1 && own.userId == from && boxes.containsKey('$from');
    if ((!selfRecipient && boxes.length != 2) || !boxes.containsKey('$from')) {
      throw const FormatException('Invalid recipients');
    }
    final box = boxes['${own.userId}'] as E2eJson;
    if (box['epoch'] != own.epoch) {
      throw const FormatException('Key unavailable');
    }
    final aad = _aad(h), binding = '${_aad(h)}:${own.userId}:${own.epoch}';
    final key = await open(
      box['box'] as String,
      await _wrap(await own.dh, h['ephemeral'] as String, binding),
      binding,
    );
    if (key.length != 32) throw const FormatException('Invalid key size');
    return jsonDecode(
          utf8.decode(await open(h['cipher'] as String, SecretKey(key), aad)),
        )
        as E2eJson;
  }

  /// Decrypts an Ordinary E2EE message packet for a local notification preview
  /// using the recipient's keyring. Never used for Double Ratchet secret chats.
  /// If [senderEd] is provided, verifies the Ed25519 signature strictly.
  static Future<E2eJson?> decryptNotificationPreview(
    Map<String, OrdinaryKeys> keyring,
    String encoded, {
    int? chatId,
    int? senderId,
    String? senderEd,
  }) async {
    if (keyring.isEmpty || encoded.trim().isEmpty) return null;
    try {
      final p = packet(encoded);
      final h = header(encoded);
      if (h['v'] != 1) return null;
      if (chatId != null && chatId > 0 && h['chat'] != chatId) return null;
      if (senderId != null && senderId > 0 && h['sender'] != senderId) {
        return null;
      }
      final body = p['body'];
      final signature = p['signature'];
      if (body is! String || signature is! String) return null;
      if (senderEd != null &&
          senderEd.isNotEmpty &&
          !await verify(body, signature, senderEd)) {
        return null;
      }
      final boxes = h['boxes'];
      if (boxes is! Map) return null;

      OrdinaryKeys? own;
      Map<String, dynamic>? ownBox;
      for (final candidate in keyring.values) {
        final rawBox = boxes['${candidate.userId}'];
        if (rawBox is Map && rawBox['epoch'] == candidate.epoch) {
          own = candidate;
          ownBox = Map<String, dynamic>.from(rawBox);
          break;
        }
      }
      if (own == null || ownBox == null) return null;

      final from = h['sender'];
      final fromKey = '$from';
      final selfRecipient =
          boxes.length == 1 && own.userId == from && boxes.containsKey(fromKey);
      if ((!selfRecipient && boxes.length != 2) || !boxes.containsKey(fromKey)) {
        return null;
      }

      final aad = _aad(h);
      final binding = '$aad:${own.userId}:${own.epoch}';
      final key = await open(
        ownBox['box'] as String,
        await _wrap(await own.dh, h['ephemeral'] as String, binding),
        binding,
      );
      if (key.length != 32) return null;
      final decoded = jsonDecode(
        utf8.decode(await open(h['cipher'] as String, SecretKey(key), aad)),
      );
      return decoded is Map<String, dynamic>
          ? decoded
          : decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : null;
    } catch (_) {
      return null;
    }
  }

  static Future<String> pair(
    OrdinaryKeys own,
    List<int> recovery,
    String target,
    String request,
    List<int> pairingSecret, {
    String domain = 'niosmess-pair-v1',
    List<E2eJson> old = const [],
  }) async {
    if (NiosE2ee.isSupported) {
      try {
        return NiosE2ee.ordinaryPair(
          own: own.toNiosSecret(),
          recoveryKey: recovery,
          targetPubB64: target,
          requestId: request,
          pairingSecret: pairingSecret,
          domain: domain,
          oldKeysJson: old.isEmpty ? null : jsonEncode(old),
        );
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final ephemeral = await X25519().newKeyPair();
    final aad = '$domain:${own.userId}:$request:$target';
    return base64Encode(
      utf8.encode(
        jsonEncode({
          'ephemeral': base64Encode((await ephemeral.extractPublicKey()).bytes),
          'cipher': await seal(
            utf8.encode(
              jsonEncode({
                'keys': own.secret(),
                'recovery': recoveryCode(recovery),
                if (old.isNotEmpty) 'old': old,
              }),
            ),
            await _wrap(ephemeral, target, aad, pairingSecret: pairingSecret),
            aad,
          ),
        }),
      ),
    );
  }

  static Future<E2eJson> unpair(
    SimpleKeyPair device,
    int user,
    String request,
    String encoded,
    List<int> pairingSecret, {
    String domain = 'niosmess-pair-v1',
  }) async {
    if (NiosE2ee.isSupported) {
      try {
        final seed = (await device.extract()).bytes;
        final rawJson = NiosE2ee.ordinaryUnpair(
          deviceDhSeed: seed,
          userId: user,
          requestId: request,
          encoded: encoded,
          pairingSecret: pairingSecret,
          domain: domain,
        );
        return jsonDecode(rawJson) as E2eJson;
      } on NiosE2eeException catch (e) {
        throw FormatException(e.message);
      }
    }
    final target = base64Encode((await device.extractPublicKey()).bytes),
        p = packet(encoded);
    final aad = '$domain:$user:$request:$target';
    return jsonDecode(
          utf8.decode(
            await open(
              p['cipher'] as String,
              await _wrap(
                device,
                p['ephemeral'] as String,
                aad,
                pairingSecret: pairingSecret,
              ),
              aad,
            ),
          ),
        )
        as E2eJson;
  }
}

/// Opens a page of ordinary envelopes as one unit of work.
///
/// Every job carries only JSON-compatible data — the recipient's own secret
/// (`OrdinaryKeys.secret()`), the sender's public identity, the packet and the
/// message coordinates — so a caller may run the whole list inside an isolate.
/// No network or storage access happens here. A failure is reported for its
/// own job and never aborts the page; results keep the input order.
Future<List<E2eJson>> decryptOrdinaryBatch(List<E2eJson> jobs) async {
  if (NiosE2ee.isSupported) {
    final rustJobs = <NiosOrdinaryDecryptJob>[];
    for (final job in jobs) {
      rustJobs.add(
        NiosOrdinaryDecryptJob(
          own: NiosOrdinarySecretKeys.fromMap(job['own'] as E2eJson),
          sender: NiosOrdinaryIdentity.fromMap(
            OrdinaryCodec.canonical(job['sender'] as E2eJson),
          ),
          packet: job['packet'] as String,
          chat: job['chat'] as int,
          fromUser: job['from'] as int,
          reply: job['reply'] as int?,
          edit: job['edit'] as int?,
        ),
      );
    }
    final outcomes = await NiosE2ee.ordinaryDecryptBatch(rustJobs);
    return outcomes
        .map<E2eJson>(
          (o) => o.ok && o.bodyJson != null
              ? {'ok': true, 'body': jsonDecode(o.bodyJson!) as E2eJson}
              : {'ok': false, 'error': o.error ?? 'Decrypt failed'},
        )
        .toList(growable: false);
  }
  final results = <E2eJson>[];
  for (final job in jobs) {
    try {
      final body = await OrdinaryCodec.decrypt(
        OrdinaryKeys.fromJson(job['own'] as E2eJson),
        job['sender'] as E2eJson,
        job['packet'] as String,
        job['chat'] as int,
        job['from'] as int,
        reply: job['reply'] as int?,
        edit: job['edit'] as int?,
      );
      results.add({'ok': true, 'body': body});
    } catch (error) {
      results.add({'ok': false, 'error': error.toString()});
    }
  }
  return results;
}

/// Non-forgeable evidence that an inner `(body, signature)` was already
/// accepted by [OrdinaryCodec.verify] against [key]. The constructor is
/// private, so the only way to obtain one is [mint], which runs the real
/// Ed25519 verification. Consumers must present it for the exact same triple;
/// [seals] enforces that, and a mismatch is handled by verifying again.
class VerifiedSignature {
  VerifiedSignature._(this.key, this.body, this.signature);
  final String key, body, signature;

  static Future<VerifiedSignature?> mint(
    String key,
    String body,
    String signature,
  ) async => await OrdinaryCodec.verify(body, signature, key)
      ? VerifiedSignature._(key, body, signature)
      : null;

  bool seals(String key, String body, String signature) =>
      this.key == key && this.body == body && this.signature == signature;
}
