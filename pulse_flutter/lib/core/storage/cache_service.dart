import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/storage/hive_bootstrap.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/post_model.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/models/api/sticker_model.dart';

class CacheService {
  const CacheService();

  static const String _chatsBoxName = 'chats_cache_box';
  static const String _contactsBoxName = 'contacts_cache_box';
  static const String _profilesBoxName = 'profiles_cache_box';
  static const String _feedBoxName = 'feed_cache_box';
  static const String _stickersBoxName = 'stickers_cache_box';
  static Future<void>? _initialization;
  static int _generation = 0;

  static int get _clearEpoch =>
      NiosStorage.isOpen ? NiosStorage.clearEpoch() : 0;

  Future<Box<List<dynamic>>?> _ensureBox(String name) async {
    try {
      if (!Hive.isBoxOpen(name)) {
        await ensureInitialized();
      }
      if (Hive.isBoxOpen(name)) {
        return Hive.box<List<dynamic>>(name);
      }
      return null;
    } catch (e) {
      debugPrint('[CacheService] _ensureBox error: $e');
      return null;
    }
  }

  Future<Box<Map<dynamic, dynamic>>?> _ensureMapBox(String name) async {
    try {
      if (!Hive.isBoxOpen(name)) {
        await ensureInitialized();
      }
      if (Hive.isBoxOpen(name)) {
        return Hive.box<Map<dynamic, dynamic>>(name);
      }
      return null;
    } catch (e) {
      debugPrint('[CacheService] _ensureMapBox error: $e');
      return null;
    }
  }

  Future<void> ensureInitialized() {
    if (NiosStorage.isOpen) return Future<void>.value();
    return _initialization ??= _openBoxes().whenComplete(() {
      _initialization = null;
    });
  }

  Future<void> _openBoxes() async {
    await HiveBootstrap.ensureInitialized();
    await Future.wait([
      Hive.openBox<List<dynamic>>(_chatsBoxName),
      Hive.openBox<List<dynamic>>(_contactsBoxName),
      Hive.openBox<Map<dynamic, dynamic>>(_profilesBoxName),
      Hive.openBox<List<dynamic>>(_feedBoxName),
      Hive.openBox<List<dynamic>>(_stickersBoxName),
    ]);
  }

  Future<void> saveProfile(ApiProfile profile) async {
    final generation = _generation;
    final clearEpoch = _clearEpoch;
    try {
      final Map<String, dynamic> json = profile.toJson();
      if (NiosStorage.isOpen) {
        final encoded = jsonEncode(json);
        if (profile.username.isNotEmpty) {
          await NiosStorage.putKv(
            accountId: 0,
            kind: NiosCacheKind.profiles,
            entryKey: profile.username.toLowerCase(),
            value: encoded,
            expectedClearEpoch: clearEpoch,
          );
        }
        if (profile.id > 0 && generation == _generation) {
          await NiosStorage.putKv(
            accountId: 0,
            kind: NiosCacheKind.profiles,
            entryKey: 'id_${profile.id}',
            value: encoded,
            expectedClearEpoch: clearEpoch,
          );
        }
        return;
      }

      final Box<Map<dynamic, dynamic>>? box = await _ensureMapBox(
        _profilesBoxName,
      );
      if (box == null || generation != _generation) return;
      if (profile.username.isNotEmpty) {
        await box.put(profile.username.toLowerCase(), json);
      }
      if (profile.id > 0 && generation == _generation) {
        await box.put('id_${profile.id}', json);
      }
    } catch (e) {
      debugPrint('[CacheService] Error saving profile: $e');
    }
  }

  ApiProfile? getCachedProfile(String username) {
    try {
      if (NiosStorage.isOpen) {
        final raw = NiosStorage.getKvSync(
          accountId: 0,
          kind: NiosCacheKind.profiles,
          entryKey: username.toLowerCase(),
        );
        if (raw == null) return null;
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return ApiProfile.fromJson(Map<String, dynamic>.from(decoded));
        }
        return null;
      }

      if (!Hive.isBoxOpen(_profilesBoxName)) return null;
      final Box<Map<dynamic, dynamic>> box = Hive.box<Map<dynamic, dynamic>>(
        _profilesBoxName,
      );
      final dynamic data = box.get(username.toLowerCase());
      if (data is Map) {
        return ApiProfile.fromJson(Map<String, dynamic>.from(data));
      }
      return null;
    } catch (e) {
      debugPrint('[CacheService] Error loading cached profile: $e');
      return null;
    }
  }

  ApiProfile? getCachedProfileById(int id) {
    try {
      if (NiosStorage.isOpen) {
        final raw = NiosStorage.getKvSync(
          accountId: 0,
          kind: NiosCacheKind.profiles,
          entryKey: 'id_$id',
        );
        if (raw == null) return null;
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return ApiProfile.fromJson(Map<String, dynamic>.from(decoded));
        }
        return null;
      }

      if (!Hive.isBoxOpen(_profilesBoxName)) return null;
      final Box<Map<dynamic, dynamic>> box = Hive.box<Map<dynamic, dynamic>>(
        _profilesBoxName,
      );
      final dynamic data = box.get('id_$id');
      if (data is Map) {
        return ApiProfile.fromJson(Map<String, dynamic>.from(data));
      }
      return null;
    } catch (e) {
      debugPrint('[CacheService] Error loading cached profile by id: $e');
      return null;
    }
  }

  static Map<String, dynamic> _sanitizeChatJson(ApiChatSummary e) {
    final data = e.toJson();
    if (e.isSecret) {
      data['last_message'] = null;
    } else if (e.lastMessage?.isE2ee == true) {
      // Persist the existing ciphertext envelope, not decrypted ordinary previews.
      data['last_message'] = {
        ...e.lastMessage!.toJson(),
        'content': '',
        'is_decrypted': false,
        'e2ee_file_key': null,
        'sticker': null,
        'reply_markup': null,
        'system_event': null,
        'system_event_type': null,
        'media_name': null,
        'media_size': null,
      };
    }
    return data;
  }

  Future<void> saveChats(List<ApiChatSummary> chats, {int? accountId}) async {
    final generation = _generation;
    final clearEpoch = _clearEpoch;
    try {
      if (NiosStorage.isOpen) {
        final rows = <NiosChatRowInput>[];
        for (var i = 0; i < chats.length; i++) {
          final chat = chats[i];
          rows.add(
            NiosChatRowInput(
              chatId: chat.id,
              sortOrder: i,
              isSecret: chat.isSecret,
              isPinned: chat.pinnedAt != null,
              lastActivityMs:
                  chat.lastMessage?.resolvedSentAt.millisecondsSinceEpoch ?? 0,
              payloadJson: jsonEncode(_sanitizeChatJson(chat)),
            ),
          );
        }
        if (generation != _generation) return;
        await NiosStorage.saveChats(
          accountId ?? 0,
          rows,
          expectedClearEpoch: clearEpoch,
        );
        return;
      }

      final Box<List<dynamic>>? box = await _ensureBox(_chatsBoxName);
      if (box == null || generation != _generation) return;
      final List<Map<String, dynamic>> jsonList =
          chats.map(_sanitizeChatJson).toList();
      if (generation != _generation) return;
      await box.put(accountId == null ? 'list' : 'account:$accountId', jsonList);
    } catch (e) {
      debugPrint('[CacheService] Error saving chats: $e');
    }
  }

  List<ApiChatSummary> _loadNiosChats({int? accountId, int? limit}) {
    final rawRows = NiosStorage.getChatsSync(accountId ?? 0, limit: limit);
    final out = <ApiChatSummary>[];
    for (final raw in rawRows) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        out.add(ApiChatSummary.fromJson(Map<String, dynamic>.from(decoded)));
      }
    }
    return out;
  }

  List<ApiChatSummary> getCachedChats({int? accountId}) {
    try {
      if (NiosStorage.isOpen) {
        return _loadNiosChats(accountId: accountId);
      }

      if (!Hive.isBoxOpen(_chatsBoxName)) return <ApiChatSummary>[];
      final Box<List<dynamic>> box = Hive.box<List<dynamic>>(_chatsBoxName);
      final List<dynamic>? list = box.get(
        accountId == null ? 'list' : 'account:$accountId',
      );
      if (list == null) return <ApiChatSummary>[];
      return list
          .whereType<Map>()
          .map((e) => ApiChatSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } catch (e) {
      debugPrint('[CacheService] Error loading cached chats: $e');
      return <ApiChatSummary>[];
    }
  }

  /// Fast first-page cold-start reader returning at most [limit] top chats.
  List<ApiChatSummary> getCachedChatsPage({int? accountId, int limit = 30}) {
    if (limit <= 0) return getCachedChats(accountId: accountId);
    try {
      if (NiosStorage.isOpen) {
        return _loadNiosChats(accountId: accountId, limit: limit);
      }
      final all = getCachedChats(accountId: accountId);
      return all.length > limit ? all.sublist(0, limit) : all;
    } catch (e) {
      debugPrint('[CacheService] Error loading cached chat page: $e');
      return <ApiChatSummary>[];
    }
  }

  /// Synchronous Zero-JSON chat-list snapshot backed by Rust `ui_row_blob`.
  List<NiosUiChatRow> getCachedChatsUiSync({int? accountId, int limit = 40}) {
    if (!NiosStorage.isOpen) return const <NiosUiChatRow>[];
    try {
      return NiosUiVm.getChatsUiSync(
        accountId ?? 0,
        limit: limit > 0 ? limit : null,
      );
    } catch (e) {
      debugPrint('[CacheService] Error loading Zero-JSON chats: $e');
      return const <NiosUiChatRow>[];
    }
  }

  Future<void> saveContacts(List<ApiChatSummary> contacts) async {
    final clearEpoch = _clearEpoch;
    try {
      final List<Map<String, dynamic>> jsonList = contacts
          .map((e) => e.toJson())
          .toList();
      if (NiosStorage.isOpen) {
        await NiosStorage.putKv(
          accountId: 0,
          kind: NiosCacheKind.contacts,
          entryKey: 'list',
          value: jsonEncode(jsonList),
          expectedClearEpoch: clearEpoch,
        );
        return;
      }

      final Box<List<dynamic>>? box = await _ensureBox(_contactsBoxName);
      if (box == null) return;
      await box.put('list', jsonList);
    } catch (e) {
      debugPrint('[CacheService] Error saving contacts: $e');
    }
  }

  List<ApiChatSummary> getCachedContacts() {
    try {
      if (NiosStorage.isOpen) {
        final raw = NiosStorage.getKvSync(
          accountId: 0,
          kind: NiosCacheKind.contacts,
          entryKey: 'list',
        );
        if (raw == null) return <ApiChatSummary>[];
        final list = jsonDecode(raw);
        if (list is! List) return <ApiChatSummary>[];
        return list
            .whereType<Map>()
            .map((e) => ApiChatSummary.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      }

      if (!Hive.isBoxOpen(_contactsBoxName)) return <ApiChatSummary>[];
      final Box<List<dynamic>> box = Hive.box<List<dynamic>>(_contactsBoxName);
      final List<dynamic>? list = box.get('list');
      if (list == null) return <ApiChatSummary>[];
      return list
          .whereType<Map>()
          .map((e) => ApiChatSummary.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } catch (e) {
      debugPrint('[CacheService] Error loading cached contacts: $e');
      return <ApiChatSummary>[];
    }
  }

  Future<void> saveFeed(List<NgPost> posts) async {
    final clearEpoch = _clearEpoch;
    try {
      final List<Map<String, dynamic>> jsonList = posts
          .take(60)
          .map((NgPost p) => p.toPublicCacheJson())
          .toList(growable: false);
      if (NiosStorage.isOpen) {
        await NiosStorage.putKv(
          accountId: 0,
          kind: NiosCacheKind.feed,
          entryKey: 'feed',
          value: jsonEncode(jsonList),
          expectedClearEpoch: clearEpoch,
        );
        return;
      }

      final Box<List<dynamic>>? box = await _ensureBox(_feedBoxName);
      if (box == null) return;
      await box.put('feed', jsonList);
    } catch (e) {
      debugPrint('[CacheService] Error saving feed: $e');
    }
  }

  List<NgPost> getCachedFeed() {
    try {
      final List<dynamic>? list;
      if (NiosStorage.isOpen) {
        final raw = NiosStorage.getKvSync(
          accountId: 0,
          kind: NiosCacheKind.feed,
          entryKey: 'feed',
        );
        list = raw == null ? null : (jsonDecode(raw) as List<dynamic>?);
      } else {
        if (!Hive.isBoxOpen(_feedBoxName)) return <NgPost>[];
        list = Hive.box<List<dynamic>>(_feedBoxName).get('feed');
      }
      if (list == null) return <NgPost>[];
      return list
          .whereType<Map>()
          .map((dynamic e) {
            final post = NgPost.fromJson(Map<String, dynamic>.from(e as Map));
            // Old shared cache entries can contain the previous account's flags.
            return NgPost.fromJson(post.toPublicCacheJson());
          })
          .toList(growable: false);
    } catch (e) {
      debugPrint('[CacheService] Error loading cached feed: $e');
      return <NgPost>[];
    }
  }

  Future<void> saveStickerSets(List<ApiStickerSet> sets) async {
    final clearEpoch = _clearEpoch;
    try {
      final List<Map<String, dynamic>> jsonList = sets
          .map((ApiStickerSet s) => s.toJson())
          .toList(growable: false);
      if (NiosStorage.isOpen) {
        await NiosStorage.putKv(
          accountId: 0,
          kind: NiosCacheKind.stickers,
          entryKey: 'sets',
          value: jsonEncode(jsonList),
          expectedClearEpoch: clearEpoch,
        );
        return;
      }

      final Box<List<dynamic>>? box = await _ensureBox(_stickersBoxName);
      if (box == null) return;
      await box.put('sets', jsonList);
    } catch (e) {
      debugPrint('[CacheService] Error saving sticker sets: $e');
    }
  }

  List<ApiStickerSet> getCachedStickerSets() {
    try {
      final List<dynamic>? list;
      if (NiosStorage.isOpen) {
        final raw = NiosStorage.getKvSync(
          accountId: 0,
          kind: NiosCacheKind.stickers,
          entryKey: 'sets',
        );
        list = raw == null ? null : (jsonDecode(raw) as List<dynamic>?);
      } else {
        if (!Hive.isBoxOpen(_stickersBoxName)) return <ApiStickerSet>[];
        list = Hive.box<List<dynamic>>(_stickersBoxName).get('sets');
      }
      if (list == null) return <ApiStickerSet>[];
      return list
          .whereType<Map>()
          .map(
            (dynamic e) =>
                ApiStickerSet.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(growable: false);
    } catch (e) {
      debugPrint('[CacheService] Error loading cached sticker sets: $e');
      return <ApiStickerSet>[];
    }
  }

  Future<void> clearAll() async {
    _generation++;
    try {
      if (NiosStorage.isOpen) {
        await NiosStorage.clearPublicCaches();
      }
      if (Hive.isBoxOpen('bluetooth_mesh_ciphertext_v1')) {
        await Hive.box<String>('bluetooth_mesh_ciphertext_v1').clear();
      }
      if (Hive.isBoxOpen(_chatsBoxName)) {
        await Hive.box<List<dynamic>>(_chatsBoxName).clear();
      }
      if (Hive.isBoxOpen(_contactsBoxName)) {
        await Hive.box<List<dynamic>>(_contactsBoxName).clear();
      }
      if (Hive.isBoxOpen(_profilesBoxName)) {
        await Hive.box<Map<dynamic, dynamic>>(_profilesBoxName).clear();
      }
      if (Hive.isBoxOpen(_feedBoxName)) {
        await Hive.box<List<dynamic>>(_feedBoxName).clear();
      }
      if (Hive.isBoxOpen(_stickersBoxName)) {
        await Hive.box<List<dynamic>>(_stickersBoxName).clear();
      }
    } catch (e) {
      debugPrint('[CacheService] Error clearing cache: $e');
    }
  }
}

final Provider<CacheService> cacheServiceProvider = Provider<CacheService>(
  (Ref ref) => const CacheService(),
);
