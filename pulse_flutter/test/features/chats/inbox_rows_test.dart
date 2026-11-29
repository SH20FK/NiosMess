import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/features/chats/application/inbox_rows.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/chat_productivity.dart';
import 'package:pulse_flutter/providers/chat_filter_provider.dart';

ApiChatSummary _chat(
  int id, {
  bool unread = false,
  bool archived = false,
  bool saved = false,
  String type = 'direct',
  String? username,
}) => ApiChatSummary(
  id: id,
  chatType: type,
  name: 'Chat $id',
  unreadCount: unread ? 1 : 0,
  membersCount: 2,
  isSaved: saved,
  isArchived: archived,
  username: username,
);

List<int> _ids(List<ApiChatSummary> chats) =>
    chats.map((ApiChatSummary c) => c.id).toList();

void main() {
  group('InboxRows.derive', () {
    test('slots follow the display order', () {
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1),
        _chat(2),
        _chat(3),
      ];
      final InboxRows rows = InboxRows.derive(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(_ids(rows.rows), <int>[1, 2, 3]);
      expect(rows.length, 3);
      expect(rows.isEmpty, isFalse);
      expect(rows.slotOf(1), 0);
      expect(rows.slotOf(3), 2);
      expect(rows.slotOf(99), isNull);
      expect(rows[1].id, 2);
    });

    test('the self-chat leads the main inbox', () {
      final InboxRows rows = InboxRows.derive(
        chats: <ApiChatSummary>[_chat(1), _chat(2), _chat(3, saved: true)],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(_ids(rows.rows), <int>[3, 1, 2]);
      expect(rows.slotOf(3), 0);
      expect(rows.hasSaved, isTrue);
      expect(rows.isEmpty, isFalse);
    });

    test('a pinned self-chat is not moved twice', () {
      final InboxRows rows = InboxRows.derive(
        chats: <ApiChatSummary>[_chat(3, saved: true), _chat(1)],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(_ids(rows.rows), <int>[3, 1]);
      expect(rows.slotOf(3), 0);
    });

    test('a filter narrows the rows and the slots', () {
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1, unread: true),
        _chat(2),
        _chat(3, unread: true),
      ];
      final InboxRows rows = InboxRows.derive(
        chats: chats,
        filter: ChatFilter.unread,
        folder: null,
        archiveOpen: false,
      );

      expect(_ids(rows.rows), <int>[1, 3]);
      expect(rows.slotOf(1), 0);
      expect(rows.slotOf(3), 1);
      expect(rows.slotOf(2), isNull);
    });

    test('each type filter keeps its own chats', () {
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1),
        _chat(2, type: 'group'),
        _chat(3, type: 'channel'),
        _chat(4, username: 'helper_bot'),
        _chat(5, type: 'bot'),
      ];

      List<int> shown(ChatFilter filter) => _ids(
        InboxRows.derive(
          chats: chats,
          filter: filter,
          folder: null,
          archiveOpen: false,
        ).rows,
      );

      expect(shown(ChatFilter.all), <int>[1, 2, 3, 4, 5]);
      expect(shown(ChatFilter.groups), <int>[2]);
      expect(shown(ChatFilter.channels), <int>[3]);
      // A chat that only carries a bot badge is a bot, not a direct chat.
      expect(shown(ChatFilter.direct), <int>[1]);
      expect(shown(ChatFilter.bots), <int>[4, 5]);
    });

    test('a folder lists its own chats and respects unreadOnly', () {
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1, unread: true),
        _chat(2),
        _chat(3, type: 'group'),
      ];
      const ChatFolder folder = ChatFolder(
        id: 'f',
        title: 'Folder',
        chatIds: <int>[1, 2],
      );
      const ChatFolder unreadOnly = ChatFolder(
        id: 'f',
        title: 'Folder',
        chatIds: <int>[1, 2],
        unreadOnly: true,
      );

      final InboxRows all = InboxRows.derive(
        chats: chats,
        filter: ChatFilter.all,
        folder: folder,
        archiveOpen: false,
      );
      final InboxRows onlyUnread = InboxRows.derive(
        chats: chats,
        filter: ChatFilter.all,
        folder: unreadOnly,
        archiveOpen: false,
      );

      expect(_ids(all.rows), <int>[1, 2]);
      expect(all.slotOf(3), isNull);
      expect(_ids(onlyUnread.rows), <int>[1]);
    });

    test('the archive lists archived chats only, with their own slots', () {
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1),
        _chat(2, archived: true, unread: true),
        _chat(3, archived: true),
      ];
      final InboxRows rows = InboxRows.derive(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: true,
      );

      expect(rows.isArchive, isTrue);
      expect(_ids(rows.rows), <int>[2, 3]);
      expect(rows.slotOf(2), 0);
      expect(rows.slotOf(1), isNull);
      expect(rows.archived.length, 2);
      expect(rows.archivedUnread, 1);
    });

    test('archived chats stay out of the inbox', () {
      final InboxRows rows = InboxRows.derive(
        chats: <ApiChatSummary>[_chat(1), _chat(2, archived: true)],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(rows.isArchive, isFalse);
      expect(_ids(rows.rows), <int>[1]);
      expect(rows.slotOf(2), isNull);
      expect(rows.archivedUnread, 0);
    });

    test('an archive request without archived chats stays on the inbox', () {
      final InboxRows rows = InboxRows.derive(
        chats: <ApiChatSummary>[_chat(1)],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: true,
      );

      expect(rows.isArchive, isFalse);
      expect(_ids(rows.rows), <int>[1]);
    });

    test('an empty snapshot has no slots', () {
      final InboxRows rows = InboxRows.derive(
        chats: const <ApiChatSummary>[],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(rows.isEmpty, isTrue);
      expect(rows.length, 0);
      expect(rows.hasSaved, isFalse);
      expect(rows.slotOf(1), isNull);
    });
  });

  group('InboxRowsCache', () {
    test('a rebuild that keeps the scope reuses the very same rows', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> chats = <ApiChatSummary>[_chat(1), _chat(2)];

      final InboxRows first = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );
      final InboxRows second = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      // Same instance: the id→slot map was not walked again.
      expect(identical(first, second), isTrue);
      expect(_ids(second.rows), <int>[1, 2]);
      expect(second.slotOf(2), 1);
    });

    test('a reordered snapshot rebuilds the slots', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> before = <ApiChatSummary>[
        _chat(1),
        _chat(2),
        _chat(3),
      ];
      final List<ApiChatSummary> after = <ApiChatSummary>[
        _chat(3),
        _chat(1),
        _chat(2),
      ];

      final InboxRows first = cache.resolve(
        chats: before,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );
      final InboxRows second = cache.resolve(
        chats: after,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(identical(first, second), isFalse);
      expect(_ids(second.rows), <int>[3, 1, 2]);
      expect(second.slotOf(3), 0);
      expect(second.slotOf(2), 2);
      // The old table is gone with the old rows.
      expect(_ids(first.rows), <int>[1, 2, 3]);
      expect(first.slotOf(3), 2);
    });

    test('a filter change rebuilds the rows and their slots', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1, unread: true),
        _chat(2),
      ];

      final InboxRows all = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );
      final InboxRows unread = cache.resolve(
        chats: chats,
        filter: ChatFilter.unread,
        folder: null,
        archiveOpen: false,
      );

      expect(identical(all, unread), isFalse);
      expect(_ids(unread.rows), <int>[1]);
      expect(unread.slotOf(1), 0);
      expect(unread.slotOf(2), isNull);
    });

    test('switching a folder rebuilds, dropping the old folder scope', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1),
        _chat(2),
        _chat(3),
      ];
      const ChatFolder one = ChatFolder(
        id: 'f',
        title: 'One',
        chatIds: <int>[1],
      );
      const ChatFolder two = ChatFolder(
        id: 'g',
        title: 'Two',
        chatIds: <int>[2, 3],
      );

      final InboxRows first = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: one,
        archiveOpen: false,
      );
      final InboxRows second = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: two,
        archiveOpen: false,
      );
      final InboxRows none = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(_ids(first.rows), <int>[1]);
      expect(_ids(second.rows), <int>[2, 3]);
      expect(second.slotOf(1), isNull);
      expect(_ids(none.rows), <int>[1, 2, 3]);
    });

    test('the same folder instance keeps the cached rows', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> chats = <ApiChatSummary>[_chat(1), _chat(2)];
      const ChatFolder folder = ChatFolder(
        id: 'f',
        title: 'Folder',
        chatIds: <int>[2],
      );

      final InboxRows first = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: folder,
        archiveOpen: false,
      );
      final InboxRows second = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: folder,
        archiveOpen: false,
      );

      expect(identical(first, second), isTrue);
      expect(_ids(second.rows), <int>[2]);
    });

    test('a folder whose rules changed under the same id rebuilds', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> chats = <ApiChatSummary>[_chat(1), _chat(2)];

      final InboxRows before = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: const ChatFolder(id: 'f', title: 'Folder', chatIds: <int>[1]),
        archiveOpen: false,
      );
      final InboxRows after = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: const ChatFolder(id: 'f', title: 'Folder', chatIds: <int>[2]),
        archiveOpen: false,
      );

      expect(_ids(before.rows), <int>[1]);
      expect(_ids(after.rows), <int>[2]);
      expect(after.slotOf(1), isNull);
    });

    test('a new snapshot with equal content still refreshes the slots', () {
      final InboxRowsCache cache = InboxRowsCache();
      final InboxRows first = cache.resolve(
        chats: <ApiChatSummary>[_chat(1), _chat(2)],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );
      final InboxRows second = cache.resolve(
        chats: <ApiChatSummary>[_chat(1), _chat(2)],
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(identical(first, second), isFalse);
      expect(_ids(second.rows), <int>[1, 2]);
      expect(second.slotOf(1), 0);
      expect(second.slotOf(2), 1);
    });

    test('opening and closing the archive swaps the whole table', () {
      final InboxRowsCache cache = InboxRowsCache();
      final List<ApiChatSummary> chats = <ApiChatSummary>[
        _chat(1),
        _chat(2, archived: true),
      ];

      final InboxRows inbox = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );
      final InboxRows archive = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: true,
      );
      final InboxRows back = cache.resolve(
        chats: chats,
        filter: ChatFilter.all,
        folder: null,
        archiveOpen: false,
      );

      expect(_ids(inbox.rows), <int>[1]);
      expect(_ids(archive.rows), <int>[2]);
      expect(archive.isArchive, isTrue);
      expect(archive.slotOf(1), isNull);
      expect(_ids(back.rows), <int>[1]);
      expect(back.isArchive, isFalse);
    });
  });
}
