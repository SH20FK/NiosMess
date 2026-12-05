@TestOn('browser')
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 9));

  setUpAll(() async {
    final ok = await NiosCore.init(requireNative: true);
    expect(ok, isTrue);
  });

  tearDown(() async {
    await NiosStorage.close();
  });

  test('opens Web-2 IndexedDB without COOP/COEP and runs full CRUD + blind search', () async {
    final dbName = 'nios_web_test_${DateTime.now().microsecondsSinceEpoch}';
    final stats = await NiosStorage.open(dbPath: dbName, keyBytes: key);
    expect(stats.backend, anyOf('web-indexeddb', 'web-memory'));

    await NiosStorage.saveChats(7, [
      const NiosChatRowInput(
        chatId: 101,
        sortOrder: 0,
        isSecret: false,
        isPinned: false,
        lastActivityMs: 5000,
        payloadJson: '{"id":101,"name":"Web Chat"}',
      ),
    ]);
    expect(NiosStorage.getChatsSync(7), ['{"id":101,"name":"Web Chat"}']);

    await NiosStorage.writeMessages(
      accountId: 7,
      chatId: 101,
      messages: [
        NiosMessageRecordInput(
          msgId: 1,
          senderId: 7,
          sentMicros: 1790000001000000,
          isPending: false,
          isDeleted: false,
          searchText: 'Браузерный поиск IndexedDB работает',
          payloadJson: jsonEncode({
            'id': 1,
            'chat_id': 101,
            'sender_id': 7,
            'content': 'Браузерный поиск IndexedDB работает',
          }),
        ),
      ],
    );

    final page = await NiosStorage.readHistory(accountId: 7, chatId: 101, limit: 20);
    expect(page.messages.single.msgId, 1);
    final hits = await NiosStorage.searchMessages(accountId: 7, query: 'indexeddb');
    expect(hits.single.msgId, 1);

    await NiosStorage.setDraft(7, 101, 'web draft');
    expect(await NiosStorage.getDraft(7, 101), 'web draft');

    // Reopen the same IndexedDB database and confirm persistence across reopen.
    await NiosStorage.close();
    await NiosStorage.open(dbPath: dbName, keyBytes: key);
    expect(NiosStorage.getChatsSync(7), ['{"id":101,"name":"Web Chat"}']);
    expect(await NiosStorage.getDraft(7, 101), 'web draft');

    await NiosStorage.eraseAccount(7);
    expect(NiosStorage.getChatsSync(7), isEmpty);
  });
}
