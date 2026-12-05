import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/widgets/chat/chat_message_list.dart';

const String _sasha = 'Саша Петров';
const String _marina = 'Марина Волкова';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => AuthState.initial().copyWith(
    hydrated: true,
    session: const AuthSession(
      accessToken: 'token',
      userId: 1,
      username: 'me',
      displayName: 'Me',
    ),
  );
}

class _Performance extends AdaptivePerformanceNotifier {
  @override
  AdaptivePerformanceState build() => const AdaptivePerformanceState(
    mode: PerformanceMode.balanced,
    targetFps: 60,
    targetFrameBudgetMs: 16.67,
    recentJankRatio: 0,
    isDegraded: false,
  );
}

ApiMessage _message({
  required int id,
  required int senderId,
  required String senderName,
  List<Map<String, dynamic>> badges = const <Map<String, dynamic>>[],
  int minute = 0,
}) => ApiMessage.fromJson(<String, dynamic>{
  'id': id,
  'chat_id': 42,
  'sender_id': senderId,
  'sender_username': 'user$senderId',
  'sender_display_name': senderName,
  'sender_badges': badges,
  'content': 'message $id',
  'msg_type': 'text',
  'sent_at': DateTime.utc(2026, 10, 15, 12, minute).toIso8601String(),
});

final List<Map<String, dynamic>> _verifiedBadge = <Map<String, dynamic>>[
  <String, dynamic>{'id': 1, 'name': 'Verified', 'icon': 'verified'},
];

Widget _harness(List<ApiMessage> messages) => ProviderScope(
  overrides: [
    authProvider.overrideWith(_Auth.new),
    adaptivePerformanceProvider.overrideWith(_Performance.new),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ChatMessageList(
        messages: messages,
        scrollController: ScrollController(),
        authUserId: 1,
        amAdminOrOwner: false,
        isChannel: false,
        isGroup: true,
        onOpenMedia: (_) {},
        onLongPressMedia: (_, _, _) {},
        onLongPress: (_, _, _, _) {},
        onSwipeToReply: (_) {},
        onCallbackQuery: (_, _) {},
        onRetrySend: (_) {},
        displayTextBuilder: (m) => m.content,
        mediaUrlBuilder: (_) => null,
        isImageMediaBuilder: (_, _) => false,
        mediaLabelBuilder: (_, _) => null,
        replyPreviewBuilder: (_, _) => null,
        dateSeparatorBuilder: (_, _) => const SizedBox.shrink(),
        animatedMessageBuilder:
            ({
              required messageId,
              required animate,
              required staggerIndex,
              required isMine,
              required child,
            }) => child,
      ),
    ),
  ),
);

void main() {
  testWidgets('consecutive group messages from one sender show the name once', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(<ApiMessage>[
        _message(id: 1, senderId: 2, senderName: _sasha),
        _message(id: 2, senderId: 2, senderName: _sasha, minute: 1),
      ]),
    );
    await tester.pump();

    expect(find.text('message 1'), findsOneWidget);
    expect(find.text('message 2'), findsOneWidget);
    expect(find.text(_sasha), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a different sender starts a new run and shows the name again', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(<ApiMessage>[
        _message(id: 1, senderId: 2, senderName: _sasha),
        _message(id: 2, senderId: 2, senderName: _sasha, minute: 1),
        _message(id: 3, senderId: 3, senderName: _marina, minute: 2),
      ]),
    );
    await tester.pump();

    expect(find.text(_sasha), findsOneWidget);
    expect(find.text(_marina), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('badges and sender name appear once at the top of a sender run', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(<ApiMessage>[
        _message(
          id: 1,
          senderId: 2,
          senderName: _sasha,
          badges: _verifiedBadge,
        ),
        _message(
          id: 2,
          senderId: 2,
          senderName: _sasha,
          badges: _verifiedBadge,
          minute: 1,
        ),
      ]),
    );
    await tester.pump();

    expect(find.text(_sasha), findsOneWidget);
    expect(find.byType(BadgeChip), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
