import 'dart:io';
import 'dart:isolate';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

const bool kIsWeb = false;

int getIsolateId() => Isolate.current.hashCode;

String getLibraryName() {
  if (Platform.isWindows) return 'nios_core.dll';
  if (Platform.isLinux || Platform.isAndroid) return 'libnios_core.so';
  if (Platform.isMacOS || Platform.isIOS) return 'libnios_core.dylib';
  throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
}

List<String> nativeAssetSearchPaths(String libraryName) {
  final paths = <String>[
    '.dart_tool/lib/$libraryName',
    'build/native_assets/${Platform.operatingSystem}/$libraryName',
    '${Directory.current.path}/build/native_assets/${Platform.operatingSystem}/$libraryName',
  ];

  try {
    final executableDir = File(Platform.resolvedExecutable).parent.path;
    paths.add('$executableDir/$libraryName');
    paths.add('$executableDir/lib/$libraryName');
    paths.add('$executableDir/../lib/$libraryName');
  } catch (_) {}

  paths.add('target/release/$libraryName');
  paths.add('../target/release/$libraryName');
  paths.add('../../target/release/$libraryName');
  return paths;
}

ExternalLibrary? tryLoadNativeAsset(String assetId) {
  final libraryName = getLibraryName();
  for (final candidate in nativeAssetSearchPaths(libraryName)) {
    final file = File(candidate);
    if (!file.existsSync()) continue;
    try {
      return ExternalLibrary.open(file.absolute.path);
    } catch (_) {
      // Continue probing remaining candidates if incompatible ABI or incomplete copy.
    }
  }
  return null;
}

Future<ExternalLibrary> loadWebLibrary({String wasmBindgenName = 'wasm_bindgen'}) {
  throw UnsupportedError('Web WASM loading is only supported in browsers');
}

ExternalLibrary openLibraryFromPath(String path) => ExternalLibrary.open(path);
