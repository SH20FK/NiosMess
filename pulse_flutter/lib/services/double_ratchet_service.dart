import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';

class DRHeader {
  final String dh;
  final int pn;
  final int n;

  const DRHeader({required this.dh, required this.pn, required this.n});

  Map<String, dynamic> toJson() => {'dh': dh, 'pn': pn, 'n': n};

  factory DRHeader.fromJson(Map<String, dynamic> json) => DRHeader(
        dh: json['dh'] as String,
        pn: json['pn'] as int,
        n: json['n'] as int,
      );
}

class DRMetadata {
  final String type;
  final String content;
  final String? fileName;
  final String? fileData;

  const DRMetadata({
    required this.type,
    required this.content,
    this.fileName,
    this.fileData,
  });

  /// What the UI shows for this payload: the caption/file name for legacy
  /// file messages, the text otherwise.
  String? get displayText => type == 'file' ? fileName : content;

  Map<String, dynamic> toJson() {
    final m = <String, dynamic>{'t': type};
    if (type == 'file') {
      m['n'] = fileName;
      m['d'] = fileData;
    } else {
      m['c'] = content;
    }
    return m;
  }

  factory DRMetadata.fromJson(Map<String, dynamic> json) => DRMetadata(
        type: json['t'] as String,
        content: (json['c'] ?? json['n'] ?? '') as String,
        fileName: json['n'] as String?,
        fileData: json['d'] as String?,
      );
}

class DoubleRatchetSession {
  SecretKey ratKey;
  List<int>? dhsSeed;
  List<int> dhrKeyBytes;
  SecretKey? chnKsx;
  SecretKey? chnKrx;
  int numSnt;
  int numRcv;
  int prvNum;
  Map<String, SecretKey> skipKs;
  SecretKey keyVal;
  SecretKey? prvKey;
  String peerStaticEd;
  String peerStaticDh;

  DoubleRatchetSession({
    required this.ratKey,
    this.dhsSeed,
    required this.dhrKeyBytes,
    this.chnKsx,
    this.chnKrx,
    this.numSnt = 0,
    this.numRcv = 0,
    this.prvNum = 0,
    Map<String, SecretKey>? skipKs,
    required this.keyVal,
    this.prvKey,
    required this.peerStaticEd,
    this.peerStaticDh = '',
  }) : skipKs = skipKs ?? {};

  DoubleRatchetSession copy() {
    return DoubleRatchetSession(
      ratKey: ratKey,
      dhsSeed: dhsSeed != null ? List<int>.from(dhsSeed!) : null,
      dhrKeyBytes: List<int>.from(dhrKeyBytes),
      chnKsx: chnKsx,
      chnKrx: chnKrx,
      numSnt: numSnt,
      numRcv: numRcv,
      prvNum: prvNum,
      skipKs: Map<String, SecretKey>.from(skipKs),
      keyVal: keyVal,
      prvKey: prvKey,
      peerStaticEd: peerStaticEd,
      peerStaticDh: peerStaticDh,
    );
  }

  Future<Map<String, dynamic>> toJson() async {
    final Map<String, String> skipKsEncoded = {};
    for (final entry in skipKs.entries) {
      skipKsEncoded[entry.key] = base64Encode(await entry.value.extractBytes());
    }
    return <String, dynamic>{
      'ratKey': base64Encode(await ratKey.extractBytes()),
      'dhsSeed': dhsSeed != null ? base64Encode(dhsSeed!) : null,
      'dhrKey': base64Encode(dhrKeyBytes),
      'chnKsx': chnKsx != null ? base64Encode(await chnKsx!.extractBytes()) : null,
      'chnKrx': chnKrx != null ? base64Encode(await chnKrx!.extractBytes()) : null,
      'numSnt': numSnt,
      'numRcv': numRcv,
      'prvNum': prvNum,
      'skipKs': skipKsEncoded,
      'keyVal': base64Encode(await keyVal.extractBytes()),
      'prvKey': prvKey != null ? base64Encode(await prvKey!.extractBytes()) : null,
      'peerStaticEd': peerStaticEd,
      'peerStaticDh': peerStaticDh,
    };
  }

  static Future<DoubleRatchetSession> fromJson(
    Map<String, dynamic> json,
  ) async {
    final Map<String, SecretKey> skipKsRestored = {};
    if (json['skipKs'] is Map) {
      (json['skipKs'] as Map).forEach((k, v) {
        if (v is String) {
          skipKsRestored[k.toString()] = SecretKey(base64Decode(v));
        }
      });
    }

    return DoubleRatchetSession(
      ratKey: SecretKey(base64Decode(json['ratKey'] as String)),
      dhsSeed: json['dhsSeed'] != null
          ? base64Decode(json['dhsSeed'] as String)
          : null,
      dhrKeyBytes: base64Decode(json['dhrKey'] as String),
      chnKsx: json['chnKsx'] != null
          ? SecretKey(base64Decode(json['chnKsx'] as String))
          : null,
      chnKrx: json['chnKrx'] != null
          ? SecretKey(base64Decode(json['chnKrx'] as String))
          : null,
      numSnt: json['numSnt'] as int? ?? 0,
      numRcv: json['numRcv'] as int? ?? 0,
      prvNum: json['prvNum'] as int? ?? 0,
      skipKs: skipKsRestored,
      keyVal: SecretKey(base64Decode(json['keyVal'] as String)),
      prvKey: json['prvKey'] != null
          ? SecretKey(base64Decode(json['prvKey'] as String))
          : null,
      peerStaticEd: json['peerStaticEd'] as String? ?? '',
      peerStaticDh: json['peerStaticDh'] as String? ?? '',
    );
  }
}

int _compareBytes(List<int> a, List<int> b) {
  final len = a.length < b.length ? a.length : b.length;
  for (var i = 0; i < len; i++) {
    if (a[i] != b[i]) return a[i] - b[i];
  }
  return a.length - b.length;
}

class DoubleRatchetService {
  final X25519 _x25519 = X25519();

  Future<KeyPair> _restoreDhs(List<int> seed) {
    return _x25519.newKeyPairFromSeed(seed);
  }

  Future<KeyPair> _generateDhs() {
    return _x25519.newKeyPair();
  }

  Future<SecretKey> _hkdf(
    List<int> input,
    List<int> info, {
    List<int>? salt,
    int outputLength = 32,
  }) async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: outputLength);
    return hkdf.deriveKey(
      secretKey: SecretKey(input),
      nonce: salt ?? <int>[],
      info: info,
    );
  }

  Future<({SecretKey newRoot, SecretKey newChain})> kdfrk(
    SecretKey ratKey,
    SecretKey dhOut,
  ) async {
    final salt = await ratKey.extractBytes();
    final output = await _hkdf(
      await dhOut.extractBytes(),
      utf8.encode('KDF_RK'),
      salt: salt,
      outputLength: 64,
    );
    final raw = await output.extractBytes();
    return (
      newRoot: SecretKey(raw.sublist(0, 32)),
      newChain: SecretKey(raw.sublist(32)),
    );
  }

  Future<({SecretKey newChain, SecretKey msgKey})> kdfck(
    SecretKey chainKey,
  ) async {
    final output = await _hkdf(
      await chainKey.extractBytes(),
      utf8.encode('KDF_CK'),
      outputLength: 64,
    );
    final raw = await output.extractBytes();
    return (
      newChain: SecretKey(raw.sublist(0, 32)),
      msgKey: SecretKey(raw.sublist(32)),
    );
  }

  Future<SecretKey> computeMasterVerificationKey({
    required SecretKey staticDhSecret,
    required List<int> ourStaticPubBytes,
    required List<int> theirStaticPubBytes,
  }) async {
    List<int> first;
    List<int> second;
    if (_compareBytes(ourStaticPubBytes, theirStaticPubBytes) <= 0) {
      first = ourStaticPubBytes;
      second = theirStaticPubBytes;
    } else {
      first = theirStaticPubBytes;
      second = ourStaticPubBytes;
    }
    return _hkdf(
      await staticDhSecret.extractBytes(),
      utf8.encode('NiosMess-Master-Verification-v1'),
      salt: [...first, ...second],
      outputLength: 32,
    );
  }

  Future<void> skipKs(DoubleRatchetSession session, int until) async {
    if (session.numRcv + 100 < until) {
      throw StateError('Too many skipped messages');
    }
    if (session.chnKrx != null) {
      while (session.numRcv < until) {
        final result = await kdfck(session.chnKrx!);
        session.chnKrx = result.newChain;
        session.skipKs['${base64Encode(session.dhrKeyBytes)}_${session.numRcv}'] =
            result.msgKey;
        session.numRcv++;
      }
    }
  }

  Future<void> dhratch(
    DoubleRatchetSession session,
    DRHeader header,
  ) async {
    session.prvNum = session.numSnt;
    session.numSnt = 0;
    session.numRcv = 0;
    session.dhrKeyBytes = base64Decode(header.dh);
    final dhrKey =
        SimplePublicKey(session.dhrKeyBytes, type: KeyPairType.x25519);

    if (session.dhsSeed == null) throw StateError('No DH private key');
    final dhsOld = await _restoreDhs(session.dhsSeed!);

    final dhOut1 = await _x25519.sharedSecretKey(
      keyPair: dhsOld,
      remotePublicKey: dhrKey,
    );
    var r = await kdfrk(session.ratKey, dhOut1);
    session.ratKey = r.newRoot;
    session.chnKrx = r.newChain;

    final newDhs = await _generateDhs();
    final newDhsData = await newDhs.extract() as SimpleKeyPairData;
    session.dhsSeed = List<int>.from(newDhsData.bytes);
    final dhOut2 = await _x25519.sharedSecretKey(
      keyPair: newDhs,
      remotePublicKey: dhrKey,
    );
    r = await kdfrk(session.ratKey, dhOut2);
    session.ratKey = r.newRoot;
    session.chnKsx = r.newChain;
  }

  Future<void> _applyStateFromJson(
    DoubleRatchetSession session,
    String sessionJson,
  ) async {
    final next = await DoubleRatchetSession.fromJson(
      jsonDecode(sessionJson) as Map<String, dynamic>,
    );
    session.ratKey = next.ratKey;
    session.dhsSeed = next.dhsSeed;
    session.dhrKeyBytes = next.dhrKeyBytes;
    session.chnKsx = next.chnKsx;
    session.chnKrx = next.chnKrx;
    session.numSnt = next.numSnt;
    session.numRcv = next.numRcv;
    session.prvNum = next.prvNum;
    session.skipKs = next.skipKs;
    session.keyVal = next.keyVal;
    session.prvKey = next.prvKey;
    if (next.peerStaticEd.isNotEmpty) session.peerStaticEd = next.peerStaticEd;
    if (next.peerStaticDh.isNotEmpty) session.peerStaticDh = next.peerStaticDh;
  }

  Future<({String headerB64, List<int> ciphertext})> encrypt({
    required DoubleRatchetSession session,
    required String plaintext,
    required String messageType,
    String? fileName,
    String? fileData,
    NiosE2eeSession? rustSession,
  }) async {
    if (session.chnKsx == null) {
      throw StateError('No sending chain key available');
    }
    if (session.dhsSeed == null) {
      throw StateError('No DH private key');
    }
    if (NiosE2ee.isSupported) {
      try {
        final sessionJson = jsonEncode(await session.toJson());
        final out = rustSession != null
            ? NiosE2ee.fencedDrEncrypt(
                session: rustSession,
                sessionJson: sessionJson,
                plaintext: plaintext,
                messageType: messageType,
                fileName: fileName,
                fileData: fileData,
              )
            : NiosE2ee.drEncrypt(
                sessionJson: sessionJson,
                plaintext: plaintext,
                messageType: messageType,
                fileName: fileName,
                fileData: fileData,
              );
        await _applyStateFromJson(session, out.sessionJson);
        return (headerB64: out.headerB64, ciphertext: out.ciphertext);
      } on NiosE2eeException catch (e) {
        throw StateError(e.message);
      }
    }

    final ckResult = await kdfck(session.chnKsx!);
    session.chnKsx = ckResult.newChain;
    final msgKey = ckResult.msgKey;

    final dhs = await _restoreDhs(session.dhsSeed!);
    final dhsPub = await dhs.extractPublicKey() as SimplePublicKey;

    final header = DRHeader(
      dh: base64Encode(dhsPub.bytes),
      pn: session.prvNum,
      n: session.numSnt,
    );
    session.numSnt++;

    final metadata = DRMetadata(
      type: messageType,
      content: plaintext,
      fileName: fileName,
      fileData: fileData,
    );

    final headerJson = utf8.encode(jsonEncode(header.toJson()));
    final headerB64 = base64Encode(headerJson);
    final headerBytes = base64Decode(headerB64);

    final aesGcm = AesGcm.with256bits();
    final secretBox = await aesGcm.encrypt(
      utf8.encode(jsonEncode(metadata.toJson())),
      secretKey: msgKey,
      aad: headerBytes,
    );

    final ciphertext = <int>[
      ...secretBox.nonce,
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ];

    return (headerB64: headerB64, ciphertext: ciphertext);
  }

  /// Decrypts a message and returns it as display text (legacy API).
  Future<String?> decrypt({
    required DoubleRatchetSession session,
    required String headerB64,
    required List<int> ciphertext,
    NiosE2eeSession? rustSession,
  }) async {
    final metadata = await decryptMessageMetadata(
      session: session,
      headerB64: headerB64,
      ciphertext: ciphertext,
      rustSession: rustSession,
    );
    return metadata?.displayText;
  }

  /// Decrypts a message into its full metadata. Unlike [decrypt], a legacy
  /// `file` payload keeps its [DRMetadata.fileData] instead of discarding it.
  Future<DRMetadata?> decryptMessageMetadata({
    required DoubleRatchetSession session,
    required String headerB64,
    required List<int> ciphertext,
    NiosE2eeSession? rustSession,
  }) async {
    if (NiosE2ee.isSupported) {
      try {
        final sessionJson = jsonEncode(await session.toJson());
        final out = rustSession != null
            ? NiosE2ee.fencedDrDecryptMetadata(
                session: rustSession,
                sessionJson: sessionJson,
                headerB64: headerB64,
                ciphertext: ciphertext,
              )
            : NiosE2ee.drDecryptMetadata(
                sessionJson: sessionJson,
                headerB64: headerB64,
                ciphertext: ciphertext,
              );
        if (!out.found) return null;
        await _applyStateFromJson(session, out.sessionJson);
        return DRMetadata(
          type: out.msgType ?? 'txt',
          content: out.content ?? '',
          fileName: out.fileName,
          fileData: out.fileData,
        );
      } on NiosE2eeException catch (e) {
        if (e.code == NiosE2eeErrorCode.sessionRevoked) {
          throw StateError(e.message);
        }
        debugPrint('[DoubleRatchet] Rust decrypt failed: $e');
        return null;
      }
    }
    final headerBytes = base64Decode(headerB64);
    final header = DRHeader.fromJson(
      jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>,
    );

    final mksKey = '${header.dh}_${header.n}';
    if (session.skipKs.containsKey(mksKey)) {
      final msgKey = session.skipKs[mksKey]!;
      final metadata = await _decryptWithKey(msgKey, headerBytes, ciphertext);
      if (metadata != null) {
        session.skipKs.remove(mksKey);
      }
      return metadata;
    }

    final tmpSession = session.copy();

    try {
      if (header.dh != base64Encode(tmpSession.dhrKeyBytes)) {
        await skipKs(tmpSession, header.pn);
        await dhratch(tmpSession, header);
      }

      await skipKs(tmpSession, header.n);

      if (tmpSession.chnKrx == null) return null;

      final ckResult = await kdfck(tmpSession.chnKrx!);
      tmpSession.chnKrx = ckResult.newChain;
      final msgKey = ckResult.msgKey;
      tmpSession.numRcv++;

      final metadata = await _decryptWithKey(msgKey, headerBytes, ciphertext);
      if (metadata == null) return null;

      session.ratKey = tmpSession.ratKey;
      session.dhsSeed = tmpSession.dhsSeed;
      session.dhrKeyBytes = tmpSession.dhrKeyBytes;
      session.chnKsx = tmpSession.chnKsx;
      session.chnKrx = tmpSession.chnKrx;
      session.numSnt = tmpSession.numSnt;
      session.numRcv = tmpSession.numRcv;
      session.prvNum = tmpSession.prvNum;
      session.skipKs = tmpSession.skipKs;

      return metadata;
    } catch (e) {
      debugPrint('[DoubleRatchet] Decrypt failed: $e');
      return null;
    }
  }

  Future<DRMetadata?> _decryptWithKey(
    SecretKey msgKey,
    List<int> headerBytes,
    List<int> ciphertext,
  ) async {
    try {
      if (ciphertext.length < 28) return null;
      final iv = ciphertext.sublist(0, 12);
      final tag = ciphertext.sublist(ciphertext.length - 16);
      final ct = ciphertext.sublist(12, ciphertext.length - 16);

      final aesGcm = AesGcm.with256bits();
      final secretBox = SecretBox(ct, nonce: iv, mac: Mac(tag));
      final decrypted = await aesGcm.decrypt(
        secretBox,
        secretKey: msgKey,
        aad: headerBytes,
      );
      return DRMetadata.fromJson(
        jsonDecode(utf8.decode(decrypted)) as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('[DoubleRatchet] _decryptWithKey failed: $e');
      return null;
    }
  }

  Future<({String dhPubB64, List<int> seed})> generateEphemeralKey() async {
    final kp = await _x25519.newKeyPair();
    final pub = await kp.extractPublicKey();
    final data = await kp.extract();
    return (dhPubB64: base64Encode(pub.bytes), seed: List<int>.from(data.bytes));
  }

  /// Initiator: create session from static keys only.
  Future<DoubleRatchetSession> initiateSession({
    required List<int> ourStaticSeed,
    required SimplePublicKey theirStaticPublic,
    required String peerStaticEdB64,
  }) async {
    if (NiosE2ee.isSupported) {
      final raw = NiosE2ee.drInitiateSession(
        ourStaticSeed: ourStaticSeed,
        theirStaticPublic: theirStaticPublic.bytes,
        peerStaticEdB64: peerStaticEdB64,
      );
      return DoubleRatchetSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    }
    final ourStatic = await _x25519.newKeyPairFromSeed(ourStaticSeed);
    final ourStaticPub = await ourStatic.extractPublicKey();

    final dhOut = await _x25519.sharedSecretKey(
      keyPair: ourStatic,
      remotePublicKey: theirStaticPublic,
    );
    var ratKey = dhOut;
    var r = await kdfrk(ratKey, dhOut);
    ratKey = r.newRoot;
    final chnKrx = r.newChain;

    final dhs = await _generateDhs();
    final dhsData = await dhs.extract() as SimpleKeyPairData;

    final dhOut2 = await _x25519.sharedSecretKey(
      keyPair: dhs,
      remotePublicKey: theirStaticPublic,
    );
    r = await kdfrk(ratKey, dhOut2);
    ratKey = r.newRoot;
    final chnKsx = r.newChain;

    final keyVal = await computeMasterVerificationKey(
      staticDhSecret: dhOut,
      ourStaticPubBytes: ourStaticPub.bytes,
      theirStaticPubBytes: theirStaticPublic.bytes,
    );

    return DoubleRatchetSession(
      ratKey: ratKey,
      dhsSeed: List<int>.from(dhsData.bytes),
      dhrKeyBytes: List<int>.from(theirStaticPublic.bytes),
      chnKsx: chnKsx,
      chnKrx: chnKrx,
      keyVal: keyVal,
      peerStaticEd: peerStaticEdB64,
    );
  }

  /// Responder: create session from static keys + initiator's ephemeral.
  Future<DoubleRatchetSession> respondSession({
    required List<int> ourStaticSeed,
    required SimplePublicKey theirStaticPublic,
    required SimplePublicKey theirEphemeralPublic,
    required String peerStaticEdB64,
  }) async {
    if (NiosE2ee.isSupported) {
      final raw = NiosE2ee.drRespondSession(
        ourStaticSeed: ourStaticSeed,
        theirStaticPublic: theirStaticPublic.bytes,
        theirEphemeralPublic: theirEphemeralPublic.bytes,
        peerStaticEdB64: peerStaticEdB64,
      );
      return DoubleRatchetSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    }
    final ourStatic = await _x25519.newKeyPairFromSeed(ourStaticSeed);
    final ourStaticPub = await ourStatic.extractPublicKey();

    final dhOut1 = await _x25519.sharedSecretKey(
      keyPair: ourStatic,
      remotePublicKey: theirStaticPublic,
    );
    var ratKey = dhOut1;
    var r = await kdfrk(ratKey, dhOut1);
    ratKey = r.newRoot;
    var chnKrx = r.newChain;

    final dhOut2 = await _x25519.sharedSecretKey(
      keyPair: ourStatic,
      remotePublicKey: theirEphemeralPublic,
    );
    r = await kdfrk(ratKey, dhOut2);
    ratKey = r.newRoot;
    chnKrx = r.newChain;

    final dhs = await _generateDhs();
    final dhsData = await dhs.extract() as SimpleKeyPairData;
    final dhOut3 = await _x25519.sharedSecretKey(
      keyPair: dhs,
      remotePublicKey: theirEphemeralPublic,
    );
    r = await kdfrk(ratKey, dhOut3);
    ratKey = r.newRoot;
    final chnKsx = r.newChain;

    final keyVal = await computeMasterVerificationKey(
      staticDhSecret: dhOut1,
      ourStaticPubBytes: ourStaticPub.bytes,
      theirStaticPubBytes: theirStaticPublic.bytes,
    );

    return DoubleRatchetSession(
      ratKey: ratKey,
      dhsSeed: List<int>.from(dhsData.bytes),
      dhrKeyBytes: List<int>.from(theirEphemeralPublic.bytes),
      chnKsx: chnKsx,
      chnKrx: chnKrx,
      keyVal: keyVal,
      peerStaticEd: peerStaticEdB64,
    );
  }

  /// Initiator completing handshake after receiving RESP.
  Future<DoubleRatchetSession> completeHandshake({
    required DoubleRatchetSession pendingSession,
    required SimplePublicKey theirEphemeralPublic,
    required String peerStaticEdB64,
  }) async {
    if (pendingSession.dhsSeed == null) {
      throw StateError('No DH private key in pending session');
    }
    if (NiosE2ee.isSupported) {
      final raw = NiosE2ee.drCompleteHandshake(
        pendingSessionJson: jsonEncode(await pendingSession.toJson()),
        theirEphemeralPublic: theirEphemeralPublic.bytes,
        peerStaticEdB64: peerStaticEdB64,
      );
      return DoubleRatchetSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    }
    final dhs = await _restoreDhs(pendingSession.dhsSeed!);
    final dhOut = await _x25519.sharedSecretKey(
      keyPair: dhs,
      remotePublicKey: theirEphemeralPublic,
    );
    var ratKey = dhOut;
    final r = await kdfrk(ratKey, dhOut);
    ratKey = r.newRoot;
    final chnKsx = r.newChain;

    return DoubleRatchetSession(
      ratKey: ratKey,
      dhsSeed: pendingSession.dhsSeed,
      dhrKeyBytes: List<int>.from(theirEphemeralPublic.bytes),
      chnKsx: chnKsx,
      chnKrx: pendingSession.chnKrx,
      keyVal: pendingSession.keyVal,
      peerStaticEd: peerStaticEdB64,
    );
  }

  /// Generate 12 colored visual words for E2EE v1 safety verification.
  Future<List<({String word, String color})>> getVisualWords(
    SecretKey keyVal,
  ) async {
    if (NiosE2ee.isSupported) {
      final words = NiosE2ee.drVisualWords(await keyVal.extractBytes());
      return words
          .map((w) => (word: w.word, color: w.color))
          .toList(growable: false);
    }
    final sha256 = Sha256();
    final hash = await sha256.hash(await keyVal.extractBytes());
    final hashBytes = hash.bytes;

    const words = [
      'acid', 'apex', 'aqua', 'atom', 'band', 'bark', 'beta', 'bolt',
      'born', 'calm', 'clay', 'coal', 'core', 'cube', 'dark', 'dawn',
      'dusk', 'echo', 'edge', 'envy', 'epic', 'fade', 'film', 'flow',
      'flux', 'glow', 'gold', 'grid', 'hawk', 'haze', 'hint', 'icon',
      'iron', 'jade', 'jolt', 'keen', 'kept', 'lava', 'leaf', 'lime',
      'lion', 'maze', 'mist', 'moon', 'neon', 'node', 'nova', 'opal',
      'open', 'path', 'pave', 'peak', 'rift', 'rust', 'sand', 'silk',
      'star', 'tide', 'toad', 'volt', 'wave', 'wolf', 'zeno', 'zinc',
    ];

    const colors = [
      'red', 'green', 'yellow', 'blue', 'purple', 'cyan', 'orange', 'teal',
    ];

    final result = <({String word, String color})>[];
    for (var i = 0; i < 12; i++) {
      final wordIdx = hashBytes[i * 2] & 0x3F;
      final colorIdx = hashBytes[i * 2 + 1] & 0x07;
      result.add((word: words[wordIdx], color: colors[colorIdx]));
    }
    return result;
  }

  Future<List<int>> hashKeyValBytes(SecretKey keyVal) async {
    final sha256 = Sha256();
    final hash = await sha256.hash(await keyVal.extractBytes());
    return hash.bytes;
  }
}
