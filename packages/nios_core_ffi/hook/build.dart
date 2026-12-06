/// Build hook for `nios_core_ffi` (Native CodeAssets + Web-2 WASM provisioning).
library;

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

const _packageName = 'nios_core_ffi';
const _assetName = 'nios_core';
const _wasmFiles = <String>['nios_core.js', 'nios_core_bg.wasm'];
const _wasmVersionMarkerName = '.wasm-version';
const _wasmStampName = '.crate-version';

Future<void> main(List<String> args) async {
  await build(args, (input, output) async {
    final packageRoot = input.packageRoot;
    final skipFile = File.fromUri(packageRoot.resolve('.skip_nios_core_hook'));
    if (skipFile.existsSync()) {
      output.dependencies.add(skipFile.uri);
      return;
    }
    if (Platform.environment['NIOS_CORE_SKIP_HOOK'] == '1') {
      return;
    }

    final repoRoot = packageRoot.resolve('../../');
    final workspaceCargo = File.fromUri(repoRoot.resolve('Cargo.toml'));
    final crateCargo = File.fromUri(repoRoot.resolve('crates/nios_core/Cargo.toml'));
    if (!crateCargo.existsSync()) {
      throw HookException('crates/nios_core/Cargo.toml not found at ${crateCargo.path}');
    }

    _declareRustDependencies(output, workspaceCargo.uri, crateCargo.uri, repoRoot);

    if (!input.config.buildCodeAssets) {
      await _handleWebBuild(input, output, repoRoot, crateCargo);
      return;
    }

    await _handleNativeBuild(input, output, repoRoot, crateCargo);
  });
}

void _declareRustDependencies(
  BuildOutputBuilder output,
  Uri workspaceCargoUri,
  Uri crateCargoUri,
  Uri repoRoot,
) {
  if (File.fromUri(workspaceCargoUri).existsSync()) {
    output.dependencies.add(workspaceCargoUri);
  }
  output.dependencies.add(crateCargoUri);

  final cargoLock = File.fromUri(repoRoot.resolve('Cargo.lock'));
  if (cargoLock.existsSync()) {
    output.dependencies.add(cargoLock.uri);
  }

  final srcDir = Directory.fromUri(repoRoot.resolve('crates/nios_core/src/'));
  if (srcDir.existsSync()) {
    for (final entity in srcDir.listSync(recursive: true, followLinks: false)) {
      if (entity is File && entity.path.endsWith('.rs')) {
        output.dependencies.add(entity.uri);
      }
    }
  }
}

Future<void> _handleNativeBuild(
  BuildInput input,
  BuildOutputBuilder output,
  Uri repoRoot,
  File crateCargo,
) async {
  final codeConfig = input.config.code;
  final targetOS = codeConfig.targetOS;
  final targetArch = codeConfig.targetArchitecture;
  final fileName = _libraryFileName(targetOS);

  final prebuilt = _findPrebuiltNative(
    repoRoot: repoRoot,
    targetOS: targetOS,
    targetArch: targetArch,
    fileName: fileName,
  );
  if (prebuilt != null) {
    output.assets.code.add(
      CodeAsset(
        package: _packageName,
        name: _assetName,
        linkMode: DynamicLoadingBundled(),
        file: prebuilt,
      ),
    );
    output.dependencies.add(prebuilt);
    return;
  }

  final isHostBuild = targetOS == OS.current && targetArch == Architecture.current;
  final allowCargo = Platform.environment['NIOS_CORE_NO_CARGO'] != '1';
  if (isHostBuild && allowCargo) {
    final built = await _tryBuildHostNative(repoRoot, fileName);
    if (built != null) {
      output.assets.code.add(
        CodeAsset(
          package: _packageName,
          name: _assetName,
          linkMode: DynamicLoadingBundled(),
          file: built,
        ),
      );
      return;
    }
  }

  final existingLocal = _findExistingHostBuild(repoRoot, targetOS, targetArch, fileName);
  if (existingLocal != null) {
    output.assets.code.add(
      CodeAsset(
        package: _packageName,
        name: _assetName,
        linkMode: DynamicLoadingBundled(),
        file: existingLocal,
      ),
    );
    output.dependencies.add(existingLocal);
    return;
  }

  final strict = Platform.environment['CI'] == 'true' ||
      Platform.environment['NIOS_CORE_REQUIRE_NATIVE'] == '1';
  if (strict) {
    throw HookException(
      'Missing nios_core native library for $targetOS-$targetArch ($fileName). '
      'Provide NIOS_CORE_PREBUILT_DIR or ensure cargo toolchain is installed.',
    );
  }
  stderr.writeln(
    '[nios_core_ffi] Skipping $targetOS-$targetArch native asset locally '
    '(set NIOS_CORE_PREBUILT_DIR or install target toolchain; pure-Dart fallback active).',
  );
}

Future<void> _handleWebBuild(
  BuildInput input,
  BuildOutputBuilder output,
  Uri repoRoot,
  File crateCargo,
) async {
  final version = _readCrateVersion(crateCargo);
  final appRoot = _findAppRoot(input.outputDirectoryShared);
  final webPkgDir =
      appRoot != null ? Directory.fromUri(appRoot.resolve('web/pkg/')) : null;
  final packageWasmDir =
      Directory.fromUri(input.packageRoot.resolve('lib/src/wasm/'));

  final prebuiltDir = _findPrebuiltWeb(repoRoot, version);
  Directory? wasmSourceDir = prebuiltDir;
  final String markerValue = 'local-$version';

  if (wasmSourceDir == null && Platform.environment['NIOS_CORE_NO_CARGO'] != '1') {
    final targetWasmDir = Directory.fromUri(repoRoot.resolve('target/nios_core_web/'));
    if (await _tryBuildWasmPack(repoRoot, targetWasmDir, version)) {
      wasmSourceDir = targetWasmDir;
    }
  }

  if (wasmSourceDir == null) {
    final packageReady = _wasmFilesExist(packageWasmDir) &&
        _readMarker(File('${packageWasmDir.path}/$_wasmVersionMarkerName')) ==
            markerValue;
    final webReady = webPkgDir == null ||
        (_wasmFilesExist(webPkgDir) &&
            _readMarker(File('${webPkgDir.path}/$_wasmVersionMarkerName')) ==
                markerValue);
    if (packageReady && webReady) {
      return;
    }
    final strict = Platform.environment['CI'] == 'true' ||
        Platform.environment['NIOS_CORE_REQUIRE_WASM'] == '1';
    if (strict) {
      throw HookException(
        'Missing Web-2 WASM build for nios_core ($version). '
        'Run wasm-pack or set NIOS_CORE_WEB_PREBUILT_DIR.',
      );
    }
    stderr.writeln(
      '[nios_core_ffi] Skipping Web-2 WASM provisioning locally (wasm-pack unavailable).',
    );
    return;
  }

  for (final targetDir in <Directory>[
    packageWasmDir,
    ?webPkgDir,
  ]) {
    if (_wasmFilesExist(targetDir) &&
        _readMarker(File('${targetDir.path}/$_wasmVersionMarkerName')) ==
            markerValue) {
      continue;
    }
    await _copyWasmFiles(wasmSourceDir, targetDir);
    File('${targetDir.path}/$_wasmVersionMarkerName')
        .writeAsStringSync('$markerValue\n');
  }
}

Uri? _findPrebuiltNative({
  required Uri repoRoot,
  required OS targetOS,
  required Architecture targetArch,
  required String fileName,
}) {
  final candidates = <String>[];
  final dirPath = Platform.environment['NIOS_CORE_PREBUILT_DIR'];
  if (dirPath != null && dirPath.trim().isNotEmpty) {
    final root = Directory(dirPath.trim());
    if (root.existsSync()) {
      candidates.addAll(<String>[
        if (targetOS == OS.android) ...<String>[
          '${root.path}/${_androidAbi(targetArch)}/$fileName',
          '${root.path}/android-${_androidAbi(targetArch)}/$fileName',
        ],
        '${root.path}/${targetOS.name}-${_archName(targetArch)}/$fileName',
        '${root.path}/$fileName',
      ]);
    }
  }

  // `hooks_runner` runs build hooks with `includeParentEnvironment: false`,
  // stripping custom env vars like `NIOS_CORE_PREBUILT_DIR` during `flutter build apk`.
  // Always probe the repository's deterministic cargo-ndk / target output dirs.
  if (targetOS == OS.android) {
    final abi = _androidAbi(targetArch);
    candidates.addAll(<String>[
      File.fromUri(
        repoRoot.resolve('target/nios_core_android/$abi/$fileName'),
      ).path,
      File.fromUri(
        repoRoot.resolve('target/nios_core_android/android-$abi/$fileName'),
      ).path,
      File.fromUri(
        repoRoot.resolve('target/${_androidRustTriple(targetArch)}/release/$fileName'),
      ).path,
    ]);
  }

  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) {
      return file.uri;
    }
  }
  return null;
}

String _androidRustTriple(Architecture arch) {
  if (arch == Architecture.arm64) return 'aarch64-linux-android';
  if (arch == Architecture.arm) return 'armv7-linux-androideabi';
  if (arch == Architecture.x64) return 'x86_64-linux-android';
  throw HookException('Unsupported Android architecture: $arch');
}

Uri? _findExistingHostBuild(
  Uri repoRoot,
  OS targetOS,
  Architecture targetArch,
  String fileName,
) {
  if (targetOS != OS.current || targetArch != Architecture.current) {
    return null;
  }
  for (final profile in const <String>['release', 'debug']) {
    final candidate = File.fromUri(repoRoot.resolve('target/$profile/$fileName'));
    if (candidate.existsSync()) {
      return candidate.uri;
    }
  }
  return null;
}

Future<Uri?> _tryBuildHostNative(Uri repoRoot, String fileName) async {
  final cargoExe = await _findExecutable('cargo');
  if (cargoExe == null) return null;

  final workspaceDir = Directory.fromUri(repoRoot).path;
  final winEnv =
      Platform.isWindows ? await _windowsCargoEnv(forWasmTarget: false) : null;

  final args = <String>[
    if (winEnv != null && winEnv.toolchainPrefix != null) winEnv.toolchainPrefix!,
    'build',
    '--release',
    '--manifest-path',
    File.fromUri(repoRoot.resolve('Cargo.toml')).path,
    '-p',
    'nios_core',
  ];

  final result = await Process.run(
    cargoExe,
    args,
    workingDirectory: workspaceDir,
    environment: winEnv?.environment,
  );
  if (result.exitCode != 0) {
    stderr.writeln('[nios_core_ffi] cargo build failed:\n${result.stderr}');
    return null;
  }

  final out = File.fromUri(repoRoot.resolve('target/release/$fileName'));
  return out.existsSync() ? out.uri : null;
}

Directory? _findPrebuiltWeb(Uri repoRoot, String version) {
  final envDir = Platform.environment['NIOS_CORE_WEB_PREBUILT_DIR'];
  if (envDir != null && envDir.trim().isNotEmpty) {
    final dir = Directory(envDir.trim());
    if (_wasmFilesExist(dir)) return dir;
  }

  for (final candidate in <Directory>[
    Directory.fromUri(repoRoot.resolve('target/nios_core_web/')),
    Directory.fromUri(repoRoot.resolve('crates/nios_core/pkg/')),
  ]) {
    if (_wasmFilesExist(candidate) &&
        _readMarker(File('${candidate.path}/$_wasmStampName')) == version) {
      return candidate;
    }
  }
  return null;
}

Future<bool> _tryBuildWasmPack(
  Uri repoRoot,
  Directory outDir,
  String version,
) async {
  final wasmPackExe = await _findExecutable('wasm-pack');
  if (wasmPackExe == null) return false;

  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }
  final crateDir = Directory.fromUri(repoRoot.resolve('crates/nios_core/')).path;
  final winEnv =
      Platform.isWindows ? await _windowsCargoEnv(forWasmTarget: true) : null;

  final env = <String, String>{
    if (winEnv != null) ...winEnv.environment,
  };
  final args = <String>[
    'build',
    '--release',
    '-t',
    'no-modules',
    '--no-typescript',
    '-d',
    outDir.path,
    '--out-name',
    'nios_core',
    crateDir,
  ];
  if (winEnv?.toolchainPrefix != null) {
    env['RUSTUP_TOOLCHAIN'] = winEnv!.toolchainPrefix!.substring(1);
  }

  final result = await Process.run(
    wasmPackExe,
    args,
    workingDirectory: Directory.fromUri(repoRoot).path,
    environment: env.isEmpty ? null : env,
  );
  if (result.exitCode != 0) {
    stderr.writeln('[nios_core_ffi] wasm-pack build failed:\n${result.stderr}');
    return false;
  }
  if (_wasmFilesExist(outDir)) {
    File('${outDir.path}/$_wasmStampName').writeAsStringSync('$version\n');
    return true;
  }
  return false;
}

class _WindowsCargoEnv {
  const _WindowsCargoEnv({
    required this.environment,
    required this.toolchainPrefix,
  });

  final Map<String, String> environment;
  final String? toolchainPrefix;
}

Future<_WindowsCargoEnv?> _windowsCargoEnv({
  required bool forWasmTarget,
}) async {
  if (!Platform.isWindows) return null;

  // Prefer native MSVC when link.exe is available on PATH or Visual Studio dev env.
  final linkExe = await _findExecutable('cl.exe');
  if (linkExe != null) return null;

  final gnuCompilerDir = Directory(r'C:\dev\w64devkit\bin');
  if (!gnuCompilerDir.existsSync()) return null;

  final userProfile = Platform.environment['USERPROFILE'] ?? '';
  final shortUserProfile = await _resolveShortPath(userProfile);
  final rustupHome = '$shortUserProfile\\.rustup';
  final cargoHome = '$shortUserProfile\\.cargo';
  final shortTc = '$rustupHome\\toolchains\\stable-x86_64-pc-windows-gnu';
  if (!Directory(shortTc).existsSync()) return null;

  final env = Map<String, String>.from(Platform.environment);
  final tempDir = Directory(r'C:\dev\temp');
  if (!tempDir.existsSync()) {
    tempDir.createSync(recursive: true);
  }
  env['TEMP'] = tempDir.path;
  env['TMP'] = tempDir.path;
  env['RUSTUP_HOME'] = rustupHome;
  env['CARGO_HOME'] = cargoHome;
  if (!forWasmTarget) {
    env['RUSTFLAGS'] = '--sysroot=$shortTc -C link-self-contained=yes';
  }
  env['PATH'] =
      '${gnuCompilerDir.path};$cargoHome\\bin;${env['PATH'] ?? ''}';
  return _WindowsCargoEnv(
    environment: env,
    toolchainPrefix: '+stable-x86_64-pc-windows-gnu',
  );
}

Future<String> _resolveShortPath(String rawPath) async {
  if (rawPath.isEmpty) return rawPath;
  if (rawPath.codeUnits.every((c) => c < 128)) return rawPath;
  final res = await Process.run(
    'powershell.exe',
    <String>[
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      r'(New-Object -ComObject Scripting.FileSystemObject).GetFolder($env:NIOS_TARGET_PATH).ShortPath',
    ],
    environment: <String, String>{'NIOS_TARGET_PATH': rawPath},
  );
  if (res.exitCode == 0) {
    final trimmed = res.stdout.toString().trim();
    if (trimmed.isNotEmpty) return trimmed;
  }
  return rawPath;
}

Future<String?> _findExecutable(String name) async {
  if (Platform.isWindows) {
    final userProfile = Platform.environment['USERPROFILE'] ?? '';
    final cargoHome = Platform.environment['CARGO_HOME'] ??
        (userProfile.isNotEmpty ? '$userProfile\\.cargo' : '');
    if (cargoHome.isNotEmpty) {
      final candidate = File('$cargoHome\\bin\\$name.exe');
      if (candidate.existsSync()) {
        return _resolveShortPath(candidate.path);
      }
    }
  }
  final cmd = Platform.isWindows ? 'where.exe' : 'which';
  final res = await Process.run(cmd, <String>[name]);
  if (res.exitCode == 0) {
    return name;
  }
  return null;
}

Uri? _findAppRoot(Uri sharedOutputDir) {
  var dir = Directory.fromUri(sharedOutputDir);
  for (var i = 0; i < 10; i++) {
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
    final pubspec = File('${dir.path}/pubspec.yaml');
    final webDir = Directory('${dir.path}/web');
    if (pubspec.existsSync() && webDir.existsSync()) {
      final text = pubspec.readAsStringSync();
      if (RegExp(r'^\s*nios_core_ffi\s*:', multiLine: true).hasMatch(text)) {
        return dir.uri;
      }
    }
  }
  return null;
}

String _readCrateVersion(File crateCargo) {
  final content = crateCargo.readAsStringSync();
  final match = RegExp(r'^version\s*=\s*"([^"]+)"', multiLine: true)
      .firstMatch(content);
  if (match == null) {
    throw HookException('Failed to parse crate version from ${crateCargo.path}');
  }
  return match.group(1)!;
}

bool _wasmFilesExist(Directory dir) =>
    dir.existsSync() &&
    _wasmFiles.every((f) => File('${dir.path}/$f').existsSync());

String? _readMarker(File file) =>
    file.existsSync() ? file.readAsStringSync().trim() : null;

Future<void> _copyWasmFiles(Directory srcDir, Directory dstDir) async {
  if (!dstDir.existsSync()) {
    dstDir.createSync(recursive: true);
  }
  for (final name in _wasmFiles) {
    final src = File('${srcDir.path}/$name');
    if (src.existsSync()) {
      await src.copy('${dstDir.path}/$name');
    }
  }
}

String _libraryFileName(OS targetOS) {
  if (targetOS == OS.windows) return 'nios_core.dll';
  if (targetOS == OS.macOS || targetOS == OS.iOS) return 'libnios_core.dylib';
  return 'libnios_core.so';
}

String _archName(Architecture arch) {
  if (arch == Architecture.arm64) return 'arm64';
  if (arch == Architecture.x64) return 'x86_64';
  if (arch == Architecture.arm) return 'arm';
  throw HookException('Unsupported architecture: $arch');
}

String _androidAbi(Architecture arch) {
  if (arch == Architecture.arm64) return 'arm64-v8a';
  if (arch == Architecture.arm) return 'armeabi-v7a';
  if (arch == Architecture.x64) return 'x86_64';
  throw HookException('Unsupported Android architecture: $arch');
}

class HookException implements Exception {
  HookException(this.message);
  final String message;
  @override
  String toString() => 'HookException: $message';
}
