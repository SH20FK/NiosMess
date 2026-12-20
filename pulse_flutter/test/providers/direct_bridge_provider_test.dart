import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/providers/direct_bridge_provider.dart';

void main() {
  group('DirectBridgeNotifier (#05)', () {
    test('tracks LAN -> progress -> done and cancel transitions', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(directBridgeProvider.notifier);
      notifier.startTransfer(
        transferId: 'tx-1',
        fileName: 'clip.mp4',
        bytesTotal: 1000,
        preferredRoute: BridgeRouteKind.lan,
      );
      notifier.updateProgress(
        transferId: 'tx-1',
        bytesDone: 500,
        speedBps: 42 * 1024 * 1024,
        force: true,
      );
      expect(container.read(directBridgeProvider).transfersById['tx-1']?.progress, 0.5);

      notifier.completeTransfer('tx-1');
      final done = container.read(directBridgeProvider).transfersById['tx-1']!;
      expect(done.status, BridgeTransferStatus.completed);
      expect(done.bytesDone, 1000);

      notifier.startTransfer(
        transferId: 'tx-2',
        fileName: 'archive.zip',
        bytesTotal: 2000,
        preferredRoute: BridgeRouteKind.direct,
      );
      notifier.cancel('tx-2');
      expect(
        container.read(directBridgeProvider).transfersById['tx-2']?.status,
        BridgeTransferStatus.cancelled,
      );
    });

    test('permission denial falls back from LAN to Direct', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(directBridgeProvider.notifier);
      notifier.setNearbyWifiPermissionDenied(true);
      notifier.startTransfer(
        transferId: 'tx-perm',
        fileName: 'photo.jpg',
        bytesTotal: 500,
        preferredRoute: BridgeRouteKind.lan,
      );
      final t = container.read(directBridgeProvider).transfersById['tx-perm']!;
      expect(t.route, isNot(BridgeRouteKind.lan));
    });
  });
}
