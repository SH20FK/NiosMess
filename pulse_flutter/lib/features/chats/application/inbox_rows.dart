import 'dart:collection';

import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/chat_productivity.dart';
import 'package:pulse_flutter/providers/chat_filter_provider.dart';

/// The rows of one inbox scope, in display order.
///
/// The sliver delegate resolves a chat to its slot on every rebuild through
/// `findChildIndexCallback`, so the id→slot map is built once here, with the
/// rows themselves, instead of on each build of the screen. The lists are
/// copies and are never written to after construction: one instance can serve
/// any number of builds.
class InboxRows {
  factory InboxRows({
    required List<ApiChatSummary> archived,
    required List<ApiChatSummary> rows,
    required bool isArchive,
  }) {
    final Map<int, int> slots = <int, int>{};
    bool hasSaved = false;
    for (int i = 0; i < rows.length; i++) {
      final ApiChatSummary chat = rows[i];
      // A repeated id keeps its later slot, as the inline map always did.
      slots[chat.id] = i;
      hasSaved = hasSaved || chat.isSaved;
    }
    int archivedUnread = 0;
    for (final ApiChatSummary chat in archived) {
      if (chat.hasUnread) archivedUnread++;
    }
    return InboxRows._(
      archived: archived,
      rows: rows,
      isArchive: isArchive,
      slots: slots,
      hasSaved: hasSaved,
      archivedUnread: archivedUnread,
    );
  }

  InboxRows._({
    required this.archived,
    required List<ApiChatSummary> rows,
    required this.isArchive,
    required Map<int, int> slots,
    required this.hasSaved,
    required this.archivedUnread,
  }) : rows = UnmodifiableListView<ApiChatSummary>(rows),
       _slots = slots;

  /// Every archived chat of the snapshot, inbox and archive view alike.
  final List<ApiChatSummary> archived;

  /// The rows in display order. Read-only: build a new [InboxRows] to change
  /// them.
  final List<ApiChatSummary> rows;

  /// The rows show the archive instead of the inbox.
  final bool isArchive;

  /// Archived chats that ask for attention.
  final int archivedUnread;

  /// Whether one of the rows is the self-chat ("Избранное").
  final bool hasSaved;

  final Map<int, int> _slots;

  bool get isEmpty => rows.isEmpty;
  int get length => rows.length;
  ApiChatSummary operator [](int index) => rows[index];

  /// Slot of [chatId] in [rows], or `null` when it is not shown.
  int? slotOf(int chatId) => _slots[chatId];

  /// Derives the rows of one scope: the type filter, the folder, the archive
  /// view, and the self-chat that leads the main inbox.
  ///
  /// A pure function of its arguments, so [InboxRowsCache] may replay the
  /// result as long as they do not change.
  static InboxRows derive({
    required List<ApiChatSummary> chats,
    required ChatFilter filter,
    required ChatFolder? folder,
    required bool archiveOpen,
  }) {
    final List<ApiChatSummary> archived = chats
        .where((ApiChatSummary c) => c.isArchived)
        .toList(growable: false);
    final bool open = archiveOpen && archived.isNotEmpty;
    // Archived chats live in the archive only: no filter or folder lists them.
    final List<ApiChatSummary> rows = open
        ? List<ApiChatSummary>.of(archived)
        : List<ApiChatSummary>.of(
            _applyFilter(
              (folder == null ? chats : chats.where(folder.includes))
                  .where((ApiChatSummary c) => !c.isArchived)
                  .toList(),
              filter,
            ),
          );
    // The self-chat is always the first pinned item in the main inbox.
    if (!open && folder == null && filter == ChatFilter.all) {
      final int index = rows.indexWhere((ApiChatSummary chat) => chat.isSaved);
      if (index > 0) rows.insert(0, rows.removeAt(index));
    }
    return InboxRows(archived: archived, rows: rows, isArchive: open);
  }

  static List<ApiChatSummary> _applyFilter(
    List<ApiChatSummary> chats,
    ChatFilter filter,
  ) {
    switch (filter) {
      case ChatFilter.all:
        return chats;
      case ChatFilter.unread:
        return chats
            .where((ApiChatSummary c) => c.hasUnread)
            .toList(growable: false);
      case ChatFilter.groups:
        return chats
            .where((ApiChatSummary c) => c.chatType == 'group')
            .toList(growable: false);
      case ChatFilter.channels:
        return chats
            .where((ApiChatSummary c) => c.chatType == 'channel')
            .toList(growable: false);
      case ChatFilter.direct:
        return chats
            .where((ApiChatSummary c) => c.chatType == 'direct' && !c.isBotChat)
            .toList(growable: false);
      case ChatFilter.bots:
        return chats
            .where((ApiChatSummary c) => c.chatType == 'bot' || c.isBotChat)
            .toList(growable: false);
    }
  }
}

/// Reuses the last [InboxRows] for as long as its scope stays the same.
///
/// The four inputs fully determine the rows and their slots: [chats] is the
/// immutable snapshot held by the list provider (every update publishes a new
/// list), [folder] is an immutable value compared by identity, [filter] is an
/// enum, and [archiveOpen] is a flag. A rebuild that touches none of them —
/// entering selection mode, toggling compact mode, opening the row menu —
/// therefore costs four comparisons instead of a walk over every chat, and the
/// delegate keeps the very same lookup it had before.
///
/// Comparing by identity is what keeps this cheap; nothing in the app writes to
/// a published chat list or to a [ChatFolder], so an instance that is still the
/// same is still the truth.
class InboxRowsCache {
  List<ApiChatSummary>? _chats;
  ChatFilter? _filter;
  ChatFolder? _folder;
  bool _archiveOpen = false;
  InboxRows? _rows;

  InboxRows resolve({
    required List<ApiChatSummary> chats,
    required ChatFilter filter,
    required ChatFolder? folder,
    required bool archiveOpen,
  }) {
    final InboxRows? cached = _rows;
    if (cached != null &&
        identical(_chats, chats) &&
        _filter == filter &&
        identical(_folder, folder) &&
        _archiveOpen == archiveOpen) {
      return cached;
    }
    final InboxRows rows = InboxRows.derive(
      chats: chats,
      filter: filter,
      folder: folder,
      archiveOpen: archiveOpen,
    );
    _chats = chats;
    _filter = filter;
    _folder = folder;
    _archiveOpen = archiveOpen;
    _rows = rows;
    return rows;
  }
}
