import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Lifecycle coordinator for the unified `nios_core` Native SQLite / Web-2 IndexedDB store.
class NiosCoreStorageService {
  NiosCoreStorageService._();

  static const String _keyAlias = 'niosmess_msg_cache_key_v1';
  static const String _dbFileName = 'nios_core_v2.db';
  static const String _webDbName = 'nios_core_v2';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();

  static Future<bool>? _initialization;
  static NiosStorageStats? _stats;
  static Object? _lastError;

  static bool get isActive => NiosStorage.isOpen;
  static NiosStorageStats? get stats => _stats;
  static Object? get lastError => _lastError;

  static Future<bool> ensureInitialized({
    String? dbPathOverride,
    Uint8List? keyOverride,
    Future<String> Function()? supportDirProvider,
  }) =>
      _initialization ??= _init(
        dbPathOverride: dbPathOverride,
        keyOverride: keyOverride,
        supportDirProvider: supportDirProvider,
      ).whenComplete(() {
        _initialization = null;
      });

  static Future<bool> _init({
    String? dbPathOverride,
    Uint8List? keyOverride,
    Future<String> Function()? supportDirProvider,
  }) async {
    if (NiosStorage.isOpen) return true;
    try {
      final Future<bool> readyFuture = NiosCore.init();
      final Future<Uint8List> keyFuture = keyOverride != null
          ? Future<Uint8List>.value(keyOverride)
          : loadOrCreateStorageKey();
      final Future<String> dbPathFuture = _resolveDbPath(
        dbPathOverride: dbPathOverride,
        supportDirProvider: supportDirProvider,
      );

      // Await all three with eagerError: false so no unhandled async error
      // escapes if NiosCore.init() returns false while another future throws.
      final List<Object> results = await Future.wait<Object>(
        <Future<Object>>[readyFuture, keyFuture, dbPathFuture],
        eagerError: false,
      );
      final bool ready = results[0] as bool;
      if (!ready) return false;

      final Uint8List keyBytes = results[1] as Uint8List;
      final String dbPath = results[2] as String;
      _stats = await NiosStorage.open(dbPath: dbPath, keyBytes: keyBytes);
      _lastError = null;
      return true;
    } catch (error) {
      _lastError = error;
      debugPrint('[NiosCoreStorageService] open failed: $error');
      return false;
    }
  }

  static Future<String> _resolveDbPath({
    String? dbPathOverride,
    Future<String> Function()? supportDirProvider,
  }) async {
    if (dbPathOverride != null && dbPathOverride.trim().isNotEmpty) {
      return dbPathOverride.trim();
    }
    if (kIsWeb) return _webDbName;
    if (supportDirProvider != null) {
      return p.join(await supportDirProvider(), _dbFileName);
    }
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, _dbFileName);
  }

  /// Reads or creates the canonical 32-byte AES-256 storage key shared with
  /// [EncryptedMessageCache] and legacy Hive archives.
  static Future<Uint8List> loadOrCreateStorageKey() async {
    final existing = await _secureStorage.read(key: _keyAlias);
    if (existing != null && existing.isNotEmpty) {
      final decoded = base64Decode(existing);
      if (decoded.length != 32) {
        throw const FormatException('CACHE_KEY_INVALID');
      }
      return Uint8List.fromList(decoded);
    }
    final rng = Random.secure();
    final created = Uint8List.fromList(
      List<int>.generate(32, (_) => rng.nextInt(256)),
    );
    await _secureStorage.write(
      key: _keyAlias,
      value: base64Encode(created),
    );
    return created;
  }

  static Future<void> close() async {
    _initialization = null;
    _stats = null;
    await NiosStorage.close();
  }

  @visibleForTesting
  static Future<void> resetForTesting() => close();
}
