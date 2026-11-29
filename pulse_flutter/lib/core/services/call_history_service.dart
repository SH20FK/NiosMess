import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';

enum CallType {
  incoming,
  outgoing,
  missed,
}

class CallLogEntry {
  const CallLogEntry({
    required this.id,
    required this.chatId,
    required this.peerUsername,
    required this.peerDisplayName,
    this.peerId,
    this.peerAvatarUrl,
    this.isVideo = false,
    this.isOutgoing = false,
    this.isMissed = false,
    this.durationSeconds = 0,
    required this.timestamp,
  });

  final String id;
  final int chatId;
  final int? peerId;
  final String peerUsername;
  final String peerDisplayName;
  final String? peerAvatarUrl;
  final bool isVideo;
  final bool isOutgoing;
  final bool isMissed;
  final int durationSeconds;
  final DateTime timestamp;

  CallType get callType {
    if (isMissed) return CallType.missed;
    if (isOutgoing) return CallType.outgoing;
    return CallType.incoming;
  }

  String get formattedDuration {
    if (durationSeconds <= 0) return '';
    final int minutes = durationSeconds ~/ 60;
    final int seconds = durationSeconds % 60;
    if (minutes > 0) {
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
    return '$seconds с';
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'chat_id': chatId,
        'peer_id': peerId,
        'peer_username': peerUsername,
        'peer_display_name': peerDisplayName,
        'peer_avatar_url': peerAvatarUrl,
        'is_video': isVideo,
        'is_outgoing': isOutgoing,
        'is_missed': isMissed,
        'duration_seconds': durationSeconds,
        'timestamp': timestamp.toIso8601String(),
      };

  factory CallLogEntry.fromJson(Map<String, dynamic> json) {
    return CallLogEntry(
      id: json['id'] as String? ?? '',
      chatId: (json['chat_id'] as num?)?.toInt() ?? 0,
      peerId: (json['peer_id'] as num?)?.toInt(),
      peerUsername: json['peer_username'] as String? ?? '',
      peerDisplayName: json['peer_display_name'] as String? ??
          json['peer_username'] as String? ??
          'Unknown',
      peerAvatarUrl: json['peer_avatar_url'] as String?,
      isVideo: json['is_video'] == true,
      isOutgoing: json['is_outgoing'] == true,
      isMissed: json['is_missed'] == true,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

/// What one account has cleared from the call journal.
///
/// The journal is only a projection of chat messages: [syncFromChats] rebuilds
/// entries from each direct chat's last message, and the source messages stay
/// in the chats. Dropping the local list alone therefore restores every old
/// call on the next sync. This marker remembers what was cleared and is stored
/// per account, so one account's clears never hide another account's calls.
class _ClearedCallHistory {
  const _ClearedCallHistory({
    required this.clearedAtMs,
    this.entryIds = const <String>{},
    this.chatMessageFloors = const <int, int>{},
  });

  /// Wall-clock boundary in epoch milliseconds. Used only for chats this
  /// device has never seen a message id for. `0` means "no boundary".
  final int clearedAtMs;

  /// Entry ids that must never be rebuilt from their source message.
  final Set<String> entryIds;

  /// chat id -> newest message id known when the journal was cleared.
  final Map<int, int> chatMessageFloors;

  bool hides({
    required String entryId,
    required int chatId,
    required DateTime sentAt,
    int? messageId,
  }) {
    if (entryIds.contains(entryId)) return true;
    final int? floor = chatMessageFloors[chatId];
    if (floor != null && floor > 0) {
      // Exact and clock independent: message ids inside a chat only grow, so
      // anything at or below the floor existed before the clear. New calls get
      // a higher id and surface immediately, even under clock skew.
      return messageId != null && messageId > 0 && messageId <= floor;
    }
    return clearedAtMs > 0 && sentAt.millisecondsSinceEpoch <= clearedAtMs;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'cleared_at_ms': clearedAtMs,
        'entry_ids': entryIds.toList(growable: false),
        'chat_message_floors': chatMessageFloors.map(
          (int chatId, int messageId) =>
              MapEntry<String, int>('$chatId', messageId),
        ),
      };

  factory _ClearedCallHistory.fromJson(Map<String, dynamic> json) {
    final Set<String> ids = <String>{};
    final dynamic rawIds = json['entry_ids'];
    if (rawIds is List) {
      for (final dynamic id in rawIds) {
        if (id is String && id.isNotEmpty) ids.add(id);
      }
    }

    final Map<int, int> floors = <int, int>{};
    final dynamic rawFloors = json['chat_message_floors'];
    if (rawFloors is Map) {
      rawFloors.forEach((dynamic key, dynamic value) {
        final int? chatId = int.tryParse('$key');
        final int? messageId = value is num
            ? value.toInt()
            : int.tryParse('$value');
        if (chatId != null && messageId != null && messageId > 0) {
          floors[chatId] = messageId;
        }
      });
    }

    return _ClearedCallHistory(
      clearedAtMs: (json['cleared_at_ms'] as num?)?.toInt() ?? 0,
      entryIds: ids,
      chatMessageFloors: floors,
    );
  }
}

class CallHistoryNotifier extends Notifier<List<CallLogEntry>> {
  static const String _storageKey = 'niosmess_call_history_v1';
  static const String _clearMarkerPrefix = 'niosmess_call_history_cleared_';
  static const int _maxTombstones = 300;

  /// Bumped by [clearHistory] so an in-flight [_loadFromStorage] cannot put the
  /// cleared entries back.
  int _epoch = 0;
  _ClearedCallHistory? _cleared;
  final Map<int, int> _observedChatMessageIds = <int, int>{};

  @override
  List<CallLogEntry> build() {
    _loadFromStorage();
    return const <CallLogEntry>[];
  }

  bool _isCurrent(int epoch) => epoch == _epoch && ref.mounted;

  int _currentAccountId() => ref.read(authProvider).session?.userId ?? 0;

  String _clearMarkerKey(int accountId) =>
      '$_clearMarkerPrefix${accountId > 0 ? accountId : 'anonymous'}';

  Future<void> _loadFromStorage() async {
    final int epoch = _epoch;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final int accountId = _currentAccountId();
      final _ClearedCallHistory? marker = _readClearMarker(prefs, accountId);
      if (!_isCurrent(epoch)) return;
      _cleared = marker;

      final String? raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = jsonDecode(raw);
        if (decoded is List) {
          final List<CallLogEntry> list = decoded
              .whereType<Map>()
              .map((Map m) =>
                  CallLogEntry.fromJson(Map<String, dynamic>.from(m)))
              .where((CallLogEntry entry) =>
                  marker == null ||
                  !marker.hides(
                    entryId: entry.id,
                    chatId: entry.chatId,
                    sentAt: entry.timestamp,
                    messageId: _messageIdFromEntryId(entry.id),
                  ))
              .toList(growable: false);
          if (_isCurrent(epoch)) state = list;
        }
      }
    } catch (_) {}

    if (!_isCurrent(epoch)) return;

    // Auto-sync with current chat list
    final List<ApiChatSummary>? chats = ref.read(chatsProvider).value;
    final int myUserId = _currentAccountId();
    if (chats != null && chats.isNotEmpty) {
      syncFromChats(chats, myUserId);
    }
  }

  _ClearedCallHistory? _readClearMarker(
    SharedPreferences prefs,
    int accountId,
  ) {
    try {
      final String? raw = prefs.getString(_clearMarkerKey(accountId));
      if (raw == null || raw.isEmpty) return null;
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return _ClearedCallHistory.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return null;
    }
  }

  static int? _messageIdFromEntryId(String entryId) {
    const String separator = '_msg_';
    final int index = entryId.lastIndexOf(separator);
    if (index < 0) return null;
    return int.tryParse(entryId.substring(index + separator.length));
  }

  Set<String> _capEntryIds(Set<String> ids) {
    if (ids.length <= _maxTombstones) return ids;
    return ids.skip(ids.length - _maxTombstones).toSet();
  }

  /// Builds the marker for "clear everything that exists right now".
  ///
  /// The per-chat message floors come from the newest ids already observed, so
  /// the decision for a known chat never depends on the device clock.
  _ClearedCallHistory _buildClearedMarker() {
    final Set<String> ids = <String>{...?_cleared?.entryIds};
    for (final CallLogEntry entry in state) {
      if (entry.id.isNotEmpty) ids.add(entry.id);
    }

    final Map<int, int> floors = <int, int>{...?_cleared?.chatMessageFloors};
    void raiseFloor(int chatId, int messageId) {
      if (chatId <= 0 || messageId <= 0) return;
      final int previous = floors[chatId] ?? 0;
      if (messageId > previous) floors[chatId] = messageId;
    }

    _observedChatMessageIds.forEach(raiseFloor);
    for (final CallLogEntry entry in state) {
      final int? messageId = _messageIdFromEntryId(entry.id);
      if (messageId != null) raiseFloor(entry.chatId, messageId);
    }

    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final int previousMs = _cleared?.clearedAtMs ?? 0;
    return _ClearedCallHistory(
      clearedAtMs: nowMs > previousMs ? nowMs : previousMs,
      entryIds: _capEntryIds(ids),
      chatMessageFloors: floors,
    );
  }

  Future<void> addEntry(CallLogEntry entry) async {
    // Prevent duplicate entries with same ID or same chat within 5 seconds
    final List<CallLogEntry> updated = <CallLogEntry>[
      entry,
      ...state.where((CallLogEntry e) => e.id != entry.id),
    ];
    // Keep max 150 items
    final List<CallLogEntry> capped =
        updated.take(150).toList(growable: false);
    state = capped;
    await _saveToStorage(capped);
  }

  Future<void> removeEntry(String id) async {
    final List<CallLogEntry> updated =
        state.where((CallLogEntry e) => e.id != id).toList(growable: false);
    state = updated;

    // The source message stays in the chat, so remember the removal or the
    // next sync would put the same call back into the journal.
    final Set<String> ids = <String>{...?_cleared?.entryIds};
    if (id.isNotEmpty) ids.add(id);
    final _ClearedCallHistory marker = _ClearedCallHistory(
      clearedAtMs: _cleared?.clearedAtMs ?? 0,
      entryIds: _capEntryIds(ids),
      chatMessageFloors: _cleared?.chatMessageFloors ?? const <int, int>{},
    );
    _cleared = marker;
    final int accountId = _currentAccountId();

    await _saveToStorage(updated);
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _clearMarkerKey(accountId),
        jsonEncode(marker.toJson()),
      );
    } catch (_) {}
  }

  Future<void> clearHistory() async {
    _epoch++;
    // Read the marker before emptying `state`, so every visible entry becomes
    // an explicit tombstone.
    final _ClearedCallHistory marker = _buildClearedMarker();
    final int accountId = _currentAccountId();
    state = const <CallLogEntry>[];
    _cleared = marker;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
      await prefs.setString(
        _clearMarkerKey(accountId),
        jsonEncode(marker.toJson()),
      );
    } catch (_) {}
  }

  /// Extracts call records from chat messages and merges with local log
  void syncFromChats(List<ApiChatSummary> chats, int currentUserId) {
    // Remember the newest message id per chat so a later clear can tell old
    // messages from new ones without relying on clocks.
    for (final ApiChatSummary chat in chats) {
      if (chat.chatType != 'direct') continue;
      final int messageId = chat.lastMessage?.id ?? 0;
      if (messageId <= 0) continue;
      final int previous = _observedChatMessageIds[chat.id] ?? 0;
      if (messageId > previous) _observedChatMessageIds[chat.id] = messageId;
    }

    final _ClearedCallHistory? marker = _cleared;
    final List<CallLogEntry> current = List<CallLogEntry>.from(state);
    final Set<String> existingIds = current.map((CallLogEntry e) => e.id).toSet();
    bool changed = false;

    for (final ApiChatSummary chat in chats) {
      if (chat.chatType != 'direct') continue;
      final ApiMessage? msg = chat.lastMessage;
      if (msg == null || !msg.isCallEvent) continue;

      final String entryId = 'chat_${chat.id}_msg_${msg.id}';
      if (existingIds.contains(entryId)) continue;
      if (marker != null &&
          marker.hides(
            entryId: entryId,
            chatId: chat.id,
            sentAt: msg.sentAt,
            messageId: msg.id,
          )) {
        continue;
      }

      // systemEvent carries structured call metadata; the text substrings
      // inside the ApiMessage getters are only a legacy fallback.
      final bool isVideo = msg.isCallVideo ||
          (msg.mediaType?.contains('video') ?? false);
      final bool isMissed = msg.isCallMissed;
      final bool isOutgoing =
          currentUserId > 0 && msg.senderId == currentUserId;

      current.add(CallLogEntry(
        id: entryId,
        chatId: chat.id,
        peerId: isOutgoing ? null : msg.senderId,
        peerUsername: chat.username ?? '',
        peerDisplayName: chat.name,
        peerAvatarUrl: chat.avatarUrl,
        isVideo: isVideo,
        isOutgoing: isOutgoing,
        isMissed: isMissed,
        durationSeconds: msg.mediaDuration ?? 0,
        timestamp: msg.sentAt,
      ));
      existingIds.add(entryId);
      changed = true;
    }

    if (changed) {
      current.sort((CallLogEntry a, CallLogEntry b) =>
          b.timestamp.compareTo(a.timestamp));
      state = current.take(150).toList(growable: false);
      _saveToStorage(state);
    }
  }

  Future<void> _saveToStorage(List<CallLogEntry> list) async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String encoded =
          jsonEncode(list.map((CallLogEntry e) => e.toJson()).toList());
      await prefs.setString(_storageKey, encoded);
    } catch (_) {}
  }
}

final NotifierProvider<CallHistoryNotifier, List<CallLogEntry>>
    callHistoryProvider =
    NotifierProvider<CallHistoryNotifier, List<CallLogEntry>>(
  CallHistoryNotifier.new,
);

final Provider<int> missedCallsCountProvider = Provider<int>((Ref ref) {
  final List<CallLogEntry> list = ref.watch(callHistoryProvider);
  return list.where((CallLogEntry e) => e.isMissed).length;
});
