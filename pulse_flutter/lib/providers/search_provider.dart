import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/models/api/search_models.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/post_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/repositories/search_repository.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/niosgram_provider.dart';

class DebouncedSearchNotifier extends AsyncNotifier<ApiSearchResult> {
  Timer? _debounce;
  int _seq = 0;
  String _currentQuery = '';

  String get currentQuery => _currentQuery;
  bool get hasActiveQuery => _currentQuery.trim().isNotEmpty;

  @override
  ApiSearchResult build() {
    _currentQuery = '';
    ref.onDispose(() {
      _debounce?.cancel();
    });
    return const ApiSearchResult.empty();
  }

  void search(String query) {
    _debounce?.cancel();
    _currentQuery = query;
    final String trimmed = query.trim();
    if (trimmed.isEmpty) {
      state = const AsyncData<ApiSearchResult>(ApiSearchResult.empty());
      return;
    }

    final chatsAsync = ref.read(chatsProvider);
    final List<ApiChatSummary> localChats = chatsAsync.value ?? [];
    final String lowerQuery = trimmed.toLowerCase();

    final List<ApiSearchChat> localMatchingChats = <ApiSearchChat>[];
    final List<ApiSearchUser> localMatchingUsers = <ApiSearchUser>[];
    final List<ApiSearchMessage> localMatchingMessages = <ApiSearchMessage>[];

    for (final ApiChatSummary chat in localChats) {
      final String name = chat.name;
      final String? username = chat.username;
      final String? lastMsg = chat.lastMessage?.content;

      final bool nameMatch = name.toLowerCase().contains(lowerQuery);
      final bool userMatch =
          username != null && username.toLowerCase().contains(lowerQuery);
      final bool msgMatch =
          lastMsg != null && lastMsg.toLowerCase().contains(lowerQuery);

      if (nameMatch || userMatch) {
        localMatchingChats.add(ApiSearchChat(
          id: chat.id,
          chatType: chat.chatType,
          name: chat.name,
          username: chat.username,
          avatarUrl: chat.avatarUrl,
          membersCount: chat.membersCount,
        ));
      }

      if (chat.chatType == 'direct' && (nameMatch || userMatch)) {
        localMatchingUsers.add(ApiSearchUser(
          id: chat.id,
          username: username ?? '',
          displayName: name,
          avatarUrl: chat.avatarUrl,
          bio: chat.description,
          badges: chat.partnerBadges,
        ));
      }

      if (msgMatch && chat.lastMessage != null) {
        localMatchingMessages.add(ApiSearchMessage(
          id: chat.lastMessage!.id,
          chatId: chat.id,
          content: chat.lastMessage!.content,
          senderDisplayName: chat.name,
          senderUsername: chat.username,
        ));
      }
    }

    final niosgramState = ref.read(niosgramProvider).value;
    final List<NgPost> localPosts = niosgramState?.posts ?? const <NgPost>[];
    final List<NgPost> localMatchingPosts = <NgPost>[];
    for (final NgPost post in localPosts) {
      if (post.content.toLowerCase().contains(lowerQuery) ||
          post.author.username.toLowerCase().contains(lowerQuery) ||
          post.author.displayName.toLowerCase().contains(lowerQuery)) {
        localMatchingPosts.add(post);
      }
    }

    final int searchSeq = ++_seq;
    // Update state instantly with local matches so the user sees results immediately
    state = AsyncData<ApiSearchResult>(ApiSearchResult(
      users: localMatchingUsers,
      chats: localMatchingChats,
      messages: localMatchingMessages,
      posts: localMatchingPosts,
    ));

    final int? accountId = ref.read(authProvider).session?.userId;
    final List<ApiSearchMessage> accumulatedMessages =
        List<ApiSearchMessage>.of(localMatchingMessages);

    if (NiosStorage.isOpen && accountId != null && trimmed.length >= 2) {
      unawaited(
        _augmentWithEncryptedArchiveSearch(
          seq: searchSeq,
          accountId: accountId,
          query: trimmed,
          localChats: localMatchingChats,
          localUsers: localMatchingUsers,
          accumulatedMessages: accumulatedMessages,
          localPosts: localMatchingPosts,
        ),
      );
    }

    // Debounce the backend request
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _executeSearch(
        searchSeq,
        trimmed,
        localMatchingChats,
        localMatchingUsers,
        accumulatedMessages,
        localMatchingPosts,
      );
    });
  }

  Future<void> _augmentWithEncryptedArchiveSearch({
    required int seq,
    required int accountId,
    required String query,
    required List<ApiSearchChat> localChats,
    required List<ApiSearchUser> localUsers,
    required List<ApiSearchMessage> accumulatedMessages,
    required List<NgPost> localPosts,
  }) async {
    try {
      final hits = await NiosStorage.searchMessages(
        accountId: accountId,
        query: query,
        limit: 30,
      );
      if (seq != _seq || hits.isEmpty || !ref.mounted) return;
      final existingAccumulated = <int>{
        for (final m in accumulatedMessages) m.id,
      };
      final newlyFound = <ApiSearchMessage>[];
      for (final hit in hits) {
        final decoded = jsonDecode(hit.payloadJson);
        if (decoded is! Map) continue;
        final msg = ApiSearchMessage.fromJson(
          Map<String, dynamic>.from(decoded),
        );
        if (msg.content.trim().isEmpty) continue;
        newlyFound.add(msg);
        if (!existingAccumulated.contains(msg.id)) {
          existingAccumulated.add(msg.id);
          accumulatedMessages.add(msg);
        }
      }
      if (newlyFound.isEmpty || seq != _seq || !ref.mounted) return;

      // Merge into whatever is currently on screen (including remote hits if `_executeSearch` finished first).
      final current = state.value;
      final baseUsers = current?.users ?? localUsers;
      final baseChats = current?.chats ?? localChats;
      final basePosts = current?.posts ?? localPosts;
      final baseMessages = current?.messages ?? accumulatedMessages;
      final seenIds = <int>{for (final m in baseMessages) m.id};
      final mergedMessages = List<ApiSearchMessage>.of(baseMessages);
      var changed = current == null;
      for (final msg in newlyFound) {
        if (seenIds.add(msg.id)) {
          mergedMessages.add(msg);
          changed = true;
        }
      }
      if (!changed || seq != _seq || !ref.mounted) return;
      state = AsyncData<ApiSearchResult>(
        ApiSearchResult(
          users: baseUsers,
          chats: baseChats,
          messages: List<ApiSearchMessage>.unmodifiable(mergedMessages),
          posts: basePosts,
        ),
      );
    } catch (_) {
      // Encrypted local archive search failure never breaks remote search.
    }
  }

  Future<void> _executeSearch(
    int seq,
    String query,
    List<ApiSearchChat> localChats,
    List<ApiSearchUser> localUsers,
    List<ApiSearchMessage> localMessages,
    List<NgPost> localPosts,
  ) async {
    try {
      final ApiSearchResult backendResult = await ref
          .read(searchRepositoryProvider)
          .search(query);

      final Map<int, ApiSearchChat> mergedChats = <int, ApiSearchChat>{
        for (final c in localChats) c.id: c,
      };
      for (final c in backendResult.chats) {
        mergedChats[c.id] = c;
      }

      final Map<String, ApiSearchUser> mergedUsers = <String, ApiSearchUser>{
        for (final u in localUsers)
          if (u.username.isNotEmpty) u.username.toLowerCase(): u,
      };
      for (final u in backendResult.users) {
        if (u.username.isNotEmpty) {
          mergedUsers[u.username.toLowerCase()] = u;
        } else {
          mergedUsers['id_${u.id}'] = u;
        }
      }

      final Map<int, ApiSearchMessage> mergedMessages = <int, ApiSearchMessage>{
        for (final m in localMessages) m.id: m,
      };
      for (final m in backendResult.messages) {
        mergedMessages[m.id] = m;
      }

      final Map<int, NgPost> mergedPosts = <int, NgPost>{
        for (final p in localPosts) p.id: p,
      };
      for (final p in backendResult.posts) {
        mergedPosts[p.id] = p;
      }

      final ApiSearchResult finalResult = ApiSearchResult(
        users: mergedUsers.values.toList(),
        chats: mergedChats.values.toList(),
        messages: mergedMessages.values.toList(),
        posts: mergedPosts.values.toList(),
      );

      if (seq == _seq) {
        state = AsyncData<ApiSearchResult>(finalResult);
      }
    } on Object {
      if (seq == _seq) {
        state = AsyncData<ApiSearchResult>(ApiSearchResult(
          users: localUsers,
          chats: localChats,
          messages: localMessages,
          posts: localPosts,
        ));
      }
    }
  }

  void clear() {
    _debounce?.cancel();
    _currentQuery = '';
    _seq++;
    state = const AsyncData<ApiSearchResult>(ApiSearchResult.empty());
  }
}

final AsyncNotifierProvider<DebouncedSearchNotifier, ApiSearchResult>
debouncedSearchProvider =
    AsyncNotifierProvider<DebouncedSearchNotifier, ApiSearchResult>(
      DebouncedSearchNotifier.new,
    );

