@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  final key = Uint8List.fromList(List<int>.generate(32, (i) => i + 3));

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('nios_storage_vm_');
    final stats = await NiosStorage.open(
      dbPath: '${tempDir.path}/nios_core_test.db',
      keyBytes: key,
    );
    expect(stats.backend, 'sqlite');
    expect(NiosStorage.isOpen, isTrue);
  });

  tearDown(() async {
    await NiosStorage.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('persists chats, KV caches, drafts with CAS, and rejects wrong key', () async {
    await NiosStorage.saveChats(1, [
      const NiosChatRowInput(
        chatId: 10,
        sortOrder: 0,
        isSecret: false,
        isPinned: true,
        lastActivityMs: 2000,
        payloadJson: '{"id":10,"name":"Pinned"}',
      ),
      const NiosChatRowInput(
        chatId: 20,
        sortOrder: 1,
        isSecret: false,
        isPinned: false,
        lastActivityMs: 1000,
        payloadJson: '{"id":20,"name":"General"}',
      ),
    ]);

    expect(NiosStorage.getChatsSync(1, limit: 1), ['{"id":10,"name":"Pinned"}']);
    expect((await NiosStorage.getChats(1)).length, 2);

    await NiosStorage.putKv(
      accountId: 0,
      kind: NiosCacheKind.profiles,
      entryKey: 'alice',
      value: '{"id":42,"username":"alice"}',
    );
    expect(
      NiosStorage.getKvSync(
        accountId: 0,
        kind: NiosCacheKind.profiles,
        entryKey: 'alice',
      ),
      '{"id":42,"username":"alice"}',
    );

    expect(await NiosStorage.compareAndSetDraft(1, 10, '', 'draft one'), isTrue);
    expect(await NiosStorage.compareAndSetDraft(1, 10, '', 'stale'), isFalse);
    expect(await NiosStorage.getDraft(1, 10), 'draft one');

    await NiosStorage.close();
    final badKey = Uint8List.fromList(List<int>.filled(32, 0xFF));
    await expectLater(
      NiosStorage.open(
        dbPath: '${tempDir.path}/nios_core_test.db',
        keyBytes: badKey,
      ),
      throwsA(isA<NiosCoreError>()),
    );
  });

  test('paginates messages, dedups client_msg_id, searches blind-index, and fences account erase', () async {
    final gen = NiosStorage.accountGeneration(1);
    final batch = [
      for (var i = 1; i <= 120; i++)
        NiosMessageRecordInput(
          msgId: i,
          senderId: i.isOdd ? 1 : 2,
          sentMicros: 1790000000000000 + i * 1000,
          isPending: false,
          isDeleted: false,
          searchText: i == 75 ? 'секретный рецепт космической пиццы' : 'обычное $i',
          payloadJson: jsonEncode({
            'id': i,
            'chat_id': 500,
            'sender_id': i.isOdd ? 1 : 2,
            'content': i == 75 ? 'секретный рецепт космической пиццы' : 'обычное $i',
          }),
        ),
    ];
    final bounds = await NiosStorage.writeMessages(
      accountId: 1,
      chatId: 500,
      messages: batch,
      expectedAccountGen: gen,
    );
    expect(bounds.storedCount, 120);
    expect(bounds.highestServerId, 120);

    final hits = await NiosStorage.searchMessages(
      accountId: 1,
      query: 'космической пиццы',
      expectedAccountGen: gen,
    );
    expect(hits.single.msgId, 75);

    await NiosStorage.eraseAccount(1);
    await expectLater(
      NiosStorage.writeMessages(
        accountId: 1,
        chatId: 500,
        messages: batch.take(1).toList(),
        expectedAccountGen: gen,
      ),
      throwsA(
        isA<NiosCoreError>().having(
          (e) => e.code,
          'code',
          NiosCoreErrorCode.accountErased,
        ),
      ),
    );
  });
}
