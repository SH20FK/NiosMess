import 'package:flutter/foundation.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';

import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/sticker_model.dart';
import 'package:pulse_flutter/core/utils/app_time.dart';

bool _parseBool(dynamic value) {
  return value == true ||
      value == 1 ||
      value == '1' ||
      value == 'true';
}

/// Normalizes legacy text aliases (e.g. 'heart', 'thumbs_up') to unicode emojis.
String normalizeReactionEmoji(String emoji) {
  final String cleaned = emoji.trim();
  switch (cleaned) {
    case 'heart':
      return '❤️';
    case 'thumbs_up':
      return '👍';
    case 'fire':
      return '🔥';
    case 'joy':
      return '😂';
    case 'wow':
      return '😮';
    case 'sad':
      return '😢';
    default:
      return cleaned;
  }
}

class ApiMessage {
  const ApiMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderUsername,
    required this.senderDisplayName,
    required this.senderBadges,
    required this.content,
    required this.msgType,
    required this.replyToId,
    required this.mediaUrl,
    required this.mediaType,
    required this.mediaName,
    required this.mediaSize,
    required this.mediaDuration,
    required this.commentsCount,
    required this.reactions,
    required this.sentAt,
    required this.editedAt,
    required this.isDeleted,
    this.senderAvatarUrl,
    this.replyMarkup,
    this.sticker,
    this.stickerSetId,
    this.isStickerExplicit,
    this.clientMessageId,
    this.isSending = false,
    this.isFailed = false,
    this.isE2ee = false,
    this.isDecrypted = false,
    this.e2eeContent,
    this.e2eeFileKey,
    this.expiresAt,
    this.isRead = false,
    this.systemEventType,
    this.systemEvent,
  });

  final String? clientMessageId;
  final int id;
  final int chatId;
  final int senderId;
  final String senderUsername;
  final String senderDisplayName;
  final String? senderAvatarUrl;
  final List<ApiBadge> senderBadges;
  final String content;
  final String msgType;
  final int? replyToId;
  final String? mediaUrl;
  final String? mediaType;
  final String? mediaName;
  final int? mediaSize;
  final int? mediaDuration;
  final int commentsCount;
  final Map<String, int> reactions;
  final DateTime sentAt;
  final DateTime? editedAt;
  final bool isDeleted;
  final InlineKeyboardMarkup? replyMarkup;
  final bool isSending;
  final bool isFailed;
  final bool isE2ee;
  final bool isDecrypted;
  final String? e2eeContent;

  /// Base64 per-file AES key for E2EE media (local + cache only, comes from
  /// the decrypted message envelope, never sent to the server).
  final String? e2eeFileKey;
  final DateTime? expiresAt;
  final bool isRead;
  final ApiSticker? sticker;
  final int? stickerSetId;
  final bool? isStickerExplicit;
  final String? systemEventType;
  final Map<String, dynamic>? systemEvent;

  bool get isExpired =>
      expiresAt != null && DateTime.now().toUtc().isAfter(expiresAt!);

  Duration? get remainingLifetime {
    if (expiresAt == null) return null;
    final Duration diff = expiresAt!.difference(DateTime.now().toUtc());
    return diff.isNegative ? Duration.zero : diff;
  }

  bool get isEdited => editedAt != null;

  bool get hasMedia => (mediaUrl ?? '').isNotEmpty;

  bool get isSticker =>
      msgType == 'sticker' ||
      (isStickerExplicit ?? false) ||
      sticker != null;

  int? get resolvedStickerSetId => stickerSetId ?? sticker?.setId;

  bool get isCallEvent => systemEventType == 'call' || msgType == 'call';

  bool get isCallVideo {
    if (systemEvent != null) {
      if (systemEvent!['is_video'] == true || systemEvent!['video'] == true) {
        return true;
      }
    }
    return content.contains('Видеозвонок') || content.startsWith('📹');
  }

  bool get isCallMissed {
    if (systemEvent != null) {
      final String? status = systemEvent!['status']?.toString().toLowerCase();
      if (status == 'missed' ||
          status == 'declined' ||
          status == 'rejected' ||
          status == 'cancelled') {
        return true;
      }
    }
    final String lower = content.toLowerCase();
    return lower.contains('пропущен') ||
        lower.contains('отклон') ||
        lower.contains('missed') ||
        lower.contains('declined');
  }

  bool get isSystemEvent => systemEventType != null;

  DateTime get resolvedSentAt => AppTimeSettings.resolve(sentAt);

  ApiMessage copyWith({
    String? clientMessageId,
    int? id,
    int? chatId,
    int? senderId,
    String? senderUsername,
    String? senderDisplayName,
    String? senderAvatarUrl,
    List<ApiBadge>? senderBadges,
    String? content,
    String? msgType,
    int? replyToId,
    String? mediaUrl,
    String? mediaType,
    String? mediaName,
    int? mediaSize,
    int? mediaDuration,
    int? commentsCount,
    Map<String, int>? reactions,
    DateTime? sentAt,
    DateTime? editedAt,
    bool? isDeleted,
    InlineKeyboardMarkup? replyMarkup,
    ApiSticker? sticker,
    int? stickerSetId,
    bool? isStickerExplicit,
    bool? isSending,
    bool? isFailed,
    bool? isE2ee,
    bool? isDecrypted,
    bool clearE2eeContent = false,
    String? e2eeContent,
    String? e2eeFileKey,
    DateTime? expiresAt,
    bool clearExpiresAt = false,
    bool? isRead,
    String? systemEventType,
    Map<String, dynamic>? systemEvent,
  }) {
    return ApiMessage(
      clientMessageId: clientMessageId ?? this.clientMessageId,
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      senderId: senderId ?? this.senderId,
      senderUsername: senderUsername ?? this.senderUsername,
      senderDisplayName: senderDisplayName ?? this.senderDisplayName,
      senderAvatarUrl: senderAvatarUrl ?? this.senderAvatarUrl,
      senderBadges: senderBadges ?? this.senderBadges,
      content: content ?? this.content,
      msgType: msgType ?? this.msgType,
      replyToId: replyToId ?? this.replyToId,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      mediaName: mediaName ?? this.mediaName,
      mediaSize: mediaSize ?? this.mediaSize,
      mediaDuration: mediaDuration ?? this.mediaDuration,
      commentsCount: commentsCount ?? this.commentsCount,
      reactions: reactions ?? this.reactions,
      sentAt: sentAt ?? this.sentAt,
      editedAt: editedAt ?? this.editedAt,
      isDeleted: isDeleted ?? this.isDeleted,
      replyMarkup: replyMarkup ?? this.replyMarkup,
      sticker: sticker ?? this.sticker,
      stickerSetId: stickerSetId ?? this.stickerSetId,
      isStickerExplicit: isStickerExplicit ?? this.isStickerExplicit,
      isSending: isSending ?? this.isSending,
      isFailed: isFailed ?? this.isFailed,
      isE2ee: isE2ee ?? this.isE2ee,
      isDecrypted: isDecrypted ?? this.isDecrypted,
      e2eeContent: clearE2eeContent ? null : (e2eeContent ?? this.e2eeContent),
      e2eeFileKey: e2eeFileKey ?? this.e2eeFileKey,
      expiresAt: clearExpiresAt ? null : (expiresAt ?? this.expiresAt),
      isRead: isRead ?? this.isRead,
      systemEventType: systemEventType ?? this.systemEventType,
      systemEvent: systemEvent ?? this.systemEvent,
    );
  }

  factory ApiMessage.fromJson(Map<String, dynamic> json) {
    final Map author = json['author'] is Map ? json['author'] as Map : const {};
    final String senderUsername =
        (json['sender_username'] ?? author['username'] ?? '').toString();
    final String displayName =
        (json['sender_display_name'] ?? author['display_name'] ?? '').toString();
    final dynamic badgesRaw = json['sender_badges'];
    final List<ApiBadge> badges;
    if (badgesRaw is List) {
      badges = badgesRaw
          .whereType<Map>()
          .map(
            (Map item) => ApiBadge.fromJson(
              item.map(
                (dynamic key, dynamic value) => MapEntry(key.toString(), value),
              ),
            ),
          )
          .toList(growable: false);
    } else {
      badges = const <ApiBadge>[];
    }

    final dynamic reactionsRaw = json['reactions'];
    final Map<String, int> reactions = <String, int>{};
    if (reactionsRaw is Map) {
      reactionsRaw.forEach((dynamic key, dynamic value) {
        final String rawEmoji = key.toString().trim();
        final String emoji = normalizeReactionEmoji(rawEmoji);
        final int count = value is int
            ? value
            : (value is num ? value.toInt() : 0);
        if (emoji.isNotEmpty && count > 0) {
          reactions[emoji] = (reactions[emoji] ?? 0) + count;
        }
      });
    }

    final bool isE2ee = _parseBool(json['is_e2ee']);
    final bool isDecrypted = _parseBool(json['is_decrypted']);
    final String? e2eeContentRaw = json['e2ee_content'] as String?;
    final String rawContent = json['content'] as String? ?? '';
    final String resolvedContent =
        (isE2ee && !isDecrypted && rawContent.isEmpty) ? '' : rawContent;

    return ApiMessage(
      clientMessageId: json['client_message_id'] as String?,
      // A message that was mid-flight when the process died can never finish
      // sending — restore it as failed so it does not spin forever.
      isSending: false,
      isFailed:
          _parseBool(json['is_failed']) || _parseBool(json['is_sending']),
      id: json['id'] as int? ?? 0,
      chatId: json['chat_id'] as int? ?? 0,
      senderId: (json['sender_id'] as num?)?.toInt() ??
          (author['id'] as num?)?.toInt() ?? (json['author_id'] as num?)?.toInt() ?? 0,
      senderUsername: senderUsername,
      senderDisplayName: displayName.trim().isNotEmpty ? displayName : senderUsername,
      senderAvatarUrl: (json['sender_avatar_url'] ?? author['avatar_url']) as String?,
      senderBadges: badges,
      content: resolvedContent,
      msgType: json['msg_type'] as String? ?? 'text',
      replyToId: json['reply_to_id'] as int?,
      mediaUrl: json['media_url'] as String?,
      mediaType: json['media_type'] as String?,
      mediaName: json['media_name'] as String?,
      mediaSize: json['media_size'] as int?,
      mediaDuration: json['media_duration'] as int?,
      commentsCount: json['comments_count'] as int? ?? 0,
      reactions: reactions,
      sentAt: parseApiDateTime((json['sent_at'] ?? json['created_at']) as String?),
      editedAt: parseApiDateTimeNullable(json['edited_at'] as String?),
      isDeleted: _parseBool(json['is_deleted']),
      replyMarkup: json['reply_markup'] is Map
          ? InlineKeyboardMarkup.fromJson(
              (json['reply_markup'] as Map).map(
                (dynamic k, dynamic v) => MapEntry(k.toString(), v),
              ),
            )
          : null,
      isE2ee: isE2ee,
      isDecrypted: isDecrypted,
      e2eeContent: e2eeContentRaw,
      e2eeFileKey: json['e2ee_file_key'] as String?,
      expiresAt: json['expires_at'] != null
          ? DateTime.tryParse(json['expires_at'].toString())?.toUtc()
          : null,
      isRead: _parseBool(json['is_read']),
      sticker: json['sticker'] is Map
          ? ApiSticker.fromJson(
              (json['sticker'] as Map).map(
                (dynamic k, dynamic v) => MapEntry(k.toString(), v),
              ),
            )
          : (json['msg_type'] == 'sticker' || _parseBool(json['is_sticker']))
              ? ApiSticker(
                  id: (json['sticker_id'] as num?)?.toInt() ?? (json['id'] as num?)?.toInt() ?? 0,
                  url: json['media_url'] as String? ?? json['file_path'] as String? ?? '',
                  setId: (json['sticker_set_id'] as num?)?.toInt() ?? (json['set_id'] as num?)?.toInt(),
                )
              : null,
      stickerSetId: (json['sticker_set_id'] as num?)?.toInt() ??
          (json['set_id'] as num?)?.toInt() ??
          (json['setId'] as num?)?.toInt() ??
          (json['sticker'] is Map
              ? (((json['sticker'] as Map)['set_id'] as num?)?.toInt() ??
                 ((json['sticker'] as Map)['setId'] as num?)?.toInt() ??
                 ((json['sticker'] as Map)['sticker_set_id'] as num?)?.toInt())
              : null),
      isStickerExplicit:
          json['is_sticker'] != null ? _parseBool(json['is_sticker']) : null,
      systemEventType: json['system_event_type'] as String?,
      systemEvent: json['system_event'] is Map
          ? (json['system_event'] as Map).map(
              (dynamic k, dynamic v) => MapEntry(k.toString(), v),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'client_message_id': clientMessageId,
      'is_failed': isFailed,
      'id': id,
      'chat_id': chatId,
      'sender_id': senderId,
      'sender_username': senderUsername,
      'sender_display_name': senderDisplayName,
      'sender_avatar_url': senderAvatarUrl,
      'sender_badges': senderBadges.map((e) => e.toJson()).toList(),
      'content': content,
      'msg_type': msgType,
      'reply_to_id': replyToId,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'media_name': mediaName,
      'media_size': mediaSize,
      'media_duration': mediaDuration,
      'comments_count': commentsCount,
      'reactions': reactions,
      'sent_at': sentAt.toIso8601String(),
      'edited_at': editedAt?.toIso8601String(),
      'is_deleted': isDeleted,
      'is_e2ee': isE2ee,
      'is_decrypted': isDecrypted,
      'is_read': isRead,
      if (sticker != null) 'sticker': sticker!.toJson(),
      if (stickerSetId != null) 'sticker_set_id': stickerSetId,
      if (isStickerExplicit != null) 'is_sticker': isStickerExplicit,
      if (e2eeContent != null) 'e2ee_content': e2eeContent,
      if (e2eeFileKey != null) 'e2ee_file_key': e2eeFileKey,
      if (expiresAt != null) 'expires_at': expiresAt!.toIso8601String(),
      if (replyMarkup != null) 'reply_markup': replyMarkup!.toJson(),
      if (systemEventType != null) 'system_event_type': systemEventType,
      if (systemEvent != null) 'system_event': systemEvent,
    };
  }
}

class InlineKeyboardMarkup {
  const InlineKeyboardMarkup({required this.inlineKeyboard});

  final List<List<InlineKeyboardButton>> inlineKeyboard;

  factory InlineKeyboardMarkup.fromJson(Map<String, dynamic> json) {
    final List<dynamic>? rows = json['inline_keyboard'] as List<dynamic>?;
    if (rows == null) {
      return const InlineKeyboardMarkup(inlineKeyboard: []);
    }
    return InlineKeyboardMarkup(
      inlineKeyboard: rows.map((dynamic row) {
        if (row is List) {
          return row
              .whereType<Map>()
              .map((dynamic btn) => InlineKeyboardButton.fromJson(
                    (btn as Map).map((dynamic k, dynamic v) => MapEntry(k.toString(), v)),
                  ))
              .toList(growable: false);
        }
        return <InlineKeyboardButton>[];
      }).toList(growable: false),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'inline_keyboard': inlineKeyboard
          .map((row) => row.map((btn) => btn.toJson()).toList(growable: false))
          .toList(growable: false),
    };
  }

  InlineKeyboardMarkup copyWith({
    List<List<InlineKeyboardButton>>? inlineKeyboard,
  }) {
    return InlineKeyboardMarkup(
      inlineKeyboard: inlineKeyboard ?? this.inlineKeyboard,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! InlineKeyboardMarkup) return false;
    if (inlineKeyboard.length != other.inlineKeyboard.length) return false;
    for (int i = 0; i < inlineKeyboard.length; i++) {
      if (!listEquals(inlineKeyboard[i], other.inlineKeyboard[i])) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(inlineKeyboard.map(Object.hashAll));

  @override
  String toString() => 'InlineKeyboardMarkup(rows: ${inlineKeyboard.length})';
}

enum InlineKeyboardButtonStyle {
  defaultStyle('default'),
  primary('primary'),
  success('success'),
  warning('warning'),
  danger('danger');

  const InlineKeyboardButtonStyle(this.value);
  final String value;

  static InlineKeyboardButtonStyle fromString(String? value) {
    return switch (value?.toLowerCase().trim()) {
      'primary' => InlineKeyboardButtonStyle.primary,
      'success' => InlineKeyboardButtonStyle.success,
      'warning' => InlineKeyboardButtonStyle.warning,
      'danger' => InlineKeyboardButtonStyle.danger,
      _ => InlineKeyboardButtonStyle.defaultStyle,
    };
  }
}

class InlineKeyboardButton {
  const InlineKeyboardButton({
    required this.text,
    this.callbackData,
    this.url,
    this.miniApp,
    this.style = 'default',
  });

  final String text;
  final String? callbackData;
  final String? url;
  final String? miniApp;
  final String style;

  InlineKeyboardButtonStyle get buttonStyle =>
      InlineKeyboardButtonStyle.fromString(style);

  bool get isMiniApp => miniApp != null && miniApp!.trim().isNotEmpty;
  bool get isUrl => url != null && url!.trim().isNotEmpty;
  bool get isCallback => callbackData != null && callbackData!.trim().isNotEmpty;

  factory InlineKeyboardButton.fromJson(Map<String, dynamic> json) {
    final String text = json['text'] as String? ?? '';
    final String? rawMiniApp = (json['mini_app'] as String?)?.trim();
    final String? rawUrl = (json['url'] as String?)?.trim();
    final String? rawCb = (json['callback_data'] as String?)?.trim();
    final String rawStyle = (json['style'] as String?)?.toLowerCase().trim() ?? 'default';

    final String? miniApp = (rawMiniApp != null && rawMiniApp.isNotEmpty)
        ? rawMiniApp.replaceFirst(RegExp(r'^@+'), '')
        : null;
    final String? url = (miniApp == null && rawUrl != null && rawUrl.isNotEmpty) ? rawUrl : null;
    final String? callbackData = (miniApp == null && url == null && rawCb != null && rawCb.isNotEmpty) ? rawCb : null;

    return InlineKeyboardButton(
      text: text,
      callbackData: callbackData,
      url: url,
      miniApp: miniApp,
      style: rawStyle.isNotEmpty ? rawStyle : 'default',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      if (callbackData != null) 'callback_data': callbackData,
      if (url != null) 'url': url,
      if (miniApp != null) 'mini_app': miniApp,
      if (style != 'default') 'style': style,
    };
  }

  InlineKeyboardButton copyWith({
    String? text,
    String? callbackData,
    String? url,
    String? miniApp,
    String? style,
  }) {
    return InlineKeyboardButton(
      text: text ?? this.text,
      callbackData: callbackData ?? this.callbackData,
      url: url ?? this.url,
      miniApp: miniApp ?? this.miniApp,
      style: style ?? this.style,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is InlineKeyboardButton &&
          runtimeType == other.runtimeType &&
          text == other.text &&
          callbackData == other.callbackData &&
          url == other.url &&
          miniApp == other.miniApp &&
          style == other.style;

  @override
  int get hashCode => Object.hash(text, callbackData, url, miniApp, style);

  @override
  String toString() =>
      'InlineKeyboardButton(text: $text, style: $style, callbackData: $callbackData, url: $url, miniApp: $miniApp)';
}

