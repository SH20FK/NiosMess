import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/features/chats/domain/member_candidate.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/search_models.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/repositories/search_repository.dart';

enum PeoplePickerMode {
  direct,
  secret,
}

@immutable
class PeoplePickerKey {
  const PeoplePickerKey({
    required this.sessionId,
    this.mode = PeoplePickerMode.direct,
  });

  final String sessionId;
  final PeoplePickerMode mode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PeoplePickerKey &&
          runtimeType == other.runtimeType &&
          sessionId == other.sessionId &&
          mode == other.mode;

  @override
  int get hashCode => Object.hash(sessionId, mode);
}

@immutable
class PeoplePickerState {
  const PeoplePickerState({
    this.query = '',
    this.recentCandidates = const <MemberCandidate>[],
    this.searchResults = const <MemberCandidate>[],
    this.isSearching = false,
    this.searchFailed = false,
    this.recentCandidatesLoading = false,
    this.recentCandidatesFailed = false,
    this.resolvingHandle,
  });

  final String query;
  final List<MemberCandidate> recentCandidates;
  final List<MemberCandidate> searchResults;
  final bool isSearching;

  /// The last search request threw. The screens owe the user a retry here —
  /// rendering this as "nothing found" claims the server answered with no
  /// matches, which it never did.
  final bool searchFailed;

  /// Recent people mirror the inbox snapshot. While that request is in flight
  /// (or failed) the list is empty for a reason that is not "no contacts", so
  /// screens must show a skeleton or a retry instead of an empty state.
  final bool recentCandidatesLoading;
  final bool recentCandidatesFailed;

  final String? resolvingHandle;

  bool get hasQuery => query.trim().isNotEmpty;

  PeoplePickerState copyWith({
    String? query,
    List<MemberCandidate>? recentCandidates,
    List<MemberCandidate>? searchResults,
    bool? isSearching,
    bool? searchFailed,
    bool? recentCandidatesLoading,
    bool? recentCandidatesFailed,
    String? resolvingHandle,
  }) {
    return PeoplePickerState(
      query: query ?? this.query,
      recentCandidates: recentCandidates ?? this.recentCandidates,
      searchResults: searchResults ?? this.searchResults,
      isSearching: isSearching ?? this.isSearching,
      searchFailed: searchFailed ?? this.searchFailed,
      recentCandidatesLoading:
          recentCandidatesLoading ?? this.recentCandidatesLoading,
      recentCandidatesFailed:
          recentCandidatesFailed ?? this.recentCandidatesFailed,
      resolvingHandle: resolvingHandle,
    );
  }
}

class PeoplePickerController extends Notifier<PeoplePickerState> {
  PeoplePickerController(this.arg);
  final PeoplePickerKey arg;

  Timer? _debounce;
  int _generation = 0;

  @override
  PeoplePickerState build() {
    ref.onDispose(() {
      _debounce?.cancel();
    });

    final chatsAsync = ref.watch(chatsProvider);
    final chats = chatsAsync.value ?? <ApiChatSummary>[];
    final recent = chats
        .map(candidateFromDirectChat)
        .whereType<MemberCandidate>()
        .fold<Map<int, MemberCandidate>>(<int, MemberCandidate>{}, (map, candidate) {
          map[candidate.userId] = candidate;
          return map;
        })
        .values
        .toList(growable: false);

    return PeoplePickerState(
      recentCandidates: recent,
      recentCandidatesLoading:
          chatsAsync.isLoading && !chatsAsync.hasValue,
      recentCandidatesFailed:
          chatsAsync.hasError && !chatsAsync.hasValue,
    );
  }

  void setQuery(String raw) {
    final String q = raw.trim();
    _debounce?.cancel();
    final int generation = ++_generation;

    if (q.isEmpty) {
      state = state.copyWith(
        query: '',
        searchResults: const <MemberCandidate>[],
        isSearching: false,
        searchFailed: false,
      );
      return;
    }

    state = state.copyWith(
      query: q,
      isSearching: true,
      searchFailed: false,
    );

    _debounce = Timer(const Duration(milliseconds: 220), () {
      _executeSearch(q, generation);
    });
  }

  Future<void> _executeSearch(String query, int generation) async {
    final searchRepo = ref.read(searchRepositoryProvider);
    try {
      final ApiSearchResult result = await searchRepo.search(query);
      if (generation != _generation) return;

      final candidates = result.users
          .where((u) => u.id > 0)
          .map((u) => MemberCandidate.fromSearchUser(u))
          .toList(growable: false);

      state = state.copyWith(
        searchResults: candidates,
        isSearching: false,
        searchFailed: false,
      );
    } catch (_) {
      if (generation != _generation) return;
      // A failed request has no answer at all. Flag it so the screens offer a
      // retry instead of the "nothing found" state, which would claim the
      // server searched and returned no matches.
      state = state.copyWith(
        searchResults: const <MemberCandidate>[],
        isSearching: false,
        searchFailed: true,
      );
    }
  }

  /// Re-runs the current query after a failed search. The debounce is skipped
  /// on purpose: the user already waited for the failed attempt.
  void retrySearch() {
    final String q = state.query.trim();
    if (q.isEmpty) return;
    _debounce?.cancel();
    final int generation = ++_generation;
    state = state.copyWith(isSearching: true, searchFailed: false);
    unawaited(_executeSearch(q, generation));
  }

  /// Retries the inbox snapshot the recent-people list is built from.
  void retryRecentCandidates() {
    unawaited(ref.read(chatsProvider.notifier).refresh());
  }

  Future<MemberCandidate?> resolveHandle(String raw) async {
    final String handle = raw.trim().replaceFirst(RegExp(r'^@'), '');
    if (handle.isEmpty) return null;

    state = state.copyWith(resolvingHandle: handle);
    try {
      final searchRepo = ref.read(searchRepositoryProvider);
      final result = await searchRepo.search(handle);
      final matched = result.users
          .where((u) => u.username.toLowerCase() == handle.toLowerCase() && u.id > 0)
          .firstOrNull;

      state = state.copyWith(resolvingHandle: null);
      if (matched != null) {
        return MemberCandidate.fromSearchUser(
          matched,
          source: MemberCandidateSource.usernameLookup,
        );
      }
      return null;
    } catch (_) {
      state = state.copyWith(resolvingHandle: null);
      return null;
    }
  }
}

final peoplePickerControllerProvider =
    NotifierProvider.family<PeoplePickerController, PeoplePickerState, PeoplePickerKey>(
  PeoplePickerController.new,
);
