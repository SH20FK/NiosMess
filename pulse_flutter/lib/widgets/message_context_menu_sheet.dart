import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/motion/tri_sync.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/widgets/motion/m3_staggered_list.dart';

enum MessageActionType {
  react,
  showAllReactions,
  reply,
  requestFile,
  copy,
  forward,
  saveToSaved,
  remind,
  comments,
  edit,
  delete,
  report,
}

class MessageActionResult {
  const MessageActionResult(this.type, {this.emoji});

  final MessageActionType type;
  final String? emoji;
}

/// Unified Material 3 Expressive message context actions modal.
/// Single surface, flat action list, real media/sticker thumbnails, and zero flower-clip noise.
class MessageContextMenuSheet extends StatelessWidget {
  const MessageContextMenuSheet({
    required this.message,
    required this.isMine,
    required this.isChannel,
    required this.amAdminOrOwner,
    this.onReact,
    this.onShowAllReactions,
    this.onReply,
    this.onCopy,
    this.onForward,
    this.onComments,
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.isSecret = false,
    super.key,
  });

  final ApiMessage message;
  final bool isMine;
  final bool isChannel;
  final bool amAdminOrOwner;
  final void Function(String emoji)? onReact;
  final VoidCallback? onShowAllReactions;
  final VoidCallback? onReply;
  final VoidCallback? onCopy;
  final VoidCallback? onForward;
  final VoidCallback? onComments;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;
  final bool isSecret;

  static const List<_QuickReaction> _quickReactions = <_QuickReaction>[
    _QuickReaction(emoji: '👍'),
    _QuickReaction(emoji: '❤️'),
    _QuickReaction(emoji: '🔥'),
    _QuickReaction(emoji: '😂'),
    _QuickReaction(emoji: '🎉'),
    _QuickReaction(emoji: '👎'),
  ];

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // SingleChildScrollView allows smooth scrolling on text scale 2.0 / landscape.
    // Bottom padding is managed by AppModal, eliminating duplicate SafeArea insets.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Compact Message Preview with real thumbnail
          _MessagePreviewCard(message: message, isMine: isMine),
          const SizedBox(height: 10),

          // 2. Horizontal Quick Reactions (48dp touch targets, semantics, clean circles)
          _ReactionsRow(
            scheme: scheme,
            onReact: onReact,
            onShowAllReactions: onShowAllReactions,
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: scheme.outlineVariant.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 4),

          // 3. Flat Action List
          ..._buildStandardActions(context, scheme),

          // 4. Destructive Action (separate last row on error tonal background)
          ..._buildDestructiveActions(context, scheme),
        ],
      ),
    );
  }

  List<Widget> _buildStandardActions(BuildContext context, ColorScheme scheme) {
    final List<Widget> list = <Widget>[];

    // Reply
    list.add(
      _ActionListTile(
        icon: Icons.reply_rounded,
        title: context.l10n.chatReply,
        onTap: () {
          Navigator.of(
            context,
          ).pop(const MessageActionResult(MessageActionType.reply));
          onReply?.call();
        },
      ),
    );

    if (!isMine &&
        !isChannel &&
        !isSecret &&
        message.hasMedia &&
        !message.isDeleted &&
        message.id > 0) {
      list.add(
        _ActionListTile(
          icon: Icons.file_download_outlined,
          leading: SvgPicture.string(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 1 1-3-6.7"/><path d="M21 3v6h-6"/></svg>',
            width: 20,
            height: 20,
            colorFilter: ColorFilter.mode(scheme.onSurface, BlendMode.srcIn),
          ),
          title: context.l10n.chatRequestFileAgain,
          onTap: () => Navigator.of(
            context,
          ).pop(const MessageActionResult(MessageActionType.requestFile)),
        ),
      );
    }

    // Copy text (with honest secret chat explanation if disabled)
    if (message.content.trim().isNotEmpty && !message.isDeleted) {
      if (isSecret) {
        list.add(
          _ActionListTile(
            icon: Icons.copy_rounded,
            title: context.l10n.chatCopyText,
            subtitle: context.l10n.chatCopyBlockedSecretChat,
            enabled: false,
            onTap: () {},
          ),
        );
      } else {
        list.add(
          _ActionListTile(
            icon: Icons.copy_rounded,
            title: context.l10n.chatCopyText,
            onTap: () {
              Navigator.of(
                context,
              ).pop(const MessageActionResult(MessageActionType.copy));
              onCopy?.call();
            },
          ),
        );
      }
    }

    // Forward (with honest secret chat explanation if disabled)
    if (isSecret) {
      list.add(
        _ActionListTile(
          icon: Icons.forward_rounded,
          title: context.l10n.chatResendTo,
          subtitle: context.l10n.chatForwardBlockedSecretChat,
          enabled: false,
          onTap: () {},
        ),
      );
    } else {
      list.add(
        _ActionListTile(
          icon: Icons.forward_rounded,
          title: context.l10n.chatResendTo,
          onTap: () {
            Navigator.of(
              context,
            ).pop(const MessageActionResult(MessageActionType.forward));
            onForward?.call();
          },
        ),
      );
    }

    if (!isSecret &&
        !message.isDeleted &&
        message.id > 0 &&
        (!message.isE2ee || message.isDecrypted)) {
      list.add(
        _ActionListTile(
          icon: Icons.bookmark_border,
          leading: const ProductivityIcon('bookmark'),
          title: context.l10n.chatSaveToSaved,
          subtitle: message.hasMedia
              ? context.l10n.chatSaveToSavedMediaHint
              : null,
          onTap: () => Navigator.of(
            context,
          ).pop(const MessageActionResult(MessageActionType.saveToSaved)),
        ),
      );
      list.add(
        _ActionListTile(
          icon: Icons.notifications_none,
          leading: const ProductivityIcon('bell'),
          title: context.l10n.chatRemind,
          onTap: () => Navigator.of(
            context,
          ).pop(const MessageActionResult(MessageActionType.remind)),
        ),
      );
    }
    // Comments for channel
    if (isChannel) {
      list.add(
        _ActionListTile(
          icon: Icons.forum_outlined,
          title: context.l10n.commentsTitle,
          onTap: () {
            Navigator.of(
              context,
            ).pop(const MessageActionResult(MessageActionType.comments));
            onComments?.call();
          },
        ),
      );
    }

    // Edit (mine & text message)
    if (isMine &&
        !message.isDeleted &&
        message.content.trim().isNotEmpty &&
        InteractiveMessage.parse(message.content) == null) {
      list.add(
        _ActionListTile(
          icon: Icons.edit_outlined,
          title: context.l10n.chatEdit,
          onTap: () {
            Navigator.of(
              context,
            ).pop(const MessageActionResult(MessageActionType.edit));
            onEdit?.call();
          },
        ),
      );
    }

    return list;
  }

  List<Widget> _buildDestructiveActions(
    BuildContext context,
    ColorScheme scheme,
  ) {
    final List<Widget> list = <Widget>[];

    if (isMine || amAdminOrOwner) {
      list.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            decoration: BoxDecoration(
              color: scheme.errorContainer.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.error.withValues(alpha: 0.2)),
            ),
            child: _ActionListTile(
              icon: Icons.delete_outline_rounded,
              title: context.l10n.chatDelete,
              color: scheme.error,
              onTap: () {
                Navigator.of(
                  context,
                ).pop(const MessageActionResult(MessageActionType.delete));
                onDelete?.call();
              },
            ),
          ),
        ),
      );
    } else {
      list.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Container(
            decoration: BoxDecoration(
              color: scheme.errorContainer.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.error.withValues(alpha: 0.15)),
            ),
            child: _ActionListTile(
              icon: Icons.flag_outlined,
              title: context.l10n.reportMessage,
              color: scheme.error,
              onTap: () {
                Navigator.of(
                  context,
                ).pop(const MessageActionResult(MessageActionType.report));
                onReport?.call();
              },
            ),
          ),
        ),
      );
    }

    return list;
  }
}

class _QuickReaction {
  const _QuickReaction({required this.emoji});
  final String emoji;
}

class _MessagePreviewCard extends StatelessWidget {
  const _MessagePreviewCard({required this.message, required this.isMine});

  final ApiMessage message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    String previewText =
        (InteractiveMessage.parse(message.content)?.preview ?? message.content)
            .trim();
    if (previewText.isEmpty) {
      if (message.isSticker) {
        final String emoji = message.sticker?.emoji.trim() ?? '';
        previewText = emoji.isNotEmpty
            ? '${context.l10n.chatPreviewSticker} $emoji'
            : context.l10n.chatPreviewSticker;
      } else if (message.msgType == 'voice' ||
          (message.mediaType ?? '').toLowerCase().startsWith('audio/')) {
        previewText = context.l10n.chatPreviewVoice;
      } else if (message.msgType == 'circle' ||
          message.msgType == 'circle_video' ||
          message.msgType == 'video_note') {
        previewText = context.l10n.chatPreviewVideoNote;
      } else if (message.hasMedia) {
        final String name = (message.mediaName ?? '').trim();
        previewText = name.isNotEmpty ? name : context.l10n.chatPreviewFile;
      }
    }

    // Resolve real thumbnail for sticker or image
    Widget? thumbnail;
    if (message.isSticker && message.sticker?.resolvedUrl != null) {
      thumbnail = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(
          imageUrl: message.sticker!.resolvedUrl,
          width: 38,
          height: 38,
          fit: BoxFit.contain,
          errorWidget: (_, _, _) => Icon(
            Icons.sticky_note_2_rounded,
            size: 20,
            color: scheme.primary,
          ),
        ),
      );
    } else if (message.hasMedia &&
        message.mediaUrl != null &&
        (message.msgType == 'image' ||
            (message.mediaType ?? '').startsWith('image/'))) {
      thumbnail = ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(
          imageUrl: message.mediaUrl!,
          width: 38,
          height: 38,
          fit: BoxFit.cover,
          errorWidget: (_, _, _) =>
              Icon(Icons.image_rounded, size: 20, color: scheme.primary),
        ),
      );
    } else if (message.hasMedia) {
      final IconData iconData =
          message.msgType == 'voice' ||
              (message.mediaType ?? '').startsWith('audio/')
          ? Icons.mic_rounded
          : message.msgType == 'video' ||
                (message.mediaType ?? '').startsWith('video/')
          ? Icons.videocam_rounded
          : Icons.insert_drive_file_rounded;
      thumbnail = Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Icon(iconData, size: 20, color: scheme.primary),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 3,
            height: 32,
            decoration: BoxDecoration(
              color: isMine ? scheme.primary : scheme.secondary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (previewText.isNotEmpty)
                  Text(
                    previewText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                  ),
                const SizedBox(height: 2),
                Text(
                  formatMessageTime(message.resolvedSentAt),
                  style: textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          if (thumbnail != null) ...<Widget>[
            const SizedBox(width: 8),
            thumbnail,
          ],
        ],
      ),
    );
  }
}

class _ReactionsRow extends ConsumerWidget {
  const _ReactionsRow({
    required this.scheme,
    this.onReact,
    this.onShowAllReactions,
  });

  final ColorScheme scheme;
  final void Function(String emoji)? onReact;
  final VoidCallback? onShowAllReactions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          for (final (int index, _QuickReaction reaction)
              in MessageContextMenuSheet._quickReactions.indexed)
            _staggered(
              index,
              Semantics(
              button: true,
              label: context.l10n.chatReactionLabel(reaction.emoji),
              child: TouchContainer(
                onTap: () {
                  TriSync.reaction(ref: ref, context: context);
                  Navigator.of(context).pop(
                    MessageActionResult(
                      MessageActionType.react,
                      emoji: reaction.emoji,
                    ),
                  );
                  onReact?.call(reaction.emoji);
                },
                borderRadius: BorderRadius.circular(24),
                width: 48,
                height: 48,
                child: Center(
                  child: Text(
                    reaction.emoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ),
            ),
            ),
          _staggered(
            MessageContextMenuSheet._quickReactions.length,
            Semantics(
            button: true,
            label: context.l10n.chatChooseReaction,
            child: TouchContainer(
              onTap: () {
                TriSync.pop(ref: ref, context: context);
                Navigator.of(context).pop(
                  const MessageActionResult(MessageActionType.showAllReactions),
                );
                onShowAllReactions?.call();
              },
              borderRadius: BorderRadius.circular(24),
              width: 48,
              height: 48,
              child: Center(
                child: Icon(Icons.add_rounded, size: 22, color: scheme.primary),
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  /// Quick reactions pop in one after another when the sheet opens.
  static Widget _staggered(int index, Widget child) => M3StaggeredItem(
    index: index,
    itemDelay: const Duration(milliseconds: 25),
    duration: M3Durations.spatialFast,
    curve: M3SpringCurves.spatialFast,
    slideOffset: 10.0,
    child: child,
  );
}

class _ActionListTile extends StatelessWidget {
  const _ActionListTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.color,
    this.subtitle,
    this.enabled = true,
    this.leading,
  });

  final IconData icon;
  final Widget? leading;
  final String title;
  final VoidCallback onTap;
  final Color? color;
  final String? subtitle;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color fg = !enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : (color ?? scheme.onSurface);

    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        leading: leading ?? Icon(icon, color: fg, size: 20),
        title: Text(
          title,
          style: TextStyle(
            color: fg,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle!,
                style: TextStyle(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  fontSize: 11,
                ),
              )
            : null,
        enabled: enabled,
        visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        onTap: enabled
            ? () {
                HapticService.tap();
                onTap();
              }
            : null,
      ),
    );
  }
}
