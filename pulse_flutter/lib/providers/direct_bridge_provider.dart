import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pulse_flutter/core/services/direct_bridge_platform.dart';

enum BridgeRouteKind { lan, direct, relayFallback }

enum BridgeTransferStatus { active, completed, cancelled, failed }

@immutable
class BridgeTransferState {
  const BridgeTransferState({
    required this.transferId,
    required this.fileName,
    required this.route,
    required this.bytesDone,
    required this.bytesTotal,
    this.speedBps = 0,
    this.status = BridgeTransferStatus.active,
    this.fallbackReason = 'none',
  });

  final String transferId;
  final String fileName;
  final BridgeRouteKind route;
  final int bytesDone;
  final int bytesTotal;
  final int speedBps;
  final BridgeTransferStatus status;
  final String fallbackReason;

  double get progress =>
      bytesTotal <= 0 ? 0.0 : (bytesDone / bytesTotal).clamp(0.0, 1.0);

  bool get isActive => status == BridgeTransferStatus.active;

  BridgeTransferState copyWith({
    BridgeRouteKind? route,
    int? bytesDone,
    int? bytesTotal,
    int? speedBps,
    BridgeTransferStatus? status,
    String? fallbackReason,
  }) {
    return BridgeTransferState(
      transferId: transferId,
      fileName: fileName,
      route: route ?? this.route,
      bytesDone: bytesDone ?? this.bytesDone,
      bytesTotal: bytesTotal ?? this.bytesTotal,
      speedBps: speedBps ?? this.speedBps,
      status: status ?? this.status,
      fallbackReason: fallbackReason ?? this.fallbackReason,
    );
  }
}

@immutable
class DirectBridgeState {
  const DirectBridgeState({
    this.transfersById = const <String, BridgeTransferState>{},
    this.activeRoute = BridgeRouteKind.relayFallback,
    this.nearbyWifiPermissionDenied = false,
  });

  /// O(1) lookup by `transferId` so chat lists never scan with `indexWhere`.
  final Map<String, BridgeTransferState> transfersById;
  final BridgeRouteKind activeRoute;
  final bool nearbyWifiPermissionDenied;

  BridgeTransferState? get latestActive {
    for (final BridgeTransferState t in transfersById.values) {
      if (t.isActive) return t;
    }
    return null;
  }

  DirectBridgeState copyWith({
    Map<String, BridgeTransferState>? transfersById,
    BridgeRouteKind? activeRoute,
    bool? nearbyWifiPermissionDenied,
  }) {
    return DirectBridgeState(
      transfersById: transfersById ?? this.transfersById,
      activeRoute: activeRoute ?? this.activeRoute,
      nearbyWifiPermissionDenied:
          nearbyWifiPermissionDenied ?? this.nearbyWifiPermissionDenied,
    );
  }
}

class DirectBridgeNotifier extends Notifier<DirectBridgeState> {
  static const int _throttleMs = 100;
  final Map<String, DateTime> _lastEmitById = <String, DateTime>{};
  final Map<String, int> _lastPctById = <String, int>{};

  @override
  DirectBridgeState build() {
    ref.onDispose(() {
      _lastEmitById.clear();
      _lastPctById.clear();
    });
    return DirectBridgeState(
      activeRoute: DirectBridgePlatform.isP2pSupported
          ? BridgeRouteKind.lan
          : BridgeRouteKind.relayFallback,
    );
  }

  /// Registers a transfer; on Web forces [BridgeRouteKind.relayFallback].
  void startTransfer({
    required String transferId,
    required String fileName,
    required int bytesTotal,
    BridgeRouteKind preferredRoute = BridgeRouteKind.lan,
    String fallbackReason = 'none',
  }) {
    final BridgeRouteKind resolvedRoute = DirectBridgePlatform.isP2pSupported
        ? (state.nearbyWifiPermissionDenied &&
                preferredRoute == BridgeRouteKind.lan
            ? BridgeRouteKind.direct
            : preferredRoute)
        : BridgeRouteKind.relayFallback;

    final String resolvedReason = !DirectBridgePlatform.isP2pSupported
        ? 'web_platform'
        : (state.nearbyWifiPermissionDenied &&
                preferredRoute == BridgeRouteKind.lan
            ? 'lan_permission_denied'
            : fallbackReason);

    final Map<String, BridgeTransferState> next =
        Map<String, BridgeTransferState>.of(state.transfersById);
    next[transferId] = BridgeTransferState(
      transferId: transferId,
      fileName: fileName,
      route: resolvedRoute,
      bytesDone: 0,
      bytesTotal: bytesTotal,
      fallbackReason: resolvedReason,
    );
    _lastEmitById[transferId] = DateTime.now();
    _lastPctById[transferId] = 0;
    state = state.copyWith(transfersById: next, activeRoute: resolvedRoute);
  }

  /// Throttled progress update: at most once per 100 ms or >= 1% delta.
  void updateProgress({
    required String transferId,
    required int bytesDone,
    required int speedBps,
    bool force = false,
  }) {
    final BridgeTransferState? current = state.transfersById[transferId];
    if (current == null || !current.isActive) return;

    final DateTime now = DateTime.now();
    final DateTime? last = _lastEmitById[transferId];
    final int nextPct = current.bytesTotal <= 0
        ? 0
        : ((bytesDone / current.bytesTotal) * 100).floor().clamp(0, 100);
    final int prevPct = _lastPctById[transferId] ?? 0;

    final bool elapsedEnough =
        last == null || now.difference(last).inMilliseconds >= _throttleMs;
    final bool deltaEnough = (nextPct - prevPct).abs() >= 1;
    if (!force && !elapsedEnough && !deltaEnough) return;

    _lastEmitById[transferId] = now;
    _lastPctById[transferId] = nextPct;

    final Map<String, BridgeTransferState> next =
        Map<String, BridgeTransferState>.of(state.transfersById);
    next[transferId] = current.copyWith(
      bytesDone: bytesDone.clamp(0, current.bytesTotal),
      speedBps: speedBps,
    );
    state = state.copyWith(transfersById: next);
  }

  void completeTransfer(String transferId) {
    final BridgeTransferState? current = state.transfersById[transferId];
    if (current == null) return;
    final Map<String, BridgeTransferState> next =
        Map<String, BridgeTransferState>.of(state.transfersById);
    next[transferId] = current.copyWith(
      bytesDone: current.bytesTotal,
      status: BridgeTransferStatus.completed,
    );
    _lastEmitById.remove(transferId);
    _lastPctById.remove(transferId);
    state = state.copyWith(transfersById: next);
  }

  void cancel(String transferId) {
    final BridgeTransferState? current = state.transfersById[transferId];
    if (current == null || !current.isActive) return;
    final Map<String, BridgeTransferState> next =
        Map<String, BridgeTransferState>.of(state.transfersById);
    next[transferId] = current.copyWith(
      speedBps: 0,
      status: BridgeTransferStatus.cancelled,
    );
    _lastEmitById.remove(transferId);
    _lastPctById.remove(transferId);
    state = state.copyWith(transfersById: next);
  }

  void setNearbyWifiPermissionDenied(bool denied) {
    state = state.copyWith(
      nearbyWifiPermissionDenied: denied,
      activeRoute: denied && state.activeRoute == BridgeRouteKind.lan
          ? BridgeRouteKind.direct
          : state.activeRoute,
    );
  }
}

final NotifierProvider<DirectBridgeNotifier, DirectBridgeState>
    directBridgeProvider =
    NotifierProvider<DirectBridgeNotifier, DirectBridgeState>(
  DirectBridgeNotifier.new,
);
