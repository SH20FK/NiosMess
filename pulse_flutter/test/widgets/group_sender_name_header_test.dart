import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/performance/adaptive_performance_provider.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/features/chats/presentation/widgets/message_bubble/message_bubble.dart';

const String _sasha = 'Саша Петров';
const List<ApiBadge> _verified = <ApiBadge>[
  ApiBadge(id: 1, name: 'Verified', icon: 'verified', color: 'primary'),
];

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

Widget _harness({
  bool isPrevSame = false,
  bool isMine = false,
  String? senderDisplayName = _sasha,
  List<ApiBadge> senderBadges = const <ApiBadge>[],
  Widget? child,
}) => ProviderScope(
  overrides: [adaptivePerformanceProvider.overrideWith(_Performance.new)],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body:
          child ??
          MessageBubble(
            text: 'Привет, группа',
            formattedTime: '12:00',
            isMine: isMine,
            chatId: 42,
            isPrevSame: isPrevSame,
            senderDisplayName: senderDisplayName,
            senderBadges: senderBadges,
          ),
    ),
  ),
);

void main() {
  testWidgets('first message of a group run shows the sender name', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pump();

    expect(find.text(_sasha), findsOneWidget);
    expect(find.byType(BadgeChip), findsNothing);
  });

  testWidgets('follow-up message from the same sender hides the name', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(isPrevSame: true));
    await tester.pump();

    expect(find.text(_sasha), findsNothing);
    // The bubble content itself must stay untouched.
    expect(find.text('Привет, группа'), findsOneWidget);
  });

  testWidgets('badges are hidden along with repeated name on follow-up bubbles', (
    tester,
  ) async {
    await tester.pumpWidget(
      _harness(isPrevSame: true, senderBadges: _verified),
    );
    await tester.pump();

    expect(find.text(_sasha), findsNothing);
    expect(find.byType(BadgeChip), findsNothing);
  });

  testWidgets('own messages never repeat the sender name', (tester) async {
    await tester.pumpWidget(_harness(isMine: true));
    await tester.pump();

    expect(find.text(_sasha), findsNothing);
  });
}
