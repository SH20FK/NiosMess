// Local history of a chat the account leaves or deletes:
// * the encrypted window, its unscoped legacy row, the plaintext copies of
//   messages this account sent and the media cache row are erased, and only
//   after the server accepted the leave;
// * another account's rows and another chat's rows survive the purge;
// * a rejected leave keeps every cached row, reports the failure and does not
//   reload the inbox.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:pulse_flutter/core/storage/chat_cache_purge.dart';
import 'package:pulse_flutter/core/storage/chat_media_cache.dart';
import 'package:pulse_flutter/core/storage/encrypted_message_cache.dart';
import 'package:pulse_flutter/core/storage/hive_bootstrap.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/chat/chat_list_provider.dart';
import 'package:pulse_flutter/providers/chat_manage_provider.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:universal_io/io.dart';

const int _me = 42;
const int _chat = 7;
const int _otherChat = 8;
const int _otherAccount = 99;

ApiMessage _text(int id, int chatId, String text) => ApiMessage.fromJson({
  'id': id,
  'chat_id': chatId,
  'sender_id': _me,
  'content': text,
  'msg_type': 'text',
  'sent_at': '2026-11-27T10:00:00Z',
});

ApiMessage _media(int id, int chatId) => ApiMessage.fromJson({
  'id': id,
  'chat_id': chatId,
  'sender_id': _me,
  'content': 'photo',
  'msg_type': 'image',
  'media_url': '/uploads/photos/$id.jpg',
  'sent_at': '2026-11-27T10:00:00Z',
});

/// One chat's cached window, sender plaintext and media row.
Future<void> _seedChat(int chatId, {int? userId, String text = 'hello'}) async {
  await EncryptedMessageCache.saveMessages(chatId, [
    _text(chatId * 100, chatId, text),
  ], userId: userId);
  await EncryptedMessageCache.saveSenderPlaintext(
    chatId: chatId,
    messageId: chatId * 100,
    plaintext: text,
    userId: userId,
  );
  await ChatMediaCache.saveMediaMessages(chatId, [
    _media(chatId * 100 + 1, chatId),
  ]);
}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState.initial().copyWith(
    session: const AuthSession(
      accessToken: 'fixture',
      userId: _me,
      username: 'me',
      displayName: 'Me',
    ),
  );
}

class _Chats extends ChatsNotifier {
  int refreshes = 0;

  @override
  Future<List<ApiChatSummary>> build() async => const <ApiChatSummary>[];

  @override
  Future<void> refresh() async => refreshes++;
}

class _Repository extends Fake implements ChatRepository {
  _Repository({this.rejection});

  final Object? rejection;
  final List<int> left = <int>[];

  @override
  Future<void> leaveChat(int chatId) async {
    final Object? error = rejection;
    if (error != null) throw error;
    left.add(chatId);
  }
}

ProviderContainer _container(_Repository repo) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(_Auth.new),
      chatsProvider.overrideWith(_Chats.new),
      chatRepositoryProvider.overrideWithValue(repo),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

Future<String?> _senderText(int chatId, {int? userId}) =>
    EncryptedMessageCache.getSenderPlaintext(
      chatId: chatId,
      messageId: chatId * 100,
      userId: userId,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;

  setUp(() async {
    // The aggregate suite shares one process: start from a cold, owned store.
    await Hive.close();
    directory = await Directory.systemTemp.createTemp('chat_leave_purge_');
    Hive.init(directory.path);
    HiveBootstrap.resetForTesting();
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
    EncryptedMessageCache.resetMemoryForTesting();
    await EncryptedMessageCache.ensureInitialized();
    await ChatMediaCache.ensureInitialized();
  });

  tearDown(() async {
    await Hive.close();
    HiveBootstrap.resetForTesting();
    await directory.delete(recursive: true);
  });

  test('the purge drops only this account rows of the one chat', () async {
    await _seedChat(_chat, userId: _me, text: 'mine');
    await _seedChat(_chat, userId: _otherAccount, text: 'theirs');
    await _seedChat(_chat, text: 'legacy');
    await _seedChat(_otherChat, userId: _me, text: 'kept');

    await purgeChatLocalCache(_chat, userId: _me);

    expect(
      await EncryptedMessageCache.loadMessages(_chat, userId: _me),
      isEmpty,
    );
    expect(await _senderText(_chat, userId: _me), isNull);
    expect(ChatMediaCache.getCachedMediaSync(_chat), isEmpty);
    // The legacy row was written before the account scope existed.
    expect(await EncryptedMessageCache.loadMessages(_chat), isEmpty);

    expect(
      (await EncryptedMessageCache.loadMessages(
        _chat,
        userId: _otherAccount,
      )).single.content,
      'theirs',
    );
    expect(await _senderText(_chat, userId: _otherAccount), 'theirs');
    expect(
      (await EncryptedMessageCache.loadMessages(
        _otherChat,
        userId: _me,
      )).single.content,
      'kept',
    );
    expect(await _senderText(_otherChat, userId: _me), 'kept');
    expect(
      ChatMediaCache.getCachedMediaSync(_otherChat).map((m) => m.id),
      contains(_otherChat * 100 + 1),
    );
  });

  test('leaving a chat purges its history once the server accepted', () async {
    await _seedChat(_chat, userId: _me);
    final _Repository repo = _Repository();
    final ProviderContainer container = _container(repo);

    await container.read(chatManageProvider(_chat).notifier).leaveChat();

    // The erasure runs behind the leave: the queue owns the timing.
    await flushChatCachePurges();
    expect(repo.left, <int>[_chat]);
    expect(
      await EncryptedMessageCache.loadMessages(_chat, userId: _me),
      isEmpty,
    );
    expect(await _senderText(_chat, userId: _me), isNull);
    expect(ChatMediaCache.getCachedMediaSync(_chat), isEmpty);
    // The reload is not held back by the purge.
    expect((container.read(chatsProvider.notifier) as _Chats).refreshes, 1);
  });

  test('a store that is closed never fails the leave', () async {
    await _seedChat(_chat, userId: _me);
    // A cold store: the boxes are not open when the chat disappears from the
    // inbox. The erasure must settle and stay silent instead of turning the
    // accepted leave into a failure.
    await Hive.close();
    final _Repository repo = _Repository();
    final ProviderContainer container = _container(repo);

    await container.read(chatManageProvider(_chat).notifier).leaveChat();

    expect(repo.left, <int>[_chat]);
    expect((container.read(chatsProvider.notifier) as _Chats).refreshes, 1);
    await flushChatCachePurges();
  });

  test('a rejected leave keeps the history and reports the failure', () async {
    await _seedChat(_chat, userId: _me);
    final _Repository repo = _Repository(rejection: StateError('offline'));
    final ProviderContainer container = _container(repo);

    await expectLater(
      container.read(chatManageProvider(_chat).notifier).leaveChat(),
      throwsA(isA<StateError>()),
    );

    expect(repo.left, isEmpty);
    expect(
      (await EncryptedMessageCache.loadMessages(
        _chat,
        userId: _me,
      )).single.content,
      'hello',
    );
    expect(await _senderText(_chat, userId: _me), 'hello');
    expect(ChatMediaCache.getCachedMediaSync(_chat), isNotEmpty);
    expect((container.read(chatsProvider.notifier) as _Chats).refreshes, 0);
  });
}
