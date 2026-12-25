import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:nios_core_ffi/src/nios_ui_vm.dart' show NiosUiChatRow;
import 'package:nios_core_ffi/src/nios_worker_protocol.dart';
import 'package:web/web.dart' as web;

/// Browser Dedicated Web Worker client exchanging 16-byte LE binary frames over
/// Transferable `ArrayBuffer`s (no `SharedArrayBuffer`, no COOP/COEP headers).
class NiosWorkerClient {
  NiosWorkerClient._();

  static final NiosWorkerClient instance = NiosWorkerClient._();

  bool get isSupported => true;
  bool get isReady => _ready;

  final NiosWorkerFenceGuard fence = NiosWorkerFenceGuard();
  List<NiosUiChatRow> _cachedChatsSnapshot = const <NiosUiChatRow>[];

  web.Worker? _worker;
  bool _ready = false;
  bool _failed = false;
  int _nextReqId = 1;
  final Map<int, Completer<Uint8List?>> _pending =
      <int, Completer<Uint8List?>>{};
  Future<bool>? _starting;

  List<NiosUiChatRow> get cachedChatsSnapshot => _cachedChatsSnapshot;

  void updateChatsSnapshot(List<NiosUiChatRow> rows) {
    _cachedChatsSnapshot = List<NiosUiChatRow>.unmodifiable(rows);
  }

  Future<bool> ensureStarted({String wasmUrl = 'pkg/nios_core_bg.wasm'}) {
    if (_ready) return Future<bool>.value(true);
    if (_failed) return Future<bool>.value(false);
    return _starting ??= _startInternal(wasmUrl);
  }

  Future<bool> _startInternal(String wasmUrl) async {
    try {
      web.Worker? worker;
      final JSAny? prewarmed = globalContext['__niosWorker'];
      if (prewarmed != null && prewarmed.isA<web.Worker>()) {
        worker = prewarmed as web.Worker;
      } else {
        worker = web.Worker('nios_worker.js'.toJS);
      }
      worker.onmessage = ((web.MessageEvent event) {
        _handleMessage(event);
      }).toJS;
      worker.onerror = ((web.Event _) {
        _failAll();
      }).toJS;
      _worker = worker;

      final Uint8List? initReply = await send(
        opCode: NiosWorkerFrameHeader.opInit,
        payload: Uint8List.fromList(utf8.encode(wasmUrl)),
      );
      _ready = initReply != null;
      if (!_ready) {
        _failed = true;
      }
      return _ready;
    } catch (_) {
      _failed = true;
      _failAll();
      return false;
    } finally {
      _starting = null;
    }
  }

  void _handleMessage(web.MessageEvent event) {
    final JSAny? raw = event.data;
    if (raw == null || !raw.isA<JSArrayBuffer>()) return;
    final ByteBuffer buffer = (raw as JSArrayBuffer).toDart;
    final Uint8List bytes = buffer.asUint8List();
    if (bytes.length < NiosWorkerFrameHeader.byteLength) return;

    final NiosWorkerFrameHeader header = NiosWorkerFrameHeader.decode(bytes);
    final Completer<Uint8List?>? completer = _pending.remove(header.reqId);
    if (completer == null || completer.isCompleted) return;

    // Discard stale responses stamped with an older account generation.
    if (!fence.accept(header)) {
      completer.complete(null);
      return;
    }
    if (header.isError) {
      completer.complete(null);
      return;
    }
    final int end =
        (NiosWorkerFrameHeader.byteLength + header.payloadLen).clamp(
          NiosWorkerFrameHeader.byteLength,
          bytes.length,
        );
    completer.complete(
      Uint8List.sublistView(bytes, NiosWorkerFrameHeader.byteLength, end),
    );
  }

  Future<Uint8List?> send({
    required int opCode,
    Uint8List? payload,
    int flags = 0,
  }) {
    final web.Worker? worker = _worker;
    if (worker == null || _failed) {
      return Future<Uint8List?>.value(null);
    }
    final int reqId = _nextReqId++;
    final Uint8List body = payload ?? Uint8List(0);
    final NiosWorkerFrameHeader header = NiosWorkerFrameHeader(
      reqId: reqId,
      opCode: opCode,
      flags: flags,
      accountGen: fence.accountGen,
      payloadLen: body.length,
    );
    final Uint8List frame = header.encodeWithPayload(body);
    final Completer<Uint8List?> completer = Completer<Uint8List?>();
    _pending[reqId] = completer;

    final JSArrayBuffer jsBuf = frame.buffer.toJS;
    final JSArray<JSObject> transfer = <JSObject>[jsBuf].toJS;
    worker.postMessage(jsBuf, transfer);
    return completer.future;
  }

  void bumpAccountGen(int nextGen) {
    fence.bumpTo(nextGen);
    _cachedChatsSnapshot = const <NiosUiChatRow>[];
  }

  void _failAll() {
    _ready = false;
    for (final Completer<Uint8List?> c in _pending.values) {
      if (!c.isCompleted) c.complete(null);
    }
    _pending.clear();
  }

  void dispose() {
    _failAll();
    _worker?.terminate();
    _worker = null;
    _cachedChatsSnapshot = const <NiosUiChatRow>[];
  }
}
