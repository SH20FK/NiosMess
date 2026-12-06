import 'dart:async';
import 'dart:typed_data';

import 'nios_core.dart';
import 'rust/api/net.dart' as rust_net;

typedef NiosNetErrorCode = rust_net.ApiNetErrorCode;
typedef NiosWsEventKind = rust_net.ApiWsEventKind;

class NiosNetException implements Exception {
  final NiosNetErrorCode code;
  final int statusCode;
  final String message;
  final String? payloadJson;

  const NiosNetException({
    required this.code,
    required this.statusCode,
    required this.message,
    this.payloadJson,
  });

  factory NiosNetException._fromApi(rust_net.ApiNetError err) =>
      NiosNetException(
        code: err.code,
        statusCode: err.statusCode,
        message: err.message,
        payloadJson: err.payloadJson,
      );

  @override
  String toString() =>
      'NiosNetException($code, status=$statusCode): $message';
}

T _wrapSync<T>(T Function() fn) {
  try {
    return fn();
  } on rust_net.ApiNetError catch (e) {
    throw NiosNetException._fromApi(e);
  }
}

Future<T> _wrapAsync<T>(Future<T> Function() fn) async {
  try {
    return await fn();
  } on rust_net.ApiNetError catch (e) {
    throw NiosNetException._fromApi(e);
  }
}

class NiosWsClientConfig {
  final String baseUrl;
  final Duration connectTimeout;
  final Duration handshakeTimeout;
  final Duration heartbeatInterval;
  final Duration heartbeatTimeout;
  final Duration probeTimeout;
  final String clientHelloJson;

  const NiosWsClientConfig({
    required this.baseUrl,
    this.connectTimeout = const Duration(seconds: 10),
    this.handshakeTimeout = const Duration(seconds: 10),
    this.heartbeatInterval = const Duration(seconds: 25),
    this.heartbeatTimeout = const Duration(seconds: 60),
    this.probeTimeout = const Duration(seconds: 8),
    required this.clientHelloJson,
  });

  rust_net.ApiWsClientConfig _toApi() => rust_net.ApiWsClientConfig(
        baseUrl: baseUrl,
        connectTimeoutMs: connectTimeout.inMilliseconds.clamp(1, 0x7fffffff),
        handshakeTimeoutMs:
            handshakeTimeout.inMilliseconds.clamp(1, 0x7fffffff),
        heartbeatIntervalMs:
            heartbeatInterval.inMilliseconds.clamp(1, 0x7fffffff),
        heartbeatTimeoutMs:
            heartbeatTimeout.inMilliseconds.clamp(1, 0x7fffffff),
        probeTimeoutMs: probeTimeout.inMilliseconds.clamp(1, 0x7fffffff),
        clientHelloJson: clientHelloJson,
      );
}

class NiosWsEvent {
  final NiosWsEventKind kind;
  final String? action;
  final String? payloadJson;
  final String? sentToken;
  final String? error;

  const NiosWsEvent({
    required this.kind,
    this.action,
    this.payloadJson,
    this.sentToken,
    this.error,
  });

  factory NiosWsEvent._fromApi(rust_net.ApiWsEvent ev) => NiosWsEvent(
        kind: ev.kind,
        action: ev.action,
        payloadJson: ev.payloadJson,
        sentToken: ev.sentToken,
        error: ev.error,
      );
}

class NiosHttpMediaOutcome {
  final int statusCode;
  final Uint8List? bytes;

  const NiosHttpMediaOutcome({
    required this.statusCode,
    this.bytes,
  });
}

class NiosWsClientHandle {
  final BigInt clientId;
  bool _closed = false;

  NiosWsClientHandle._(this.clientId);

  bool get isClosed => _closed;

  bool get isConnected =>
      !_closed && rust_net.netWsIsConnected(clientId: clientId);

  bool get isBackgroundPaused =>
      !_closed && rust_net.netWsIsBackgroundPaused(clientId: clientId);

  Stream<NiosWsEvent> attachEventStream() {
    if (_closed) {
      return const Stream<NiosWsEvent>.empty();
    }
    return rust_net
        .netWsAttachEventStream(clientId: clientId)
        .map(NiosWsEvent._fromApi);
  }

  Future<void> connect() {
    if (_closed) {
      return Future<void>.error(
        const NiosNetException(
          code: NiosNetErrorCode.closed,
          statusCode: 0,
          message: 'WebSocket client closed',
        ),
      );
    }
    return _wrapAsync(() => rust_net.netWsConnect(clientId: clientId));
  }

  Future<String> sendRequest({
    required String action,
    required String payloadJson,
    String? token,
    required Duration timeout,
  }) async {
    if (_closed) {
      throw const NiosNetException(
        code: NiosNetErrorCode.closed,
        statusCode: 0,
        message: 'WebSocket client closed',
      );
    }
    final reply = await _wrapAsync(
      () => rust_net.netWsSendRequest(
        clientId: clientId,
        action: action,
        payloadJson: payloadJson,
        token: token,
        timeoutMs: timeout.inMilliseconds.clamp(1, 0x7fffffff),
      ),
    );
    return reply.payloadJson;
  }

  void sendRaw(String data) {
    if (_closed) return;
    _wrapSync(
      () => rust_net.netWsSendRaw(clientId: clientId, data: data),
    );
  }

  void reconnectNow() {
    if (_closed) return;
    rust_net.netWsReconnectNow(clientId: clientId);
  }

  void pauseForBackground() {
    if (_closed) return;
    rust_net.netWsPauseForBackground(clientId: clientId);
  }

  void resumeFromBackground() {
    if (_closed) return;
    rust_net.netWsResumeFromBackground(clientId: clientId);
  }

  void disconnect() {
    if (_closed) return;
    rust_net.netWsDisconnect(clientId: clientId);
  }

  void close() {
    if (_closed) return;
    _closed = true;
    rust_net.netWsCloseClient(clientId: clientId);
  }
}

/// Facade over the `nios_core` Rust network actor and authenticated media downloader.
abstract final class NiosNet {
  static bool get isSupported => NiosCore.isInitialized;

  static NiosWsClientHandle createWsClient(NiosWsClientConfig config) {
    final id = _wrapSync(
      () => rust_net.netWsCreateClient(config: config._toApi()),
    );
    return NiosWsClientHandle._(id);
  }

  static bool isSafeToRetry(String action) =>
      rust_net.netWsIsSafeToRetry(action: action);

  static String sealEnvelope(List<int> key, String plainJson) => _wrapSync(
        () => rust_net.netWsSealEnvelope(key: key, plainJson: plainJson),
      );

  static String openEnvelope(List<int> key, String envelopeJson) => _wrapSync(
        () => rust_net.netWsOpenEnvelope(
          key: key,
          envelopeJson: envelopeJson,
        ),
      );

  static Future<NiosHttpMediaOutcome> downloadMedia({
    required String origin,
    required String token,
    required String filePath,
    String? destPartialPath,
  }) async {
    final out = await _wrapAsync(
      () => rust_net.netHttpDownloadMedia(
        origin: origin,
        token: token,
        filePath: filePath,
        destPartialPath: destPartialPath,
      ),
    );
    return NiosHttpMediaOutcome(
      statusCode: out.statusCode,
      bytes: out.bytes,
    );
  }
}
