import 'dart:typed_data';

/// 16-byte little-endian binary RPC frame header shared with `web/nios_worker.js`.
///
/// Layout:
/// - `0..4`: `u32 reqId`
/// - `4..6`: `u16 opCode`
/// - `6..8`: `u16 flags`
/// - `8..12`: `u32 accountGen`
/// - `12..16`: `u32 payloadLen`
class NiosWorkerFrameHeader {
  const NiosWorkerFrameHeader({
    required this.reqId,
    required this.opCode,
    required this.flags,
    required this.accountGen,
    required this.payloadLen,
  });

  static const int byteLength = 16;

  static const int flagStreamEvent = 0x1;
  static const int flagStreamEnd = 0x2;
  static const int flagError = 0x4;

  static const int opPing = 0x0001;
  static const int opInit = 0x0002;
  static const int opUiParseText = 0x0010;
  static const int opClose = 0x00ff;

  final int reqId;
  final int opCode;
  final int flags;
  final int accountGen;
  final int payloadLen;

  bool get isStreamEvent => (flags & flagStreamEvent) != 0;
  bool get isStreamEnd => (flags & flagStreamEnd) != 0;
  bool get isError => (flags & flagError) != 0;

  Uint8List encodeWithPayload(Uint8List payload) {
    final Uint8List out = Uint8List(byteLength + payload.length);
    final ByteData view = ByteData.sublistView(out);
    view.setUint32(0, reqId, Endian.little);
    view.setUint16(4, opCode & 0xffff, Endian.little);
    view.setUint16(6, flags & 0xffff, Endian.little);
    view.setUint32(8, accountGen, Endian.little);
    view.setUint32(12, payload.length, Endian.little);
    if (payload.isNotEmpty) {
      out.setRange(byteLength, byteLength + payload.length, payload);
    }
    return out;
  }

  static NiosWorkerFrameHeader decode(Uint8List bytes) {
    if (bytes.length < byteLength) {
      throw ArgumentError.value(
        bytes.length,
        'bytes.length',
        'Expected at least $byteLength header bytes',
      );
    }
    final ByteData view = ByteData.sublistView(bytes);
    return NiosWorkerFrameHeader(
      reqId: view.getUint32(0, Endian.little),
      opCode: view.getUint16(4, Endian.little),
      flags: view.getUint16(6, Endian.little),
      accountGen: view.getUint32(8, Endian.little),
      payloadLen: view.getUint32(12, Endian.little),
    );
  }
}

/// Drops incoming worker frames stamped with an older `accountGen` so stale
/// responses after `erase_account` can never resurrect erased chats/messages.
class NiosWorkerFenceGuard {
  NiosWorkerFenceGuard({int initialAccountGen = 0})
    : _accountGen = initialAccountGen;

  int _accountGen;

  int get accountGen => _accountGen;

  void bumpTo(int nextGen) {
    if (nextGen > _accountGen) {
      _accountGen = nextGen;
    }
  }

  bool accept(NiosWorkerFrameHeader header) => header.accountGen >= _accountGen;
}
