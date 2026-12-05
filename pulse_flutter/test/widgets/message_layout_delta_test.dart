import 'dart:collection';

import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/storage/message_history_snapshot.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/widgets/chat/message_layout_store.dart';

ApiMessage _row(int id) => ApiMessage.fromJson({
  'id': id,
  'chat_id': 42,
  'sender_id': id.isEven ? 1 : 2,
  'content': 'Message $id',
  'msg_type': 'text',
  'sent_at': DateTime.utc(
    2026,
    10,
    15,
  ).add(Duration(seconds: id.abs())).toIso8601String(),
});

/// `parseApiDateTime` reads an offset-less ISO string as UTC wall clock, so pin
/// the local offset explicitly to keep resolved wall times timezone independent.
String _isoWithLocalOffset(DateTime dateTime) {
  final local = dateTime.isUtc ? dateTime.toLocal() : dateTime;
  final offset = local.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final absolute = offset.abs();
  return '${local.toIso8601String()}$sign'
      '${absolute.inHours.toString().padLeft(2, '0')}:'
      '${(absolute.inMinutes % 60).toString().padLeft(2, '0')}';
}

ApiMessage _at(int id, DateTime sentAt, {int senderId = 1}) =>
    ApiMessage.fromJson({
      'id': id,
      'chat_id': 42,
      'sender_id': senderId,
      'content': 'Message $id',
      'msg_type': 'text',
      'sent_at': _isoWithLocalOffset(sentAt),
    });

class _CountedRows extends ListBase<ApiMessage> {
  _CountedRows(this.rows);
  final List<ApiMessage> rows;
  int reads = 0;
  @override
  int get length => rows.length;
  @override
  set length(int value) => throw UnsupportedError('read only');
  @override
  ApiMessage operator [](int index) {
    reads++;
    return rows[index];
  }

  @override
  void operator []=(int index, ApiMessage value) =>
      throw UnsupportedError('read only');
}

void _expectLayout(MessageLayoutStore store, List<ApiMessage> expected) {
  final reference = MessageLayoutStore()..reset(expected);
  expect(store.byId, reference.byId);
  expect(store.idToIndex, reference.idToIndex);
  for (var i = 0; i < expected.length; i++) {
    expect(store.layout[i].showDateSep, reference.layout[i].showDateSep);
    expect(store.layout[i].isPrevSame, reference.layout[i].isPrevSame);
    expect(store.layout[i].isNextSame, reference.layout[i].isNextSame);
  }
}

void main() {
  group('Known history deltas (algorithmic, not device FPS)', () {
    for (final count in [100, 1000, 10000]) {
      test('tail append reads bounded rows for history length $count', () {
        final previous = List.generate(count, (i) => _row(i + 1));
        final store = MessageLayoutStore()..reset(previous);
        final retained = store.layout.first;
        final added = _row(count + 1);
        final rows = _CountedRows([...previous, added]);
        final next = MessageHistorySnapshot(
          previous: previous,
          rows: rows,
          appended: [added],
        );
        store.sync(next);
        expect(rows.reads, lessThanOrEqualTo(3));
        expect(identical(store.layout.first, retained), isTrue);
        expect(store.idToIndex[count + 1], 0);
        expect(store.idToIndex[1], count);
        _expectLayout(store, rows.rows);
      });

      test(
        'known middle update reads bounded rows for history length $count',
        () {
          final previous = List.generate(count, (i) => _row(i + 1));
          final store = MessageLayoutStore()..reset(previous);
          final retained = store.layout.first;
          final index = count ~/ 2;
          final edited = previous[index].copyWith(
            content: 'Edited',
            senderId: 7,
          );
          final rows = _CountedRows([...previous]..[index] = edited);
          store.sync(
            MessageHistorySnapshot(
              previous: previous,
              rows: rows,
              replacements: {index: edited},
            ),
          );
          expect(rows.reads, lessThanOrEqualTo(3));
          expect(identical(store.layout.first, retained), isTrue);
          expect(identical(store.byId[edited.id], edited), isTrue);
          _expectLayout(store, rows.rows);
        },
      );
    }

    test('direct append/update APIs preserve untouched layout and indexes', () {
      final previous = List.generate(1000, (i) => _row(i + 1));
      final store = MessageLayoutStore()..reset(previous);
      final retained = store.layout[10];
      final added = _row(1001);
      store.append(added);
      final edited = previous[500].copyWith(isDeleted: true);
      expect(store.update(edited), isTrue);
      expect(store.update(_row(90000)), isFalse);
      expect(identical(store.layout[10], retained), isTrue);
      final expected = [...previous]..[500] = edited;
      expected.add(added);
      _expectLayout(store, expected);
    });

    test(
      'pending acknowledgement replaces identity without scanning old rows',
      () {
        final previous = [_row(1), _row(2), _row(-3)];
        final store = MessageLayoutStore()..reset(previous);
        final confirmed = _row(3);
        final rows = _CountedRows([previous[0], previous[1], confirmed]);
        final next = MessageHistorySnapshot.afterAcknowledgement(
          previous: previous,
          rows: rows,
          pendingId: -3,
          confirmed: confirmed,
        );
        store.sync(next);
        expect(rows.reads, lessThanOrEqualTo(5));
        expect(store.byId.containsKey(-3), isFalse);
        expect(store.idToIndex[3], 0);
        _expectLayout(store, rows.rows);
      },
    );

    test(
      'skipped producer snapshot falls back and retains concurrent middle edit',
      () {
        final previous = List.generate(100, (i) => _row(i + 1));
        final store = MessageLayoutStore()..reset(previous);
        final skipped = [...previous, _row(101)];
        final finalRows = [...skipped, _row(102)]
          ..[50] = previous[50].copyWith(content: 'Concurrent edit');
        store.sync(
          MessageHistorySnapshot(
            previous: skipped,
            rows: finalRows,
            appended: [finalRows.last],
          ),
        );
        expect(store.byId[51]!.content, 'Concurrent edit');
        _expectLayout(store, finalRows);
      },
    );

    test(
      'invalid index hint falls back before partially applying mutations',
      () {
        final previous = [_row(1), _row(2), _row(3)];
        final edited = previous[1].copyWith(content: 'Changed');
        final rows = [previous[0], edited, previous[2]];
        final store = MessageLayoutStore()..reset(previous);
        store.sync(
          MessageHistorySnapshot(
            previous: previous,
            rows: rows,
            replacements: {999: edited},
          ),
        );
        _expectLayout(store, rows);
      },
    );

    test(
      'snapshot is read only and retains only an opaque previous identity',
      () {
        final previous = [_row(1)];
        final added = _row(2);
        final next = MessageHistorySnapshot(
          previous: previous,
          rows: [...previous, added],
          appended: [added],
        );
        expect(
          next.previousIdentity,
          same(MessageHistorySnapshot.identityOf(previous)),
        );
        expect(() => next.add(_row(3)), throwsUnsupportedError);
        expect(() => next.replacements[0] = added, throwsUnsupportedError);
        expect(() => next.appended.add(added), throwsUnsupportedError);
      },
    );
  });

  group('Author grouping window', () {
    final noon = DateTime(2026, 10, 15, 12);

    test('same author under five minutes shares one lane', () {
      final rows = [
        _at(1, noon),
        _at(2, noon.add(const Duration(minutes: 4, seconds: 59))),
        _at(3, noon.add(const Duration(minutes: 9, seconds: 58))),
      ];
      final store = MessageLayoutStore()..reset(rows);
      // Only the first bubble of the lane keeps the sender header.
      expect(store.layout[0].isNextSame, isTrue);
      expect(store.layout[1].isPrevSame, isTrue);
      expect(store.layout[1].isNextSame, isTrue);
      expect(store.layout[2].isPrevSame, isTrue);
      expect(rows.map((row) => row.senderId).toSet(), hasLength(1));
      // Row zero always opens the conversation with a date separator.
      for (var i = 1; i < store.layout.length; i++) {
        expect(store.layout[i].showDateSep, isFalse);
      }
      expect(store.layout[2].isNextSame, isFalse);
    });

    test('exact five minute boundary groups but a minute more does not', () {
      final edge = _at(2, noon.add(MessageLayoutStore.groupingWindow));
      final store = MessageLayoutStore()..reset([_at(1, noon), edge]);
      expect(store.layout[1].isPrevSame, isTrue);
      expect(store.layout[0].isNextSame, isTrue);

      final late = _at(
        2,
        noon.add(
          MessageLayoutStore.groupingWindow + const Duration(seconds: 1),
        ),
      );
      store.reset([_at(1, noon), late]);
      expect(store.layout[1].isPrevSame, isFalse);
      expect(store.layout[0].isNextSame, isFalse);
      // A pause never splits the day, so the separator must not repeat.
      expect(store.layout[1].showDateSep, isFalse);
    });

    test('a pause longer than five minutes reopens the lane incrementally', () {
      final previous = [
        for (var i = 0; i < 100; i++)
          _at(i + 1, noon.add(Duration(seconds: i))),
      ];
      final store = MessageLayoutStore()..reset(previous);
      final retained = store.layout.first;
      final added = _at(101, noon.add(const Duration(minutes: 10)));
      final rows = _CountedRows([...previous, added]);
      store.sync(
        MessageHistorySnapshot(
          previous: previous,
          rows: rows,
          appended: [added],
        ),
      );
      expect(rows.reads, lessThanOrEqualTo(3));
      expect(identical(store.layout.first, retained), isTrue);
      expect(store.layout[100].isPrevSame, isFalse);
      expect(store.layout[99].isNextSame, isFalse);
      expect(store.layout[100].showDateSep, isFalse);
      _expectLayout(store, rows.rows);
    });

    test('known timestamp edit reopens the lane with bounded row reads', () {
      final previous = [
        for (var i = 0; i < 50; i++) _at(i + 1, noon.add(Duration(minutes: i))),
      ];
      final store = MessageLayoutStore()..reset(previous);
      final retained = store.layout.first;
      const index = 25;
      final edited = previous[index].copyWith(
        sentAt: noon.add(const Duration(hours: 2)),
      );
      final rows = _CountedRows([...previous]..[index] = edited);
      store.sync(
        MessageHistorySnapshot(
          previous: previous,
          rows: rows,
          replacements: {index: edited},
        ),
      );
      expect(rows.reads, lessThanOrEqualTo(3));
      expect(identical(store.layout.first, retained), isTrue);
      expect(store.layout[index].isPrevSame, isFalse);
      expect(store.layout[index].isNextSame, isFalse);
      expect(store.layout[index - 1].isNextSame, isFalse);
      expect(store.layout[index + 1].isPrevSame, isFalse);
      expect(store.layout[index].showDateSep, isFalse);
      _expectLayout(store, rows.rows);
    });

    test('reverse adjacency never groups across a date boundary', () {
      final rows = [
        _at(1, DateTime(2026, 10, 15, 23, 58)),
        _at(2, DateTime(2026, 10, 15, 23, 59)),
        _at(3, DateTime(2026, 10, 16, 0, 1)),
        _at(4, DateTime(2026, 10, 16, 0, 2)),
      ];
      final store = MessageLayoutStore()..reset(rows);
      expect(store.layout[1].isPrevSame, isTrue);
      expect(store.layout[0].isNextSame, isTrue);
      // Two minutes apart, but midnight still starts a new day.
      expect(store.layout[2].showDateSep, isTrue);
      expect(store.layout[2].isPrevSame, isFalse);
      expect(store.layout[1].isNextSame, isFalse);
      expect(store.layout[3].isPrevSame, isTrue);
      expect(store.layout[2].isNextSame, isTrue);
      for (var i = 0; i + 1 < rows.length; i++) {
        // Reverse painting order: newer neighbour is exactly one index lower.
        expect(
          store.idToIndex[rows[i].id]! - 1,
          store.idToIndex[rows[i + 1].id]!,
        );
        // With no deletions the lane flags mirror the reverse adjacency.
        expect(store.layout[i].isNextSame, store.layout[i + 1].isPrevSame);
      }
      _expectLayout(store, rows);
    });

    test('sliding window head trim keeps surviving layout entries', () {
      final rows = [
        _at(1, DateTime(2026, 10, 15, 12, 0), senderId: 1),
        _at(2, DateTime(2026, 10, 15, 12, 1), senderId: 1),
        _at(3, DateTime(2026, 10, 15, 12, 2), senderId: 2),
        _at(4, DateTime(2026, 10, 15, 12, 3), senderId: 2),
        _at(5, DateTime(2026, 10, 16, 9, 0), senderId: 2),
      ];
      final store = MessageLayoutStore()..reset(rows);
      final retainedTail = store.layout[3];
      final trimmedWindow = rows.sublist(1);
      store.sync(trimmedWindow);

      expect(identical(store.layout[2], retainedTail), isTrue);
      expect(store.byId.containsKey(1), isFalse);
      expect(store.idToIndex.containsKey(1), isFalse);
      expect(store.layout.first.showDateSep, isTrue);
      expect(store.layout.first.isPrevSame, isFalse);
      expect(store.idToIndex[5], 0);
      expect(store.idToIndex[2], 3);
      _expectLayout(store, trimmedWindow);
    });
  });
}
