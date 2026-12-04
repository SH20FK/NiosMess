import 'package:pulse_flutter/widgets/media/media_hero.dart';
import 'package:pulse_flutter/core/media/media_album.dart';
import 'package:pulse_flutter/widgets/chat/bubble/media_album_bubble.dart';
import 'dart:async';
import 'package:pulse_flutter/widgets/chat/video_message_preview.dart';
import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:pulse_flutter/models/live_location.dart';
import 'package:pulse_flutter/widgets/chat/live_location_card.dart';
import 'package:pulse_flutter/widgets/chat/file_request_action.dart';
import 'package:pulse_flutter/widgets/chat/interactive_message_card.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/motion/tri_sync.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/core/utils/message_formatter.dart';
import 'package:pulse_flutter/core/utils/noto_emoji.dart';
import 'package:pulse_flutter/core/utils/shared_utilities.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/models/api/sticker_model.dart';
import 'package:pulse_flutter/providers/token_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/providers/upload_queue_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/services/e2ee_service.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_carousel.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_channel_comments.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_circle_player.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_footer.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_gestures.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_header.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_reaction_chip.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_sticker_player.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_text_renderer.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_upload_overlay.dart';
import 'package:pulse_flutter/widgets/chat/inline_keyboard_view.dart';
import 'package:pulse_flutter/widgets/chat/ordinary_encryption_settings_button.dart';
import 'package:pulse_flutter/widgets/chat/noto_message_emoji.dart';
import 'package:pulse_flutter/widgets/chat/sticker_set_details_sheet.dart';
import 'package:pulse_flutter/widgets/chat/ws_cached_image.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/widgets/voice_message_player.dart';
import 'package:universal_io/io.dart';

export 'package:pulse_flutter/widgets/chat/bubble/bubble_carousel.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_channel_comments.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_circle_player.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_footer.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_gestures.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_header.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_sticker_player.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_text_renderer.dart';
export 'package:pulse_flutter/widgets/chat/bubble/bubble_upload_overlay.dart';


part 'message_bubble_media.dart';
part 'message_bubble_content.dart';

class MessageBubble extends ConsumerWidget {
  const MessageBubble({
    required this.text,
    required this.formattedTime,
    required this.isMine,
    required this.chatId,
    this.messageData,
    this.isDeleted = false,
    this.isEdited = false,
    this.isRead = false,
    this.replyPreview,
    this.replyToId,
    this.onReplyTap,
    this.reactions = const <String, int>{},
    this.onLongPress,
    this.mediaUrl,
    this.mediaLabel,
    this.mediaIsImage = false,
    this.onOpenMedia,
    this.onLongPressMedia,
    this.senderBadges = const <ApiBadge>[],
    this.senderDisplayName,
    this.senderAvatarUrl,
    this.onSwipeToReply,
    this.onReactionTap,
    this.replyMarkup,
    this.onCallbackQuery,
    this.isPrevSame = false,
    this.isNextSame = false,
    this.animate = false,
    this.isE2ee = false,
    this.showEncryptionSettings = false,
    this.e2eeFileKey,
    this.isVoice = false,
    this.isCircleVideo = false,
    this.isSticker = false,
    this.sticker,
    this.onStickerTap,
    this.mediaDuration,
    this.animateHighlight = false,
    this.hideFooter = false,
    this.isSending = false,
    this.isFailed = false,
    this.meshDeliveryStatus,
    this.onRetrySend,
    this.uploadProgress,
    this.uploadBytesSent,
    this.uploadTotalBytes,
    this.mediaSize,
    this.localId,
    this.uploadTask,
    this.uploadQueuePosition,
    this.isChannel = false,
    this.commentsCount = 0,
    this.onOpenComments,
    this.expiresAt,
    super.key,
  });

  final ApiMessage? messageData;
  final String text;
  final String formattedTime;
  final bool isMine;
  final int chatId;
  final bool isDeleted;
  final bool isEdited;
  final bool isRead;
  final bool isE2ee;
  final bool showEncryptionSettings;

  /// Base64 per-file AES key from the E2EE envelope (secret chats).
  final String? e2eeFileKey;
  final String? replyPreview;
  final int? replyToId;
  final VoidCallback? onReplyTap;
  final Map<String, int> reactions;
  final VoidCallback? onLongPress;
  final String? mediaUrl;
  final String? mediaLabel;
  final bool mediaIsImage;
  final VoidCallback? onOpenMedia;
  final VoidCallback? onLongPressMedia;
  final List<ApiBadge> senderBadges;
  final String? senderDisplayName;
  final String? senderAvatarUrl;
  final VoidCallback? onSwipeToReply;
  final ValueChanged<String>? onReactionTap;
  final InlineKeyboardMarkup? replyMarkup;
  final FutureOr<void> Function(String)? onCallbackQuery;
  final bool isPrevSame;
  final bool isNextSame;
  final bool animate;
  final bool isVoice;
  final bool isCircleVideo;
  final bool isSticker;
  final ApiSticker? sticker;
  final VoidCallback? onStickerTap;
  final int? mediaDuration;
  final bool animateHighlight;
  final bool hideFooter;
  final bool isSending;
  final bool isFailed;
  final String? meshDeliveryStatus;
  final VoidCallback? onRetrySend;
  final double? uploadProgress;
  final int? uploadBytesSent;
  final int? uploadTotalBytes;
  final int? mediaSize;
  final String? localId;
  final UploadTask? uploadTask;
  final int? uploadQueuePosition;
  final bool isChannel;
  final int commentsCount;
  final VoidCallback? onOpenComments;
  final DateTime? expiresAt;

  List<String> get mediaUrls {
    if (mediaUrl == null || mediaUrl!.trim().isEmpty) return [];
    return mediaUrl!
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static BorderRadius _getBubbleRadius(
    bool isMine,
    bool isPrevSame,
    bool isNextSame, [
    double outer = AppRadii.md,
  ]) {
    final MessageBubblePosition position;
    if (!isPrevSame && !isNextSame) {
      position = MessageBubblePosition.single;
    } else if (!isPrevSame && isNextSame) {
      position = MessageBubblePosition.top;
    } else if (isPrevSame && isNextSame) {
      position = MessageBubblePosition.middle;
    } else {
      position = MessageBubblePosition.bottom;
    }
    return getBubbleRadius(
      isOutgoing: isMine,
      position: position,
      baseRadius: outer,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ForwardedPayload? forwarded = _parseForwarded(text);
    final List<ApiBadge> visibleBadges = senderBadges
        .take(2)
        .toList(growable: false);
    final int hiddenBadgeCount = senderBadges.length - visibleBadges.length;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color bubbleColor = isDeleted
        ? scheme.surfaceContainerHighest
        : (isMine ? scheme.primaryContainer : scheme.surfaceContainerHigh);
    final Color textColor = isDeleted
        ? scheme.onSurfaceVariant
        : isVoice
        ? scheme.onSurface
        : (isMine ? scheme.onPrimaryContainer : scheme.onSurface);
    final Border? bubbleBorder = (!isMine && !isDark)
        ? Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.25),
            width: 0.8,
          )
        : null;
    final bool hasMedia = (mediaUrl ?? '').trim().isNotEmpty;
    final String displayText = forwarded != null ? forwarded.body : text;
    final bool hasText = displayText.trim().isNotEmpty;
    final NotoEmoji? standaloneEmoji = !isDeleted && !hasMedia
        ? NotoEmoji.fromMessage(displayText)
        : null;

    final Map<String, String> headers = cachedAuthHeaders(mediaUrl);

    final double messageRadius = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.messageBubbleRadius),
    );
    final double innerRadius = (messageRadius * 0.5).clamp(4.0, 16.0);
    final double mediaRadius = (messageRadius * 0.75).clamp(6.0, 20.0);

    final BorderRadius bubbleRadius = _getBubbleRadius(
      isMine,
      isPrevSame,
      isNextSame,
      messageRadius,
    );

    final contextHeader = <Widget>[
      MessageBubbleHeader(
        isMine: isMine,
        senderDisplayName: senderDisplayName,
        senderAvatarUrl: senderAvatarUrl,
        visibleBadges: visibleBadges,
        hiddenBadgeCount: hiddenBadgeCount,
        scheme: scheme,
        textTheme: textTheme,
        // A run of group messages from one sender shows the name once, at the
        // top of the run; badges stay on every bubble.
        showSenderName: !isPrevSame,
      ),
      if ((replyPreview ?? '').trim().isNotEmpty)
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onReplyTap,
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (isMine ? scheme.primary : scheme.secondary).withValues(
                  alpha: 0.12,
                ),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(innerRadius),
                  bottomRight: Radius.circular(innerRadius),
                ),
                border: Border(
                  left: BorderSide(
                    color: isMine ? scheme.primary : scheme.secondary,
                    width: 3,
                  ),
                ),
              ),
              child: Text(
                replyPreview!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: isMine ? scheme.primary : scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      if (forwarded != null) ...<Widget>[
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(innerRadius),
            border: Border(
              left: BorderSide(color: scheme.outlineVariant, width: 2.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(Icons.forward_rounded, size: 14, color: scheme.primary),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.chatForwardedCard,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (forwarded.sender.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  context.l10n.chatForwardedFrom(forwarded.sender),
                  style: textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    ];

    Widget content = Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
        child: Column(
          crossAxisAlignment: isMine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: <Widget>[
            if (isSticker && (sticker != null || hasMedia)) ...<Widget>[
              if ((replyPreview ?? '').trim().isNotEmpty)
                GestureDetector(
                  onTap: onReplyTap,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.9,
                      ),
                      borderRadius: BorderRadius.circular(innerRadius),
                      border: Border(
                        left: BorderSide(
                          color: isMine ? scheme.primary : scheme.secondary,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Text(
                      replyPreview!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              _buildStickerContent(
                context,
                scheme,
                textTheme,
                ref: ref,
                radius: mediaRadius,
              ),
            ] else if (isCircleVideo && hasMedia)
              _buildCircleVideoContent(
                context,
                scheme,
                textTheme,
                ref: ref,
                chatId: chatId,
                wsClient: ref.watch(webSocketClientProvider),
                e2eeService: ref.watch(e2eeServiceProvider),
              )
            else if (!isDeleted &&
                (standaloneEmoji != null || (hasMedia && !isVoice)))
              _buildUnframedMessage(
                context,
                ref: ref,
                emoji: standaloneEmoji,
                caption: displayText,
                header: contextHeader,
                scheme: scheme,
                textTheme: textTheme,
                bubbleColor: bubbleColor,
                textColor: textColor,
                radius: messageRadius,
                headers: headers,
              )
            else
              // TouchContainer adds the M3 press-scale (M3PressScale inside,
              // after a short press delay) that the bare InkWell never had.
              TouchContainer(
                borderRadius: bubbleRadius,
                enableHaptics: false,
                onDoubleTap: onReactionTap != null
                    ? () {
                        final String emoji = ref
                            .read(uiSettingsProvider)
                            .doubleTapReactionEmoji;
                        if (emoji.isNotEmpty) {
                          TriSync.reaction(ref: ref, context: context);
                          onReactionTap!(emoji);
                        }
                      }
                    : null,
                onLongPress: onLongPress != null
                    ? () {
                        HapticService.confirm();
                        onLongPress!();
                      }
                    : null,
                onSecondaryTapDown: (Offset _) {
                  if (onLongPress != null) {
                    HapticService.confirm();
                    onLongPress!();
                  }
                },
                child: AnimatedContainer(
                  key: isVoice && !isDeleted
                      ? const ValueKey('voice-message-unframed')
                      : null,
                  duration: context.reduceMotion
                      ? Duration.zero
                      : M3Durations.short4,
                  curve: M3SpringCurves.spatialFast,
                  constraints: BoxConstraints(
                    minWidth: 76,
                    maxWidth: MediaQuery.sizeOf(context).width > 600
                        ? 520.0
                        : MediaQuery.sizeOf(context).width * 0.78,
                  ),
                  padding: isVoice && !isDeleted
                      ? const EdgeInsets.symmetric(horizontal: 4, vertical: 4)
                      : const EdgeInsets.fromLTRB(14, 9, 14, 7),
                  decoration: BoxDecoration(
                    color: isVoice && !isDeleted ? null : bubbleColor,
                    borderRadius: bubbleRadius,
                    border: isVoice && !isDeleted ? null : bubbleBorder,
                  ),
                  child: Semantics(
                    label: isMine
                        ? context.l10n.messageSentByMe
                        : (senderDisplayName ?? context.l10n.messageSemantics),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        ...contextHeader,
                        if (hasMedia)
                          _mediaPreview(
                            context,
                            ref: ref,
                            scheme: scheme,
                            textTheme: textTheme,
                            textColor: textColor,
                            headers: headers,
                            chatId: chatId,
                            wsClient: ref.watch(webSocketClientProvider),
                            e2eeService: ref.watch(e2eeServiceProvider),
                            radius: mediaRadius,
                          ),
                        if (hasMedia && hasText) const SizedBox(height: 6),
                        if (hasText)
                          _buildMessageTextAndFooter(
                            context: context,
                            text: displayText,
                            emoji: standaloneEmoji,
                            textColor: textColor,
                            isDeleted: isDeleted,
                            isMine: isMine,
                            scheme: scheme,
                            textTheme: textTheme,
                            hideFooter: hideFooter,
                            footer: MessageBubbleFooter(
                              isMine: isMine,
                              isUnframed: isVoice && !isDeleted,
                              isE2ee: isE2ee,
                              isEdited: isEdited,
                              isDeleted: isDeleted,
                              isRead: isRead,
                              isSending: isSending,
                              isFailed: isFailed,
                              meshDeliveryStatus: meshDeliveryStatus,
                              onRetrySend: onRetrySend,
                              formattedTime: formattedTime,
                              scheme: scheme,
                              textTheme: textTheme,
                              expiresAt: expiresAt,
                            ),
                          )
                        else if (!hideFooter)
                          Align(
                            alignment: Alignment.bottomRight,
                            child: MessageBubbleFooter(
                              isMine: isMine,
                              isUnframed: isVoice && !isDeleted,
                              isE2ee: isE2ee,
                              isEdited: isEdited,
                              isDeleted: isDeleted,
                              isRead: isRead,
                              isSending: isSending,
                              isFailed: isFailed,
                              meshDeliveryStatus: meshDeliveryStatus,
                              onRetrySend: onRetrySend,
                              formattedTime: formattedTime,
                              scheme: scheme,
                              textTheme: textTheme,
                              expiresAt: expiresAt,
                            ),
                          ),
                        if (isChannel && onOpenComments != null) ...<Widget>[
                          const SizedBox(height: 6),
                          ChannelCommentsBar(
                            commentsCount: commentsCount,
                            scheme: scheme,
                            textTheme: textTheme,
                            onTap: onOpenComments!,
                            borderRadius: innerRadius,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (showEncryptionSettings && !isDeleted)
              OrdinaryEncryptionSettingsButton(isMine: isMine)
            else if (replyMarkup != null &&
                replyMarkup!.inlineKeyboard.isNotEmpty)
              _buildInlineKeyboard(scheme, textTheme),
            if (hasMedia && !isSticker && !isDeleted && messageData != null)
              FileRequestAction(message: messageData!),
            BubbleReactionRow(
              reactions: reactions,
              alignEnd: isMine,
              labelBuilder: normalizeReactionEmoji,
              onReactionTap: onReactionTap != null
                  ? (String key) {
                      TriSync.reaction(ref: ref, context: context);
                      onReactionTap!(key);
                    }
                  : null,
            ),
          ],
        ),
      ),
    );

    if (animateHighlight) {
      content = TweenAnimationBuilder<Color?>(
        tween: ColorTween(
          begin: scheme.secondaryContainer.withValues(alpha: 0.4),
          end: Colors.transparent,
        ),
        duration: context.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 1500),
        // Critically damped (no overshoot) effects spring: safe for colour.
        // `effectsSlow` keeps the visible part of the fade inside ~20 % of the
        // 1500 ms window instead of snapping it into the first 200 ms.
        curve: M3SpringCurves.effectsSlow,
        builder: (BuildContext context, Color? color, Widget? child) {
          return Container(
            decoration: BoxDecoration(borderRadius: bubbleRadius, color: color),
            child: child,
          );
        },
        child: content,
      );
    }

    if (onSwipeToReply != null) {
      content = SwipeToReply(
        onReply: onSwipeToReply!,
        scheme: scheme,
        child: content,
      );
    }

    return RepaintBoundary(child: content);
  }

}
