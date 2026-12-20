@TestOn('vm')
library;

import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() async {
    await NiosCore.init();
  });

  group('NiosDirectBridge (#05)', () {
    test('ticket binary encode/decode roundtrip', () {
      final ticket = NiosBridgeTicket(
        version: 1,
        kind: 0,
        blake3Hash: Uint8List.fromList(List<int>.filled(32, 0xAB)),
        sizeBytes: 500 * 1024 * 1024,
        senderEndpointId: Uint8List.fromList(List<int>.filled(32, 0xCD)),
        relayUrl: 'https://relay.ni-os.ru',
        fileName: 'video_4k.mp4',
        mimeType: 'video/mp4',
        expiresAtMs: 1800000000000,
      );
      final encoded = NiosDirectBridge.encodeTicket(ticket);
      expect(encoded.length, inInclusiveRange(110, 180));
      final decoded = NiosDirectBridge.decodeTicket(encoded);
      expect(decoded.version, ticket.version);
      expect(decoded.kind, ticket.kind);
      expect(decoded.sizeBytes, ticket.sizeBytes);
      expect(decoded.fileName, ticket.fileName);
      expect(decoded.relayUrl, ticket.relayUrl);
      expect(decoded.blake3Hash, equals(ticket.blake3Hash));
    });

    test('selectRoute falls back when offline or permission denied', () async {
      final offline = await NiosDirectBridge.selectRoute(
        nearbyWifiGranted: true,
        peerOnline: false,
      );
      expect(offline.route, 'relay_fallback');
      expect(offline.fallbackReason, 'peer_offline');

      final denied = await NiosDirectBridge.selectRoute(
        nearbyWifiGranted: false,
        peerOnline: true,
      );
      expect(denied.route, 'relay_fallback');
      expect(denied.fallbackReason, 'lan_permission_denied');
    });

    test('validateClipboard rejects payload > 256 KiB', () {
      expect(NiosDirectBridge.validateClipboard('hello'), hasLength(32));
      expect(
        () => NiosDirectBridge.validateClipboard('a' * (256 * 1024 + 1)),
        throwsA(isA<NiosCoreError>()),
      );
    });
  });
}
