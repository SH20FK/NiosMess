import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';

/// Bit flags matching `crates/nios_core/src/storage/fact_extractor.rs`.
abstract final class ChatFacetMask {
  static const int date = 1 << 0;
  static const int amount = 1 << 1;
  static const int link = 1 << 2;
}

@immutable
class ChatFacetCounts {
  const ChatFacetCounts({
    this.linkCount = 0,
    this.amountCount = 0,
    this.dateCount = 0,
  });

  final int linkCount;
  final int amountCount;
  final int dateCount;

  bool get isEmpty => linkCount == 0 && amountCount == 0 && dateCount == 0;
}

@immutable
class ChatFacetResultItem {
  const ChatFacetResultItem({
    required this.msgId,
    required this.normDisplay,
    required this.snippet,
    this.sentAt,
  });

  final int msgId;
  final String normDisplay;
  final String snippet;
  final DateTime? sentAt;
}

@immutable
class ChatFacetsState {
  const ChatFacetsState({
    this.counts = const ChatFacetCounts(),
    this.activeMask = 0,
    this.results = const <ChatFacetResultItem>[],
    this.query = '',
    this.isLoading = false,
    this.error,
  });

  final ChatFacetCounts counts;
  final int activeMask;
  final List<ChatFacetResultItem> results;
  final String query;
  final bool isLoading;
  final String? error;

  bool isFacetSelected(int bit) => (activeMask & bit) != 0;

  ChatFacetsState copyWith({
    ChatFacetCounts? counts,
    int? activeMask,
    List<ChatFacetResultItem>? results,
    String? query,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ChatFacetsState(
      counts: counts ?? this.counts,
      activeMask: activeMask ?? this.activeMask,
      results: results ?? this.results,
      query: query ?? this.query,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// Pure-Dart deterministic facet extractor for in-memory fallback when
/// `NiosStorage` isn't open (e.g., widget tests or fresh browser session).
abstract final class ChatFacetLocalMatcher {
  static final RegExp _linkRe = RegExp(
    r'https?://[^\s]+|\bt\.me/[^\s]+|\b[a-zA-Z0-9-]+\.(?:ru|com|org|net|io|me)\b',
    caseSensitive: false,
  );
  static final RegExp _amountRe = RegExp(
    r'(?:\d[\d\s.,]*\s?(?:₽|руб\.?|рублей|рубля|рубль|usd|eur|евро|\$|€))|(?:(?:\$|€)\s?\d[\d\s.,]*)',
    caseSensitive: false,
  );
  static final RegExp _dateRe = RegExp(
    r'(?<![vV\d:])\b(?:\d{1,2}\.\d{2}(?:\.\d{4})?|сегодня|завтра|послезавтра|понедельник|вторник|среду|четверг|пятницу|субботу|воскресенье)\b',
    caseSensitive: false,
  );

  static String? matchLink(String text) => _linkRe.firstMatch(text)?.group(0);

  static String? matchAmount(String text) =>
      _amountRe.firstMatch(text)?.group(0)?.trim();

  static String? matchDate(String text) => _dateRe.firstMatch(text)?.group(0);

  static int maskForText(String text) {
    int mask = 0;
    if (matchLink(text) != null) mask |= ChatFacetMask.link;
    if (matchAmount(text) != null) mask |= ChatFacetMask.amount;
    if (matchDate(text) != null) mask |= ChatFacetMask.date;
    return mask;
  }
}

class ChatFacetsNotifier extends Notifier<ChatFacetsState> {
  ChatFacetsNotifier(this.chatId);

  final int chatId;

  @override
  ChatFacetsState build() => const ChatFacetsState();

  void setCounts(ChatFacetCounts counts) {
    state = state.copyWith(counts: counts, clearError: true);
  }

  void setQuery(String query) {
    state = state.copyWith(query: query, clearError: true);
  }

  void toggleFacet(int bit) {
    final int nextMask = (state.activeMask & bit) != 0
        ? (state.activeMask & ~bit)
        : (state.activeMask | bit);
    state = state.copyWith(activeMask: nextMask, clearError: true);
  }

  void setResults(List<ChatFacetResultItem> results) {
    state = state.copyWith(results: results, isLoading: false, clearError: true);
  }

  void setLoading(bool loading) {
    state = state.copyWith(isLoading: loading);
  }

  void setError(String message) {
    state = state.copyWith(isLoading: false, error: message);
  }

  /// Loads facet counts from `NiosStorage` when open, running a cooperative
  /// backfill batch (`<= 64`) or falling back to in-memory indexing.
  Future<void> loadFromStorage({
    required int accountId,
    Iterable<({int id, String text, DateTime? sentAt})> fallbackMessages =
        const <({int id, String text, DateTime? sentAt})>[],
  }) async {
    if (!NiosStorage.isOpen) {
      indexMessages(fallbackMessages);
      return;
    }
    try {
      await NiosStorage.backfillFacetsStep(
        accountId: accountId,
        chatIdFilter: chatId,
        maxBatch: 64,
      );
      final NiosFacetCounts counts = await NiosStorage.getFacetCounts(
        accountId: accountId,
        chatId: chatId,
      );
      setCounts(
        ChatFacetCounts(
          linkCount: counts.linkCount,
          amountCount: counts.amountCount,
          dateCount: counts.dateCount,
        ),
      );
    } catch (_) {
      indexMessages(fallbackMessages);
    }
  }

  /// Queries matching messages from `NiosStorage` (`queryFacets` / `searchMessages`)
  /// when open, or falls back to in-memory filtering.
  Future<void> runQuery({
    required int accountId,
    Iterable<({int id, String text, DateTime? sentAt})> fallbackMessages =
        const <({int id, String text, DateTime? sentAt})>[],
  }) async {
    if (!NiosStorage.isOpen) {
      indexMessages(fallbackMessages);
      return;
    }
    final String q = state.query.trim();
    final int mask = state.activeMask;
    if (mask == 0 && q.isEmpty) {
      setResults(const <ChatFacetResultItem>[]);
      return;
    }
    setLoading(true);
    try {
      if (mask != 0) {
        final List<NiosFacetHit> hits = await NiosStorage.queryFacets(
          accountId: accountId,
          chatId: chatId,
          filterMask: mask,
          limit: 50,
        );
        final List<ChatFacetResultItem> items = hits
            .where(
              (NiosFacetHit h) =>
                  q.isEmpty ||
                  h.normDisplay.toLowerCase().contains(q.toLowerCase()) ||
                  h.payloadJson.toLowerCase().contains(q.toLowerCase()),
            )
            .map(
              (NiosFacetHit h) => ChatFacetResultItem(
                msgId: h.msgId,
                normDisplay: h.normDisplay,
                snippet: h.normDisplay,
                sentAt: h.sentMicros > 0
                    ? DateTime.fromMicrosecondsSinceEpoch(h.sentMicros)
                    : null,
              ),
            )
            .toList(growable: false);
        setResults(items);
      } else {
        final List<NiosSearchHit> hits = await NiosStorage.searchMessages(
          accountId: accountId,
          query: q,
          chatIdFilter: chatId,
          limit: 50,
        );
        setResults(
          hits
              .map(
                (NiosSearchHit h) => ChatFacetResultItem(
                  msgId: h.msgId,
                  normDisplay: '',
                  snippet: q,
                  sentAt: h.sentMicros > 0
                      ? DateTime.fromMicrosecondsSinceEpoch(h.sentMicros)
                      : null,
                ),
              )
              .toList(growable: false),
        );
      }
    } catch (_) {
      indexMessages(fallbackMessages);
    }
  }

  /// Indexes in-memory messages for instant fallback counting & filtering.
  void indexMessages(Iterable<({int id, String text, DateTime? sentAt})> messages) {
    int links = 0;
    int amounts = 0;
    int dates = 0;
    final List<ChatFacetResultItem> hits = <ChatFacetResultItem>[];
    final String q = state.query.trim().toLowerCase();

    for (final ({int id, String text, DateTime? sentAt}) msg in messages) {
      if (msg.text.isEmpty) continue;
      final String? link = ChatFacetLocalMatcher.matchLink(msg.text);
      final String? amount = ChatFacetLocalMatcher.matchAmount(msg.text);
      final String? date = ChatFacetLocalMatcher.matchDate(msg.text);
      if (link != null) links++;
      if (amount != null) amounts++;
      if (date != null) dates++;

      int mask = 0;
      if (link != null) mask |= ChatFacetMask.link;
      if (amount != null) mask |= ChatFacetMask.amount;
      if (date != null) mask |= ChatFacetMask.date;

      final bool maskOk =
          state.activeMask == 0 || (mask & state.activeMask) == state.activeMask;
      final bool queryOk = q.isEmpty || msg.text.toLowerCase().contains(q);
      if (maskOk && queryOk && (state.activeMask != 0 || q.isNotEmpty)) {
        final String display = (state.activeMask & ChatFacetMask.amount) != 0
            ? (amount ?? '')
            : (state.activeMask & ChatFacetMask.link) != 0
                ? (link ?? '')
                : (state.activeMask & ChatFacetMask.date) != 0
                    ? (date ?? '')
                    : (amount ?? link ?? date ?? '');
        hits.add(
          ChatFacetResultItem(
            msgId: msg.id,
            normDisplay: display,
            snippet: msg.text,
            sentAt: msg.sentAt,
          ),
        );
      }
    }

    hits.sort((ChatFacetResultItem a, ChatFacetResultItem b) =>
        b.msgId.compareTo(a.msgId));
    state = state.copyWith(
      counts: ChatFacetCounts(
        linkCount: links,
        amountCount: amounts,
        dateCount: dates,
      ),
      results: hits.take(50).toList(growable: false),
      isLoading: false,
      clearError: true,
    );
  }
}

final chatFacetsProvider = NotifierProvider.family<ChatFacetsNotifier,
    ChatFacetsState, int>(ChatFacetsNotifier.new);
