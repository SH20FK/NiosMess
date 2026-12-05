import 'dart:async';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'platform/platform.dart' as platform;
import 'rust/api/core.dart' as rust_api;
import 'rust/frb_generated.dart';

const String _nativeAssetId = 'package:nios_core_ffi/nios_core';

/// High-level runtime facade for the unified `nios_core` Native + Web-2 WASM engine.
class NiosCore {
  const NiosCore._();

  static final Set<int> _initializedIsolates = <int>{};
  static bool _frbInitialized = false;
  static Future<bool>? _pendingInit;
  static rust_api.CoreRuntimeInfo? _runtimeInfo;
  static Object? _lastInitError;

  /// True after [init] succeeds in loading the Rust/WASM engine in this isolate.
  static bool get isInitialized =>
      _frbInitialized && _initializedIsolates.contains(platform.getIsolateId());

  /// Metadata returned by `init_nios_core()` (`crateVersion` and `target`), if loaded.
  static rust_api.CoreRuntimeInfo? get runtimeInfo => _runtimeInfo;

  /// Last initialization error if [init] returned `false`.
  static Object? get lastInitError => _lastInitError;

  /// Initializes the `nios_core` native library or Web-2 WASM module for the current isolate.
  ///
  /// When [requireNative] is `false` (default), missing native libraries in stripped local
  /// dev/test runs fail gracefully and return `false` so callers can fall back to pure Dart.
  static Future<bool> init({
    String? libraryPath,
    bool requireNative = false,
  }) async {
    final isolateId = platform.getIsolateId();
    if (_frbInitialized && _initializedIsolates.contains(isolateId)) {
      return true;
    }

    final inFlight = _pendingInit;
    if (inFlight != null) {
      return inFlight;
    }

    final completer = Completer<bool>();
    _pendingInit = completer.future;
    try {
      if (!_frbInitialized) {
        final library = await _loadLibrary(libraryPath);
        await RustLib.init(externalLibrary: library);
        _runtimeInfo = rust_api.initNiosCore();
        _frbInitialized = true;
      }
      _initializedIsolates.add(isolateId);
      _lastInitError = null;
      completer.complete(true);
      return true;
    } catch (error) {
      _lastInitError = error;
      if (requireNative) {
        completer.completeError(error);
        rethrow;
      }
      completer.complete(false);
      return false;
    } finally {
      _pendingInit = null;
    }
  }

  static Future<ExternalLibrary> _loadLibrary(String? customPath) async {
    if (platform.kIsWeb) {
      return platform.loadWebLibrary(
        wasmBindgenName:
            RustLib.kDefaultExternalLibraryLoaderConfig.wasmBindgenName,
      );
    }

    if (customPath != null) {
      return platform.openLibraryFromPath(customPath);
    }

    final nativeAssetLib = platform.tryLoadNativeAsset(_nativeAssetId);
    if (nativeAssetLib != null) {
      return nativeAssetLib;
    }

    return loadExternalLibrary(RustLib.kDefaultExternalLibraryLoaderConfig);
  }

  /// Projects Markdown text into a single-line plain preview, or `null` when unavailable.
  static String? tryMessagePreviewText(String source) {
    if (!isInitialized) return null;
    try {
      return rust_api.messagePreviewText(source: source);
    } catch (_) {
      return null;
    }
  }

  static String messagePreviewText(String source) =>
      rust_api.messagePreviewText(source: source);

  static String sha256HexSync(List<int> data) =>
      rust_api.sha256Hex(data: data);

  static Future<Uint8List> sha256Bytes(List<int> data) =>
      rust_api.sha256Bytes(data: data);

  static String blake3HexSync(List<int> data) =>
      rust_api.blake3Hex(data: data);

  static Future<Uint8List> blake3Bytes(List<int> data) =>
      rust_api.blake3Bytes(data: data);

  static Uint8List encryptE2eeBlobSync(
    Uint8List plain,
    Uint8List key,
  ) =>
      rust_api.encryptE2EeBlobSync(plain: plain, key: key);

  static Uint8List decryptE2eeBlobSync(
    Uint8List blob,
    Uint8List key, {
    Uint8List? iv,
  }) =>
      rust_api.decryptE2EeBlobSync(blob: blob, key: key, iv: iv);

  static Future<Uint8List> encryptE2eeBlob(
    Uint8List plain,
    Uint8List key,
  ) =>
      rust_api.encryptE2EeBlob(plain: plain, key: key);

  static Future<Uint8List> encryptE2eeBlobWithNonce(
    Uint8List plain,
    Uint8List key,
    Uint8List nonce,
  ) =>
      rust_api.encryptE2EeBlobWithNonce(
        plain: plain,
        key: key,
        nonce: nonce,
      );

  static Future<Uint8List> decryptE2eeBlob(
    Uint8List blob,
    Uint8List key, {
    Uint8List? iv,
  }) =>
      rust_api.decryptE2EeBlob(blob: blob, key: key, iv: iv);

  static Future<Uint8List> compressImageBytes(
    Uint8List bytes, {
    int maxWidth = 1920,
    int maxHeight = 1920,
    int quality = 80,
  }) =>
      rust_api.compressImageBytes(
        bytes: bytes,
        maxWidth: maxWidth,
        maxHeight: maxHeight,
        quality: quality.clamp(1, 100),
      );

  static Future<String> sha256File(String path) =>
      rust_api.sha256File(path: path);
}
