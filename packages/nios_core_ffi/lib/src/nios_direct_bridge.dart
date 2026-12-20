import 'dart:typed_data';

import 'rust/api/direct_bridge.dart' as rust_bridge;

final class NiosBridgeTicket {
  const NiosBridgeTicket({
    required this.version,
    required this.kind,
    required this.blake3Hash,
    required this.sizeBytes,
    required this.senderEndpointId,
    this.relayUrl,
    this.fileName,
    this.mimeType,
    required this.expiresAtMs,
  });

  factory NiosBridgeTicket._fromApi(rust_bridge.ApiBridgeTicket api) {
    return NiosBridgeTicket(
      version: api.version,
      kind: api.kind,
      blake3Hash: api.blake3Hash,
      sizeBytes: api.sizeBytes.toInt(),
      senderEndpointId: api.senderEndpointId,
      relayUrl: api.relayUrl,
      fileName: api.fileName,
      mimeType: api.mimeType,
      expiresAtMs: api.expiresAtMs.toInt(),
    );
  }

  rust_bridge.ApiBridgeTicket _toApi() => rust_bridge.ApiBridgeTicket(
    version: version,
    kind: kind,
    blake3Hash: blake3Hash,
    sizeBytes: BigInt.from(sizeBytes),
    senderEndpointId: senderEndpointId,
    relayUrl: relayUrl,
    fileName: fileName,
    mimeType: mimeType,
    expiresAtMs: BigInt.from(expiresAtMs),
  );

  final int version;
  final int kind;
  final Uint8List blake3Hash;
  final int sizeBytes;
  final Uint8List senderEndpointId;
  final String? relayUrl;
  final String? fileName;
  final String? mimeType;
  final int expiresAtMs;
}

final class NiosBridgeRouteDecision {
  const NiosBridgeRouteDecision({
    required this.route,
    required this.fallbackReason,
    required this.elapsedMs,
  });

  final String route;
  final String fallbackReason;
  final int elapsedMs;
}

final class NiosBridgeProgressEvent {
  const NiosBridgeProgressEvent({
    required this.transferId,
    required this.route,
    required this.bytesDone,
    required this.bytesTotal,
    required this.speedBps,
    required this.completed,
    required this.cancelled,
    required this.fallbackReason,
    this.ticketBytes,
  });

  factory NiosBridgeProgressEvent._fromApi(
    rust_bridge.ApiBridgeProgressEvent api,
  ) {
    return NiosBridgeProgressEvent(
      transferId: api.transferId,
      route: api.route,
      bytesDone: api.bytesDone.toInt(),
      bytesTotal: api.bytesTotal.toInt(),
      speedBps: api.speedBps.toInt(),
      completed: api.completed,
      cancelled: api.cancelled,
      fallbackReason: api.fallbackReason,
      ticketBytes: api.ticketBytes,
    );
  }

  final String transferId;
  final String route;
  final int bytesDone;
  final int bytesTotal;
  final int speedBps;
  final bool completed;
  final bool cancelled;
  final String fallbackReason;
  final Uint8List? ticketBytes;
}

/// Unified Direct Bridge facade (#05) backed by `crates/nios_core`.
abstract final class NiosDirectBridge {
  static Uint8List encodeTicket(NiosBridgeTicket ticket) =>
      rust_bridge.bridgeEncodeTicket(input: ticket._toApi());

  static NiosBridgeTicket decodeTicket(Uint8List bytes) =>
      NiosBridgeTicket._fromApi(rust_bridge.bridgeDecodeTicket(bytes: bytes));

  static Future<NiosBridgeRouteDecision> selectRoute({
    String? lanProbeAddr,
    String? directProbeAddr,
    required bool nearbyWifiGranted,
    required bool peerOnline,
  }) async {
    final api = await rust_bridge.bridgeSelectRoute(
      lanProbeAddr: lanProbeAddr,
      directProbeAddr: directProbeAddr,
      nearbyWifiGranted: nearbyWifiGranted,
      peerOnline: peerOnline,
    );
    return NiosBridgeRouteDecision(
      route: api.route,
      fallbackReason: api.fallbackReason,
      elapsedMs: api.elapsedMs.toInt(),
    );
  }

  static Stream<NiosBridgeProgressEvent> sendFile({
    required String transferId,
    required String path,
    required Uint8List senderEndpointId,
    String? relayUrl,
    String? mimeType,
    required int expiresAtMs,
    String? lanProbeAddr,
    String? directProbeAddr,
    required bool nearbyWifiGranted,
    required bool peerOnline,
  }) => rust_bridge
      .bridgeSendFile(
        transferId: transferId,
        path: path,
        senderEndpointId: senderEndpointId,
        relayUrl: relayUrl,
        mimeType: mimeType,
        expiresAtMs: BigInt.from(expiresAtMs),
        lanProbeAddr: lanProbeAddr,
        directProbeAddr: directProbeAddr,
        nearbyWifiGranted: nearbyWifiGranted,
        peerOnline: peerOnline,
      )
      .map(NiosBridgeProgressEvent._fromApi);

  static bool cancel(String transferId) =>
      rust_bridge.bridgeCancel(transferId: transferId);

  static Uint8List validateClipboard(String text) =>
      rust_bridge.bridgeValidateClipboard(text: text);

  static int verifyChunkResume({
    required Uint8List partialBytes,
    required Uint8List expectedHashesConcat,
  }) => rust_bridge
      .bridgeVerifyChunkResume(
        partialBytes: partialBytes,
        expectedHashesConcat: expectedHashesConcat,
      )
      .toInt();
}
