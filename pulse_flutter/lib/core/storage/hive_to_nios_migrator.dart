import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/storage/chat_history_anchor.dart';
import 'package:pulse_flutter/core/storage/hive_bootstrap.dart';
import 'package:pulse_flutter/core/storage/nios_core_storage_service.dart';
import 'package:pulse_flutter/core/utils/message_preview_text.dart';
import 'package:pulse_flutter/models/api/message_model.dart';

/// Non-destructive, verified one-time migrator from legacy Hive boxes to `nios_core`.
///
/// Legacy boxes are left intact on disk after migration for zero-downtime safety;
/// once `hive_migrated_v1` is recorded in `nios_core`, subsequent cold starts skip
/// opening those Hive boxes altogether.
class HiveToNiosMigrator {
  const HiveToNiosMigrator._();

  static const String _migrationMetaKey = 'hive_migrated_v1';
  static Future<bool>? _inFlight;

  static const List<String> _legacyBoxNames = <String>[
    'chats_cache_box',
    'contacts_cache_box',
    'profiles_cache_box',
    'feed_cache_box',
    'stickers_cache_box',
    'enc_messages_v1',
    'enc_sender_plaintext_v2',
    'enc_history_archive_v1',
    'chat_shared_media_v1',
  ];

  static Future<bool> migrateIfNeeded({Uint8List? legacyKeyOverride}) {
    final running = _inFlight;
    if (running != null) return running;
    final future = _run(legacyKeyOverride: legacyKeyOverride).whenComplete(() {
      _inFlight = null;
    });
    _inFlight = future;
    return future;
  }

  static Future<bool> _run({Uint8List? legacyKeyOverride}) async {
    if (!NiosStorage.isOpen) return false;
    try {
      if (await NiosStorage.getMetaFlag(_migrationMetaKey)) {
        return true;
      }

      try {
        await HiveBootstrap.ensureInitialized();
      } catch (_) {
        // Platforms without a Hive directory/backend (e.g. cold web contexts with no IDB) mark migrated.
        await NiosStorage.setMetaFlag(_migrationMetaKey, true);
        return true;
      }
      final existing = <String>{};
      for (final name in _legacyBoxNames) {
        if (Hive.isBoxOpen(name) || await Hive.boxExists(name)) {
          existing.add(name);
        }
      }
      if (existing.isEmpty) {
        await NiosStorage.setMetaFlag(_migrationMetaKey, true);
        return true;
      }

      final expectedChatCount = <(int, int)>{};
      final uniqueVisibleMessages = <String>{};

      if (existing.contains('chats_cache_box')) {
        await _migrateChatsBox(expectedChatCount);
      }
      if (existing.contains('contacts_cache_box')) {
        await _migrateSimpleListBox(
          boxName: 'contacts_cache_box',
          sourceKey: 'list',
          kind: NiosCacheKind.contacts,
          targetKey: 'list',
        );
      }
      if (existing.contains('feed_cache_box')) {
        await _migrateSimpleListBox(
          boxName: 'feed_cache_box',
          sourceKey: 'feed',
          kind: NiosCacheKind.feed,
          targetKey: 'feed',
        );
      }
      if (existing.contains('stickers_cache_box')) {
        await _migrateSimpleListBox(
          boxName: 'stickers_cache_box',
          sourceKey: 'sets',
          kind: NiosCacheKind.stickers,
          targetKey: 'sets',
        );
      }
      if (existing.contains('profiles_cache_box')) {
        await _migrateProfilesBox();
      }
      if (existing.contains('chat_shared_media_v1')) {
        await _migrateMediaBox();
      }

      SecretKey? legacyKey;
      if (existing.contains('enc_messages_v1') ||
          existing.contains('enc_sender_plaintext_v2') ||
          existing.contains('enc_history_archive_v1')) {
        final rawKey =
            legacyKeyOverride ?? await NiosCoreStorageService.loadOrCreateStorageKey();
        legacyKey = SecretKey(rawKey);
      }

      if (legacyKey != null) {
        if (existing.contains('enc_sender_plaintext_v2')) {
          await _migrateSenderPlaintexts(legacyKey);
        }
        if (existing.contains('enc_messages_v1')) {
          await _migrateLegacyMessageSnapshots(legacyKey);
        }
        if (existing.contains('enc_history_archive_v1')) {
          await _migrateHistoryArchive(legacyKey, uniqueVisibleMessages);
        }
      }

      final stats = await NiosStorage.stats();
      if (stats.chatCount < expectedChatCount.length ||
          stats.messageCount < uniqueVisibleMessages.length) {
        debugPrint(
          '[HiveToNiosMigrator] verification mismatch: '
          'chats=${stats.chatCount}/${expectedChatCount.length}, '
          'msgs=${stats.messageCount}/${uniqueVisibleMessages.length}',
        );
        return false;
      }

      await NiosStorage.setMetaFlag(_migrationMetaKey, true);
      return true;
    } catch (error, stack) {
      debugPrint('[HiveToNiosMigrator] migration skipped/retrying: $error\n$stack');
      return false;
    }
  }

  static Future<void> _migrateChatsBox(Set<(int, int)> expectedChatKeys) async {
    final box = await Hive.openBox<List<dynamic>>('chats_cache_box');
    for (final rawKey in box.keys) {
      final key = '$rawKey';
      int? accountId;
      if (key == 'list') {
        accountId = 0;
      } else if (key.startsWith('account:')) {
        accountId = int.tryParse(key.substring('account:'.length));
      }
      if (accountId == null) continue;
      final rawList = box.get(rawKey);
      if (rawList == null) continue;

      final rows = <NiosChatRowInput>[];
      for (var i = 0; i < rawList.length; i++) {
        final item = rawList[i];
        if (item is! Map) continue;
        final normalized = _normalizeJsonMap(item);
        final chatId = (normalized['id'] as num?)?.toInt();
        if (chatId == null) continue;
        final lastMsg = normalized['last_message'];
        var lastActivityMs = 0;
        if (lastMsg is Map) {
          final sentRaw = (lastMsg['sent_at'] ?? lastMsg['created_at'])?.toString();
          if (sentRaw != null) {
            lastActivityMs =
                DateTime.tryParse(sentRaw)?.toUtc().millisecondsSinceEpoch ?? 0;
          }
        }
        rows.add(
          NiosChatRowInput(
            chatId: chatId,
            sortOrder: i,
            isSecret: normalized['is_secret'] == true,
            isPinned: normalized['pinned_at'] != null,
            lastActivityMs: lastActivityMs,
            payloadJson: jsonEncode(normalized),
          ),
        );
      }
      await NiosStorage.saveChats(accountId, rows);
      for (final row in rows) {
        expectedChatKeys.add((accountId, row.chatId));
      }
    }
  }

  static Future<void> _migrateSimpleListBox({
    required String boxName,
    required String sourceKey,
    required NiosCacheKind kind,
    required String targetKey,
  }) async {
    final box = await Hive.openBox<List<dynamic>>(boxName);
    final raw = box.get(sourceKey);
    if (raw == null) return;
    final maps = raw.whereType<Map>().map(_normalizeJsonMap).toList();
    await NiosStorage.putKv(
      accountId: 0,
      kind: kind,
      entryKey: targetKey,
      value: jsonEncode(maps),
    );
  }

  static Future<void> _migrateProfilesBox() async {
    final box = await Hive.openBox<Map<dynamic, dynamic>>('profiles_cache_box');
    for (final rawKey in box.keys) {
      final raw = box.get(rawKey);
      if (raw == null) continue;
      final normalized = _normalizeJsonMap(raw);
      await NiosStorage.putKv(
        accountId: 0,
        kind: NiosCacheKind.profiles,
        entryKey: '$rawKey',
        value: jsonEncode(normalized),
      );
    }
  }

  static Future<void> _migrateMediaBox() async {
    final box = await Hive.openBox<List<dynamic>>('chat_shared_media_v1');
    for (final rawKey in box.keys) {
      final raw = box.get(rawKey);
      if (raw == null) continue;
      final maps = raw.whereType<Map>().map(_normalizeJsonMap).toList();
      await NiosStorage.putKv(
        accountId: 0,
        kind: NiosCacheKind.chatMedia,
        entryKey: '$rawKey',
        value: jsonEncode(maps),
      );
    }
  }

  static Future<void> _migrateSenderPlaintexts(SecretKey key) async {
    final box = await Hive.openBox<String>('enc_sender_plaintext_v2');
    final aes = AesGcm.with256bits();
    for (final rawKey in box.keys) {
      final entryKey = '$rawKey';
      final encoded = box.get(rawKey);
      if (encoded == null) continue;
      try {
        final plainBytes = await _decryptAesBlob(
          aes: aes,
          key: key,
          base64Value: encoded,
          aad: utf8.encode('NiosMess/sender-cache/2:$entryKey'),
        );
        final parts = entryKey.split('_');
        final accountId = int.tryParse(parts.first) ?? 0;
        await NiosStorage.putKv(
          accountId: accountId,
          kind: NiosCacheKind.senderPlaintexts,
          entryKey: entryKey,
          value: utf8.decode(plainBytes),
        );
      } catch (_) {
        // Corrupt individual entry should not abort the rest of the migration.
      }
    }
  }

  static Future<void> _migrateLegacyMessageSnapshots(SecretKey key) async {
    final box = await Hive.openBox<String>('enc_messages_v1');
    final aes = AesGcm.with256bits();
    for (final rawKey in box.keys) {
      final entryKey = '$rawKey';
      final encoded = box.get(rawKey);
      if (encoded == null) continue;
      try {
        final plainBytes = await _decryptAesBlob(
          aes: aes,
          key: key,
          base64Value: encoded,
        );
        final accountId = entryKey.contains('_')
            ? (int.tryParse(entryKey.split('_').first) ?? 0)
            : 0;
        await NiosStorage.putKv(
          accountId: accountId,
          kind: NiosCacheKind.legacyMessages,
          entryKey: entryKey,
          value: utf8.decode(plainBytes),
        );
      } catch (_) {
        // Corrupt legacy snapshot skipped safely.
      }
    }
  }

  static Future<void> _migrateHistoryArchive(
    SecretKey key,
    Set<String> uniqueVisibleMessages,
  ) async {
    final box = await Hive.openLazyBox<String>('enc_history_archive_v1');
    final aes = AesGcm.with256bits();
    final grouped = <(int, int), List<NiosMessageRecordInput>>{};
    final watermarkPairs = <(int, int), Map<int, int>>{};
    final anchors = <(int, int), NiosScrollAnchor>{};

    for (final rawKey in box.keys) {
      final k = '$rawKey';
      if (k.startsWith('m:')) {
        final parts = k.split(':');
        if (parts.length < 7) continue;
        final accountId = int.tryParse(parts[1]);
        final chatId = int.tryParse(parts[2]);
        final msgId = int.tryParse(parts.last);
        if (accountId == null || chatId == null || msgId == null) continue;
        // Verify committed identity pointer (`i:`) so orphaned crash rows are ignored.
        if (await box.get('i:$accountId:$chatId:$msgId') != k) continue;
        final encoded = await box.get(k);
        if (encoded == null) continue;
        try {
          final plainBytes = await _decryptAesBlob(
            aes: aes,
            key: key,
            base64Value: encoded,
            aad: utf8.encode(k),
          );
          final map = _normalizeJsonMap(
            jsonDecode(utf8.decode(plainBytes)) as Map,
          );
          final msg = ApiMessage.fromJson(map);
          final logicalId = msg.clientMessageId ??
              (msg.id < 0 ? 'normal:$accountId:$chatId:${msg.id}' : null);
          if (logicalId != null) {
            final pointer = await box.get('c:$accountId:$chatId:$logicalId');
            if (pointer != k) continue;
          }
          grouped.putIfAbsent((accountId, chatId), () => <NiosMessageRecordInput>[]).add(
                NiosMessageRecordInput(
                  msgId: msg.id,
                  clientMsgId: logicalId,
                  senderId: msg.senderId,
                  sentMicros: msg.resolvedSentAt.toUtc().microsecondsSinceEpoch,
                  isPending: msg.id < 0 || msg.isSending,
                  isDeleted: msg.isDeleted,
                  expiresAtMs: msg.expiresAt?.toUtc().millisecondsSinceEpoch,
                  searchText: buildMessageSearchText(msg),
                  payloadJson: jsonEncode({
                    ...msg.toJson(),
                    'sent_at': msg.sentAt.toUtc().toIso8601String(),
                    'client_message_id': ?logicalId,
                  }),
                ),
              );
        } catch (_) {
          // Skip malformed message row while preserving the rest of the archive.
        }
      } else if (k.startsWith('a:')) {
        final parts = k.split(':');
        if (parts.length != 3) continue;
        final accountId = int.tryParse(parts[1]);
        final chatId = int.tryParse(parts[2]);
        if (accountId == null || chatId == null) continue;
        final encoded = await box.get(k);
        if (encoded == null) continue;
        try {
          final plainBytes = await _decryptAesBlob(
            aes: aes,
            key: key,
            base64Value: encoded,
            aad: utf8.encode(k),
          );
          final parsed = ChatHistoryAnchor.fromJson(
            _normalizeJsonMap(jsonDecode(utf8.decode(plainBytes)) as Map),
          );
          if (parsed != null) {
            anchors[(accountId, chatId)] = NiosScrollAnchor(
              messageId: parsed.messageId,
              fraction: parsed.fraction,
              followingLatest: parsed.followingLatest,
            );
          }
        } catch (_) {}
      } else if (k.startsWith('r:')) {
        final parts = k.split(':');
        if (parts.length != 3) continue;
        final accountId = int.tryParse(parts[1]);
        final chatId = int.tryParse(parts[2]);
        if (accountId == null || chatId == null) continue;
        final raw = await box.get(k);
        if (raw == null) continue;
        try {
          final map = jsonDecode(raw) as Map;
          final parsed = <int, int>{};
          map.forEach((dynamic rk, dynamic rv) {
            final rid = int.tryParse('$rk');
            final high = rv is int ? rv : (rv is num ? rv.toInt() : null);
            if (rid != null && high != null) parsed[rid] = high;
          });
          if (parsed.isNotEmpty) watermarkPairs[(accountId, chatId)] = parsed;
        } catch (_) {}
      }
    }

    for (final entry in grouped.entries) {
      final (accountId, chatId) = entry.key;
      final rows = entry.value;
      const chunkSize = 500;
      for (var i = 0; i < rows.length; i += chunkSize) {
        final end = (i + chunkSize).clamp(0, rows.length);
        await NiosStorage.writeMessages(
          accountId: accountId,
          chatId: chatId,
          messages: rows.sublist(i, end),
        );
      }
      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      for (final row in rows) {
        if (!row.isDeleted &&
            (row.expiresAtMs == null || row.expiresAtMs! > nowMs)) {
          final logicalKey = row.clientMsgId ?? '${row.msgId}';
          uniqueVisibleMessages.add('$accountId:$chatId:$logicalKey');
        }
      }
    }

    for (final entry in anchors.entries) {
      await NiosStorage.writeScrollAnchor(
        accountId: entry.key.$1,
        chatId: entry.key.$2,
        anchor: entry.value,
      );
    }

    for (final entry in watermarkPairs.entries) {
      for (final readerEntry in entry.value.entries) {
        await NiosStorage.markReadBy(
          accountId: entry.key.$1,
          chatId: entry.key.$2,
          readerId: readerEntry.key,
          upToMsgId: readerEntry.value,
        );
      }
    }
  }

  /// Extracts clean searchable text for local blind-index indexing in `nios_core`.
  static String buildMessageSearchText(ApiMessage message) {
    if (message.isE2ee && !message.isDecrypted && message.content.isEmpty) {
      return '';
    }
    final parts = <String>[
      if (message.content.isNotEmpty) messagePreviewText(message.content),
      if (message.mediaName != null && message.mediaName!.trim().isNotEmpty)
        message.mediaName!.trim(),
      if (message.senderDisplayName.trim().isNotEmpty)
        message.senderDisplayName.trim(),
      if (message.senderUsername.trim().isNotEmpty)
        message.senderUsername.trim(),
    ];
    return parts.join(' ');
  }

  static Future<List<int>> _decryptAesBlob({
    required AesGcm aes,
    required SecretKey key,
    required String base64Value,
    List<int> aad = const <int>[],
  }) async {
    final data = base64Decode(base64Value);
    if (data.length < 28) throw const FormatException('archive_blob_short');
    return aes.decrypt(
      SecretBox(
        data.sublist(12, data.length - 16),
        nonce: data.sublist(0, 12),
        mac: Mac(data.sublist(data.length - 16)),
      ),
      secretKey: key,
      aad: aad,
    );
  }

  static Map<String, dynamic> _normalizeJsonMap(Map<dynamic, dynamic> raw) {
    final out = <String, dynamic>{};
    raw.forEach((dynamic k, dynamic v) {
      out['$k'] = _normalizeJsonValue(v);
    });
    return out;
  }

  static dynamic _normalizeJsonValue(dynamic v) {
    if (v is Map) return _normalizeJsonMap(v);
    if (v is List) return v.map(_normalizeJsonValue).toList(growable: false);
    return v;
  }
}
