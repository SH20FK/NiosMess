import 'dart:async';
import 'dart:typed_data';

import 'package:nios_core_ffi/src/nios_ui_vm.dart' show NiosUiChatRow;
import 'package:nios_core_ffi/src/nios_worker_protocol.dart';

/// Native/test stub for the Dedicated Web Worker WASM client.
class NiosWorkerClient {
  NiosWorkerClient._();

  static final NiosWorkerClient instance = NiosWorkerClient._();

  bool get isSupported => false;
  bool get isReady => false;

  final NiosWorkerFenceGuard fence = NiosWorkerFenceGuard();
  List<NiosUiChatRow> _cachedChatsSnapshot = const <NiosUiChatRow>[];

  List<NiosUiChatRow> get cachedChatsSnapshot => _cachedChatsSnapshot;

  void updateChatsSnapshot(List<NiosUiChatRow> rows) {
    _cachedChatsSnapshot = List<NiosUiChatRow>.unmodifiable(rows);
  }

  Future<bool> ensureStarted({String wasmUrl = 'pkg/nios_core_bg.wasm'}) async =>
      false;

  Future<Uint8List?> send({
    required int opCode,
    Uint8List? payload,
    int flags = 0,
  }) async => null;

  void bumpAccountGen(int nextGen) {
    fence.bumpTo(nextGen);
    _cachedChatsSnapshot = const <NiosUiChatRow>[];
  }

  void dispose() {
    _cachedChatsSnapshot = const <NiosUiChatRow>[];
  }
}
