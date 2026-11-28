import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';

final miniAppInfoProvider =
    FutureProvider.autoDispose.family<Map<String, dynamic>?, String>((
  ref,
  botUsername,
) async {
  return MiniAppE2eeClient.fetchMiniAppInfo(botUsername);
});

class MiniAppUserInfo {
  const MiniAppUserInfo({
    required this.id,
    required this.username,
    required this.displayName,
    this.avatarUrl = '',
    this.bio = '',
    required this.isPlus,
  });

  final int id;
  final String username;
  final String displayName;
  final String avatarUrl;
  final String bio;
  final bool isPlus;

  factory MiniAppUserInfo.fromJson(Map<String, dynamic> json) {
    return MiniAppUserInfo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: (json['username'] as String?) ?? '',
      displayName: (json['display_name'] as String?) ?? '',
      avatarUrl: (json['avatar_url'] as String?) ?? '',
      bio: (json['bio'] as String?) ?? '',
      isPlus: json['is_plus'] == true,
    );
  }
}

sealed class MiniAppTunnelEvent {
  const MiniAppTunnelEvent();
}

class MiniAppBundleEvent extends MiniAppTunnelEvent {
  const MiniAppBundleEvent({
    required this.title,
    required this.html,
    required this.user,
  });

  final String title;
  final String html;
  final MiniAppUserInfo user;
}

class MiniAppMessageEvent extends MiniAppTunnelEvent {
  const MiniAppMessageEvent(this.data);
  final dynamic data;
}

class MiniAppErrorEvent extends MiniAppTunnelEvent {
  const MiniAppErrorEvent({required this.code, required this.message});
  final String code;
  final String message;
}

/// Runs E2EE MiniApp traffic (X25519 + HKDF-SHA256 + AES-256-GCM) over the
/// existing NiosMess `/ws` connection — double encrypted, no extra socket.
class MiniAppE2eeClient {
  MiniAppE2eeClient({
    required this.botUsername,
    required this.wsClient,
  });

  final String botUsername;
  final WebSocketClient wsClient;

  final _x25519 = X25519();
  final _aesGcm = AesGcm.with256bits();
  final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
  final _rng = Random.secure();

  final _events = StreamController<MiniAppTunnelEvent>.broadcast();
  Stream<MiniAppTunnelEvent> get events => _events.stream;

  StreamSubscription<Map<String, dynamic>>? _pushSub;
  SecretKey? _sessionAesKey;
  String? _sessionId;
  String? _clientPubBase64;
  MiniAppUserInfo? _user;
  bool _handshakeSent = false;
  bool _disposed = false;

  String get _cleanUsername =>
      botUsername.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();

  Future<void> connect() async {
    if (_disposed) return;
    _pushSub = wsClient.pushStream.listen((msg) {
      unawaited(_handlePush(msg));
    });

    try {
      final raw = await wsClient.request(
        'miniapp_open',
        payload: <String, dynamic>{'bot_username': _cleanUsername},
      );
      if (_disposed) return;
      final res = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
      if (res['error'] != null) {
        _events.add(
          MiniAppErrorEvent(
            code: (res['code'] as String?) ?? 'error',
            message: res['error'].toString(),
          ),
        );
        return;
      }

      final sessionId = (res['session_id'] as String?) ?? '';
      final botPubB64 = (res['bot_x25519_pub'] as String?) ?? '';
      final userJson = res['user'] is Map
          ? Map<String, dynamic>.from(res['user'] as Map)
          : <String, dynamic>{};
      _sessionId = sessionId;
      _user = MiniAppUserInfo.fromJson(userJson);

      final keyPair = await _x25519.newKeyPair();
      final pubKey = await keyPair.extractPublicKey();
      _clientPubBase64 = base64Encode(pubKey.bytes);

      final botPub = SimplePublicKey(
        base64Decode(botPubB64),
        type: KeyPairType.x25519,
      );
      final sharedSecret = await _x25519.sharedSecretKey(
        keyPair: keyPair,
        remotePublicKey: botPub,
      );
      _sessionAesKey = await _hkdf.deriveKey(
        secretKey: sharedSecret,
        nonce: utf8.encode(sessionId),
        info: utf8.encode('nios-miniapp-e2ee-v1'),
      );

      await _sendEncrypted(<String, dynamic>{'op': 'get_bundle'}, includePub: true);
    } catch (e) {
      if (!_disposed && !_events.isClosed) {
        _events.add(
          MiniAppErrorEvent(
            code: 'connection_error',
            message: 'Ошибка подключения: $e',
          ),
        );
      }
    }
  }

  Future<void> _handlePush(Map<String, dynamic> msg) async {
    if (_disposed || _sessionId == null) return;
    final action = msg['action'] as String?;
    if (action != 'miniapp_e2ee' && action != 'miniapp_error') return;
    final payloadRaw = msg['payload'];
    if (payloadRaw is! Map) return;
    final payload = Map<String, dynamic>.from(payloadRaw);
    if (payload['session_id'] != _sessionId) return;

    if (action == 'miniapp_error') {
      _events.add(
        MiniAppErrorEvent(
          code: (payload['code'] as String?) ?? 'error',
          message: (payload['message'] as String?) ?? 'Ошибка мини-аппа',
        ),
      );
      return;
    }

    final key = _sessionAesKey;
    if (key == null) return;
    try {
      final nonce = base64Decode((payload['nonce'] as String?) ?? '');
      final combined = base64Decode((payload['ciphertext'] as String?) ?? '');
      if (combined.length < 16) return;
      final cipherBytes = combined.sublist(0, combined.length - 16);
      final macBytes = combined.sublist(combined.length - 16);
      final clearBytes = await _aesGcm.decrypt(
        SecretBox(cipherBytes, nonce: nonce, mac: Mac(macBytes)),
        secretKey: key,
      );
      final inner = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(clearBytes)) as Map,
      );
      final op = inner['op'] as String?;
      if (op == 'bundle') {
        _events.add(
          MiniAppBundleEvent(
            title: (inner['title'] as String?) ?? botUsername,
            html: (inner['html'] as String?) ?? '',
            user: _user ??
                const MiniAppUserInfo(
                  id: 0,
                  username: '',
                  displayName: '',
                  isPlus: false,
                ),
          ),
        );
      } else if (op == 'event') {
        _events.add(MiniAppMessageEvent(inner['data']));
      }
    } catch (_) {}
  }

  Future<void> _sendEncrypted(
    Map<String, dynamic> payload, {
    bool includePub = false,
  }) async {
    final key = _sessionAesKey;
    final sid = _sessionId;
    if (key == null || sid == null || _disposed) return;

    final nonce = List<int>.generate(12, (_) => _rng.nextInt(256));
    final pt = utf8.encode(jsonEncode(payload));
    final box = await _aesGcm.encrypt(pt, secretKey: key, nonce: nonce);
    final combined = <int>[...box.cipherText, ...box.mac.bytes];

    await wsClient.request(
      'miniapp_e2ee',
      payload: <String, dynamic>{
        'session_id': sid,
        if (includePub || !_handshakeSent) 'client_x25519_pub': _clientPubBase64,
        'nonce': base64Encode(nonce),
        'ciphertext': base64Encode(combined),
      },
    );
    _handshakeSent = true;
  }

  Future<void> sendEvent(dynamic data) async {
    await _sendEncrypted(<String, dynamic>{'op': 'event', 'data': data});
  }

  static Future<Map<String, dynamic>?> fetchMiniAppInfo(String botUsername) async {
    final clean = botUsername.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    if (clean.isEmpty) return null;
    try {
      final uri = Uri.parse('${ApiConstants.devProxyOrigin}/api/miniapps/$clean');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body);
      if (data is Map<String, dynamic> && data['ok'] == true && data['online'] == true) {
        return data;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> reportMiniApp({
    required String botUsername,
    required WebSocketClient wsClient,
    required String reason,
    String details = '',
  }) async {
    final clean = botUsername.trim().replaceFirst(RegExp(r'^@+'), '').toLowerCase();
    final raw = await wsClient.request(
      'miniapp_report',
      payload: <String, dynamic>{
        'bot_username': clean,
        'reason': reason,
        'details': details,
      },
    );
    if (raw is Map && raw['error'] != null) {
      throw StateError(raw['error'].toString());
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _pushSub?.cancel();
    final sid = _sessionId;
    _sessionId = null;
    if (sid != null) {
      try {
        await wsClient.request('miniapp_close', payload: <String, dynamic>{'session_id': sid});
      } catch (_) {}
    }
    if (!_events.isClosed) {
      await _events.close();
    }
  }
}
