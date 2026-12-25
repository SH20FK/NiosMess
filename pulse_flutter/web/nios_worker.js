/* Dedicated Web Worker for nios_core WASM (no COOP/COEP, Transferable ArrayBuffer).
 *
 * Binary RPC Frame Header (16 bytes, little-endian):
 *   u32 req_id       (offset 0)
 *   u16 op_code      (offset 4)
 *   u16 flags        (offset 6)  0x1=stream_event, 0x2=stream_end, 0x4=error
 *   u32 account_gen  (offset 8)
 *   u32 payload_len  (offset 12)
 */
'use strict';

const HEADER_BYTES = 16;
const FLAG_STREAM_EVENT = 0x1;
const FLAG_STREAM_END = 0x2;
const FLAG_ERROR = 0x4;

const OP_PING = 0x0001;
const OP_INIT = 0x0002;
const OP_UI_PARSE_TEXT = 0x0010;
const OP_CLOSE = 0x00ff;

const encoder = new TextEncoder();
const decoder = new TextDecoder();

let wasmReadyPromise = null;
let currentAccountGen = 0;

function ensureWasm(wasmUrl) {
  if (!wasmReadyPromise) {
    wasmReadyPromise = (async () => {
      importScripts('pkg/nios_core.js');
      if (typeof wasm_bindgen !== 'function') {
        throw new Error('nios_core.js did not expose wasm_bindgen');
      }
      await wasm_bindgen({
        module_or_path: wasmUrl || 'pkg/nios_core_bg.wasm',
      });
      return true;
    })().catch((err) => {
      wasmReadyPromise = null;
      throw err;
    });
  }
  return wasmReadyPromise;
}

function packFrame(reqId, opCode, flags, accountGen, payloadBytes) {
  const payload = payloadBytes instanceof Uint8Array
    ? payloadBytes
    : new Uint8Array(0);
  const out = new Uint8Array(HEADER_BYTES + payload.byteLength);
  const view = new DataView(out.buffer);
  view.setUint32(0, reqId >>> 0, true);
  view.setUint16(4, opCode & 0xffff, true);
  view.setUint16(6, flags & 0xffff, true);
  view.setUint32(8, accountGen >>> 0, true);
  view.setUint32(12, payload.byteLength >>> 0, true);
  if (payload.byteLength > 0) {
    out.set(payload, HEADER_BYTES);
  }
  return out.buffer;
}

function replyOk(reqId, opCode, payloadBytes, flags = 0) {
  const buf = packFrame(reqId, opCode, flags, currentAccountGen, payloadBytes);
  self.postMessage(buf, [buf]);
}

function replyErr(reqId, opCode, message) {
  const bytes = encoder.encode(String(message || 'worker_error'));
  const buf = packFrame(reqId, opCode, FLAG_ERROR, currentAccountGen, bytes);
  self.postMessage(buf, [buf]);
}

self.onmessage = async (event) => {
  const data = event.data;
  if (!(data instanceof ArrayBuffer) || data.byteLength < HEADER_BYTES) {
    return;
  }
  const view = new DataView(data);
  const reqId = view.getUint32(0, true);
  const opCode = view.getUint16(4, true);
  const flags = view.getUint16(6, true);
  const accountGen = view.getUint32(8, true);
  const payloadLen = view.getUint32(12, true);
  const payload = new Uint8Array(
    data,
    HEADER_BYTES,
    Math.min(payloadLen, data.byteLength - HEADER_BYTES),
  );

  // Drop stale frames stamped with an older account generation.
  if (accountGen < currentAccountGen && opCode !== OP_INIT) {
    replyErr(reqId, opCode, 'history_account_erased');
    return;
  }
  if (accountGen > currentAccountGen) {
    currentAccountGen = accountGen;
  }

  try {
    switch (opCode) {
      case OP_PING: {
        replyOk(reqId, opCode, encoder.encode('pong'));
        break;
      }
      case OP_INIT: {
        const wasmPath = payload.byteLength > 0
          ? decoder.decode(payload)
          : 'pkg/nios_core_bg.wasm';
        await ensureWasm(wasmPath);
        replyOk(reqId, opCode, encoder.encode('ok'));
        break;
      }
      case OP_UI_PARSE_TEXT: {
        await ensureWasm();
        // Reserved for direct binary SSE invocation once worker bindings are enabled.
        replyOk(reqId, opCode, new Uint8Array(0), flags & FLAG_STREAM_EVENT);
        break;
      }
      case OP_CLOSE: {
        replyOk(reqId, opCode, new Uint8Array(0), FLAG_STREAM_END);
        self.close();
        break;
      }
      default: {
        replyErr(reqId, opCode, `unsupported_op:${opCode}`);
      }
    }
  } catch (err) {
    replyErr(reqId, opCode, err && err.message ? err.message : String(err));
  }
};

// Warm WASM lazily right after script load when fetched from index.html.
ensureWasm('pkg/nios_core_bg.wasm').catch(() => {});
