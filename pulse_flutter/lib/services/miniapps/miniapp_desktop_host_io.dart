import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

/// Loopback-only HTTP + WebSocket bridge for running sandboxed Mini Apps
/// in the system browser on Windows / Linux desktop without external network access.
class DesktopMiniAppHost {
  DesktopMiniAppHost({
    required this.onBridgeMessage,
    required this.onControlMessage,
  });

  final void Function(String jsonMessage) onBridgeMessage;
  final void Function(String jsonMessage) onControlMessage;

  HttpServer? _server;
  WebSocket? _ws;
  String _token = '';
  String _html = '';

  static String _randomToken() {
    final rng = Random.secure();
    final bytes = List<int>.generate(24, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  Future<Uri?> start(String sandboxedHtml) async {
    await dispose();
    _token = _randomToken();
    _html = _injectDesktopBridge(sandboxedHtml, _token);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    unawaited(_serve(server));
    return Uri.parse('http://127.0.0.1:${server.port}/?t=$_token');
  }

  String _injectDesktopBridge(String html, String token) {
    final csp = "default-src 'none'; "
        "script-src 'unsafe-inline'; "
        "style-src 'unsafe-inline'; "
        "img-src data: blob:; "
        "font-src data:; "
        "connect-src 'self' ws://127.0.0.1:*; "
        "frame-src 'none'; "
        "object-src 'none'; "
        "base-uri 'none'; "
        "form-action 'none';";
    final bridge = '''
<meta http-equiv="Content-Security-Policy" content="$csp">
<script>
(function() {
  const _ws = new WebSocket((location.protocol === 'https:' ? 'wss://' : 'ws://') + location.host + '/ws?t=$token');
  const _queue = [];
  _ws.onopen = function() {
    while (_queue.length) _ws.send(_queue.shift());
  };
  _ws.onmessage = function(ev) {
    try {
      const msg = JSON.parse(ev.data);
      if (msg && msg.type === 'dispatch' && typeof window.__niosDispatch === 'function') {
        window.__niosDispatch(msg.payload);
      }
    } catch (_) {}
  };
  function _sendRaw(obj) {
    const raw = JSON.stringify(obj);
    if (_ws.readyState === 1) _ws.send(raw);
    else _queue.push(raw);
  }
  window.NiosBridge = { postMessage: function(s) { _sendRaw({type: 'bridge', data: s}); } };
  window.NiosControl = { postMessage: function(s) { _sendRaw({type: 'control', data: s}); } };
})();
</script>
''';
    // Strip the stricter mobile CSP meta tag so loopback WebSocket works.
    var cleaned = html.replaceAll(
      RegExp(
        r'<meta\s+http-equiv="Content-Security-Policy"[^>]*>',
        caseSensitive: false,
      ),
      '',
    );
    final lower = cleaned.toLowerCase();
    final headIdx = lower.indexOf('<head>');
    if (headIdx != -1) {
      final at = headIdx + '<head>'.length;
      return cleaned.substring(0, at) + bridge + cleaned.substring(at);
    }
    return '<!doctype html><html><head>$bridge</head><body>$cleaned</body></html>';
  }

  Future<void> _serve(HttpServer server) async {
    await for (final req in server) {
      try {
        if (req.uri.queryParameters['t'] != _token) {
          req.response.statusCode = HttpStatus.forbidden;
          await req.response.close();
          continue;
        }
        if (req.uri.path == '/ws' && WebSocketTransformer.isUpgradeRequest(req)) {
          final ws = await WebSocketTransformer.upgrade(req);
          await _ws?.close();
          _ws = ws;
          ws.listen(
            (dynamic event) {
              if (event is! String) return;
              try {
                final decoded = jsonDecode(event);
                if (decoded is! Map) return;
                final data = decoded['data']?.toString() ?? '';
                if (decoded['type'] == 'bridge') {
                  onBridgeMessage(data);
                } else if (decoded['type'] == 'control') {
                  onControlMessage(data);
                }
              } catch (_) {}
            },
            onDone: () {
              if (_ws == ws) _ws = null;
            },
          );
          continue;
        }
        req.response.headers.contentType = ContentType.html;
        req.response.headers.set('Cache-Control', 'no-store');
        req.response.write(_html);
        await req.response.close();
      } catch (_) {
        try {
          await req.response.close();
        } catch (_) {}
      }
    }
  }

  void dispatchToApp(String payloadJson) {
    final ws = _ws;
    if (ws == null || ws.readyState != WebSocket.open) return;
    try {
      final decoded = jsonDecode(payloadJson);
      ws.add(jsonEncode(<String, dynamic>{'type': 'dispatch', 'payload': decoded}));
    } catch (_) {}
  }

  Future<void> dispose() async {
    try {
      await _ws?.close();
    } catch (_) {}
    _ws = null;
    try {
      await _server?.close(force: true);
    } catch (_) {}
    _server = null;
  }
}
