part of 'encrypted_message_cache.dart';

/// Persistent backing for ordinary history windows.
///
/// Uses unified `nios_core` storage (Native SQLite WAL + blind-index search /
/// Web-2 IndexedDB `rexie`) when active, with legacy Hive `LazyBox` fallback
/// preserved for unmigrated environments and white-box tests.
class EncryptedHistoryArchive {
  EncryptedHistoryArchive._(
    this.accountId,
    this.chatId,
    this.generation, {
    required bool niosBacked,
    required int niosGeneration,
    NiosWindowBounds bounds = const NiosWindowBounds(),
  })  : _niosBacked = niosBacked,
        _niosGeneration = niosGeneration,
        _bounds = bounds;

  @visibleForTesting
  static bool debugSimulateDiskFailure = false;

  static const _boxName = 'enc_history_archive_v1';
  static final Map<int, Future<void>> _tails = {};
  final int accountId;
  final int chatId;
  final int generation;
  final bool _niosBacked;
  final int _niosGeneration;
  NiosWindowBounds _bounds;

  String get _prefix => 'm:$accountId:$chatId:';
  String _identity(int id) => 'i:$accountId:$chatId:$id';
  String? _clientId(ApiMessage row) =>
      row.clientMessageId ??
      (row.id < 0 ? 'normal:$accountId:$chatId:${row.id}' : null);
  String _clientPointer(String id) => 'c:$accountId:$chatId:$id';
  LazyBox<String> get _box => Hive.lazyBox<String>(_boxName);

  bool get valid =>
      generation == EncryptedMessageCache.accountGeneration(accountId) &&
      (!_niosBacked ||
          (NiosStorage.isOpen &&
              _niosGeneration == NiosStorage.accountGeneration(accountId)));

  static Future<EncryptedHistoryArchive> open(
    int accountId,
    int chatId, {
    int? generation,
  }) async {
    final resolvedGen =
        generation ?? EncryptedMessageCache.accountGeneration(accountId);
    if (NiosStorage.isOpen) {
      final rustGen = NiosStorage.accountGeneration(accountId);
      final bounds = await NiosStorage.windowBounds(
        accountId: accountId,
        chatId: chatId,
      );
      return EncryptedHistoryArchive._(
        accountId,
        chatId,
        resolvedGen,
        niosBacked: true,
        niosGeneration: rustGen,
        bounds: bounds,
      );
    }

    await HiveBootstrap.ensureInitialized();
    await Hive.openLazyBox<String>(_boxName);
    return EncryptedHistoryArchive._(
      accountId,
      chatId,
      resolvedGen,
      niosBacked: false,
      niosGeneration: 0,
    );
  }

  static String _number(int value) {
    final digits = value.abs().toString().padLeft(20, '0');
    return value >= 0
        ? '1$digits'
        : '0${digits.split('').map((d) => 9 - int.parse(d)).join()}';
  }

  String orderKey(ApiMessage message) {
    final pending = message.id < 0 || message.isSending;
    return '$_prefix${_number(message.resolvedSentAt.microsecondsSinceEpoch)}:'
        '${pending ? 1 : 0}:${_number(pending ? message.id.abs() : message.id)}:${message.id}';
  }

  int _lowerBound(String key) {
    var lower = 0;
    var upper = _box.length;
    while (lower < upper) {
      final middle = lower + ((upper - lower) >> 1);
      if ((_box.keyAt(middle) as String).compareTo(key) < 0) {
        lower = middle + 1;
      } else {
        upper = middle;
      }
    }
    return lower;
  }

  int get _start => _lowerBound(_prefix);
  int get _end => _lowerBound('$_prefix\uffff');

  int get storedCount =>
      _niosBacked ? _bounds.storedCount : (_end - _start);

  bool hasBefore(ApiMessage first) {
    if (_niosBacked) {
      final minKey = _bounds.firstOrderKey;
      return minKey != null && minKey.compareTo(orderKey(first)) < 0;
    }
    return _lowerBound(orderKey(first)) > _start;
  }

  bool hasAfter(ApiMessage last) {
    if (_niosBacked) {
      final maxKey = _bounds.lastOrderKey;
      return maxKey != null && maxKey.compareTo(orderKey(last)) > 0;
    }
    return _lowerBound('${orderKey(last)}\u0000') < _end;
  }

  void _checkDiskFailure() {
    if (debugSimulateDiskFailure) {
      throw StateError('history_archive_disk_closed');
    }
  }

  Never _rethrowNiosError(Object error, StackTrace stack) {
    if (error is NiosCoreError && error.code == NiosCoreErrorCode.accountErased) {
      throw StateError('history_account_erased');
    }
    Error.throwWithStackTrace(error, stack);
  }

  Future<T> _serialized<T>(Future<T> Function() operation) {
    final result = Completer<T>();
    final previous = _tails[accountId] ?? Future<void>.value();
    late final Future<void> next;
    next = previous
        .then((_) async {
          try {
            if (!valid) throw StateError('history_account_erased');
            result.complete(await operation());
          } catch (error, stack) {
            result.completeError(error, stack);
          }
        })
        .whenComplete(() {
          if (identical(_tails[accountId], next)) _tails.remove(accountId);
        });
    _tails[accountId] = next;
    return result.future;
  }

  static const int _isolateRowThreshold = 8;
  static const int _isolateByteThreshold = 16 * 1024;

  static Future<Map<String, String>> _encodeRowsWithAes(
    Map<String, String> jsonRows,
    AesGcm aes,
    SecretKey secret,
  ) async {
    final result = <String, String>{};
    for (final row in jsonRows.entries) {
      final encrypted = await aes.encrypt(
        utf8.encode(row.value),
        secretKey: secret,
        aad: utf8.encode(row.key),
      );
      result[row.key] = base64Encode([
        ...encrypted.nonce,
        ...encrypted.cipherText,
        ...encrypted.mac.bytes,
      ]);
    }
    return result;
  }

  static Future<List<Map<String, dynamic>>> _decodeRowsWithAes(
    Map<String, String> rows,
    AesGcm aes,
    SecretKey secret,
  ) async {
    final result = <Map<String, dynamic>>[];
    for (final row in rows.entries) {
      final data = base64Decode(row.value);
      if (data.length < 28) {
        throw const FormatException('history_archive_record');
      }
      final plain = await aes.decrypt(
        SecretBox(
          data.sublist(12, data.length - 16),
          nonce: data.sublist(0, 12),
          mac: Mac(data.sublist(data.length - 16)),
        ),
        secretKey: secret,
        aad: utf8.encode(row.key),
      );
      result.add(
        Map<String, dynamic>.from(jsonDecode(utf8.decode(plain)) as Map),
      );
    }
    return result;
  }

  static Future<Map<String, String>> _encode(
    Map<String, Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return const <String, String>{};
    final key = await EncryptedMessageCache._getOrCreateKey();
    final jsonRows = <String, String>{};
    var totalChars = 0;
    for (final row in rows.entries) {
      final encoded = jsonEncode(row.value);
      totalChars += encoded.length;
      jsonRows[row.key] = encoded;
    }
    if (rows.length <= _isolateRowThreshold &&
        totalChars < _isolateByteThreshold) {
      return _encodeRowsWithAes(jsonRows, EncryptedMessageCache._aes, key);
    }
    final bytes = await key.extractBytes();
    return EncryptedMessageCache._runCompute(
      () => _encodeRowsWithAes(
        jsonRows,
        AesGcm.with256bits(),
        SecretKey(bytes),
      ),
    );
  }

  static Future<List<ApiMessage>> _decode(Map<String, String> rows) async =>
      (await _decodeJson(rows)).map(ApiMessage.fromJson).toList();

  static Future<List<Map<String, dynamic>>> _decodeJson(
    Map<String, String> rows,
  ) async {
    if (rows.isEmpty) return const <Map<String, dynamic>>[];
    final key = await EncryptedMessageCache._getOrCreateKey();
    if (rows.length <= _isolateRowThreshold) {
      var totalChars = 0;
      for (final value in rows.values) {
        totalChars += value.length;
      }
      if (totalChars < _isolateByteThreshold * 2) {
        return _decodeRowsWithAes(rows, EncryptedMessageCache._aes, key);
      }
    }
    final bytes = await key.extractBytes();
    return EncryptedMessageCache._runCompute(
      () => _decodeRowsWithAes(
        rows,
        AesGcm.with256bits(),
        SecretKey(bytes),
      ),
    );
  }

  String get _anchorKey => 'a:$accountId:$chatId';

  Future<ChatHistoryAnchor?> readScrollAnchor() async {
    if (!valid) throw StateError('history_account_erased');
    if (_niosBacked) {
      try {
        final anchor = await NiosStorage.readScrollAnchor(
          accountId: accountId,
          chatId: chatId,
          expectedAccountGen: _niosGeneration,
        );
        if (!valid) throw StateError('history_account_erased');
        if (anchor == null) return null;
        return ChatHistoryAnchor.fromJson({
          'version': 1,
          'message_id': anchor.messageId,
          'fraction': anchor.fraction,
          'following_latest': anchor.followingLatest,
        });
      } catch (e, s) {
        if (e is NiosCoreError &&
            e.code == NiosCoreErrorCode.accountErased) {
          Error.throwWithStackTrace(StateError('history_account_erased'), s);
        }
        if (!valid) throw StateError('history_account_erased');
        debugPrint('[EncryptedHistoryArchive] readScrollAnchor failed: $e');
        return null;
      }
    }

    final value = await _box.get(_anchorKey);
    if (value == null) return null;
    ChatHistoryAnchor? anchor;
    try {
      anchor = ChatHistoryAnchor.fromJson(
        (await _decodeJson({_anchorKey: value})).single,
      );
    } catch (_) {
      // A malformed bookmark must never make otherwise intact history unusable.
    }
    if (!valid) throw StateError('history_account_erased');
    return anchor;
  }

  Future<void> writeScrollAnchor(ChatHistoryAnchor? anchor) =>
      _serialized(() async {
        _checkDiskFailure();
        if (_niosBacked) {
          try {
            await NiosStorage.writeScrollAnchor(
              accountId: accountId,
              chatId: chatId,
              anchor: anchor == null
                  ? null
                  : NiosScrollAnchor(
                      messageId: anchor.messageId,
                      fraction: anchor.fraction,
                      followingLatest: anchor.followingLatest,
                    ),
              expectedAccountGen: _niosGeneration,
            );
            return;
          } catch (e, s) {
            _rethrowNiosError(e, s);
          }
        }

        if (anchor == null) {
          await _box.delete(_anchorKey);
        } else {
          final encoded = await _encode({_anchorKey: anchor.toJson()});
          if (!valid) throw StateError('history_account_erased');
          await _box.put(_anchorKey, encoded[_anchorKey]!);
        }
        await _box.flush();
      });

  Future<void> write(
    List<ApiMessage> messages, {
    Set<int> remove = const {},
    bool flush = true,
  }) => _serialized(() => _writeRows(messages, remove: remove, flush: flush));

  Future<void> flush() {
    if (!valid) return Future<void>.value();
    if (_niosBacked) {
      return _serialized(() async {
        _checkDiskFailure();
      });
    }
    if (!Hive.isBoxOpen(_boxName)) return Future<void>.value();
    return _serialized(() async {
      _checkDiskFailure();
      if (Hive.isBoxOpen(_boxName)) await _box.flush();
    });
  }

  Future<void> _writeRows(
    List<ApiMessage> messages, {
    Set<int> remove = const {},
    bool flush = true,
  }) async {
    if (messages.isEmpty && remove.isEmpty) return;
    _checkDiskFailure();
    if (_niosBacked) {
      try {
        final records = <NiosMessageRecordInput>[
          for (final message in messages)
            NiosMessageRecordInput(
              msgId: message.id,
              clientMsgId: _clientId(message),
              senderId: message.senderId,
              sentMicros: message.resolvedSentAt.toUtc().microsecondsSinceEpoch,
              isPending: message.id < 0 || message.isSending,
              isDeleted: message.isDeleted,
              expiresAtMs: message.expiresAt?.toUtc().millisecondsSinceEpoch,
              searchText: HiveToNiosMigrator.buildMessageSearchText(message),
              payloadJson: jsonEncode({
                ...message.toJson(),
                'sent_at': message.sentAt.toUtc().toIso8601String(),
                if (_clientId(message) != null)
                  'client_message_id': _clientId(message),
              }),
            ),
        ];
        _bounds = await NiosStorage.writeMessages(
          accountId: accountId,
          chatId: chatId,
          messages: records,
          removeIds: remove,
          expectedAccountGen: _niosGeneration,
        );
        if (!valid) throw StateError('history_account_erased');
        return;
      } catch (e, s) {
        _rethrowNiosError(e, s);
      }
    }

    final rows = <String, Map<String, dynamic>>{
      for (final message in messages)
        orderKey(message): {
          ...message.toJson(),
          // API parsing treats zone-less server timestamps as UTC. Persist a
          // canonical zone so local optimistic timestamps retain their identity.
          'sent_at': message.sentAt.toUtc().toIso8601String(),
          if (_clientId(message) != null)
            'client_message_id': _clientId(message),
        },
    };
    final encoded = await _encode(rows);
    final obsolete = <String>{};
    for (final message in messages) {
      final previous = await _box.get(_identity(message.id));
      if (previous != null && previous != orderKey(message)) {
        obsolete.add(previous);
      }
    }
    for (final id in remove) {
      final previous = await _box.get(_identity(id));
      if (previous != null) obsolete.add(previous);
      obsolete.add(_identity(id));
    }
    if (!valid) throw StateError('history_account_erased');
    final highest = messages.fold<int>(
      await highestServerId,
      (a, m) => m.id > a ? m.id : a,
    );
    await _box.putAll({
      ...encoded,
      for (final message in messages) _identity(message.id): orderKey(message),
      for (final message in messages)
        if (_clientId(message) != null)
          _clientPointer(_clientId(message)!): orderKey(message),
      'h:$accountId:$chatId': '$highest',
    });
    await _box.deleteAll(obsolete);
    if (flush) await _box.flush();
  }

  bool contains(int id) {
    if (!valid) return false;
    if (_niosBacked) {
      try {
        return NiosStorage.containsMessageSync(
          accountId: accountId,
          chatId: chatId,
          msgId: id,
          expectedAccountGen: _niosGeneration,
        );
      } catch (_) {
        return false;
      }
    }
    return _box.containsKey(_identity(id));
  }

  Future<int> get highestServerId async => _niosBacked
      ? (await NiosStorage.windowBounds(accountId: accountId, chatId: chatId))
          .highestServerId
      : (int.tryParse(await _box.get('h:$accountId:$chatId') ?? '') ?? 0);

  Future<void> markReadBy(int readerId) => _serialized(() async {
    _checkDiskFailure();
    if (_niosBacked) {
      try {
        await NiosStorage.markReadBy(
          accountId: accountId,
          chatId: chatId,
          readerId: readerId,
          expectedAccountGen: _niosGeneration,
        );
        return;
      } catch (e, s) {
        _rethrowNiosError(e, s);
      }
    }

    final key = 'r:$accountId:$chatId';
    final previous = await _box.get(key);
    final read = previous == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(previous) as Map);
    read['$readerId'] = await highestServerId;
    if (!valid) return;
    await _box.put(key, jsonEncode(read));
    await _box.flush();
  });

  Future<List<ApiMessage>> _readFlags(List<ApiMessage> messages) async {
    final encoded = await _box.get('r:$accountId:$chatId');
    if (encoded == null) return messages;
    final read = Map<String, dynamic>.from(jsonDecode(encoded) as Map);
    return messages.map((message) {
      final seen =
          message.id > 0 &&
          read.entries.any(
            (entry) =>
                message.senderId != int.parse(entry.key) &&
                message.id <= (entry.value as int),
          );
      return seen && !message.isRead ? message.copyWith(isRead: true) : message;
    }).toList();
  }

  static ApiMessage _materializeNiosRow(NiosMessageRow row) {
    final parsed = ApiMessage.fromJson(
      Map<String, dynamic>.from(jsonDecode(row.payloadJson) as Map),
    );
    return row.readByWatermark && !parsed.isRead
        ? parsed.copyWith(isRead: true)
        : parsed;
  }

  /// Zero-JSON paginated history read backed by Rust `ui_vm::projector`.
  Future<List<NiosUiMessagePacket>> readUi({
    int limit = 100,
    ApiMessage? before,
    ApiMessage? after,
    int? tzOffsetMinutes,
  }) async {
    if (!valid) throw StateError('history_account_erased');
    if (!_niosBacked) return const <NiosUiMessagePacket>[];
    try {
      final page = await NiosUiVm.readHistoryUi(
        accountId: accountId,
        chatId: chatId,
        limit: limit,
        beforeOrderKey: before == null ? null : orderKey(before),
        afterOrderKey: after == null ? null : orderKey(after),
        tzOffsetMinutes:
            tzOffsetMinutes ?? DateTime.now().timeZoneOffset.inMinutes,
        expectedAccountGen: _niosGeneration,
      );
      if (!valid) throw StateError('history_account_erased');
      _bounds = page.bounds;
      return page.messages;
    } catch (e, s) {
      _rethrowNiosError(e, s);
    }
  }

  /// Lazy raw-JSON fetch for rare messages carrying `reply_markup` or an
  /// interactive document (`poll`/`quiz`/`list`).
  Future<String?> getMessageRawJson(int msgId) async {
    if (!valid) throw StateError('history_account_erased');
    if (!_niosBacked) return null;
    try {
      final raw = await NiosUiVm.getMessageJson(
        accountId: accountId,
        chatId: chatId,
        msgId: msgId,
        expectedAccountGen: _niosGeneration,
      );
      if (!valid) throw StateError('history_account_erased');
      return raw;
    } catch (e, s) {
      _rethrowNiosError(e, s);
    }
  }

  Future<List<ApiMessage>> read({
    int limit = 300,
    ApiMessage? before,
    ApiMessage? after,
  }) async {
    if (!valid) throw StateError('history_account_erased');
    if (_niosBacked) {
      try {
        final page = await NiosStorage.readHistory(
          accountId: accountId,
          chatId: chatId,
          limit: limit,
          beforeOrderKey: before == null ? null : orderKey(before),
          afterOrderKey: after == null ? null : orderKey(after),
          expectedAccountGen: _niosGeneration,
        );
        if (!valid) throw StateError('history_account_erased');
        _bounds = page.bounds;
        return page.messages.map(_materializeNiosRow).toList(growable: false);
      } catch (e, s) {
        _rethrowNiosError(e, s);
      }
    }

    final start = after == null
        ? _start
        : _lowerBound('${orderKey(after)}\u0000');
    final end = before == null ? _end : _lowerBound(orderKey(before));
    var cursor = after == null ? end : start;
    final result = <ApiMessage>[];
    final now = DateTime.now().toUtc();
    while (result.length < limit &&
        (after == null ? cursor > start : cursor < end)) {
      final remaining = limit - result.length;
      final lower = after == null
          ? (cursor - remaining).clamp(start, cursor)
          : cursor;
      final upper = after == null
          ? cursor
          : (cursor + remaining).clamp(cursor, end);
      final keys = [
        for (var i = lower; i < upper; i++) _box.keyAt(i) as String,
      ];
      final validRows = <String, String>{};
      for (final key in keys) {
        final id = int.parse(key.substring(key.lastIndexOf(':') + 1));
        if (await _box.get(_identity(id)) != key) continue;
        final value = await _box.get(key);
        if (value != null) validRows[key] = value;
      }
      final decoded = await _decode(validRows);
      final visible = <ApiMessage>[];
      for (final row in decoded) {
        final logicalId = _clientId(row);
        if (logicalId != null &&
            await _box.get(_clientPointer(logicalId)) != orderKey(row)) {
          continue;
        }
        if (!row.isDeleted &&
            (row.expiresAt == null || row.expiresAt!.isAfter(now))) {
          visible.add(row);
        }
      }
      if (after == null) {
        result.insertAll(0, visible);
        cursor = lower;
      } else {
        result.addAll(visible);
        cursor = upper;
      }
    }
    if (!valid) throw StateError('history_account_erased');
    return _readFlags(result);
  }

  Future<ApiMessage?> message(int id) async {
    if (!valid) throw StateError('history_account_erased');
    if (_niosBacked) {
      try {
        final row = await NiosStorage.getMessage(
          accountId: accountId,
          chatId: chatId,
          msgId: id,
          expectedAccountGen: _niosGeneration,
        );
        if (!valid) throw StateError('history_account_erased');
        return row == null ? null : _materializeNiosRow(row);
      } catch (e, s) {
        _rethrowNiosError(e, s);
      }
    }

    final key = await _box.get(_identity(id));
    if (key == null) return null;
    final encoded = await _box.get(key);
    if (encoded == null) return null;
    final row = (await _decode({key: encoded})).single;
    final logicalId = _clientId(row);
    if (logicalId != null && await _box.get(_clientPointer(logicalId)) != key) {
      return null;
    }
    if (!valid) throw StateError('history_account_erased');
    if (row.isDeleted ||
        row.expiresAt?.isBefore(DateTime.now().toUtc()) == true) {
      return null;
    }
    return (await _readFlags([row])).single;
  }

  Future<void> patch(int id, ApiMessage Function(ApiMessage) update) =>
      _serialized(() async {
        final row = await message(id);
        if (row != null) await _writeRows([update(row)]);
      });

  /// Searches this chat's persistent history via `nios_core` blind-index search.
  Future<List<ApiMessage>> searchLocal(String query, {int limit = 30}) async {
    if (!valid || !_niosBacked || query.trim().isEmpty) {
      return const <ApiMessage>[];
    }
    final hits = await NiosStorage.searchMessages(
      accountId: accountId,
      query: query,
      chatIdFilter: chatId,
      limit: limit,
      expectedAccountGen: _niosGeneration,
    );
    return hits
        .map(
          (h) => ApiMessage.fromJson(
            Map<String, dynamic>.from(jsonDecode(h.payloadJson) as Map),
          ),
        )
        .toList(growable: false);
  }

  static Future<void> eraseAccount(int accountId) async {
    await (_tails[accountId] ?? Future<void>.value());
    if (NiosStorage.isOpen) {
      await NiosStorage.eraseAccount(accountId);
      if (!Hive.isBoxOpen(_boxName)) {
        if (kIsWeb) return;
        try {
          await HiveBootstrap.ensureInitialized();
          if (!await Hive.boxExists(_boxName)) return;
        } catch (_) {
          // Pure-Rust environments without a legacy Hive/path_provider setup have no archive box to purge.
          return;
        }
      }
    } else {
      await HiveBootstrap.ensureInitialized();
    }
    final box = await Hive.openLazyBox<String>(_boxName);
    await box.deleteAll(
      box.keys
          .where((key) => RegExp('^[amichr]:$accountId:').hasMatch('$key'))
          .toList(),
    );
    await box.flush();
  }
}
