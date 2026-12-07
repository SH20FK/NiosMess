import 'package:flutter/foundation.dart';

@immutable
class SessionCapabilities {
  const SessionCapabilities({
    this.calls = true,
    this.secretChats = true,
  });

  final bool calls;
  final bool secretChats;

  factory SessionCapabilities.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const SessionCapabilities();
    return SessionCapabilities(
      calls: map['calls'] as bool? ?? true,
      secretChats: map['secret_chats'] as bool? ?? true,
    );
  }
}

@immutable
class AccountSession {
  const AccountSession({
    required this.id,
    required this.isCurrent,
    required this.deviceName,
    required this.platform,
    this.osVersion,
    this.appName = 'NiosMess',
    this.appVersion = '',
    required this.ipAddress,
    this.approximateRegion,
    required this.createdAt,
    required this.lastActiveAt,
    this.capabilities = const SessionCapabilities(),
  });

  final int id;
  final bool isCurrent;
  final String deviceName;
  final String platform;
  final String? osVersion;
  final String appName;
  final String appVersion;
  final String ipAddress;
  final String? approximateRegion;
  final DateTime createdAt;
  final DateTime lastActiveAt;
  final SessionCapabilities capabilities;

  static String inferPlatform(String rawDevice, {String? explicitPlatform}) {
    final String? direct = explicitPlatform?.trim().toLowerCase();
    if (direct != null && direct.isNotEmpty && direct != 'unknown') {
      return switch (direct) {
        'android' => 'Android',
        'ios' => 'iOS',
        'windows' => 'Windows',
        'macos' => 'macOS',
        'linux' => 'Linux',
        'web' => 'Web',
        _ => explicitPlatform!.trim(),
      };
    }
    final String lower = rawDevice.trim().toLowerCase();
    if (lower.isEmpty || lower == 'niosid') return 'unknown';
    if (RegExp(r'(?:^|[^a-z])android(?:$|[^a-z])').hasMatch(lower)) {
      return 'Android';
    }
    if (RegExp(
      r'(?:^|[^a-z])(ios|iphone|ipad|ipod)(?:$|[^a-z])',
    ).hasMatch(lower)) {
      return 'iOS';
    }
    if (RegExp(
      r'(?:^|[^a-z])(windows|win32|win64)(?:$|[^a-z])',
    ).hasMatch(lower)) {
      return 'Windows';
    }
    if (RegExp(
      r'(?:^|[^a-z])(macos|mac\s?os|macintosh|darwin)(?:$|[^a-z])',
    ).hasMatch(lower)) {
      return 'macOS';
    }
    if (RegExp(r'(?:^|[^a-z])(linux|ubuntu|debian|fedora)(?:$|[^a-z])')
        .hasMatch(lower)) {
      return 'Linux';
    }
    if (RegExp(
      r'(?:^|[^a-z])(web|browser|chrome|firefox|safari|edge|chromium)(?:$|[^a-z])',
    ).hasMatch(lower)) {
      return 'Web';
    }
    return 'unknown';
  }

  factory AccountSession.fromJson(Map<String, dynamic> json, {int? currentSessionId}) {
    final int id = json['id'] as int? ?? 0;
    final bool isCurrent =
        (json['is_current'] as bool? ?? false) ||
        (currentSessionId != null && id == currentSessionId);
    final String rawDevice = json['device_info']?.toString().trim().isNotEmpty == true
        ? json['device_info'].toString().trim()
        : (json['device_name']?.toString().trim() ?? '');
    final String ip = json['ip_address']?.toString().trim() ?? '';
    
    DateTime created = DateTime.now();
    if (json['created_at'] != null) {
      try {
        created = DateTime.parse(json['created_at'].toString());
      } catch (_) {}
    }

    DateTime active = created;
    if (json['last_active'] != null || json['last_active_at'] != null) {
      try {
        active = DateTime.parse((json['last_active_at'] ?? json['last_active']).toString());
      } catch (_) {}
    }

    final String platform = inferPlatform(
      rawDevice,
      explicitPlatform: json['platform']?.toString(),
    );

    return AccountSession(
      id: id,
      isCurrent: isCurrent,
      deviceName: rawDevice,
      platform: platform,
      osVersion: json['os_version']?.toString(),
      appName: json['app_name']?.toString() ?? 'NiosMess',
      appVersion: json['app_version']?.toString() ?? '',
      ipAddress: ip,
      approximateRegion: json['approximate_region']?.toString(),
      createdAt: created,
      lastActiveAt: active,
      capabilities: SessionCapabilities.fromMap(json['capabilities'] as Map<String, dynamic>?),
    );
  }
}
