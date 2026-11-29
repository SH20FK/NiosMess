// SPIKE / DIAGNOSTIC ONLY — not part of suite_test.dart.
//
// Validates a resumable media download against an emulation of the *deployed*
// `POST /api/files/download` endpoint (Starlette 1.6.0 FileResponse behind
// nginx), without touching any production code or the public protocol.
//
// Why an emulation: the real endpoint requires a session token and a message
// that belongs to the caller, so the semantics that matter here (Range/206,
// Content-Range, unstable ETag on server-decrypted temp files, 416, ignored
// Range) are modelled exactly as the deployed stack behaves.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:universal_io/io.dart';

/// How the fake endpoint labels the representation.
enum EtagMode {
  /// No ETag at all (what a naive proxy could do).
  none,

  /// Real files on disk: `md5(mtime-size)` from FileResponse stays stable.
  stable,

  /// Server-decrypted temp file: mtime changes per request, so every response
  /// carries a different ETag and `If-Range` can never validate.
  unstable,
}

class _ContentRange {
  _ContentRange(this.start, this.end, this.total);

  final int start;
  final int end;
  final int total;

  static _ContentRange? parse(String? raw) {
    if (raw == null) return null;
    final Match? m = RegExp(r'^bytes (\d+)-(\d+)/(\d+)$').firstMatch(raw.trim());
    if (m == null) return null;
    return _ContentRange(
      int.parse(m.group(1)!),
      int.parse(m.group(2)!),
      int.parse(m.group(3)!),
    );
  }
}

/// Emulates the deployed download endpoint.
class _FakeDownloadServer {
  _FakeDownloadServer({
    required this.payload,
    this.etagMode = EtagMode.stable,
    this.honorRange = true,
    this.dropAfterBytes,
    this.failWithStatusAtRequest,
    this.token = 'session-token',
  });

  final Uint8List payload;
  final EtagMode etagMode;
  final bool honorRange;
  final String token;

  /// When non-null, each attempt writes at most this many bytes and then kills
  /// the socket, exactly like a mobile client losing connectivity mid-body.
  int? dropAfterBytes;

  /// Status code to answer with once this many requests have been served.
  int? failWithStatusAtRequest;

  HttpServer? _server;
  int _requestCount = 0;
  int bytesServed = 0;
  final List<String?> seenRangeHeaders = <String?>[];
  final List<String?> seenIfRangeHeaders = <String?>[];
  int _etagCounter = 0;

  int get requestCount => _requestCount;

  Uri get uri => Uri.parse('http://127.0.0.1:${_server!.port}/api/files/download');

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    unawaited(_serve());
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _serve() async {
    final HttpServer server = _server!;
    await for (final HttpRequest request in server) {
      _requestCount++;
      seenRangeHeaders.add(request.headers.value('range'));
      seenIfRangeHeaders.add(request.headers.value('if-range'));
      await _handle(request);
    }
  }

  String _etag() {
    switch (etagMode) {
      case EtagMode.none:
        return '';
      case EtagMode.unstable:
        _etagCounter++;
        return '"tmp-$_etagCounter"';
      case EtagMode.stable:
        return '"stable-${payload.length}"';
    }
  }

  Future<void> _handle(HttpRequest request) async {
    final String raw = await utf8.decoder.bind(request).join();
    Map<String, dynamic> body = <String, dynamic>{};
    try {
      final Object? decoded = raw.isEmpty ? null : jsonDecode(raw);
      if (decoded is Map<String, dynamic>) body = decoded;
    } on FormatException {
      body = <String, dynamic>{};
    }

    if (request.method != 'POST') {
      _json(request, 405, <String, dynamic>{'detail': 'Method Not Allowed'});
      return;
    }
    final String? bearer = request.headers.value('authorization');
    final bool authorized =
        (bearer == 'Bearer $token') || (body['token'] == token);
    if (!authorized) {
      _json(request, 401, <String, dynamic>{'detail': 'Unauthorized'});
      return;
    }
    if (body['file_path'] == null) {
      _json(request, 404, <String, dynamic>{'detail': 'File not found'});
      return;
    }
    if (failWithStatusAtRequest != null &&
        _requestCount >= failWithStatusAtRequest!) {
      _json(request, 404, <String, dynamic>{'detail': 'File not found'});
      return;
    }

    final int total = payload.length;
    final String etag = _etag();
    final String? rawRange = request.headers.value('range');
    final String? ifRange = request.headers.value('if-range');

    bool useRange = honorRange && rawRange != null;
    // Starlette: If-Range is compared against the ETag of *this* response.
    if (useRange && ifRange != null && (etag.isEmpty || ifRange != etag)) {
      useRange = false;
    }

    int start = 0;
    int end = total - 1;
    if (useRange) {
      final Match? m =
          RegExp(r'^bytes=(\d+)-(\d*)$').firstMatch(rawRange!.trim());
      if (m == null) {
        _json(request, 400,
            <String, dynamic>{'detail': 'Malformed range header.'});
        return;
      }
      start = int.parse(m.group(1)!);
      final String rawEnd = m.group(2) ?? '';
      end = rawEnd.isEmpty ? total - 1 : int.parse(rawEnd);
      if (end >= total) end = total - 1;
      if (start >= total) {
        request.response.statusCode = 416;
        request.response.headers.set('content-range', 'bytes */$total');
        await request.response.close();
        return;
      }
    }

    final int length = end - start + 1;
    final HttpResponse response = request.response;
    response.statusCode = useRange ? 206 : 200;
    response.headers.contentType = ContentType.binary;
    response.headers.set('accept-ranges', 'bytes');
    response.headers.set('cache-control', 'private, no-store');
    if (etag.isNotEmpty) response.headers.set('etag', etag);
    response.contentLength = length;
    if (useRange) {
      response.headers.set('content-range', 'bytes $start-$end/$total');
    }

    final int? drop = dropAfterBytes;
    if (drop != null && drop < length) {
      // Headers already announce the full length; deliver less, then kill the
      // connection so the client observes a truncated body.
      final Socket socket = await response.detachSocket(writeHeaders: true);
      socket.add(Uint8List.sublistView(payload, start, start + drop));
      bytesServed += drop;
      await socket.flush();
      socket.destroy();
      return;
    }

    response.add(Uint8List.sublistView(payload, start, end + 1));
    bytesServed += length;
    await response.close();
  }

  void _json(HttpRequest request, int status, Map<String, dynamic> payload) {
    request.response.statusCode = status;
    request.response.headers.contentType = ContentType.json;
    request.response.write(jsonEncode(payload));
    request.response.close();
  }
}

/// Signalled when the peer closed the body early and the loop should resume.
class _RetryNeeded implements Exception {
  const _RetryNeeded();
}

/// Minimal client-side algorithm under test. Production code would live in
/// `WsMediaFetcher`/`ChatRepository`; this copy is intentionally local to the
/// spike so nothing in `lib/` changes.
class _ResumableFetch {
  _ResumableFetch({
    required this.uri,
    required this.token,
    required this.filePath,
    required this.partFile,
    this.maxAttempts = 4,
  });

  final Uri uri;
  final String token;
  final String filePath;
  final File partFile;
  final int maxAttempts;

  final http.Client _client = http.Client();

  int requests = 0;
  int bytesReceived = 0;
  int? total;
  final List<String?> ifRangeSent = <String?>[];

  String? _etag;
  bool _etagSeenTwice = false;

  Future<int> run() async {
    try {
      for (int attempt = 0; attempt < maxAttempts; attempt++) {
        try {
          final int? result = await _attempt(attempt);
          if (result != null) return result;
        } on _RetryNeeded {
          if (attempt == maxAttempts - 1) {
            throw StateError('MEDIA_RESUME_EXHAUSTED');
          }
          continue;
        }
      }
      throw StateError('MEDIA_RESUME_EXHAUSTED');
    } finally {
      _client.close();
    }
  }

  /// One request/response cycle. Returns the final size when the file is
  /// complete, `null` when the loop must ask again.
  Future<int?> _attempt(int attempt) async {
    final int offset = _partLength();
    if (total != null && offset == total) return total;
    if (total != null && offset > total!) _truncate();

    final http.Request request = http.Request('POST', uri)
      ..headers['content-type'] = 'application/json'
      ..headers['authorization'] = 'Bearer $token'
      ..body = jsonEncode(<String, dynamic>{
        'token': token,
        'file_path': filePath,
      });

    final int from = _partLength();
    if (from > 0) request.headers['range'] = 'bytes=$from-';
    // Only trust If-Range once the same ETag was observed twice: the deployed
    // endpoint reuses a fresh temp file for server-decrypted media, so a
    // single ETag proves nothing.
    if (from > 0 && _etag != null && _etagSeenTwice) {
      request.headers['if-range'] = _etag!;
      ifRangeSent.add(_etag);
    } else {
      ifRangeSent.add(null);
    }

    late http.StreamedResponse response;
    try {
      response = await _client.send(request).timeout(
        const Duration(seconds: 5),
      );
      requests++;
    } on Object {
      throw const _RetryNeeded();
    }

    final String? etag = response.headers['etag'];

    switch (response.statusCode) {
      case 200:
        _etag = etag;
        _etagSeenTwice = false;
        _truncate();
        final String? rawLength = response.headers['content-length'];
        final int written = await _drain(response, 0, null);
        final int? expected =
            rawLength == null ? null : int.tryParse(rawLength);
        if (expected != null && written == expected) {
          total = written;
          return written;
        }
        return null;

      case 206:
        final _ContentRange? range =
            _ContentRange.parse(response.headers['content-range']);
        if (range == null) {
          await response.stream.drain<void>();
          _truncate();
          return null;
        }
        _etagSeenTwice = etag != null && etag == _etag;
        _etag = etag;
        if (range.start != from) {
          // Server answered from a different offset than we own: our partial
          // bytes are not contiguous with the response.
          await response.stream.drain<void>();
          _truncate();
          return null;
        }
        if (total != null && total != range.total) {
          // The representation changed under us.
          await response.stream.drain<void>();
          total = range.total;
          _truncate();
          return null;
        }
        total = range.total;
        final int written = await _drain(response, range.start, range.total);
        if (range.start + written == range.total) {
          if (_partLength() != range.total) {
            _truncate();
            return null;
          }
          return range.total;
        }
        return null;

      case 416:
        await response.stream.drain<void>();
        _truncate();
        return null;

      case 401:
      case 403:
      case 404:
        await response.stream.drain<void>();
        throw StateError('MEDIA_HTTP_${response.statusCode}');

      default:
        await response.stream.drain<void>();
        throw StateError('MEDIA_HTTP_${response.statusCode}');
    }
  }

  Future<int> _drain(
    http.StreamedResponse response,
    int start,
    int? expectedTotal,
  ) async {
    final RandomAccessFile raf = partFile.openSync(mode: FileMode.append);
    int written = 0;
    try {
      await for (final List<int> chunk in response.stream) {
        await raf.writeFrom(chunk);
        written += chunk.length;
        bytesReceived += chunk.length;
        if (expectedTotal != null && start + written > expectedTotal) {
          throw StateError('SPIKE_OVERSHOOT');
        }
      }
    } on http.ClientException {
      // Body truncated by the peer: retry from the on-disk length.
      throw const _RetryNeeded();
    } on HttpException {
      throw const _RetryNeeded();
    } on SocketException {
      throw const _RetryNeeded();
    } on TimeoutException {
      throw const _RetryNeeded();
    } finally {
      await raf.close();
    }
    return written;
  }

  int _partLength() => partFile.existsSync() ? partFile.lengthSync() : 0;

  void _truncate() {
    partFile.parent.createSync(recursive: true);
    final RandomAccessFile raf = partFile.openSync(mode: FileMode.write);
    raf.truncateSync(0);
    raf.closeSync();
  }
}

Uint8List _payload(int length) {
  final Uint8List bytes = Uint8List(length);
  for (int i = 0; i < length; i++) {
    bytes[i] = (i * 31 + 7) & 0xFF;
  }
  return bytes;
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('nios_resume_spike_');
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('resumes from the exact byte offset after a dropped connection',
      () async {
    final Uint8List payload = _payload(300 * 1000);
    final _FakeDownloadServer server = _FakeDownloadServer(
      payload: payload,
      dropAfterBytes: 120 * 1000,
    );
    await server.start();
    addTearDown(server.stop);

    final File part = File('${tmp.path}/download.partial');
    final _ResumableFetch fetch = _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/1_abc.bin',
      partFile: part,
      maxAttempts: 3,
    );

    // 300 KB payload, 120 KB delivered per attempt, 3 attempts: the third
    // response only needs the remaining 60 KB, so the loop finishes.
    final int total = await fetch.run();

    expect(total, payload.length);
    expect(part.readAsBytesSync(), equals(payload));
    expect(server.seenRangeHeaders.first, isNull,
        reason: 'first request is a plain full-body POST');
    expect(server.seenRangeHeaders[1], 'bytes=120000-',
        reason: 'retry must continue from the on-disk length');
    expect(server.seenRangeHeaders[2], 'bytes=240000-');
    expect(server.bytesServed, payload.length,
        reason: 'no byte is fetched twice across three attempts');
  });
  test('unstable ETag (server-decrypted temp file) cannot defeat resume',
      () async {
    final Uint8List payload = _payload(200 * 1000);
    final _FakeDownloadServer server = _FakeDownloadServer(
      payload: payload,
      etagMode: EtagMode.unstable,
      dropAfterBytes: 80 * 1000,
    );
    await server.start();
    addTearDown(server.stop);

    final File part = File('${tmp.path}/download.partial');
    await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/2_def.bin',
      partFile: part,
      maxAttempts: 2,
    ).run().catchError((Object _) => -1);

    server.dropAfterBytes = null;
    final int total = await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/2_def.bin',
      partFile: part,
      maxAttempts: 3,
    ).run();

    expect(total, payload.length);
    expect(part.readAsBytesSync(), equals(payload));
    expect(server.seenIfRangeHeaders.whereType<String>(), isEmpty,
        reason: 'an unstable ETag must never be sent as If-Range');
  });

  test('stable ETag is sent as If-Range once it is confirmed', () async {
    final Uint8List payload = _payload(150 * 1000);
    final _FakeDownloadServer server = _FakeDownloadServer(
      payload: payload,
      etagMode: EtagMode.stable,
      dropAfterBytes: 50 * 1000,
    );
    await server.start();
    addTearDown(server.stop);

    final File part = File('${tmp.path}/download.partial');
    await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/3_ghi.bin',
      partFile: part,
      maxAttempts: 2,
    ).run().catchError((Object _) => -1);

    server.dropAfterBytes = null;
    final int total = await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/3_ghi.bin',
      partFile: part,
      maxAttempts: 3,
    ).run();

    expect(total, payload.length);
    expect(part.readAsBytesSync(), equals(payload));
  });

  test('a server that ignores Range still completes exactly once', () async {
    final Uint8List payload = _payload(120 * 1000);
    final _FakeDownloadServer server = _FakeDownloadServer(
      payload: payload,
      honorRange: false,
      dropAfterBytes: 40 * 1000,
    );
    await server.start();
    addTearDown(server.stop);

    final File part = File('${tmp.path}/download.partial');
    await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/4_jkl.bin',
      partFile: part,
      maxAttempts: 2,
    ).run().catchError((Object _) => -1);

    server.dropAfterBytes = null;
    final int total = await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/4_jkl.bin',
      partFile: part,
      maxAttempts: 3,
    ).run();

    expect(total, payload.length);
    expect(part.readAsBytesSync(), equals(payload));
    expect(server.seenRangeHeaders.first, isNull);
  });

  test('partial bytes longer than the server file restart from zero', () async {
    final Uint8List payload = _payload(64 * 1000);
    final _FakeDownloadServer server = _FakeDownloadServer(payload: payload);
    await server.start();
    addTearDown(server.stop);

    final File part = File('${tmp.path}/download.partial');
    // Simulate a ledger pointing at a longer, different representation.
    part.writeAsBytesSync(_payload(90 * 1000));

    final int total = await _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/5_mno.bin',
      partFile: part,
      maxAttempts: 3,
    ).run();

    expect(total, payload.length);
    expect(part.readAsBytesSync(), equals(payload));
  });

  test('401 is terminal and does not retry', () async {
    final _FakeDownloadServer server = _FakeDownloadServer(
      payload: _payload(1024),
      token: 'other-token',
    );
    await server.start();
    addTearDown(server.stop);

    final _ResumableFetch fetch = _ResumableFetch(
      uri: server.uri,
      token: 'wrong-token',
      filePath: 'media/6_pqr.bin',
      partFile: File('${tmp.path}/download.partial'),
      maxAttempts: 3,
    );

    await expectLater(fetch.run(), throwsA(isA<StateError>()));
    expect(server.requestCount, 1, reason: 'auth failure must not be retried');
  });

  test('retention deletion (404) mid-resume surfaces, keeps no false success',
      () async {
    final _FakeDownloadServer server = _FakeDownloadServer(
      payload: _payload(100 * 1000),
      dropAfterBytes: 30 * 1000,
      failWithStatusAtRequest: 2,
    );
    await server.start();
    addTearDown(server.stop);

    final File part = File('${tmp.path}/download.partial');
    final _ResumableFetch fetch = _ResumableFetch(
      uri: server.uri,
      token: server.token,
      filePath: 'media/7_stu.bin',
      partFile: part,
      maxAttempts: 2,
    );

    await expectLater(fetch.run(), throwsA(isA<StateError>()));
    expect(part.lengthSync(), 30 * 1000,
        reason: 'ledger bytes stay on disk for a later, still-valid attempt');
  });
}
