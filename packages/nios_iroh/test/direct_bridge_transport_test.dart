import 'package:nios_iroh/nios_iroh.dart';
import 'package:test/test.dart';

void main() {
  group('DirectBridgeTransport', () {
    test('selects LAN when probe succeeds within timeout', () async {
      final bridge = DirectBridgeTransport();
      final decision = await bridge.selectRoute(
        nearbyWifiGranted: true,
        peerOnline: true,
        probeLan: () async => true,
        probeDirect: () async => true,
      );
      expect(decision.route, DirectBridgeRoute.lan);
      expect(decision.fallbackReason, 'none');
    });

    test('falls back from LAN permission denial to Direct', () async {
      final bridge = DirectBridgeTransport();
      final decision = await bridge.selectRoute(
        nearbyWifiGranted: false,
        peerOnline: true,
        probeLan: () async => true,
        probeDirect: () async => true,
      );
      expect(decision.route, DirectBridgeRoute.direct);
      expect(decision.fallbackReason, 'lan_permission_denied');
    });

    test('falls back to relay on timeout or offline peer', () async {
      final bridge = DirectBridgeTransport(
        lanTimeout: const Duration(milliseconds: 50),
        directTimeout: const Duration(milliseconds: 50),
      );
      final offline = await bridge.selectRoute(
        nearbyWifiGranted: true,
        peerOnline: false,
      );
      expect(offline.route, DirectBridgeRoute.relayFallback);
      expect(offline.fallbackReason, 'peer_offline');

      final timedOut = await bridge.selectRoute(
        nearbyWifiGranted: true,
        peerOnline: true,
        probeLan: () async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return true;
        },
        probeDirect: () async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return true;
        },
      );
      expect(timedOut.route, DirectBridgeRoute.relayFallback);
      expect(timedOut.fallbackReason, 'direct_timeout');
    });

    test('aligns resume offset to 16 KiB boundary', () {
      expect(DirectBridgeTransport.alignResumeOffset(0), 0);
      expect(DirectBridgeTransport.alignResumeOffset(16383), 0);
      expect(DirectBridgeTransport.alignResumeOffset(16384), 16384);
      expect(DirectBridgeTransport.alignResumeOffset(35000), 32768);
    });
  });
}
