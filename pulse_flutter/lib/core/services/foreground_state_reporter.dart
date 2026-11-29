import 'dart:async';

import 'package:pulse_flutter/core/network/web_socket_client.dart';

/// Best-effort foreground hint. Only a visible chat suppresses its own FCM
/// message push; the inbox and every non-Android client keep existing delivery.
class ForegroundStateReporter {
  ForegroundStateReporter(this._client, {required this.enabled});

  static const Duration ttl = Duration(seconds: 60);
  static const Duration refreshEvery = Duration(seconds: 20);
  static const Duration _requestTimeout = Duration(seconds: 5);

  final WebSocketClient _client;
  final bool enabled;
  StreamSubscription<void>? _connected;
  Timer? _refresh;
  int? _accountId;
  int? _chatId;
  bool _foreground = false;
  bool _disposed = false;

  void attach({required int? accountId}) {
    if (!enabled || _accountId == accountId) return;
    if (_accountId != null) unawaited(_send(state: 'background'));
    _stopRefresh();
    _accountId = accountId;
    _chatId = null;
    _foreground = false;
    _connected ??= _client.onConnected.listen((_) => _pushNow());
  }

  void onChat(int? chatId) {
    if (!enabled || _chatId == chatId) return;
    _chatId = chatId;
    _pushNow();
  }

  void onAppLifecycle(bool foreground) {
    if (!enabled) return;
    _foreground = foreground;
    _pushNow();
  }

  void dispose() {
    _disposed = true;
    _stopRefresh();
    _connected?.cancel();
    _connected = null;
  }

  void _pushNow() {
    if (_disposed || _accountId == null) return;
    if (!_foreground || _chatId == null) {
      _stopRefresh();
      unawaited(_send(state: 'background'));
      return;
    }
    _refresh?.cancel();
    _refresh = Timer.periodic(
      refreshEvery,
      (_) => unawaited(_send(state: 'foreground')),
    );
    unawaited(_send(state: 'foreground'));
  }

  void _stopRefresh() {
    _refresh?.cancel();
    _refresh = null;
  }

  Future<void> _send({required String state}) async {
    if (_disposed || !_client.isConnected) return;
    try {
      await _client.request(
        'foreground_state',
        payload: <String, dynamic>{
          'state': state,
          if (state == 'foreground') 'chat_id': _chatId,
          if (state == 'foreground') 'ttl_seconds': ttl.inSeconds,
        },
        timeout: _requestTimeout,
        maxRetries: 0,
      );
    } catch (_) {
      // Old servers and transient network failures must not affect the UI.
    }
  }
}
