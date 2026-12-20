import 'dart:async';

import 'package:nios_sdk/link.dart';

import 'transport.dart';

/// Selected route for a Direct Bridge transfer.
///
/// Per `audit_05.md`, route selection happens once at transfer start with NO
/// mid-stream QUIC handover in v1.
enum DirectBridgeRoute { lan, direct, relayFallback }

/// Outcome of the one-shot Direct Bridge route selection cascade.
final class DirectBridgeRouteDecision {
  final DirectBridgeRoute route;
  final String fallbackReason;
  final Duration elapsed;

  const DirectBridgeRouteDecision({
    required this.route,
    required this.fallbackReason,
    required this.elapsed,
  });
}

/// Thin Direct Bridge adapter over [IrohLinkTransport] implementing the
/// one-shot route cascade (`LAN 800 ms -> Direct 2 500 ms -> Relay fallback`)
/// and 16 KiB-aligned chunk resume tracking.
final class DirectBridgeTransport {
  static const Duration defaultLanTimeout = Duration(milliseconds: 800);
  static const Duration defaultDirectTimeout = Duration(milliseconds: 2500);
  static const int chunkGroupBytes = 16 * 1024;

  final IrohLinkTransport? irohTransport;
  final Duration lanTimeout;
  final Duration directTimeout;

  DirectBridgeTransport({
    this.irohTransport,
    this.lanTimeout = defaultLanTimeout,
    this.directTimeout = defaultDirectTimeout,
  });

  /// Selects a transfer route once at transfer start without mid-stream handover.
  Future<DirectBridgeRouteDecision> selectRoute({
    required bool nearbyWifiGranted,
    required bool peerOnline,
    Future<bool> Function()? probeLan,
    Future<bool> Function()? probeDirect,
  }) async {
    final watch = Stopwatch()..start();
    if (!peerOnline) {
      return DirectBridgeRouteDecision(
        route: DirectBridgeRoute.relayFallback,
        fallbackReason: 'peer_offline',
        elapsed: watch.elapsed,
      );
    }

    var lanReason = 'ap_isolation';
    if (!nearbyWifiGranted) {
      lanReason = 'lan_permission_denied';
    } else if (probeLan != null) {
      try {
        final ok = await probeLan().timeout(lanTimeout);
        if (ok) {
          return DirectBridgeRouteDecision(
            route: DirectBridgeRoute.lan,
            fallbackReason: 'none',
            elapsed: watch.elapsed,
          );
        }
      } on TimeoutException {
        lanReason = 'lan_timeout';
      } catch (_) {
        lanReason = 'ap_isolation';
      }
    }

    if (probeDirect != null) {
      try {
        final ok = await probeDirect().timeout(directTimeout);
        if (ok) {
          return DirectBridgeRouteDecision(
            route: DirectBridgeRoute.direct,
            fallbackReason: lanReason,
            elapsed: watch.elapsed,
          );
        }
      } on TimeoutException {
        return DirectBridgeRouteDecision(
          route: DirectBridgeRoute.relayFallback,
          fallbackReason: 'direct_timeout',
          elapsed: watch.elapsed,
        );
      } catch (_) {
        return DirectBridgeRouteDecision(
          route: DirectBridgeRoute.relayFallback,
          fallbackReason: 'firewall_blocked',
          elapsed: watch.elapsed,
        );
      }
    }

    return DirectBridgeRouteDecision(
      route: DirectBridgeRoute.relayFallback,
      fallbackReason: lanReason,
      elapsed: watch.elapsed,
    );
  }

  /// Rounds down a received byte count to the nearest 16 KiB resume boundary.
  static int alignResumeOffset(int receivedBytes) {
    if (receivedBytes <= 0) return 0;
    return (receivedBytes ~/ chunkGroupBytes) * chunkGroupBytes;
  }

  /// Delivers an encrypted envelope via the pinned [irohTransport] when present.
  Future<TransportReceipt> deliverEnvelope(EncryptedEnvelope envelope) {
    final transport = irohTransport;
    if (transport == null) {
      throw const LinkTransportException('direct_unavailable');
    }
    return transport.deliver(envelope);
  }

  Future<void> close() async {
    await irohTransport?.close();
  }
}
