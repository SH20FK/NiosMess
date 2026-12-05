import 'dart:js_interop';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';
import 'package:web/web.dart' as web;

const bool kIsWeb = true;

int getIsolateId() => 0;

String getLibraryName() => 'nios_core_bg.wasm';

List<String> nativeAssetSearchPaths(String libraryName) => const <String>[];

ExternalLibrary? tryLoadNativeAsset(String assetId) => null;

Future<bool> _assetExists(String url) async {
  try {
    final response = await web.window
        .fetch(url.toJS, web.RequestInit(method: 'HEAD'))
        .toDart;
    if (response.ok) return true;
    // Some static dev servers reject HEAD with 405; confirm with GET before giving up.
    if (response.status == 405) {
      final getResponse = await web.window.fetch(url.toJS).toDart;
      return getResponse.ok;
    }
    return false;
  } catch (_) {
    return false;
  }
}

Future<ExternalLibrary> loadWebLibrary({
  String wasmBindgenName = 'wasm_bindgen',
}) async {
  const candidates = <String>[
    'pkg/',
    '/packages/nios_core_ffi/src/wasm/',
    'packages/nios_core_ffi/src/wasm/',
  ];
  for (final webPrefix in candidates) {
    if (await _assetExists('${webPrefix}nios_core.js')) {
      return await loadExternalLibrary(
        ExternalLibraryLoaderConfig(
          stem: 'nios_core',
          ioDirectory: '',
          webPrefix: webPrefix,
          wasmBindgenName: wasmBindgenName,
        ),
      );
    }
  }
  throw StateError(
    'Unable to locate nios_core Web-2 WASM glue (checked pkg/nios_core.js and '
    '/packages/nios_core_ffi/src/wasm/nios_core.js).',
  );
}

ExternalLibrary openLibraryFromPath(String path) {
  throw UnsupportedError('Custom library paths are not supported on Web');
}
