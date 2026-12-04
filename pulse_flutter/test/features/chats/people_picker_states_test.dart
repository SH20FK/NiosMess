// N-45: people picker, group member picker and contacts must not render a
// "nothing here" empty state while the data is still loading or after the
// request failed. Each screen used to swallow `AsyncLoading`/`AsyncError` into
// an empty list, so the UI claimed there were no contacts and no search hits.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pulse_flutter/features/chats/application/people_picker_controller.dart';
import 'package:pulse_flutter/features/chats/presentation/create_group_members_screen.dart';
import 'package:pulse_flutter/features/chats/presentation/people_picker_screen.dart';
import 'package:pulse_flutter/l10n/app_localizations.dart';
import 'package:pulse_flutter/models/api/auth_models.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/search_models.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/repositories/search_repository.dart';
import 'package:pulse_flutter/screens/contacts_screen.dart';
import 'package:pulse_flutter/shared/widgets/pulse_skeleton.dart';

const String _refreshFailed = 'Could not refresh your chats. Try again.';
const String _searchFailed =
    'Search failed. Check your connection and try again.';
const String _retry = 'Retry';

class _Settings extends UiSettingsNotifier {
  @override
  UiSettingsState build() => const UiSettingsState.defaults().copyWith(
    soundEffects: false,
    haptics: false,
  );
}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    hydrated: true,
    busy: false,
    pendingIdentifier: null,
    error: null,
    profile: null,
    session: AuthSession(
      accessToken: 'picker-states-fixture',
      userId: 42,
      username: 'preview',
      displayName: 'Preview',
    ),
  );
}

/// Chats stub: the screen only needs the inbox snapshot's async shape.
class _Chats extends ChatsNotifier {
  _Chats(this._load);

  final Future<List<ApiChatSummary>> Function() _load;

  @override
  Future<List<ApiChatSummary>> build() => _load();
}

Future<List<ApiChatSummary>> _pendingChats() =>
    Completer<List<ApiChatSummary>>().future;

Future<List<ApiChatSummary>> _failedChats() =>
    Future<List<ApiChatSummary>>.error(StateError('offline'));

Future<List<ApiChatSummary>> _emptyChats() async => const <ApiChatSummary>[];

class _FailingSearchRepository extends SearchRepository {
  // The stub is not a provider; `ref` only reaches the real repository.
  // ignore: use_super_parameters
  _FailingSearchRepository(Ref ref) : super(ref);

  int calls = 0;

  @override
  Future<ApiSearchResult> search(String query) async {
    calls++;
    throw StateError('offline');
  }
}

class _RecoveringSearchRepository extends SearchRepository {
  // ignore: use_super_parameters
  _RecoveringSearchRepository(Ref ref) : super(ref);

  int calls = 0;

  @override
  Future<ApiSearchResult> search(String query) async {
    calls++;
    if (calls == 1) throw StateError('offline');
    return const ApiSearchResult(
      users: <ApiSearchUser>[
        ApiSearchUser(
          id: 7,
          username: 'alice',
          displayName: 'Alice',
          bio: '',
          badges: <ApiBadge>[],
        ),
      ],
      chats: <ApiSearchChat>[],
      messages: <ApiSearchMessage>[],
    );
  }
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('en'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: ThemeData(useMaterial3: true),
  home: home,
);

/// Reads the picker with the inbox snapshot already resolved. A rebuild while
/// the debounce is pending would cancel it (the provider's `onDispose` owns the
/// timer), which would make the search tests observe a reset state instead of
/// the request outcome.
Future<PeoplePickerController> _pickerController(
  ProviderContainer container,
  PeoplePickerKey key,
) async {
  container.listen(chatsProvider, (_, _) {});
  container.listen(peoplePickerControllerProvider(key), (_, _) {});
  container.read(chatsProvider);
  await Future<void>.delayed(Duration.zero);
  return container.read(peoplePickerControllerProvider(key).notifier);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  group('PeoplePickerController async states', () {
    const PeoplePickerKey key = PeoplePickerKey(sessionId: 'unit');

    /// Waits until the debounced search settles instead of guessing a delay:
    /// under a loaded aggregate suite the timer and the repository future can
    /// take longer than any fixed window.
    Future<void> settleSearch(ProviderContainer container) async {
      for (int i = 0; i < 200; i++) {
        if (!container.read(peoplePickerControllerProvider(key)).isSearching) {
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    test(
      'failed search exposes searchFailed instead of an empty answer',
      () async {
        final ProviderContainer container = ProviderContainer(
          overrides: [
            chatsProvider.overrideWith(() => _Chats(_emptyChats)),
            searchRepositoryProvider.overrideWith(
              (Ref ref) => _FailingSearchRepository(ref),
            ),
          ],
        );
        addTearDown(container.dispose);
        final PeoplePickerController controller = await _pickerController(
          container,
          key,
        );
        controller.setQuery('alice');
        expect(
          container.read(peoplePickerControllerProvider(key)).isSearching,
          isTrue,
        );

        await settleSearch(container);

        final PeoplePickerState state = container.read(
          peoplePickerControllerProvider(key),
        );
        expect(state.isSearching, isFalse);
        expect(state.searchFailed, isTrue);
        expect(state.searchResults, isEmpty);
      },
    );

    test(
      'retrySearch clears the flag and shows the recovered answer',
      () async {
        final ProviderContainer container = ProviderContainer(
          overrides: [
            chatsProvider.overrideWith(() => _Chats(_emptyChats)),
            searchRepositoryProvider.overrideWith(
              (Ref ref) => _RecoveringSearchRepository(ref),
            ),
          ],
        );
        addTearDown(container.dispose);
        final PeoplePickerController controller = await _pickerController(
          container,
          key,
        );
        controller.setQuery('alice');
        await settleSearch(container);
        expect(
          container.read(peoplePickerControllerProvider(key)).searchFailed,
          isTrue,
        );

        controller.retrySearch();
        final PeoplePickerState retrying = container.read(
          peoplePickerControllerProvider(key),
        );
        expect(retrying.isSearching, isTrue);
        expect(retrying.searchFailed, isFalse);

        await settleSearch(container);
        final PeoplePickerState state = container.read(
          peoplePickerControllerProvider(key),
        );
        expect(state.searchFailed, isFalse);
        expect(state.searchResults.single.username, 'alice');
      },
    );

    test('clearing the query drops a stale failure flag', () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [
          chatsProvider.overrideWith(() => _Chats(_emptyChats)),
          searchRepositoryProvider.overrideWith(
            (Ref ref) => _FailingSearchRepository(ref),
          ),
        ],
      );
      addTearDown(container.dispose);
      final PeoplePickerController controller = await _pickerController(
        container,
        key,
      );
      controller.setQuery('alice');
      await settleSearch(container);
      expect(
        container.read(peoplePickerControllerProvider(key)).searchFailed,
        isTrue,
      );

      controller.setQuery('');
      final PeoplePickerState state = container.read(
        peoplePickerControllerProvider(key),
      );
      expect(state.searchFailed, isFalse);
      expect(state.hasQuery, isFalse);
    });

    test(
      'recent people report loading while the inbox snapshot is pending',
      () {
        final ProviderContainer container = ProviderContainer(
          overrides: [chatsProvider.overrideWith(() => _Chats(_pendingChats))],
        );
        addTearDown(container.dispose);
        // Keep the family provider alive: only a listener prevents Riverpod 3
        // from disposing it (and cancelling the debounce) after the first read.
        container.listen(peoplePickerControllerProvider(key), (_, _) {});

        final PeoplePickerState state = container.read(
          peoplePickerControllerProvider(key),
        );
        expect(state.recentCandidatesLoading, isTrue);
        expect(state.recentCandidatesFailed, isFalse);
        expect(state.recentCandidates, isEmpty);
      },
    );

    test(
      'recent people report failure when the inbox snapshot fails',
      () async {
        final ProviderContainer container = ProviderContainer(
          overrides: [chatsProvider.overrideWith(() => _Chats(_failedChats))],
        );
        addTearDown(container.dispose);
        // Keep the family provider alive: only a listener prevents Riverpod 3
        // from disposing it (and cancelling the debounce) after the first read.
        container.listen(peoplePickerControllerProvider(key), (_, _) {});

        container.read(peoplePickerControllerProvider(key));
        await Future<void>.delayed(Duration.zero);

        final PeoplePickerState state = container.read(
          peoplePickerControllerProvider(key),
        );
        expect(state.recentCandidatesFailed, isTrue);
        expect(state.recentCandidatesLoading, isFalse);
      },
    );
  });

  group('PeoplePickerScreen async states', () {
    testWidgets('pending inbox shows the skeleton, not an empty state', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [chatsProvider.overrideWith(() => _Chats(_pendingChats))],
          child: _app(const PeoplePickerScreen()),
        ),
      );
      await tester.pump();

      expect(find.byType(ChatListSkeleton), findsOneWidget);
      expect(find.text(_refreshFailed), findsNothing);
    });

    testWidgets('failed inbox offers a retry instead of "no contacts"', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [chatsProvider.overrideWith(() => _Chats(_failedChats))],
          child: _app(const PeoplePickerScreen()),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text(_refreshFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
    });

    testWidgets('failed search offers a retry instead of "nothing found"', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatsProvider.overrideWith(() => _Chats(_emptyChats)),
            searchRepositoryProvider.overrideWith(
              (Ref ref) => _FailingSearchRepository(ref),
            ),
          ],
          child: _app(const PeoplePickerScreen()),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'alice');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text(_searchFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
    });
  });

  group('CreateGroupMembersScreen async states', () {
    testWidgets('pending inbox shows the skeleton, not "no contacts"', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [chatsProvider.overrideWith(() => _Chats(_pendingChats))],
          child: _app(const CreateGroupMembersScreen()),
        ),
      );
      await tester.pump();

      expect(find.byType(ChatListSkeleton), findsOneWidget);
      expect(find.text('No contacts'), findsNothing);
    });

    testWidgets('failed inbox offers a retry instead of "no contacts"', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [chatsProvider.overrideWith(() => _Chats(_failedChats))],
          child: _app(const CreateGroupMembersScreen()),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text(_refreshFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
      expect(find.text('No contacts'), findsNothing);
    });

    testWidgets('failed search offers a retry instead of "nothing found"', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatsProvider.overrideWith(() => _Chats(_emptyChats)),
            searchRepositoryProvider.overrideWith(
              (Ref ref) => _FailingSearchRepository(ref),
            ),
          ],
          child: _app(const CreateGroupMembersScreen()),
        ),
      );
      await tester.pump();

      await tester.enterText(find.byType(TextField), 'alice');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(find.text(_searchFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
    });
  });

  group('ContactsScreen async states', () {
    Future<void> pumpContacts(
      WidgetTester tester,
      Future<List<ApiChatSummary>> Function() load,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uiSettingsProvider.overrideWith(_Settings.new),
            authProvider.overrideWith(_Auth.new),
            chatsProvider.overrideWith(() => _Chats(load)),
          ],
          child: _app(const ContactsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('failed inbox shows an error with a retry, not an empty book', (
      WidgetTester tester,
    ) async {
      await pumpContacts(tester, _failedChats);

      expect(find.text(_refreshFailed), findsOneWidget);
      expect(find.text(_retry), findsOneWidget);
      expect(
        find.text(
          'No recent contacts yet.\nStart a conversation from the Search tab.',
        ),
        findsNothing,
      );
    });
  });
}
