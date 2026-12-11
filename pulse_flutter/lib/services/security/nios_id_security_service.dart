import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/storage/secure_storage.dart';

class NiosAuthLocalCredential {
  const NiosAuthLocalCredential({
    required this.identityId,
    required this.deviceId,
    required this.secretB64,
  });

  final String identityId;
  final String deviceId;
  final String secretB64;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'identity_id': identityId,
        'device_id': deviceId,
        'secret_b64': secretB64,
      };

  factory NiosAuthLocalCredential.fromJson(Map<String, dynamic> json) =>
      NiosAuthLocalCredential(
        identityId: json['identity_id']?.toString() ?? '',
        deviceId: json['device_id']?.toString() ?? '',
        secretB64: json['secret_b64']?.toString() ?? '',
      );
}

class NiosIdSecurityService {
  static const String _storageKey = 'niosid_authenticator_cred_v1';
  static const FlutterSecureStorage _storage = defaultSecureStorage;

  static bool get isMobileSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static String get _platformHeader =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  static Map<String, String> _headers(String token) => <String, String>{
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        if (isMobileSupported) 'X-Nios-Platform': _platformHeader,
      };

  static Uri _uri(String path) =>
      Uri.parse('${ApiConstants.devProxyOrigin}/api/niosid$path');

  static Future<NiosAuthLocalCredential?> loadLocalCredential() async {
    final String? raw = await _storage.read(key: _storageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final cred = NiosAuthLocalCredential.fromJson(decoded);
      if (cred.identityId.isEmpty ||
          cred.deviceId.isEmpty ||
          cred.secretB64.isEmpty) {
        return null;
      }
      return cred;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLocalCredential(NiosAuthLocalCredential cred) async {
    await _storage.write(key: _storageKey, value: jsonEncode(cred.toJson()));
  }

  static Future<void> clearLocalCredential() async {
    await _storage.delete(key: _storageKey);
  }

  static Future<Map<String, dynamic>> _request(
    String method,
    String path,
    String token, {
    Map<String, dynamic>? body,
  }) async {
    final http.Response resp;
    final uri = _uri(path);
    final headers = _headers(token);
    switch (method) {
      case 'GET':
        resp = await http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
      case 'POST':
        resp = await http
            .post(uri, headers: headers, body: body == null ? null : jsonEncode(body))
            .timeout(const Duration(seconds: 12));
      case 'DELETE':
        resp = await http.delete(uri, headers: headers).timeout(const Duration(seconds: 12));
      default:
        throw ArgumentError('Unsupported method $method');
    }
    if (resp.statusCode >= 400) {
      String msg = 'Ошибка ${resp.statusCode}';
      try {
        final dynamic decoded = jsonDecode(resp.body);
        if (decoded is Map && decoded['detail'] != null) {
          msg = decoded['detail'].toString();
        }
      } catch (_) {}
      throw Exception(msg);
    }
    if (resp.statusCode == 204 || resp.body.isEmpty) return <String, dynamic>{};
    final dynamic decoded = jsonDecode(resp.body);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> fetchStatus(String token) =>
      _request('GET', '/status', token);

  static Future<Map<String, dynamic>> fetchOverview(String token) =>
      _request('GET', '/overview', token);

  static Future<Map<String, dynamic>> enrollAuthenticator(
    String token, {
    required String deviceName,
  }) async {
    final res = await _request(
      'POST',
      '/authenticator/enroll',
      token,
      body: <String, dynamic>{
        'device_name': deviceName,
        'platform': _platformHeader,
      },
    );
    await saveLocalCredential(
      NiosAuthLocalCredential(
        identityId: res['identity_id']?.toString() ?? '',
        deviceId: res['device_id']?.toString() ?? '',
        secretB64: res['secret_b64']?.toString() ?? '',
      ),
    );
    return res;
  }

  static Future<void> removeDevice(String token, String deviceId) =>
      _request('DELETE', '/authenticator/$deviceId', token);

  static Future<void> revokeSession(String token, String sessionId) =>
      _request('POST', '/sessions/$sessionId/revoke', token);

  static Future<void> revokeAllSessions(String token) =>
      _request('POST', '/sessions/revoke-all', token);

  static Future<void> disconnectApp(String token, String clientId) =>
      _request('DELETE', '/apps/$clientId', token);

  static Future<void> changePassword(
    String token, {
    required String currentPassword,
    required String newPassword,
  }) =>
      _request(
        'POST',
        '/password',
        token,
        body: <String, dynamic>{
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );

  static Future<void> verifyAdminBot(String token, String code) =>
      _request(
        'POST',
        '/adminbot/verify',
        token,
        body: <String, dynamic>{'code': code},
      );
}
