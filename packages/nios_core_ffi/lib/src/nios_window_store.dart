import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'nios_ui_vm.dart' show NiosUiMessagePacket, kMflagIsRead;
import 'rust/api/ui_vm_api.dart' as frb;

enum NiosWindowDirection { older, newer }

enum NiosUiWindowDeltaKind {
  resetWindow,
  shiftSlice,
  insertBatch,
  replaceId,
  patchOne,
  removeIds,
  readWatermark,
  invalidated,
}

class NiosUiWindowDelta {
  const NiosUiWindowDelta({
    required this.kind,
    required this.seq,
    this.items = const <NiosUiMessagePacket>[],
    this.msgIds = const <int>[],
    this.anchorId = 0,
    this.oldId = 0,
    this.readerId = 0,
    this.upToMsgId = 0,
    this.atStart = false,
    this.hasBefore = false,
    this.hasAfter = false,
    this.followingLatest = false,
    this.reason = 0,
  });

  final NiosUiWindowDeltaKind kind;
  final int seq;
  final List<NiosUiMessagePacket> items;
  final List<int> msgIds;
  final int anchorId;
  final int oldId;
  final int readerId;
  final int upToMsgId;
  final bool atStart;
  final bool hasBefore;
  final bool hasAfter;
  final bool followingLatest;
  final int reason;

  factory NiosUiWindowDelta.fromFrb(frb.ApiUiWindowDelta raw) =>
      NiosUiWindowDelta(
        kind: switch (raw.kind) {
          frb.ApiUiWindowDeltaKind.resetWindow =>
            NiosUiWindowDeltaKind.resetWindow,
          frb.ApiUiWindowDeltaKind.shiftSlice =>
            NiosUiWindowDeltaKind.shiftSlice,
          frb.ApiUiWindowDeltaKind.insertBatch =>
            NiosUiWindowDeltaKind.insertBatch,
          frb.ApiUiWindowDeltaKind.replaceId => NiosUiWindowDeltaKind.replaceId,
          frb.ApiUiWindowDeltaKind.patchOne => NiosUiWindowDeltaKind.patchOne,
          frb.ApiUiWindowDeltaKind.removeIds => NiosUiWindowDeltaKind.removeIds,
          frb.ApiUiWindowDeltaKind.readWatermark =>
            NiosUiWindowDeltaKind.readWatermark,
          frb.ApiUiWindowDeltaKind.invalidated =>
            NiosUiWindowDeltaKind.invalidated,
        },
        seq: raw.seq.toInt(),
        items: raw.items
            .map(NiosUiMessagePacket.fromFrb)
            .toList(growable: false),
        msgIds: raw.msgIds.map((id) => id.toInt()).toList(growable: false),
        anchorId: raw.anchorId.toInt(),
        oldId: raw.oldId.toInt(),
        readerId: raw.readerId.toInt(),
        upToMsgId: raw.upToMsgId.toInt(),
        atStart: raw.atStart,
        hasBefore: raw.hasBefore,
        hasAfter: raw.hasAfter,
        followingLatest: raw.followingLatest,
        reason: raw.reason,
      );
}

enum NiosWindowJumpKind { inWindow, reset, needRemoteFetch }

class NiosWindowJumpResult {
  const NiosWindowJumpResult({
    required this.kind,
    required this.anchorId,
    this.delta,
    this.beforeId = 0,
    this.pageSize = 0,
  });

  final NiosWindowJumpKind kind;
  final int anchorId;
  final NiosUiWindowDelta? delta;
  final int beforeId;
  final int pageSize;

  factory NiosWindowJumpResult.fromFrb(frb.ApiWindowJumpResult raw) =>
      NiosWindowJumpResult(
        kind: switch (raw.kind) {
          frb.ApiWindowJumpKind.inWindow => NiosWindowJumpKind.inWindow,
          frb.ApiWindowJumpKind.reset => NiosWindowJumpKind.reset,
          frb.ApiWindowJumpKind.needRemoteFetch =>
            NiosWindowJumpKind.needRemoteFetch,
        },
        anchorId: raw.anchorId.toInt(),
        delta: raw.delta == null
            ? null
            : NiosUiWindowDelta.fromFrb(raw.delta!),
        beforeId: raw.beforeId.toInt(),
        pageSize: raw.pageSize,
      );
}

/// Thin async wrapper around Rust-owned `StoreWindow` FFI APIs.
class NiosWindowStore {
  const NiosWindowStore._();

  static Future<NiosUiWindowDelta> open({
    required int accountId,
    required int chatId,
    int? anchorId,
    int? nowMs,
    int tzOffsetMinutes = 0,
    int? expectedAccountGen,
  }) async {
    final frb.ApiUiWindowDelta raw = await frb.windowOpen(
      accountId: PlatformInt64Util.from(accountId),
      chatId: PlatformInt64Util.from(chatId),
      anchorId: anchorId == null ? null : PlatformInt64Util.from(anchorId),
      nowMs: PlatformInt64Util.from(
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
      tzOffsetMinutes: tzOffsetMinutes,
      expectedAccountGen:
          expectedAccountGen == null ? null : BigInt.from(expectedAccountGen),
    );
    return NiosUiWindowDelta.fromFrb(raw);
  }

  static Future<NiosUiWindowDelta> shift({
    required int accountId,
    required int chatId,
    required NiosWindowDirection direction,
    int? nowMs,
    int? expectedAccountGen,
  }) async {
    final frb.ApiUiWindowDelta raw = await frb.windowShift(
      accountId: PlatformInt64Util.from(accountId),
      chatId: PlatformInt64Util.from(chatId),
      direction: direction == NiosWindowDirection.older
          ? frb.ApiWindowDirection.older
          : frb.ApiWindowDirection.newer,
      nowMs: PlatformInt64Util.from(
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
      expectedAccountGen:
          expectedAccountGen == null ? null : BigInt.from(expectedAccountGen),
    );
    return NiosUiWindowDelta.fromFrb(raw);
  }

  static Future<NiosWindowJumpResult> jump({
    required int accountId,
    required int chatId,
    required int targetMsgId,
    int? nowMs,
    int? expectedAccountGen,
  }) async {
    final frb.ApiWindowJumpResult raw = await frb.windowJump(
      accountId: PlatformInt64Util.from(accountId),
      chatId: PlatformInt64Util.from(chatId),
      targetMsgId: PlatformInt64Util.from(targetMsgId),
      nowMs: PlatformInt64Util.from(
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
      expectedAccountGen:
          expectedAccountGen == null ? null : BigInt.from(expectedAccountGen),
    );
    return NiosWindowJumpResult.fromFrb(raw);
  }

  static Future<NiosUiWindowDelta?> applyWatermark({
    required int accountId,
    required int chatId,
    required int readerId,
    required int upToMsgId,
  }) async {
    final frb.ApiUiWindowDelta? raw = await frb.windowApplyWatermark(
      accountId: PlatformInt64Util.from(accountId),
      chatId: PlatformInt64Util.from(chatId),
      readerId: PlatformInt64Util.from(readerId),
      upToMsgId: PlatformInt64Util.from(upToMsgId),
    );
    return raw == null ? null : NiosUiWindowDelta.fromFrb(raw);
  }

  static Future<void> close({required int accountId, required int chatId}) =>
      frb.windowClose(
        accountId: PlatformInt64Util.from(accountId),
        chatId: PlatformInt64Util.from(chatId),
      );
}

/// Pure-Dart reducer applying sequenced [NiosUiWindowDelta]s onto a virtual
/// message slice with automatic sequence-gap detection.
class NiosWindowReducer {
  final List<NiosUiMessagePacket> _items = <NiosUiMessagePacket>[];
  int _lastSeq = 0;
  bool _hasBefore = false;
  bool _hasAfter = false;
  bool _followingLatest = true;
  bool _invalidated = false;

  List<NiosUiMessagePacket> get items =>
      List<NiosUiMessagePacket>.unmodifiable(_items);
  int get lastSeq => _lastSeq;
  bool get hasBefore => _hasBefore;
  bool get hasAfter => _hasAfter;
  bool get followingLatest => _followingLatest;
  bool get invalidated => _invalidated;

  /// Applies [delta] and returns `true` when a sequence gap was detected and
  /// the caller should resync with [NiosWindowStore.open].
  bool apply(NiosUiWindowDelta delta) {
    if (delta.kind == NiosUiWindowDeltaKind.invalidated) {
      _items.clear();
      _lastSeq = delta.seq;
      _hasBefore = false;
      _hasAfter = false;
      _followingLatest = false;
      _invalidated = true;
      return false;
    }

    if (delta.kind != NiosUiWindowDeltaKind.resetWindow &&
        _lastSeq > 0 &&
        delta.seq != _lastSeq + 1) {
      return true;
    }

    _lastSeq = delta.seq;
    _invalidated = false;

    switch (delta.kind) {
      case NiosUiWindowDeltaKind.resetWindow:
        _items
          ..clear()
          ..addAll(delta.items);
        _hasBefore = delta.hasBefore;
        _hasAfter = delta.hasAfter;
        _followingLatest = delta.followingLatest;
      case NiosUiWindowDeltaKind.shiftSlice:
        final Set<int> evicted = delta.msgIds.toSet();
        if (delta.atStart) {
          final Set<int> existingIds = _items.map((e) => e.msgId).toSet();
          final List<NiosUiMessagePacket> prepend = delta.items
              .where((e) => !existingIds.contains(e.msgId))
              .toList(growable: false);
          _items.insertAll(0, prepend);
        } else {
          final Set<int> existingIds = _items.map((e) => e.msgId).toSet();
          _items.addAll(delta.items.where((e) => !existingIds.contains(e.msgId)));
        }
        if (evicted.isNotEmpty) {
          _items.removeWhere((e) => evicted.contains(e.msgId));
        }
        _hasBefore = delta.hasBefore;
        _hasAfter = delta.hasAfter;
      case NiosUiWindowDeltaKind.insertBatch:
        final Set<int> existingIds = _items.map((e) => e.msgId).toSet();
        final Iterable<NiosUiMessagePacket> fresh = delta.items.where(
          (e) => !existingIds.contains(e.msgId),
        );
        if (delta.atStart) {
          _items.insertAll(0, fresh);
        } else {
          _items.addAll(fresh);
        }
      case NiosUiWindowDeltaKind.replaceId:
        if (delta.items.isNotEmpty) {
          final int idx = _items.indexWhere((e) => e.msgId == delta.oldId);
          if (idx >= 0) {
            _items[idx] = delta.items.first;
          } else {
            _items.add(delta.items.first);
          }
        }
      case NiosUiWindowDeltaKind.patchOne:
        if (delta.items.isNotEmpty) {
          final NiosUiMessagePacket updated = delta.items.first;
          final int idx = _items.indexWhere((e) => e.msgId == updated.msgId);
          if (idx >= 0) {
            _items[idx] = updated;
          }
        }
      case NiosUiWindowDeltaKind.removeIds:
        final Set<int> removed = delta.msgIds.toSet();
        _items.removeWhere((e) => removed.contains(e.msgId));
      case NiosUiWindowDeltaKind.readWatermark:
        for (int i = 0; i < _items.length; i++) {
          final NiosUiMessagePacket m = _items[i];
          if (m.msgId > 0 &&
              m.senderId != delta.readerId &&
              m.msgId <= delta.upToMsgId &&
              !m.isRead) {
            _items[i] = m.copyWith(msgFlags: m.msgFlags | kMflagIsRead);
          }
        }
      case NiosUiWindowDeltaKind.invalidated:
        break;
    }
    return false;
  }
}
