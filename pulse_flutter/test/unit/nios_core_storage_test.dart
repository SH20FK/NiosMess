import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/core/storage/cache_service.dart';
import 'package:pulse_flutter/core/storage/chat_history_anchor.dart';
import 'package:pulse_flutter/core/storage/chat_media_cache.dart';
import 'package:pulse_flutter/core/storage/encrypted_message_cache.dart';
import 'package:pulse_flutter/core/storage/hive_to_nios_migrator.dart';
import 'package:pulse_flutter/core/storage/nios_core_storage_service.dart';
import 'package:pulse_flutter/core/utils/draft_storage.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/models/api/search_models.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/niosgram_provider.dart';
import 'package:pulse_flutter/providers/search_provider.dart';
import 'package:pulse_flutter/repositories/search_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_io/io.dart';

Uint8List _testKey([int seed = 11]) => Uint8List.fromList(
  List<int>.generate(32, (index) => (index * 17 + seed) & 0xff),
);

ApiMessage _msg(
  int id, {
  int chatId = 700,
  int senderId = 7,
  String senderDisplayName = 'Alice',
  String senderUsername = 'alice',
  String content = 'hello world',
  String msgType = 'text',
  String? clientMessageId,
  String? mediaUrl,
  String? mediaType,
  String? mediaName,
  DateTime? sentAt,
  DateTime? expiresAt,
  bool isDeleted = false,
  bool isRead = false,
}) => ApiMessage(
  id: id,
  chatId: chatId,
  senderId: senderId,
  senderUsername: senderUsername,
  senderDisplayName: senderDisplayName,
  senderBadges: const [],
  content: content,
  msgType: msgType,
  replyToId: null,
  mediaUrl: mediaUrl,
  mediaType: mediaType,
  mediaName: mediaName,
  mediaSize: null,
  mediaDuration: null,
  commentsCount: 0,
  reactions: const {},
  sentAt: sentAt ?? DateTime.utc(2026, 6, 1, 12, 0, id.abs() % 60),
  editedAt: null,
  isDeleted: isDeleted,
  clientMessageId: clientMessageId,
  isSending: id < 0,
  expiresAt: expiresAt,
  isRead: isRead,
);

String _legacyOrderKey(int accountId, int chatId, ApiMessage message) {
  String number(int value) {
    final digits = value.abs().toString().padLeft(20, '0');
    return value >= 0
        ? '1$digits'
        : '0${digits.split('').map((d) => 9 - int.parse(d)).join()}';
  }

  final pending = message.id < 0 || message.isSending;
  return 'm:$accountId:$chatId:${number(message.resolvedSentAt.microsecondsSinceEpoch)}:'
      '${pending ? 1 : 0}:${number(pending ? message.id.abs() : message.id)}:${message.id}';
}

Future<String> _sealLegacyAes({
  required List<int> keyBytes,
  required List<int> plainBytes,
  List<int> aad = const <int>[],
}) async {
  final aes = AesGcm.with256bits();
  final box = await aes.encrypt(
    plainBytes,
    secretKey: SecretKey(keyBytes),
    aad: aad,
  );
  return base64Encode(<int>[...box.nonce, ...box.cipherText, ...box.mac.bytes]);
}

class _StubAuth extends AuthNotifier {
  _StubAuth(this._userId);

  final int _userId;

  @override
  AuthState build() => AuthState(
    hydrated: true,
    busy: false,
    pendingIdentifier: null,
    error: null,
    profile: null,
    session: AuthSession(
      accessToken: 'test-token',
      userId: _userId,
      username: 'tester',
      displayName: 'Tester',
    ),
  );
}

class _EmptyChats extends ChatsNotifier {
  @override
  Future<List<ApiChatSummary>> build() async => const <ApiChatSummary>[];
}

class _EmptyNiosgram extends NiosgramNotifier {
  @override
  Future<NiosgramState> build() async => const NiosgramState();
}

class _OfflineSearchRepo extends SearchRepository {
  _OfflineSearchRepo(super.ref);

  @override
  Future<ApiSearchResult> search(String query) async {
    throw StateError('offline');
  }
}

void main() {
  group('nios_core Phase 2 storage & offline search', () {
    late Directory tempDir;

    setUpAll(() async {
      final ready = await NiosCore.init(requireNative: true);
      expect(ready, isTrue);
    });

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('nios_storage_phase2_');
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      EncryptedMessageCache.resetMemoryForTesting();
      await NiosCoreStorageService.resetForTesting();
      await Hive.close();
      Hive.init('${tempDir.path}/hive');
    });

    tearDown(() async {
      EncryptedMessageCache.resetMemoryForTesting();
      await NiosCoreStorageService.resetForTesting();
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'non-destructive verified migration moves all 9 Hive boxes to encrypted nios_core',
      () async {
        final key = _testKey(31);
        const accountId = 7;
        const chatId = 700;

        // 1. Seed all legacy Hive boxes before opening nios_core.
        final chatsBox = await Hive.openBox<List<dynamic>>('chats_cache_box');
        await chatsBox.put('account:$accountId', [
          const ApiChatSummary(
            id: chatId,
            chatType: 'direct',
            name: 'Alice',
            username: 'alice',
            unreadCount: 2,
            membersCount: 2,
          ).toJson(),
          const ApiChatSummary(
            id: 701,
            chatType: 'group',
            name: 'Rust Guild',
            unreadCount: 0,
            membersCount: 15,
          ).toJson(),
        ]);

        final contactsBox = await Hive.openBox<List<dynamic>>(
          'contacts_cache_box',
        );
        await contactsBox.put('list', [
          const ApiProfile(
            id: 10,
            username: 'alice',
            displayName: 'Alice',
            bio: 'hi',
          ).toJson(),
        ]);

        final profilesBox = await Hive.openBox<Map<dynamic, dynamic>>(
          'profiles_cache_box',
        );
        const alice = ApiProfile(
          id: 10,
          username: 'alice',
          displayName: 'Alice',
          bio: 'Rustacean',
        );
        await profilesBox.put('alice', alice.toJson());
        await profilesBox.put('id_10', alice.toJson());

        final feedBox = await Hive.openBox<List<dynamic>>('feed_cache_box');
        await feedBox.put('feed', [
          {
            'id': 55,
            'content': 'Hello from migrated feed',
            'author': alice.toJson(),
            'created_at': '2026-06-01T12:00:00Z',
            'likes_count': 3,
            'dislikes_count': 0,
            'comments_count': 1,
          },
        ]);

        final stickersBox = await Hive.openBox<List<dynamic>>(
          'stickers_cache_box',
        );
        await stickersBox.put('sets', [
          {
            'id': 9,
            'name': 'ferris',
            'title': 'Ferris Pack',
            'is_public': true,
            'stickers': <dynamic>[],
          },
        ]);

        final mediaBox = await Hive.openBox<List<dynamic>>(
          'chat_shared_media_v1',
        );
        await mediaBox.put('chat_$chatId', [
          _msg(
            101,
            chatId: chatId,
            content: 'sunset',
            msgType: 'image',
            mediaUrl: '/media/sunset.png',
            mediaType: 'image/png',
            mediaName: 'sunset.png',
          ).toJson(),
        ]);

        final senderBox = await Hive.openBox<String>('enc_sender_plaintext_v2');
        await senderBox.put(
          '${accountId}_${chatId}_11',
          await _sealLegacyAes(
            keyBytes: key,
            plainBytes: utf8.encode('my outgoing secret'),
            aad: utf8.encode('NiosMess/sender-cache/2:${accountId}_${chatId}_11'),
          ),
        );

        final legacyMsgsBox = await Hive.openBox<String>('enc_messages_v1');
        final m100 = _msg(100, chatId: chatId, content: 'legacy snapshot');
        await legacyMsgsBox.put(
          '${accountId}_$chatId',
          await _sealLegacyAes(
            keyBytes: key,
            plainBytes: utf8.encode(jsonEncode([m100.toJson()])),
          ),
        );

        final archiveBox = await Hive.openLazyBox<String>(
          'enc_history_archive_v1',
        );
        final committed1 = _msg(
          101,
          chatId: chatId,
          senderId: 7,
          content: 'Committed encrypted crab message',
        );
        final committedNewer = _msg(
          102,
          chatId: chatId,
          senderId: 7,
          content: 'Newer unread encrypted message',
        );
        final committed2 = _msg(
          -5,
          chatId: chatId,
          senderId: 7,
          content: 'Pending crab draft message',
          clientMessageId: 'cid-pending-5',
        );
        final orphan = _msg(
          999,
          chatId: chatId,
          senderId: 7,
          content: 'Uncommitted crash orphan',
        );
        for (final row in [committed1, committedNewer, committed2]) {
          final order = _legacyOrderKey(accountId, chatId, row);
          await archiveBox.put('i:$accountId:$chatId:${row.id}', order);
          if (row.clientMessageId != null) {
            await archiveBox.put(
              'c:$accountId:$chatId:${row.clientMessageId}',
              order,
            );
          }
          await archiveBox.put(
            order,
            await _sealLegacyAes(
              keyBytes: key,
              plainBytes: utf8.encode(
                jsonEncode({
                  ...row.toJson(),
                  'sent_at': row.sentAt.toUtc().toIso8601String(),
                }),
              ),
              aad: utf8.encode(order),
            ),
          );
        }
        // Orphan row has m: entry WITHOUT committed i: pointer.
        final orphanKey = _legacyOrderKey(accountId, chatId, orphan);
        await archiveBox.put(
          orphanKey,
          await _sealLegacyAes(
            keyBytes: key,
            plainBytes: utf8.encode(jsonEncode(orphan.toJson())),
            aad: utf8.encode(orphanKey),
          ),
        );
        // Corrupt row with committed pointer should be skipped cleanly.
        final corruptKey = _legacyOrderKey(
          accountId,
          chatId,
          _msg(888, chatId: chatId),
        );
        await archiveBox.put('i:$accountId:$chatId:888', corruptKey);
        await archiveBox.put(corruptKey, 'not-valid-base64-@@!!');

        const anchor = ChatHistoryAnchor(
          messageId: 101,
          fraction: 0.42,
          followingLatest: true,
        );
        await archiveBox.put(
          'a:$accountId:$chatId',
          await _sealLegacyAes(
            keyBytes: key,
            plainBytes: utf8.encode(jsonEncode(anchor.toJson())),
            aad: utf8.encode('a:$accountId:$chatId'),
          ),
        );
        await archiveBox.put('r:$accountId:$chatId', jsonEncode({'99': 101}));

        // Close Hive boxes and initialize nios_core + run migrator.
        await Hive.close();
        Hive.init('${tempDir.path}/hive');

        final dbPath = '${tempDir.path}/nios_core_v2.db';
        final opened = await NiosCoreStorageService.ensureInitialized(
          dbPathOverride: dbPath,
          keyOverride: key,
        );
        expect(opened, isTrue);

        final migrated = await HiveToNiosMigrator.migrateIfNeeded(
          legacyKeyOverride: key,
        );
        expect(migrated, isTrue);
        expect(await NiosStorage.getMetaFlag('hive_migrated_v1'), isTrue);

        // Close Hive again to confirm app facades read exclusively from nios_core.
        await Hive.close();
        Hive.init('${tempDir.path}/hive');

        // Non-destructive: legacy box files must still exist on disk.
        expect(await Hive.boxExists('enc_history_archive_v1'), isTrue);
        expect(await Hive.boxExists('chats_cache_box'), isTrue);

        // Re-running migration is an instant no-op with zero duplicates.
        expect(await HiveToNiosMigrator.migrateIfNeeded(), isTrue);

        const cache = CacheService();
        final loadedChats = cache.getCachedChats(accountId: accountId);
        expect(loadedChats.map((c) => c.id), [chatId, 701]);
        expect(
          cache.getCachedChatsPage(accountId: accountId, limit: 1).length,
          1,
        );
        expect(cache.getCachedProfile('alice')?.displayName, 'Alice');
        expect(cache.getCachedProfileById(10)?.username, 'alice');
        expect(cache.getCachedContacts().single.id, 10);
        expect(cache.getCachedFeed().single.id, 55);
        expect(cache.getCachedStickerSets().single.name, 'ferris');

        final media = ChatMediaCache.getCachedMediaSync(chatId);
        expect(media.single.id, 101);
        expect(media.single.mediaName, 'sunset.png');

        expect(
          await EncryptedMessageCache.getSenderPlaintext(
            chatId: chatId,
            messageId: 11,
            userId: accountId,
          ),
          'my outgoing secret',
        );
        final legacyLoaded = await EncryptedMessageCache.loadMessages(
          chatId,
          userId: accountId,
        );
        expect(legacyLoaded.single.content, 'legacy snapshot');

        final archive = await EncryptedHistoryArchive.open(accountId, chatId);
        final rows = await archive.read(limit: 20);
        expect(rows.map((m) => m.id).toSet(), {101, 102, -5});
        expect(rows.any((m) => m.id == 999), isFalse);
        expect(rows.any((m) => m.id == 888), isFalse);
        expect(rows.firstWhere((m) => m.id == 101).isRead, isTrue);
        expect(rows.firstWhere((m) => m.id == 102).isRead, isFalse);
        expect(await archive.readScrollAnchor(), anchor);

        // Opening the same encrypted SQLite file with a wrong key must fail.
        await NiosCoreStorageService.resetForTesting();
        await expectLater(
          NiosStorage.open(dbPath: dbPath, keyBytes: _testKey(99)),
          throwsA(anything),
        );
      },
    );

    test(
      'archive dedups pending->confirmed clientMessageId, filters expired TTL, and fences eraseAccount',
      () async {
        final key = _testKey(5);
        final opened = await NiosCoreStorageService.ensureInitialized(
          dbPathOverride: '${tempDir.path}/archive.db',
          keyOverride: key,
        );
        expect(opened, isTrue);

        const accountId = 3;
        const chatId = 300;
        final archive = await EncryptedHistoryArchive.open(accountId, chatId);

        final pending = _msg(
          -12,
          chatId: chatId,
          senderId: 3,
          content: 'optimistic hello',
          clientMessageId: 'cli-12',
          sentAt: DateTime.utc(2026, 6, 1, 10, 0, 1),
        );
        final older = _msg(
          10,
          chatId: chatId,
          senderId: 4,
          content: 'earlier item',
          sentAt: DateTime.utc(2026, 6, 1, 9, 0, 0),
        );
        final expired = _msg(
          11,
          chatId: chatId,
          senderId: 4,
          content: 'vanished secret',
          sentAt: DateTime.utc(2026, 6, 1, 9, 30, 0),
          expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
        );
        await archive.write([older, expired, pending]);
        expect(archive.storedCount, 2);
        expect(await archive.message(11), isNull);

        // Confirm pending message with same clientMessageId -> replaces -12 with 501.
        final confirmed = _msg(
          501,
          chatId: chatId,
          senderId: 3,
          content: 'confirmed hello',
          clientMessageId: 'cli-12',
          sentAt: DateTime.utc(2026, 6, 1, 10, 0, 2),
        );
        await archive.write([confirmed]);
        expect(archive.storedCount, 2);
        expect(archive.contains(-12), isFalse);
        expect(archive.contains(501), isTrue);

        await archive.patch(
          501,
          (m) => m.copyWith(content: 'patched confirmed'),
        );
        expect((await archive.message(501))?.content, 'patched confirmed');

        final latestPage = await archive.read(limit: 1);
        expect(latestPage.single.id, 501);
        expect(archive.hasBefore(latestPage.single), isTrue);
        expect(archive.hasAfter(latestPage.single), isFalse);

        // Account erasure fences all prior archive handles.
        await EncryptedMessageCache.clearAccount(accountId, const []);
        expect(archive.valid, isFalse);
        await expectLater(archive.read(), throwsStateError);
        await expectLater(
          archive.write([_msg(502, chatId: chatId)]),
          throwsStateError,
        );
      },
    );

    test(
      'DraftStorage CAS and selective account erase preserve message archives',
      () async {
        final opened = await NiosCoreStorageService.ensureInitialized(
          dbPathOverride: '${tempDir.path}/drafts.db',
          keyOverride: _testKey(7),
        );
        expect(opened, isTrue);

        const accountId = 12;
        const chatId = 88;
        final archive = await EncryptedHistoryArchive.open(accountId, chatId);
        await archive.write([_msg(1, chatId: chatId, content: 'keep my msg')]);

        // Seed ownership-verified SharedPreferences legacy draft + verify migration.
        SharedPreferences.setMockInitialValues({
          'draft.$chatId': 'legacy owned draft',
          'draft.owner.$chatId': accountId,
        });
        final drafts = DraftStorage.forAccount(accountId);
        expect(await drafts.get(chatId), 'legacy owned draft');

        // CAS succeeds on exact expected value, rejects on stale value.
        expect(
          await drafts.compareAndSet(
            chatId,
            'legacy owned draft',
            'remote updated draft',
          ),
          isTrue,
        );
        expect(
          await drafts.compareAndSet(chatId, 'wrong expected', 'overwrite'),
          isFalse,
        );
        expect(await drafts.get(chatId), 'remote updated draft');
        expect((await drafts.list()).single.text, 'remote updated draft');

        // Selective draft erasure removes drafts without touching message archive.
        await DraftStorage.eraseAccount(accountId);
        expect(await DraftStorage.forAccount(accountId).get(chatId), isNull);
        expect((await archive.message(1))?.content, 'keep my msg');

        // Purging a chat erases its drafts and unscoped `0_{chatId}_` legacy sender keys too.
        final freshDrafts = DraftStorage.forAccount(accountId);
        await freshDrafts.set(chatId, 'draft to purge');
        await NiosStorage.putKv(
          accountId: 0,
          kind: NiosCacheKind.senderPlaintexts,
          entryKey: '0_${chatId}_1',
          value: 'unscoped outgoing plaintext',
        );
        await EncryptedMessageCache.purgeChat(chatId, userId: accountId);
        expect(await freshDrafts.get(chatId), isNull);
        expect(
          await NiosStorage.getKv(
            accountId: 0,
            kind: NiosCacheKind.senderPlaintexts,
            entryKey: '0_${chatId}_1',
          ),
          isNull,
        );
      },
    );

    test(
      'DebouncedSearchNotifier returns encrypted local archive matches while offline',
      () async {
        final opened = await NiosCoreStorageService.ensureInitialized(
          dbPathOverride: '${tempDir.path}/search.db',
          keyOverride: _testKey(13),
        );
        expect(opened, isTrue);

        const accountId = 21;
        const chatId = 9001;
        final archive = await EncryptedHistoryArchive.open(accountId, chatId);
        await archive.write([
          _msg(
            401,
            chatId: chatId,
            senderId: 77,
            senderDisplayName: 'Ksenia',
            senderUsername: 'ferris_dev',
            content: '**Meet**\nthe quantum_hedgehog near Rust station',
          ),
          _msg(
            402,
            chatId: chatId,
            senderId: 78,
            content: 'Completely unrelated groceries list',
          ),
        ]);

        final container = ProviderContainer(
          overrides: [
            authProvider.overrideWith(() => _StubAuth(accountId)),
            chatsProvider.overrideWith(_EmptyChats.new),
            niosgramProvider.overrideWith(_EmptyNiosgram.new),
            searchRepositoryProvider.overrideWith(
              (ref) => _OfflineSearchRepo(ref),
            ),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(debouncedSearchProvider.notifier);
        notifier.search('quantum_hedgehog');

        // Wait briefly for the async blind-index query to settle before the 300ms remote debounce.
        var matched = false;
        for (var i = 0; i < 40; i++) {
          final current = container.read(debouncedSearchProvider).value;
          if (current != null && current.messages.any((m) => m.id == 401)) {
            matched = true;
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(matched, isTrue);
        final res = container.read(debouncedSearchProvider).requireValue;
        expect(res.messages.single.chatId, chatId);
        expect(res.messages.single.senderDisplayName, 'Ksenia');

        // Verify markdown newline whitespace folding + sender username + out-of-order multi-word queries.
        final multiWordHits = await archive.searchLocal('station quantum_hedgehog');
        expect(multiWordHits.single.id, 401);
        final usernameHits = await archive.searchLocal('ferris_dev');
        expect(usernameHits.single.id, 401);
        final newlineHits = await archive.searchLocal('meet the');
        expect(newlineHits.single.id, 401);

        notifier.clear();
        expect(container.read(debouncedSearchProvider).value?.messages, isEmpty);
      },
    );
  });
}
