import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/services/call_history_service.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/chat/chat_list_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal session so the journal can resolve its per-account clear marker.
class _StubAuthNotifier extends AuthNotifier {
  _StubAuthNotifier(this.userId);

  final int userId;

  @override
  AuthState build() => AuthState(
    hydrated: true,
    busy: false,
    session: AuthSession(
      accessToken: 'test-token',
      userId: userId,
      username: 'user$userId',
      displayName: 'User $userId',
    ),
    pendingIdentifier: null,
    error: null,
    profile: null,
  );
}

/// Chat list that never hits the network in tests.
class _StubChatsNotifier extends ChatsNotifier {
  _StubChatsNotifier(this.chats);

  final List<ApiChatSummary> chats;

  @override
  Future<List<ApiChatSummary>> build() async => chats;
}

ApiMessage _callMessage({
  required int id,
  required int chatId,
  required DateTime sentAt,
}) {
  return ApiMessage(
    id: id,
    chatId: chatId,
    senderId: 2,
    senderUsername: 'peer',
    senderDisplayName: 'Peer',
    senderBadges: const <ApiBadge>[],
    content: 'Пропущенный звонок',
    msgType: 'call',
    replyToId: null,
    mediaUrl: null,
    mediaType: null,
    mediaName: null,
    mediaSize: null,
    mediaDuration: 0,
    commentsCount: 0,
    reactions: const <String, int>{},
    sentAt: sentAt,
    editedAt: null,
    isDeleted: false,
    systemEventType: 'call',
    systemEvent: const <String, dynamic>{'status': 'missed'},
  );
}

ApiChatSummary _directChat({required int id, required ApiMessage lastMessage}) {
  return ApiChatSummary(
    id: id,
    chatType: 'direct',
    name: 'Peer',
    unreadCount: 0,
    membersCount: 2,
    username: 'peer',
    lastMessage: lastMessage,
  );
}

ProviderContainer _container({
  required int userId,
  required List<ApiChatSummary> chats,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      authProvider.overrideWith(() => _StubAuthNotifier(userId)),
      chatsProvider.overrideWith(() => _StubChatsNotifier(chats)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test(
    'cleared history stays empty after the next sync and new calls appear',
    () async {
      final DateTime now = DateTime.now();
      final ApiMessage oldCall = _callMessage(
        id: 10,
        chatId: 7,
        sentAt: now.subtract(const Duration(hours: 2)),
      );
      final ApiChatSummary oldChat = _directChat(id: 7, lastMessage: oldCall);

      final ProviderContainer container = _container(
        userId: 1,
        chats: <ApiChatSummary>[oldChat],
      );
      final CallHistoryNotifier notifier = container.read(
        callHistoryProvider.notifier,
      );
      await pumpEventQueue();

      notifier.syncFromChats(<ApiChatSummary>[oldChat], 1);
      expect(
        container.read(callHistoryProvider).map((CallLogEntry e) => e.id),
        <String>['chat_7_msg_10'],
      );

      await notifier.clearHistory();
      expect(container.read(callHistoryProvider), isEmpty);

      // The source message still exists in the chat, so a plain sync used to
      // restore the entry that was just cleared.
      notifier.syncFromChats(<ApiChatSummary>[oldChat], 1);
      expect(container.read(callHistoryProvider), isEmpty);

      // A call made after the clear is a new message id and must show up.
      final ApiMessage newCall = _callMessage(
        id: 11,
        chatId: 7,
        sentAt: now.add(const Duration(minutes: 1)),
      );
      notifier.syncFromChats(<ApiChatSummary>[
        _directChat(id: 7, lastMessage: newCall),
      ], 1);
      expect(
        container.read(callHistoryProvider).map((CallLogEntry e) => e.id),
        <String>['chat_7_msg_11'],
      );
    },
  );

  test('per-account clear marker survives a restart', () async {
    final DateTime now = DateTime.now();
    final ApiChatSummary oldChat = _directChat(
      id: 7,
      lastMessage: _callMessage(
        id: 10,
        chatId: 7,
        sentAt: now.subtract(const Duration(hours: 2)),
      ),
    );

    final ProviderContainer before = _container(
      userId: 1,
      chats: <ApiChatSummary>[oldChat],
    );
    final CallHistoryNotifier beforeNotifier = before.read(
      callHistoryProvider.notifier,
    );
    await pumpEventQueue();
    beforeNotifier.syncFromChats(<ApiChatSummary>[oldChat], 1);
    await beforeNotifier.clearHistory();
    expect(before.read(callHistoryProvider), isEmpty);

    // Same account, same prefs, new provider container: the app was restarted.
    final ProviderContainer after = _container(
      userId: 1,
      chats: <ApiChatSummary>[oldChat],
    );
    after.read(callHistoryProvider.notifier);
    await pumpEventQueue();

    // The load path auto-syncs the chat list; the marker must still win.
    expect(after.read(callHistoryProvider), isEmpty);

    final ApiMessage newCall = _callMessage(
      id: 11,
      chatId: 7,
      sentAt: now.add(const Duration(minutes: 1)),
    );
    after.read(callHistoryProvider.notifier).syncFromChats(<ApiChatSummary>[
      _directChat(id: 7, lastMessage: newCall),
    ], 1);
    expect(
      after.read(callHistoryProvider).map((CallLogEntry e) => e.id),
      <String>['chat_7_msg_11'],
    );
  });

  test('clearing one account does not hide another account calls', () async {
    final ApiChatSummary oldChat = _directChat(
      id: 7,
      lastMessage: _callMessage(
        id: 10,
        chatId: 7,
        sentAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    );

    final ProviderContainer first = _container(
      userId: 1,
      chats: <ApiChatSummary>[oldChat],
    );
    final CallHistoryNotifier firstNotifier = first.read(
      callHistoryProvider.notifier,
    );
    await pumpEventQueue();
    await firstNotifier.clearHistory();
    expect(first.read(callHistoryProvider), isEmpty);

    final ProviderContainer second = _container(
      userId: 2,
      chats: <ApiChatSummary>[oldChat],
    );
    final CallHistoryNotifier secondNotifier = second.read(
      callHistoryProvider.notifier,
    );
    await pumpEventQueue();
    secondNotifier.syncFromChats(<ApiChatSummary>[oldChat], 2);

    expect(
      second.read(callHistoryProvider).map((CallLogEntry e) => e.id),
      <String>['chat_7_msg_10'],
    );
  });

  test('a single removed entry does not come back on sync', () async {
    final ApiChatSummary oldChat = _directChat(
      id: 7,
      lastMessage: _callMessage(
        id: 10,
        chatId: 7,
        sentAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    );

    final ProviderContainer container = _container(
      userId: 1,
      chats: <ApiChatSummary>[oldChat],
    );
    final CallHistoryNotifier notifier = container.read(
      callHistoryProvider.notifier,
    );
    await pumpEventQueue();
    notifier.syncFromChats(<ApiChatSummary>[oldChat], 1);
    expect(container.read(callHistoryProvider), hasLength(1));

    await notifier.removeEntry('chat_7_msg_10');
    expect(container.read(callHistoryProvider), isEmpty);

    notifier.syncFromChats(<ApiChatSummary>[oldChat], 1);
    expect(container.read(callHistoryProvider), isEmpty);
  });
}
