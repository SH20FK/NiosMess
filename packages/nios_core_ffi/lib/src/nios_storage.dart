import 'dart:async';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'nios_core.dart';
import 'rust/api/storage.dart' as rust_storage;

typedef NiosCacheKind = rust_storage.ApiCacheKind;

PlatformInt64 _i64(int value) => PlatformInt64Util.from(value);
PlatformInt64? _i64OrNull(int? value) =>
    value == null ? null : PlatformInt64Util.from(value);

class NiosChatRowInput {
  final int chatId;
  final int sortOrder;
  final bool isSecret;
  final bool isPinned;
  final int lastActivityMs;
  final String payloadJson;

  const NiosChatRowInput({
    required this.chatId,
    required this.sortOrder,
    required this.isSecret,
    required this.isPinned,
    required this.lastActivityMs,
    required this.payloadJson,
  });

  rust_storage.ApiChatRowInput _toApi() => rust_storage.ApiChatRowInput(
        chatId: _i64(chatId),
        sortOrder: _i64(sortOrder),
        isSecret: isSecret,
        isPinned: isPinned,
        lastActivityMs: _i64(lastActivityMs),
        payloadJson: payloadJson,
      );
}

class NiosMessageRecordInput {
  final int msgId;
  final String? clientMsgId;
  final int senderId;
  final int sentMicros;
  final bool isPending;
  final bool isDeleted;
  final int? expiresAtMs;
  final String searchText;
  final String payloadJson;

  const NiosMessageRecordInput({
    required this.msgId,
    this.clientMsgId,
    required this.senderId,
    required this.sentMicros,
    required this.isPending,
    required this.isDeleted,
    this.expiresAtMs,
    required this.searchText,
    required this.payloadJson,
  });

  rust_storage.ApiMessageRecordInput _toApi() =>
      rust_storage.ApiMessageRecordInput(
        msgId: _i64(msgId),
        clientMsgId: clientMsgId,
        senderId: _i64(senderId),
        sentMicros: _i64(sentMicros),
        isPending: isPending,
        isDeleted: isDeleted,
        expiresAtMs: _i64OrNull(expiresAtMs),
        searchText: searchText,
        payloadJson: payloadJson,
      );
}

class NiosMessageRow {
  final int msgId;
  final int senderId;
  final String payloadJson;
  final bool readByWatermark;
  final String orderKey;

  const NiosMessageRow({
    required this.msgId,
    required this.senderId,
    required this.payloadJson,
    required this.readByWatermark,
    required this.orderKey,
  });

  factory NiosMessageRow._fromApi(rust_storage.ApiMessageRow api) =>
      NiosMessageRow(
        msgId: api.msgId.toInt(),
        senderId: api.senderId.toInt(),
        payloadJson: api.payloadJson,
        readByWatermark: api.readByWatermark,
        orderKey: api.orderKey,
      );
}

class NiosScrollAnchor {
  final int messageId;
  final double fraction;
  final bool followingLatest;

  const NiosScrollAnchor({
    required this.messageId,
    required this.fraction,
    required this.followingLatest,
  });

  factory NiosScrollAnchor._fromApi(rust_storage.ApiScrollAnchor api) =>
      NiosScrollAnchor(
        messageId: api.messageId.toInt(),
        fraction: api.fraction,
        followingLatest: api.followingLatest,
      );

  rust_storage.ApiScrollAnchor _toApi() => rust_storage.ApiScrollAnchor(
        messageId: _i64(messageId),
        fraction: fraction,
        followingLatest: followingLatest,
      );
}

class NiosWindowBounds {
  final int storedCount;
  final int highestServerId;
  final String? firstOrderKey;
  final String? lastOrderKey;

  const NiosWindowBounds({
    this.storedCount = 0,
    this.highestServerId = 0,
    this.firstOrderKey,
    this.lastOrderKey,
  });

  factory NiosWindowBounds._fromApi(rust_storage.ApiWindowBounds api) =>
      NiosWindowBounds(
        storedCount: api.storedCount.toInt(),
        highestServerId: api.highestServerId.toInt(),
        firstOrderKey: api.firstOrderKey,
        lastOrderKey: api.lastOrderKey,
      );
}

class NiosHistoryPage {
  final List<NiosMessageRow> messages;
  final NiosWindowBounds bounds;

  const NiosHistoryPage({required this.messages, required this.bounds});

  factory NiosHistoryPage._fromApi(rust_storage.ApiHistoryPage api) =>
      NiosHistoryPage(
        messages: api.messages
            .map(NiosMessageRow._fromApi)
            .toList(growable: false),
        bounds: NiosWindowBounds._fromApi(api.bounds),
      );
}

class NiosSearchHit {
  final int chatId;
  final int msgId;
  final int sentMicros;
  final String payloadJson;

  const NiosSearchHit({
    required this.chatId,
    required this.msgId,
    required this.sentMicros,
    required this.payloadJson,
  });

  factory NiosSearchHit._fromApi(rust_storage.ApiSearchHit api) =>
      NiosSearchHit(
        chatId: api.chatId.toInt(),
        msgId: api.msgId.toInt(),
        sentMicros: api.sentMicros.toInt(),
        payloadJson: api.payloadJson,
      );
}

class NiosDraftEntry {
  final int chatId;
  final String text;
  final int updatedMs;

  const NiosDraftEntry({
    required this.chatId,
    required this.text,
    required this.updatedMs,
  });

  factory NiosDraftEntry._fromApi(rust_storage.ApiDraftEntry api) =>
      NiosDraftEntry(
        chatId: api.chatId.toInt(),
        text: api.text,
        updatedMs: api.updatedMs.toInt(),
      );
}

class NiosKvEntry {
  final String entryKey;
  final String value;
  final int updatedMs;

  const NiosKvEntry({
    required this.entryKey,
    required this.value,
    required this.updatedMs,
  });

  factory NiosKvEntry._fromApi(rust_storage.ApiKvEntry api) => NiosKvEntry(
        entryKey: api.entryKey,
        value: api.value,
        updatedMs: api.updatedMs.toInt(),
      );
}

class NiosStorageStats {
  final String backend;
  final int schemaVersion;
  final String dbPath;
  final int messageCount;
  final int chatCount;
  final int searchTokenCount;
  final bool hiveMigratedV1;

  const NiosStorageStats({
    required this.backend,
    required this.schemaVersion,
    required this.dbPath,
    required this.messageCount,
    required this.chatCount,
    required this.searchTokenCount,
    required this.hiveMigratedV1,
  });

  factory NiosStorageStats._fromApi(rust_storage.ApiStorageStats api) =>
      NiosStorageStats(
        backend: api.backend,
        schemaVersion: api.schemaVersion,
        dbPath: api.dbPath,
        messageCount: api.messageCount.toInt(),
        chatCount: api.chatCount.toInt(),
        searchTokenCount: api.searchTokenCount.toInt(),
        hiveMigratedV1: api.hiveMigratedV1,
      );
}

/// High-level encrypted local storage facade backed by `nios_core`:
/// - Native (`Android`, `Windows`, `Linux`, `macOS`, `iOS`): SQLite WAL + blind-index search.
/// - Web-2 (`wasm32`): IndexedDB (`rexie`) + synchronous warm mirror without COOP/COEP.
class NiosStorage {
  const NiosStorage._();

  static Future<NiosStorageStats>? _pendingOpen;

  /// True after `nios_core` native/Web-2 runtime is loaded AND storage DB is opened.
  static bool get isOpen =>
      NiosCore.isInitialized && rust_storage.storageIsOpen();

  static Future<NiosStorageStats> open({
    required String dbPath,
    required Uint8List keyBytes,
  }) {
    final inFlight = _pendingOpen;
    if (inFlight != null) return inFlight;
    final completer = Completer<NiosStorageStats>();
    _pendingOpen = completer.future;
    () async {
      try {
        if (!NiosCore.isInitialized) {
          await NiosCore.init(requireNative: true);
        }
        final stats = await rust_storage.storageOpen(
          dbPath: dbPath,
          keyBytes: keyBytes,
        );
        completer.complete(NiosStorageStats._fromApi(stats));
      } catch (error, stack) {
        completer.completeError(error, stack);
      } finally {
        _pendingOpen = null;
      }
    }();
    return completer.future;
  }

  static Future<void> close() async {
    if (!NiosCore.isInitialized) return;
    await rust_storage.storageClose();
  }

  static Future<NiosStorageStats> stats() async =>
      NiosStorageStats._fromApi(await rust_storage.storageStats());

  static Future<bool> getMetaFlag(String key) =>
      rust_storage.storageGetMetaFlag(key: key);

  static Future<void> setMetaFlag(String key, bool value) =>
      rust_storage.storageSetMetaFlag(key: key, value: value);

  static int accountGeneration(int accountId) =>
      rust_storage.storageAccountGeneration(accountId: _i64(accountId)).toInt();

  static int clearEpoch() => rust_storage.storageClearEpoch().toInt();

  static Future<void> saveChats(
    int accountId,
    List<NiosChatRowInput> rows, {
    int? expectedAccountGen,
    int? expectedClearEpoch,
  }) =>
      rust_storage.storageSaveChats(
        accountId: _i64(accountId),
        rows: rows.map((r) => r._toApi()).toList(growable: false),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
        expectedClearEpoch: _i64OrNull(expectedClearEpoch),
      );

  static List<String> getChatsSync(int accountId, {int? limit}) =>
      rust_storage.storageGetChatsSync(accountId: _i64(accountId), limit: limit);

  static Future<List<String>> getChats(int accountId, {int? limit}) =>
      rust_storage.storageGetChats(accountId: _i64(accountId), limit: limit);

  static Future<void> putKv({
    required int accountId,
    required NiosCacheKind kind,
    required String entryKey,
    required String value,
    int? updatedMs,
    int? expectedAccountGen,
    int? expectedClearEpoch,
  }) =>
      rust_storage.storagePutKv(
        accountId: _i64(accountId),
        kind: kind,
        entryKey: entryKey,
        value: value,
        updatedMs: _i64(
          updatedMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
        expectedClearEpoch: _i64OrNull(expectedClearEpoch),
      );

  static String? getKvSync({
    required int accountId,
    required NiosCacheKind kind,
    required String entryKey,
  }) =>
      rust_storage.storageGetKvSync(
        accountId: _i64(accountId),
        kind: kind,
        entryKey: entryKey,
      );

  static Future<String?> getKv({
    required int accountId,
    required NiosCacheKind kind,
    required String entryKey,
  }) =>
      rust_storage.storageGetKv(
        accountId: _i64(accountId),
        kind: kind,
        entryKey: entryKey,
      );

  static Future<List<NiosKvEntry>> listKvPrefix({
    required int accountId,
    required NiosCacheKind kind,
    required String prefix,
  }) async {
    final rows = await rust_storage.storageListKvPrefix(
      accountId: _i64(accountId),
      kind: kind,
      prefix: prefix,
    );
    return rows.map(NiosKvEntry._fromApi).toList(growable: false);
  }

  static Future<void> deleteKv({
    required int accountId,
    required NiosCacheKind kind,
    required String entryKey,
  }) =>
      rust_storage.storageDeleteKv(
        accountId: _i64(accountId),
        kind: kind,
        entryKey: entryKey,
      );

  static Future<NiosWindowBounds> writeMessages({
    required int accountId,
    required int chatId,
    required List<NiosMessageRecordInput> messages,
    Iterable<int> removeIds = const <int>[],
    int? nowMs,
    int? expectedAccountGen,
  }) async =>
      NiosWindowBounds._fromApi(
        await rust_storage.storageWriteMessages(
          accountId: _i64(accountId),
          chatId: _i64(chatId),
          messages: messages.map((m) => m._toApi()).toList(growable: false),
          removeIds: Int64List.fromList(removeIds.toList(growable: false)),
          nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
          expectedAccountGen: _i64OrNull(expectedAccountGen),
        ),
      );

  static Future<NiosHistoryPage> readHistory({
    required int accountId,
    required int chatId,
    int limit = 300,
    String? beforeOrderKey,
    String? afterOrderKey,
    int? nowMs,
    int? expectedAccountGen,
  }) async =>
      NiosHistoryPage._fromApi(
        await rust_storage.storageReadHistory(
          accountId: _i64(accountId),
          chatId: _i64(chatId),
          limit: limit,
          beforeOrderKey: beforeOrderKey,
          afterOrderKey: afterOrderKey,
          nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
          expectedAccountGen: _i64OrNull(expectedAccountGen),
        ),
      );

  static Future<NiosMessageRow?> getMessage({
    required int accountId,
    required int chatId,
    required int msgId,
    int? nowMs,
    int? expectedAccountGen,
  }) async {
    final row = await rust_storage.storageGetMessage(
      accountId: _i64(accountId),
      chatId: _i64(chatId),
      msgId: _i64(msgId),
      nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
      expectedAccountGen: _i64OrNull(expectedAccountGen),
    );
    return row == null ? null : NiosMessageRow._fromApi(row);
  }

  static bool containsMessageSync({
    required int accountId,
    required int chatId,
    required int msgId,
    int? nowMs,
    int? expectedAccountGen,
  }) =>
      rust_storage.storageContainsMessageSync(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
        msgId: _i64(msgId),
        nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
      );

  static Future<NiosWindowBounds> windowBounds({
    required int accountId,
    required int chatId,
    int? nowMs,
  }) async =>
      NiosWindowBounds._fromApi(
        await rust_storage.storageWindowBounds(
          accountId: _i64(accountId),
          chatId: _i64(chatId),
          nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
        ),
      );

  static Future<void> markReadBy({
    required int accountId,
    required int chatId,
    required int readerId,
    int? upToMsgId,
    int? expectedAccountGen,
  }) =>
      rust_storage.storageMarkReadBy(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
        readerId: _i64(readerId),
        upToMsgId: _i64OrNull(upToMsgId),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
      );

  static Future<NiosScrollAnchor?> readScrollAnchor({
    required int accountId,
    required int chatId,
    int? expectedAccountGen,
  }) async {
    final anchor = await rust_storage.storageReadScrollAnchor(
      accountId: _i64(accountId),
      chatId: _i64(chatId),
      expectedAccountGen: _i64OrNull(expectedAccountGen),
    );
    return anchor == null ? null : NiosScrollAnchor._fromApi(anchor);
  }

  static Future<void> writeScrollAnchor({
    required int accountId,
    required int chatId,
    NiosScrollAnchor? anchor,
    int? expectedAccountGen,
  }) =>
      rust_storage.storageWriteScrollAnchor(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
        anchor: anchor?._toApi(),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
      );

  static Future<List<NiosSearchHit>> searchMessages({
    required int accountId,
    required String query,
    int? chatIdFilter,
    int limit = 30,
    int? nowMs,
    int? expectedAccountGen,
  }) async {
    final hits = await rust_storage.storageSearchMessages(
      accountId: _i64(accountId),
      query: query,
      chatIdFilter: _i64OrNull(chatIdFilter),
      limit: limit,
      nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
      expectedAccountGen: _i64OrNull(expectedAccountGen),
    );
    return hits.map(NiosSearchHit._fromApi).toList(growable: false);
  }

  static Future<NiosFacetCounts> getFacetCounts({
    required int accountId,
    required int chatId,
    int? expectedAccountGen,
  }) async {
    final api = await rust_storage.storageGetFacetCounts(
      accountId: _i64(accountId),
      chatId: _i64(chatId),
      expectedAccountGen: _i64OrNull(expectedAccountGen),
    );
    return NiosFacetCounts._fromApi(api);
  }

  static Future<List<NiosFacetHit>> queryFacets({
    required int accountId,
    required int chatId,
    required int filterMask,
    int? cursorMsgId,
    int limit = 50,
    int? nowMs,
    int? expectedAccountGen,
  }) async {
    final hits = await rust_storage.storageQueryFacets(
      accountId: _i64(accountId),
      chatId: _i64(chatId),
      filterMask: filterMask,
      cursorMsgId: _i64OrNull(cursorMsgId),
      limit: limit,
      nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
      expectedAccountGen: _i64OrNull(expectedAccountGen),
    );
    return hits.map(NiosFacetHit._fromApi).toList(growable: false);
  }

  static Future<int> backfillFacetsStep({
    required int accountId,
    int? chatIdFilter,
    int maxBatch = 64,
    int? nowMs,
    int? expectedAccountGen,
  }) =>
      rust_storage.storageBackfillFacetsStep(
        accountId: _i64(accountId),
        chatIdFilter: _i64OrNull(chatIdFilter),
        maxBatch: maxBatch,
        nowMs: _i64(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
      );

  static String orderKey({
    required int accountId,
    required int chatId,
    required int sentMicros,
    required bool isPending,
    required int msgId,
  }) =>
      rust_storage.storageOrderKey(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
        sentMicros: _i64(sentMicros),
        isPending: isPending,
        msgId: _i64(msgId),
      );

  static Future<String?> getDraft(int accountId, int chatId) =>
      rust_storage.storageGetDraft(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
      );

  static Future<void> setDraft(
    int accountId,
    int chatId,
    String text, {
    int? updatedMs,
    int? expectedAccountGen,
  }) =>
      rust_storage.storageSetDraft(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
        text: text,
        updatedMs: _i64(
          updatedMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
      );

  static Future<bool> compareAndSetDraft(
    int accountId,
    int chatId,
    String expected,
    String replacement, {
    int? updatedMs,
    int? expectedAccountGen,
  }) =>
      rust_storage.storageCompareAndSetDraft(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
        expected: expected,
        replacement: replacement,
        updatedMs: _i64(
          updatedMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
        ),
        expectedAccountGen: _i64OrNull(expectedAccountGen),
      );

  static Future<List<NiosDraftEntry>> listDrafts(int accountId) async {
    final rows = await rust_storage.storageListDrafts(
      accountId: _i64(accountId),
    );
    return rows.map(NiosDraftEntry._fromApi).toList(growable: false);
  }

  static Future<void> purgeChat(int accountId, int chatId) =>
      rust_storage.storagePurgeChat(
        accountId: _i64(accountId),
        chatId: _i64(chatId),
      );

  static Future<int> eraseAccount(int accountId) async =>
      (await rust_storage.storageEraseAccount(accountId: _i64(accountId)))
          .toInt();

  static Future<int> clearPublicCaches() async =>
      (await rust_storage.storageClearPublicCaches()).toInt();

  static Future<void> clearChatMediaCache() =>
      rust_storage.storageClearChatMediaCache();

  static Future<void> clearLegacyMessagesCache() =>
      rust_storage.storageClearLegacyMessagesCache();
}

/// Bitmask constants matching `crates/nios_core/src/storage/fact_extractor.rs`.
abstract final class NiosFacetMask {
  static const int date = 1 << 0;
  static const int amount = 1 << 1;
  static const int link = 1 << 2;
}

final class NiosFacetCounts {
  const NiosFacetCounts({
    required this.linkCount,
    required this.amountCount,
    required this.dateCount,
    required this.totalIndexed,
  });

  factory NiosFacetCounts._fromApi(rust_storage.ApiFacetCounts api) {
    return NiosFacetCounts(
      linkCount: api.linkCount,
      amountCount: api.amountCount,
      dateCount: api.dateCount,
      totalIndexed: api.totalIndexed,
    );
  }

  final int linkCount;
  final int amountCount;
  final int dateCount;
  final int totalIndexed;
}

final class NiosFacetHit {
  const NiosFacetHit({
    required this.chatId,
    required this.msgId,
    required this.sentMicros,
    required this.facetMask,
    required this.factKind,
    required this.normVersion,
    required this.normDisplay,
    required this.payloadJson,
  });

  factory NiosFacetHit._fromApi(rust_storage.ApiFacetHit api) {
    return NiosFacetHit(
      chatId: api.chatId.toInt(),
      msgId: api.msgId.toInt(),
      sentMicros: api.sentMicros.toInt(),
      facetMask: api.facetMask,
      factKind: api.factKind,
      normVersion: api.normVersion,
      normDisplay: api.normDisplay,
      payloadJson: api.payloadJson,
    );
  }

  final int chatId;
  final int msgId;
  final int sentMicros;
  final int facetMask;
  final int factKind;
  final int normVersion;
  final String normDisplay;
  final String payloadJson;
}
