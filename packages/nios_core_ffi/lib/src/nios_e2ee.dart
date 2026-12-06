import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'nios_core.dart';
import 'rust/api/e2ee.dart' as rust_e2ee;

typedef NiosE2eeErrorCode = rust_e2ee.ApiE2eeErrorCode;

PlatformInt64 _i64(int value) => PlatformInt64Util.from(value);
PlatformInt64? _i64OrNull(int? value) =>
    value == null ? null : PlatformInt64Util.from(value);

class NiosE2eeException implements Exception {
  final NiosE2eeErrorCode code;
  final String message;

  const NiosE2eeException({
    required this.code,
    required this.message,
  });

  factory NiosE2eeException._fromApi(rust_e2ee.ApiE2eeError err) =>
      NiosE2eeException(code: err.code, message: err.message);

  @override
  String toString() => 'NiosE2eeException($code): $message';
}

void _requireSupported() {
  if (!NiosE2ee.isSupported) {
    throw StateError(
      'nios_core E2EE engine is not initialized; call NiosCore.init() first.',
    );
  }
}

T _wrapSync<T>(T Function() fn) {
  _requireSupported();
  try {
    return fn();
  } on rust_e2ee.ApiE2eeError catch (e) {
    throw NiosE2eeException._fromApi(e);
  }
}

Future<T> _wrapAsync<T>(Future<T> Function() fn) async {
  _requireSupported();
  try {
    return await fn();
  } on rust_e2ee.ApiE2eeError catch (e) {
    throw NiosE2eeException._fromApi(e);
  }
}

class NiosOrdinaryIdentity {
  final int userId;
  final String epoch;
  final String dh;
  final String ed;

  const NiosOrdinaryIdentity({
    required this.userId,
    required this.epoch,
    required this.dh,
    required this.ed,
  });

  factory NiosOrdinaryIdentity.fromMap(Map<String, dynamic> map) =>
      NiosOrdinaryIdentity(
        userId: (map['user_id'] as num).toInt(),
        epoch: map['epoch'] as String,
        dh: map['dh'] as String,
        ed: map['ed'] as String,
      );

  factory NiosOrdinaryIdentity._fromApi(rust_e2ee.ApiOrdinaryPublicIdentity a) =>
      NiosOrdinaryIdentity(
        userId: a.userId.toInt(),
        epoch: a.epoch,
        dh: a.dh,
        ed: a.ed,
      );

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'epoch': epoch,
        'dh': dh,
        'ed': ed,
      };

  rust_e2ee.ApiOrdinaryPublicIdentity _toApi() =>
      rust_e2ee.ApiOrdinaryPublicIdentity(
        userId: _i64(userId),
        epoch: epoch,
        dh: dh,
        ed: ed,
      );
}

class NiosOrdinarySecretKeys {
  final int userId;
  final String epoch;
  final String dhSeed;
  final String edSeed;

  const NiosOrdinarySecretKeys({
    required this.userId,
    required this.epoch,
    required this.dhSeed,
    required this.edSeed,
  });

  factory NiosOrdinarySecretKeys.fromMap(Map<String, dynamic> map) =>
      NiosOrdinarySecretKeys(
        userId: (map['user_id'] as num).toInt(),
        epoch: map['epoch'] as String,
        dhSeed: map['dh_seed'] as String,
        edSeed: map['ed_seed'] as String,
      );

  factory NiosOrdinarySecretKeys._fromApi(rust_e2ee.ApiOrdinarySecretKeys a) =>
      NiosOrdinarySecretKeys(
        userId: a.userId.toInt(),
        epoch: a.epoch,
        dhSeed: a.dhSeed,
        edSeed: a.edSeed,
      );

  Map<String, dynamic> toMap() => {
        'user_id': userId,
        'epoch': epoch,
        'dh_seed': dhSeed,
        'ed_seed': edSeed,
      };

  rust_e2ee.ApiOrdinarySecretKeys _toApi() => rust_e2ee.ApiOrdinarySecretKeys(
        userId: _i64(userId),
        epoch: epoch,
        dhSeed: dhSeed,
        edSeed: edSeed,
      );
}

class NiosOrdinaryDecryptJob {
  final NiosOrdinarySecretKeys own;
  final NiosOrdinaryIdentity sender;
  final String packet;
  final int chat;
  final int fromUser;
  final int? reply;
  final int? edit;
  final bool skipEdVerify;

  const NiosOrdinaryDecryptJob({
    required this.own,
    required this.sender,
    required this.packet,
    required this.chat,
    required this.fromUser,
    this.reply,
    this.edit,
    this.skipEdVerify = false,
  });

  rust_e2ee.ApiOrdinaryDecryptJob _toApi() => rust_e2ee.ApiOrdinaryDecryptJob(
        own: own._toApi(),
        sender: sender._toApi(),
        packet: packet,
        chat: _i64(chat),
        fromUser: _i64(fromUser),
        reply: _i64OrNull(reply),
        edit: _i64OrNull(edit),
        skipEdVerify: skipEdVerify,
      );
}

class NiosFencedOrdinaryDecryptItem {
  final String ownEpoch;
  final NiosOrdinaryIdentity sender;
  final String packet;
  final int chat;
  final int fromUser;
  final int? reply;
  final int? edit;
  final bool skipEdVerify;

  const NiosFencedOrdinaryDecryptItem({
    required this.ownEpoch,
    required this.sender,
    required this.packet,
    required this.chat,
    required this.fromUser,
    this.reply,
    this.edit,
    this.skipEdVerify = false,
  });

  rust_e2ee.ApiFencedOrdinaryDecryptItem _toApi() =>
      rust_e2ee.ApiFencedOrdinaryDecryptItem(
        ownEpoch: ownEpoch,
        sender: sender._toApi(),
        packet: packet,
        chat: _i64(chat),
        fromUser: _i64(fromUser),
        reply: _i64OrNull(reply),
        edit: _i64OrNull(edit),
        skipEdVerify: skipEdVerify,
      );
}

class NiosOrdinaryBatchOutcome {
  final bool ok;
  final String? bodyJson;
  final String? error;

  const NiosOrdinaryBatchOutcome({
    required this.ok,
    this.bodyJson,
    this.error,
  });

  factory NiosOrdinaryBatchOutcome._fromApi(
    rust_e2ee.ApiOrdinaryBatchOutcome a,
  ) =>
      NiosOrdinaryBatchOutcome(
        ok: a.ok,
        bodyJson: a.bodyJson,
        error: a.error,
      );
}

class NiosDrEncryptOutcome {
  final String sessionJson;
  final String headerB64;
  final Uint8List ciphertext;

  const NiosDrEncryptOutcome({
    required this.sessionJson,
    required this.headerB64,
    required this.ciphertext,
  });

  factory NiosDrEncryptOutcome._fromApi(rust_e2ee.ApiDrEncryptOutcome a) =>
      NiosDrEncryptOutcome(
        sessionJson: a.sessionJson,
        headerB64: a.headerB64,
        ciphertext: a.ciphertext,
      );
}

class NiosDrDecryptOutcome {
  final bool found;
  final String sessionJson;
  final String? msgType;
  final String? content;
  final String? fileName;
  final String? fileData;

  const NiosDrDecryptOutcome({
    required this.found,
    required this.sessionJson,
    this.msgType,
    this.content,
    this.fileName,
    this.fileData,
  });

  factory NiosDrDecryptOutcome._fromApi(rust_e2ee.ApiDrDecryptOutcome a) =>
      NiosDrDecryptOutcome(
        found: a.found,
        sessionJson: a.sessionJson,
        msgType: a.msgType,
        content: a.content,
        fileName: a.fileName,
        fileData: a.fileData,
      );
}

class NiosDrVisualWord {
  final String word;
  final String color;

  const NiosDrVisualWord({
    required this.word,
    required this.color,
  });

  factory NiosDrVisualWord._fromApi(rust_e2ee.ApiDrVisualWord a) =>
      NiosDrVisualWord(word: a.word, color: a.color);
}

class NiosE2eeSession {
  final BigInt sessionHandle;
  final BigInt accountEpoch;

  const NiosE2eeSession({
    required this.sessionHandle,
    required this.accountEpoch,
  });

  factory NiosE2eeSession._fromApi(rust_e2ee.ApiOpenedAccountSession a) =>
      NiosE2eeSession(
        sessionHandle: a.sessionHandle,
        accountEpoch: a.accountEpoch,
      );

  bool get isActive =>
      NiosE2ee.isSessionActive(sessionHandle, accountEpoch);

  bool get hasSecretSeeds =>
      NiosE2ee.hasSecretSeeds(sessionHandle, accountEpoch);

  void updateKeyring({
    required List<NiosOrdinarySecretKeys> ordinaryKeyring,
    String? activeEpoch,
  }) =>
      NiosE2ee.updateSessionKeyring(
        sessionHandle: sessionHandle,
        accountEpoch: accountEpoch,
        ordinaryKeyring: ordinaryKeyring,
        activeEpoch: activeEpoch,
      );

  bool revoke() => NiosE2ee.revokeSessionHandle(sessionHandle);
}

/// Unified Native + Web-2 WASM E2EE engine backed by `crates/nios_core`.
abstract final class NiosE2ee {
  static bool get isSupported => NiosCore.isInitialized;

  static Uint8List random32() => _wrapSync(rust_e2ee.e2EeRandom32);

  // -------------------------------------------------------------------------
  // Account Session Fence
  // -------------------------------------------------------------------------

  static NiosE2eeSession openSession({
    required int userId,
    List<NiosOrdinarySecretKeys> ordinaryKeyring = const [],
    String? activeEpoch,
    List<int>? secretStaticSeed,
    List<int>? secretIdentitySeed,
  }) =>
      _wrapSync(
        () => NiosE2eeSession._fromApi(
          rust_e2ee.e2EeOpenSession(
            userId: _i64(userId),
            ordinaryKeyring:
                ordinaryKeyring.map((k) => k._toApi()).toList(growable: false),
            activeEpoch: activeEpoch,
            secretStaticSeed: secretStaticSeed == null
                ? null
                : Uint8List.fromList(secretStaticSeed),
            secretIdentitySeed: secretIdentitySeed == null
                ? null
                : Uint8List.fromList(secretIdentitySeed),
          ),
        ),
      );

  static void updateSessionKeyring({
    required BigInt sessionHandle,
    required BigInt accountEpoch,
    required List<NiosOrdinarySecretKeys> ordinaryKeyring,
    String? activeEpoch,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeUpdateSessionKeyring(
          sessionHandle: sessionHandle,
          accountEpoch: accountEpoch,
          ordinaryKeyring:
              ordinaryKeyring.map((k) => k._toApi()).toList(growable: false),
          activeEpoch: activeEpoch,
        ),
      );

  /// Synchronously fences all active handles for `userId` and zeroizes all key
  /// material held by Rust for that account. Safe to call even if `nios_core`
  /// is not initialized (returns 0).
  static int revokeAccount(int userId) {
    if (!isSupported) return 0;
    return _wrapSync(() => rust_e2ee.e2EeRevokeAccount(userId: _i64(userId)));
  }

  static bool revokeSessionHandle(BigInt sessionHandle) {
    if (!isSupported) return false;
    return _wrapSync(
      () => rust_e2ee.e2EeRevokeSessionHandle(sessionHandle: sessionHandle),
    );
  }

  static bool isSessionActive(BigInt sessionHandle, BigInt accountEpoch) {
    if (!isSupported) return false;
    return _wrapSync(
      () => rust_e2ee.e2EeIsSessionActive(
        sessionHandle: sessionHandle,
        accountEpoch: accountEpoch,
      ),
    );
  }

  static bool hasSecretSeeds(BigInt sessionHandle, BigInt accountEpoch) {
    if (!isSupported) return false;
    return _wrapSync(
      () => rust_e2ee.e2EeHasSecretSeeds(
        sessionHandle: sessionHandle,
        accountEpoch: accountEpoch,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Ordinary E2EE
  // -------------------------------------------------------------------------

  static NiosOrdinaryIdentity ordinaryPublicKeys(
    NiosOrdinarySecretKeys secret,
  ) =>
      _wrapSync(
        () => NiosOrdinaryIdentity._fromApi(
          rust_e2ee.e2EeOrdinaryPublicKeys(secret: secret._toApi()),
        ),
      );

  static String ordinarySign({
    required String edSeedB64,
    required String text,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinarySign(edSeedB64: edSeedB64, text: text),
      );

  static bool ordinaryVerify({
    required String text,
    required String signatureB64,
    required String publicEdB64,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryVerify(
          text: text,
          signatureB64: signatureB64,
          publicEdB64: publicEdB64,
        ),
      );

  static String ordinaryRecoveryCode(List<int> key) => _wrapSync(
        () => rust_e2ee.e2EeOrdinaryRecoveryCode(key: key),
      );

  static Uint8List ordinaryRecoveryBytes(String code) => _wrapSync(
        () => rust_e2ee.e2EeOrdinaryRecoveryBytes(code: code),
      );

  static String ordinarySealDraft({
    required NiosOrdinarySecretKeys keys,
    required int chatId,
    required String text,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinarySealDraft(
          keys: keys._toApi(),
          chatId: _i64(chatId),
          text: text,
        ),
      );

  static String ordinaryOpenDraft({
    required NiosOrdinarySecretKeys keys,
    required int chatId,
    required String packet,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryOpenDraft(
          keys: keys._toApi(),
          chatId: _i64(chatId),
          packet: packet,
        ),
      );

  static String ordinaryBackup({
    required NiosOrdinarySecretKeys keys,
    required List<int> secret,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryBackup(keys: keys._toApi(), secret: secret),
      );

  static NiosOrdinarySecretKeys ordinaryRestore({
    required NiosOrdinaryIdentity identity,
    required String encrypted,
    required String code,
  }) =>
      _wrapSync(
        () => NiosOrdinarySecretKeys._fromApi(
          rust_e2ee.e2EeOrdinaryRestore(
            identity: identity._toApi(),
            encrypted: encrypted,
            code: code,
          ),
        ),
      );

  static String ordinaryEncrypt({
    required NiosOrdinarySecretKeys sender,
    required NiosOrdinaryIdentity peer,
    required int chat,
    required String contentJson,
    String? messageIdOverride,
    int? reply,
    int? edit,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryEncrypt(
          sender: sender._toApi(),
          peer: peer._toApi(),
          chat: _i64(chat),
          contentJson: contentJson,
          messageIdOverride: messageIdOverride,
          reply: _i64OrNull(reply),
          edit: _i64OrNull(edit),
        ),
      );

  static String ordinaryDecrypt({
    required NiosOrdinarySecretKeys own,
    required NiosOrdinaryIdentity sender,
    required String packet,
    required int chat,
    required int fromUser,
    int? reply,
    int? edit,
    bool skipEdVerify = false,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryDecrypt(
          own: own._toApi(),
          sender: sender._toApi(),
          packet: packet,
          chat: _i64(chat),
          fromUser: _i64(fromUser),
          reply: _i64OrNull(reply),
          edit: _i64OrNull(edit),
          skipEdVerify: skipEdVerify,
        ),
      );

  static Future<List<NiosOrdinaryBatchOutcome>> ordinaryDecryptBatch(
    List<NiosOrdinaryDecryptJob> jobs,
  ) =>
      _wrapAsync(() async {
        final raw = await rust_e2ee.e2EeOrdinaryDecryptBatch(
          jobs: jobs.map((j) => j._toApi()).toList(growable: false),
        );
        return raw
            .map(NiosOrdinaryBatchOutcome._fromApi)
            .toList(growable: false);
      });

  static String ordinaryPair({
    required NiosOrdinarySecretKeys own,
    required List<int> recoveryKey,
    required String targetPubB64,
    required String requestId,
    required List<int> pairingSecret,
    String domain = 'niosmess-pair-v1',
    String? oldKeysJson,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryPair(
          own: own._toApi(),
          recoveryKey: recoveryKey,
          targetPubB64: targetPubB64,
          requestId: requestId,
          pairingSecret: pairingSecret,
          domain: domain,
          oldKeysJson: oldKeysJson,
        ),
      );

  static String ordinaryUnpair({
    required List<int> deviceDhSeed,
    required int userId,
    required String requestId,
    required String encoded,
    required List<int> pairingSecret,
    String domain = 'niosmess-pair-v1',
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeOrdinaryUnpair(
          deviceDhSeed: deviceDhSeed,
          userId: _i64(userId),
          requestId: requestId,
          encoded: encoded,
          pairingSecret: pairingSecret,
          domain: domain,
        ),
      );

  static String ordinaryFingerprint(NiosOrdinaryIdentity identity) => _wrapSync(
        () => rust_e2ee.e2EeOrdinaryFingerprint(identity: identity._toApi()),
      );

  static String fencedOrdinaryEncrypt({
    required NiosE2eeSession session,
    required NiosOrdinaryIdentity peer,
    required int chat,
    required String contentJson,
    int? reply,
    int? edit,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeFencedOrdinaryEncrypt(
          sessionHandle: session.sessionHandle,
          accountEpoch: session.accountEpoch,
          peer: peer._toApi(),
          chat: _i64(chat),
          contentJson: contentJson,
          reply: _i64OrNull(reply),
          edit: _i64OrNull(edit),
        ),
      );

  static String fencedOrdinarySealDraft({
    required NiosE2eeSession session,
    required int chatId,
    required String text,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeFencedOrdinarySealDraft(
          sessionHandle: session.sessionHandle,
          accountEpoch: session.accountEpoch,
          chatId: _i64(chatId),
          text: text,
        ),
      );

  static String fencedOrdinaryOpenDraft({
    required NiosE2eeSession session,
    required String epoch,
    required int chatId,
    required String packet,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeFencedOrdinaryOpenDraft(
          sessionHandle: session.sessionHandle,
          accountEpoch: session.accountEpoch,
          epoch: epoch,
          chatId: _i64(chatId),
          packet: packet,
        ),
      );

  static Future<List<NiosOrdinaryBatchOutcome>> fencedOrdinaryDecryptBatch({
    required NiosE2eeSession session,
    required List<NiosFencedOrdinaryDecryptItem> items,
  }) =>
      _wrapAsync(() async {
        final raw = await rust_e2ee.e2EeFencedOrdinaryDecryptBatch(
          sessionHandle: session.sessionHandle,
          accountEpoch: session.accountEpoch,
          items: items.map((i) => i._toApi()).toList(growable: false),
        );
        return raw
            .map(NiosOrdinaryBatchOutcome._fromApi)
            .toList(growable: false);
      });

  // -------------------------------------------------------------------------
  // Double Ratchet & Secret Chats
  // -------------------------------------------------------------------------

  static String drInitiateSession({
    required List<int> ourStaticSeed,
    required List<int> theirStaticPublic,
    required String peerStaticEdB64,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeDrInitiateSession(
          ourStaticSeed: ourStaticSeed,
          theirStaticPublic: theirStaticPublic,
          peerStaticEdB64: peerStaticEdB64,
        ),
      );

  static String drRespondSession({
    required List<int> ourStaticSeed,
    required List<int> theirStaticPublic,
    required List<int> theirEphemeralPublic,
    required String peerStaticEdB64,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeDrRespondSession(
          ourStaticSeed: ourStaticSeed,
          theirStaticPublic: theirStaticPublic,
          theirEphemeralPublic: theirEphemeralPublic,
          peerStaticEdB64: peerStaticEdB64,
        ),
      );

  static String drCompleteHandshake({
    required String pendingSessionJson,
    required List<int> theirEphemeralPublic,
    required String peerStaticEdB64,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeDrCompleteHandshake(
          pendingSessionJson: pendingSessionJson,
          theirEphemeralPublic: theirEphemeralPublic,
          peerStaticEdB64: peerStaticEdB64,
        ),
      );

  static NiosDrEncryptOutcome drEncrypt({
    required String sessionJson,
    required String plaintext,
    required String messageType,
    String? fileName,
    String? fileData,
  }) =>
      _wrapSync(
        () => NiosDrEncryptOutcome._fromApi(
          rust_e2ee.e2EeDrEncrypt(
            sessionJson: sessionJson,
            plaintext: plaintext,
            messageType: messageType,
            fileName: fileName,
            fileData: fileData,
          ),
        ),
      );

  static NiosDrDecryptOutcome drDecryptMetadata({
    required String sessionJson,
    required String headerB64,
    required List<int> ciphertext,
  }) =>
      _wrapSync(
        () => NiosDrDecryptOutcome._fromApi(
          rust_e2ee.e2EeDrDecryptMetadata(
            sessionJson: sessionJson,
            headerB64: headerB64,
            ciphertext: ciphertext,
          ),
        ),
      );

  static NiosDrEncryptOutcome fencedDrEncrypt({
    required NiosE2eeSession session,
    required String sessionJson,
    required String plaintext,
    required String messageType,
    String? fileName,
    String? fileData,
  }) =>
      _wrapSync(
        () => NiosDrEncryptOutcome._fromApi(
          rust_e2ee.e2EeFencedDrEncrypt(
            sessionHandle: session.sessionHandle,
            accountEpoch: session.accountEpoch,
            sessionJson: sessionJson,
            plaintext: plaintext,
            messageType: messageType,
            fileName: fileName,
            fileData: fileData,
          ),
        ),
      );

  static NiosDrDecryptOutcome fencedDrDecryptMetadata({
    required NiosE2eeSession session,
    required String sessionJson,
    required String headerB64,
    required List<int> ciphertext,
  }) =>
      _wrapSync(
        () => NiosDrDecryptOutcome._fromApi(
          rust_e2ee.e2EeFencedDrDecryptMetadata(
            sessionHandle: session.sessionHandle,
            accountEpoch: session.accountEpoch,
            sessionJson: sessionJson,
            headerB64: headerB64,
            ciphertext: ciphertext,
          ),
        ),
      );

  static List<NiosDrVisualWord> drVisualWords(List<int> keyVal) => _wrapSync(
        () => rust_e2ee
            .e2EeDrVisualWords(keyVal: keyVal)
            .map(NiosDrVisualWord._fromApi)
            .toList(growable: false),
      );

  static String secretSafetyNumber({
    required String ownDhPubB64,
    required String ownEdPubB64,
    required String peerDhPubB64,
    required String peerEdPubB64,
  }) =>
      _wrapSync(
        () => rust_e2ee.e2EeSecretSafetyNumber(
          ownDhPubB64: ownDhPubB64,
          ownEdPubB64: ownEdPubB64,
          peerDhPubB64: peerDhPubB64,
          peerEdPubB64: peerEdPubB64,
        ),
      );
}
