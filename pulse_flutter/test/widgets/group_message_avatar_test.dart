import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/token_provider.dart';
import 'package:pulse_flutter/widgets/chat/chat_message_list.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';

const String _senderName = 'Саша Петров';
const String _trustedAvatarUrl = 'https://ni-os.ru/static/group-sender.png';

class _GroupAvatarAuth extends AuthNotifier {
  @override
  AuthState build() => AuthState.initial().copyWith(
    hydrated: true,
    session: const AuthSession(
      accessToken: 'account-one-token',
      userId: 1,
      username: 'me',
      displayName: 'Me',
    ),
  );

  void switchAccount() => state = state.copyWith(
    session: const AuthSession(
      accessToken: 'account-two-token',
      userId: 2,
      username: 'other',
      displayName: 'Other',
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

ApiMessage _groupMessage({String? avatarUrl = _trustedAvatarUrl}) =>
    ApiMessage.fromJson(<String, dynamic>{
      'id': 7,
      'chat_id': 42,
      'sender_id': 2,
      'sender_username': 'sasha',
      'sender_display_name': _senderName,
      'sender_avatar_url': avatarUrl,
      'content': 'Привет, группа',
      'msg_type': 'text',
      'sent_at': DateTime.utc(2026, 10, 15, 12).toIso8601String(),
    });

ProviderContainer _container() {
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(_GroupAvatarAuth.new),
      adaptivePerformanceProvider.overrideWith(_Performance.new),
    ],
  );
  container
      .read(sessionAccessTokenProvider.notifier)
      .setToken('account-one-token');
  return container;
}

Widget _harness(
  ProviderContainer container,
  ScrollController scroll,
  List<ApiMessage> messages,
) => UncontrolledProviderScope(
  container: container,
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: ChatMessageList(
        messages: messages,
        scrollController: scroll,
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
  testWidgets(
    'group sender avatar uses the account-scoped PulseAvatar cache key',
    (tester) async {
      if (kIsWeb) return;
      final container = _container();
      addTearDown(() {
        container.read(sessionAccessTokenProvider.notifier).clear();
        container.dispose();
      });
      final scroll = ScrollController();
      addTearDown(scroll.dispose);

      await tester.pumpWidget(_harness(container, scroll, [_groupMessage()]));
      await tester.pump();

      // The row draws the shared avatar widget, not a bare image cache path.
      expect(find.byType(PulseAvatar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PulseAvatar),
          matching: find.byType(CachedNetworkImage),
        ),
        findsOneWidget,
      );
      final size = tester.getSize(find.byType(PulseAvatar));
      expect(size.width, 28);
      expect(size.height, 28);

      final handle = tester.ensureSemantics();
      final BuildContext context = tester.element(find.byType(ChatMessageList));
      expect(
        find.bySemanticsLabel(context.l10n.semanticsAvatar(_senderName)),
        findsOneWidget,
      );
      handle.dispose();

      CachedNetworkImageProvider currentProvider() {
        final image = tester.widget<Image>(
          find.descendant(
            of: find.byType(PulseAvatar),
            matching: find.byType(Image),
          ),
        );
        final source = image.image;
        return (source is ResizeImage ? source.imageProvider : source)
            as CachedNetworkImageProvider;
      }

      final resolved = ApiConstants.resolve(_trustedAvatarUrl);
      final provider = currentProvider();
      expect(provider.cacheKey, accountScopedAvatarCacheKey(resolved, 1));
      expect(provider.cacheKey, contains(':1:'));
      expect(provider.cacheKey, isNot(contains('account-one-token')));
      expect(provider.headers ?? const <String, String>{}, {
        'Authorization': 'Bearer account-one-token',
      });

      // Switching the signed-in account must re-key the protected avatar cache.
      (container.read(authProvider.notifier) as _GroupAvatarAuth)
          .switchAccount();
      await tester.pump();
      final next = currentProvider();
      expect(next.cacheKey, isNot(provider.cacheKey));
      expect(next.cacheKey, accountScopedAvatarCacheKey(resolved, 2));

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('group sender without an avatar falls back to initials', (
    tester,
  ) async {
    final container = _container();
    addTearDown(container.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    await tester.pumpWidget(
      _harness(container, scroll, [_groupMessage(avatarUrl: null)]),
    );
    await tester.pump();

    expect(find.byType(PulseAvatar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(PulseAvatar),
        matching: find.byType(Image),
      ),
      findsNothing,
    );
    expect(
      find.descendant(of: find.byType(PulseAvatar), matching: find.text('СП')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
