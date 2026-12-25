import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart';

import 'nios_storage.dart' show NiosWindowBounds;
import 'rust/api/ui_vm_api.dart' as frb;

// Grouping flags (`groupFlags`).
const int kGflagShowDateHdr = 1 << 0;
const int kGflagIsPrevSame = 1 << 1;
const int kGflagIsNextSame = 1 << 2;
const int kGflagBoundaryUnknownPrev = 1 << 3;
const int kGflagBoundaryUnknownNext = 1 << 4;

// Message flags (`msgFlags`).
const int kMflagIsDeleted = 1 << 0;
const int kMflagIsEdited = 1 << 1;
const int kMflagIsFailed = 1 << 2;
const int kMflagIsE2ee = 1 << 3;
const int kMflagIsDecrypted = 1 << 4;
const int kMflagIsRead = 1 << 5;
const int kMflagIsSticker = 1 << 6;
const int kMflagIsCallEvent = 1 << 7;
const int kMflagIsSystemEvent = 1 << 8;
const int kMflagHasReplyMarkup = 1 << 9;
const int kMflagHasSpoiler = 1 << 10;
const int kMflagIsInteractive = 1 << 11;
const int kMflagHasInteractiveDoc = 1 << 12;
const int kMflagIsLiveLocation = 1 << 13;
const int kMflagIsCallVideo = 1 << 14;
const int kMflagIsCallMissed = 1 << 15;

// Chat flags (`chatFlags`).
const int kCflagIsSecret = 1 << 0;
const int kCflagKeyMismatch = 1 << 1;
const int kCflagIsPrivate = 1 << 2;
const int kCflagIsBlockedByMe = 1 << 3;
const int kCflagIsBlockedByUser = 1 << 4;
const int kCflagIsBlocked = 1 << 5;
const int kCflagIsOnline = 1 << 6;
const int kCflagIsSaved = 1 << 7;
const int kCflagTopicsEnabled = 1 << 8;
const int kCflagTopicClosed = 1 << 9;
const int kCflagIsArchived = 1 << 10;
const int kCflagMarkedUnread = 1 << 11;
const int kCflagNotifMutedPresent = 1 << 12;
const int kCflagNotifMutedValue = 1 << 13;
const int kCflagIsBot = 1 << 14;
const int kCflagIsVerified = 1 << 15;
const int kCflagPreviewIsRead = 1 << 16;
const int kCflagPreviewIsE2ee = 1 << 17;
const int kCflagPreviewIsDeleted = 1 << 18;

const int _msPerDay = 86400000;
const int _groupingWindowMs = 5 * 60 * 1000;

int _localDayIndex(int sentMs, int tzOffsetMinutes) {
  final int shifted = sentMs + tzOffsetMinutes * 60000;
  final int q = shifted ~/ _msPerDay;
  final int r = shifted % _msPerDay;
  // Euclidean floor division for pre-1970 timestamps.
  return r < 0 ? q - 1 : q;
}

enum NiosUiTextRunKind { plain, url, mention, customEmoji, spoiler }

class NiosUiTextRun {
  const NiosUiTextRun({
    required this.kind,
    required this.text,
    this.href = '',
    this.trailing = '',
    this.bold = false,
  });

  final NiosUiTextRunKind kind;
  final String text;
  final String href;
  final String trailing;
  final bool bold;

  factory NiosUiTextRun.fromFrb(frb.ApiUiTextRun raw) => NiosUiTextRun(
    kind: switch (raw.kind) {
      frb.ApiUiTextRunKind.plain => NiosUiTextRunKind.plain,
      frb.ApiUiTextRunKind.url => NiosUiTextRunKind.url,
      frb.ApiUiTextRunKind.mention => NiosUiTextRunKind.mention,
      frb.ApiUiTextRunKind.customEmoji => NiosUiTextRunKind.customEmoji,
      frb.ApiUiTextRunKind.spoiler => NiosUiTextRunKind.spoiler,
    },
    text: raw.text,
    href: raw.href,
    trailing: raw.trailing,
    bold: raw.bold,
  );
}

enum NiosUiMediaKind { none, image, video, voice, circle, sticker, file, album }

NiosUiMediaKind _mediaKindFromFrb(frb.ApiUiMediaKind raw) => switch (raw) {
  frb.ApiUiMediaKind.none => NiosUiMediaKind.none,
  frb.ApiUiMediaKind.image => NiosUiMediaKind.image,
  frb.ApiUiMediaKind.video => NiosUiMediaKind.video,
  frb.ApiUiMediaKind.voice => NiosUiMediaKind.voice,
  frb.ApiUiMediaKind.circle => NiosUiMediaKind.circle,
  frb.ApiUiMediaKind.sticker => NiosUiMediaKind.sticker,
  frb.ApiUiMediaKind.file => NiosUiMediaKind.file,
  frb.ApiUiMediaKind.album => NiosUiMediaKind.album,
};

class NiosUiMediaMeta {
  const NiosUiMediaMeta({
    required this.kind,
    required this.url,
    this.extraUrls = const <String>[],
    this.mime,
    this.name,
    this.sizeBytes,
    this.durationSec,
    this.width = 0,
    this.height = 0,
    this.stickerId,
    this.stickerSetId,
    this.stickerEmoji,
    this.isAnimated = false,
  });

  final NiosUiMediaKind kind;
  final String url;
  final List<String> extraUrls;
  final String? mime;
  final String? name;
  final int? sizeBytes;
  final int? durationSec;
  final int width;
  final int height;
  final int? stickerId;
  final int? stickerSetId;
  final String? stickerEmoji;
  final bool isAnimated;

  factory NiosUiMediaMeta.fromFrb(frb.ApiUiMediaMeta raw) => NiosUiMediaMeta(
    kind: _mediaKindFromFrb(raw.kind),
    url: raw.url,
    extraUrls: raw.extraUrls,
    mime: raw.mime,
    name: raw.name,
    sizeBytes: raw.sizeBytes?.toInt(),
    durationSec: raw.durationSec,
    width: raw.width,
    height: raw.height,
    stickerId: raw.stickerId?.toInt(),
    stickerSetId: raw.stickerSetId?.toInt(),
    stickerEmoji: raw.stickerEmoji,
    isAnimated: raw.isAnimated,
  );
}

class NiosUiReaction {
  const NiosUiReaction({required this.emoji, required this.count});
  final String emoji;
  final int count;

  factory NiosUiReaction.fromFrb(frb.ApiUiReaction raw) =>
      NiosUiReaction(emoji: raw.emoji, count: raw.count);
}

class NiosUiBadgeChip {
  const NiosUiBadgeChip({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
  });

  final int id;
  final String name;
  final String icon;
  final String color;

  factory NiosUiBadgeChip.fromFrb(frb.ApiUiBadgeChip raw) => NiosUiBadgeChip(
    id: raw.id.toInt(),
    name: raw.name,
    icon: raw.icon,
    color: raw.color,
  );
}

class NiosUiMessagePacket {
  const NiosUiMessagePacket({
    required this.msgId,
    required this.chatId,
    this.clientMsgId,
    required this.senderId,
    required this.senderUsername,
    required this.senderDisplayName,
    this.senderAvatarUrl,
    this.senderBadges = const <NiosUiBadgeChip>[],
    this.hiddenBadgesCount = 0,
    required this.sentMs,
    this.editedMs,
    this.expiresAtMs,
    required this.msgFlags,
    required this.groupFlags,
    this.replyToId,
    this.commentsCount = 0,
    this.forwardSender,
    this.runs = const <NiosUiTextRun>[],
    this.media,
    this.e2eeFileKey,
    this.reactions = const <NiosUiReaction>[],
    required this.orderKey,
    this.estLines = 0,
  });

  final int msgId;
  final int chatId;
  final String? clientMsgId;
  final int senderId;
  final String senderUsername;
  final String senderDisplayName;
  final String? senderAvatarUrl;
  final List<NiosUiBadgeChip> senderBadges;
  final int hiddenBadgesCount;
  final int sentMs;
  final int? editedMs;
  final int? expiresAtMs;
  final int msgFlags;
  final int groupFlags;
  final int? replyToId;
  final int commentsCount;
  final String? forwardSender;
  final List<NiosUiTextRun> runs;
  final NiosUiMediaMeta? media;
  final String? e2eeFileKey;
  final List<NiosUiReaction> reactions;
  final String orderKey;
  final int estLines;

  bool get showDateHeader => (groupFlags & kGflagShowDateHdr) != 0;
  bool get isPrevSame => (groupFlags & kGflagIsPrevSame) != 0;
  bool get isNextSame => (groupFlags & kGflagIsNextSame) != 0;
  bool get isDeleted => (msgFlags & kMflagIsDeleted) != 0;
  bool get isEdited => (msgFlags & kMflagIsEdited) != 0;
  bool get isFailed => (msgFlags & kMflagIsFailed) != 0;
  bool get isE2ee => (msgFlags & kMflagIsE2ee) != 0;
  bool get isRead => (msgFlags & kMflagIsRead) != 0;
  bool get hasReplyMarkup => (msgFlags & kMflagHasReplyMarkup) != 0;
  bool get hasInteractiveDoc => (msgFlags & kMflagHasInteractiveDoc) != 0;

  NiosUiMessagePacket copyWith({int? msgFlags, int? groupFlags}) =>
      NiosUiMessagePacket(
        msgId: msgId,
        chatId: chatId,
        clientMsgId: clientMsgId,
        senderId: senderId,
        senderUsername: senderUsername,
        senderDisplayName: senderDisplayName,
        senderAvatarUrl: senderAvatarUrl,
        senderBadges: senderBadges,
        hiddenBadgesCount: hiddenBadgesCount,
        sentMs: sentMs,
        editedMs: editedMs,
        expiresAtMs: expiresAtMs,
        msgFlags: msgFlags ?? this.msgFlags,
        groupFlags: groupFlags ?? this.groupFlags,
        replyToId: replyToId,
        commentsCount: commentsCount,
        forwardSender: forwardSender,
        runs: runs,
        media: media,
        e2eeFileKey: e2eeFileKey,
        reactions: reactions,
        orderKey: orderKey,
        estLines: estLines,
      );

  factory NiosUiMessagePacket.fromFrb(frb.ApiUiMessagePacket raw) =>
      NiosUiMessagePacket(
        msgId: raw.msgId.toInt(),
        chatId: raw.chatId.toInt(),
        clientMsgId: raw.clientMsgId,
        senderId: raw.senderId.toInt(),
        senderUsername: raw.senderUsername,
        senderDisplayName: raw.senderDisplayName,
        senderAvatarUrl: raw.senderAvatarUrl,
        senderBadges: raw.senderBadges
            .map(NiosUiBadgeChip.fromFrb)
            .toList(growable: false),
        hiddenBadgesCount: raw.hiddenBadgesCount,
        sentMs: raw.sentMs.toInt(),
        editedMs: raw.editedMs?.toInt(),
        expiresAtMs: raw.expiresAtMs?.toInt(),
        msgFlags: raw.msgFlags,
        groupFlags: raw.groupFlags,
        replyToId: raw.replyToId?.toInt(),
        commentsCount: raw.commentsCount,
        forwardSender: raw.forwardSender,
        runs: raw.runs.map(NiosUiTextRun.fromFrb).toList(growable: false),
        media: raw.media == null ? null : NiosUiMediaMeta.fromFrb(raw.media!),
        e2eeFileKey: raw.e2EeFileKey,
        reactions: raw.reactions
            .map(NiosUiReaction.fromFrb)
            .toList(growable: false),
        orderKey: raw.orderKey,
        estLines: raw.estLines,
      );
}

class NiosUiChatRow {
  const NiosUiChatRow({
    required this.chatId,
    required this.chatType,
    required this.chatFlags,
    this.topicParentId,
    this.partnerUserId,
    this.unreadCount = 0,
    this.membersCount = 0,
    this.pinnedMs,
    this.lastActivityMs = 0,
    this.autoDeleteSeconds,
    required this.name,
    this.username,
    this.avatarUrl,
    this.statusEmojiCode,
    this.statusEmojiUrl,
    this.previewSenderId = 0,
    this.previewMediaKind = NiosUiMediaKind.none,
    this.previewForwardSender,
    this.previewRuns = const <NiosUiTextRun>[],
  });

  final int chatId;
  final int chatType;
  final int chatFlags;
  final int? topicParentId;
  final int? partnerUserId;
  final int unreadCount;
  final int membersCount;
  final int? pinnedMs;
  final int lastActivityMs;
  final int? autoDeleteSeconds;
  final String name;
  final String? username;
  final String? avatarUrl;
  final String? statusEmojiCode;
  final String? statusEmojiUrl;
  final int previewSenderId;
  final NiosUiMediaKind previewMediaKind;
  final String? previewForwardSender;
  final List<NiosUiTextRun> previewRuns;

  bool get isSecret => (chatFlags & kCflagIsSecret) != 0;
  bool get isArchived => (chatFlags & kCflagIsArchived) != 0;
  bool get isSaved => (chatFlags & kCflagIsSaved) != 0;
  bool get hasNotificationsMuted => (chatFlags & kCflagNotifMutedPresent) != 0;
  bool get notificationsMuted => (chatFlags & kCflagNotifMutedValue) != 0;

  factory NiosUiChatRow.fromFrb(frb.ApiUiChatRow raw) => NiosUiChatRow(
    chatId: raw.chatId.toInt(),
    chatType: raw.chatType,
    chatFlags: raw.chatFlags,
    topicParentId: raw.topicParentId?.toInt(),
    partnerUserId: raw.partnerUserId?.toInt(),
    unreadCount: raw.unreadCount,
    membersCount: raw.membersCount,
    pinnedMs: raw.pinnedMs?.toInt(),
    lastActivityMs: raw.lastActivityMs.toInt(),
    autoDeleteSeconds: raw.autoDeleteSeconds,
    name: raw.name,
    username: raw.username,
    avatarUrl: raw.avatarUrl,
    statusEmojiCode: raw.statusEmojiCode,
    statusEmojiUrl: raw.statusEmojiUrl,
    previewSenderId: raw.previewSenderId.toInt(),
    previewMediaKind: _mediaKindFromFrb(raw.previewMediaKind),
    previewForwardSender: raw.previewForwardSender,
    previewRuns: raw.previewRuns
        .map(NiosUiTextRun.fromFrb)
        .toList(growable: false),
  );
}

class NiosUiHistoryPage {
  const NiosUiHistoryPage({
    required this.messages,
    required this.bounds,
  });

  final List<NiosUiMessagePacket> messages;
  final NiosWindowBounds bounds;
}

class NiosUiVm {
  const NiosUiVm._();

  static Future<NiosUiHistoryPage> readHistoryUi({
    required int accountId,
    required int chatId,
    int limit = 100,
    String? beforeOrderKey,
    String? afterOrderKey,
    int? nowMs,
    int tzOffsetMinutes = 0,
    int? expectedAccountGen,
  }) async {
    final frb.ApiUiHistoryPage raw = await frb.storageReadHistoryUi(
      accountId: PlatformInt64Util.from(accountId),
      chatId: PlatformInt64Util.from(chatId),
      limit: limit,
      beforeOrderKey: beforeOrderKey,
      afterOrderKey: afterOrderKey,
      nowMs: PlatformInt64Util.from(
        nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
      tzOffsetMinutes: tzOffsetMinutes,
      expectedAccountGen:
          expectedAccountGen == null ? null : BigInt.from(expectedAccountGen),
    );
    return NiosUiHistoryPage(
      messages: raw.messages
          .map(NiosUiMessagePacket.fromFrb)
          .toList(growable: false),
      bounds: NiosWindowBounds(
        storedCount: raw.storedCount.toInt(),
        highestServerId: raw.highestServerId.toInt(),
        firstOrderKey: raw.firstOrderKey,
        lastOrderKey: raw.lastOrderKey,
      ),
    );
  }

  static List<NiosUiChatRow> getChatsUiSync(
    int accountId, {
    int? limit,
  }) {
    final List<frb.ApiUiChatRow> raw = frb.storageGetChatsUiSync(
      accountId: PlatformInt64Util.from(accountId),
      limit: limit,
    );
    return raw.map(NiosUiChatRow.fromFrb).toList(growable: false);
  }

  static Future<String?> getMessageJson({
    required int accountId,
    required int chatId,
    required int msgId,
    int? nowMs,
    int? expectedAccountGen,
  }) => frb.storageGetMessageJson(
    accountId: PlatformInt64Util.from(accountId),
    chatId: PlatformInt64Util.from(chatId),
    msgId: PlatformInt64Util.from(msgId),
    nowMs: PlatformInt64Util.from(
      nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch,
    ),
    expectedAccountGen:
        expectedAccountGen == null ? null : BigInt.from(expectedAccountGen),
  );

  static List<NiosUiTextRun> parseText(
    String text, {
    bool parseSpoilers = false,
  }) {
    final List<frb.ApiUiTextRun> raw = frb.uiVmParseText(
      text: text,
      parseSpoilers: parseSpoilers,
    );
    return raw.map(NiosUiTextRun.fromFrb).toList(growable: false);
  }

  /// O(1) seam reconciliation matching Rust `ui_vm::recompute_seam`.
  static (NiosUiMessagePacket, NiosUiMessagePacket) recomputeSeam(
    NiosUiMessagePacket prev,
    NiosUiMessagePacket next, {
    required int tzOffsetMinutes,
  }) {
    final bool sameDay =
        _localDayIndex(prev.sentMs, tzOffsetMinutes) ==
        _localDayIndex(next.sentMs, tzOffsetMinutes);
    final bool canGroup =
        sameDay &&
        prev.senderId == next.senderId &&
        (prev.sentMs - next.sentMs).abs() <= _groupingWindowMs;

    int nextFlags =
        next.groupFlags &
        ~(kGflagShowDateHdr | kGflagIsPrevSame | kGflagBoundaryUnknownPrev);
    if (!sameDay) {
      nextFlags |= kGflagShowDateHdr;
    } else if (canGroup && !prev.isDeleted) {
      nextFlags |= kGflagIsPrevSame;
    }

    int prevFlags =
        prev.groupFlags & ~(kGflagIsNextSame | kGflagBoundaryUnknownNext);
    if (canGroup && !next.isDeleted) {
      prevFlags |= kGflagIsNextSame;
    }

    return (
      prev.copyWith(groupFlags: prevFlags),
      next.copyWith(groupFlags: nextFlags),
    );
  }
}
