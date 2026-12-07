import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/motion/tri_sync.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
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
class MessageContextMenuSheet extends ConsumerWidget {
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
    this.isSaved = false,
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
  final bool isSaved;

  static const List<_QuickReaction> _quickReactions = <_QuickReaction>[
    _QuickReaction(emoji: '👍'),
    _QuickReaction(emoji: '❤️'),
    _QuickReaction(emoji: '🔥'),
    _QuickReaction(emoji: '😂'),
    _QuickReaction(emoji: '🎉'),
    _QuickReaction(emoji: '👎'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool inSavedChat =
        isSaved || (ref.watch(chatByIdProvider(message.chatId))?.isSaved == true);
    final List<_MessageActionSpec> allActions = _collectStandardActions(
      context,
      scheme,
      inSavedChat: inSavedChat,
    );

    // Promote up to 4 active primary actions without subtitles into a compact
    // M3E tonal Bento strip right below reactions; keep disabled / explanatory
    // rows (e.g. secret chat notices) and secondary actions in the grouped list.
    final List<_MessageActionSpec> quickActions = <_MessageActionSpec>[];
    final List<_MessageActionSpec> listActions = <_MessageActionSpec>[];
    for (final _MessageActionSpec spec in allActions) {
      if (spec.isQuickCandidate &&
          spec.enabled &&
          spec.subtitle == null &&
          quickActions.length < 4) {
        quickActions.add(spec);
      } else {
        listActions.add(spec);
      }
    }

    // SingleChildScrollView allows smooth scrolling on text scale 2.0 / landscape.
    // Bottom padding is managed by AppModal, eliminating duplicate SafeArea insets.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Compact Message Preview with real thumbnail
          _MessagePreviewCard(message: message, isMine: isMine),
          const SizedBox(height: 10),

          // 2. Horizontal Quick Reactions Dock
          _ReactionsRow(
            scheme: scheme,
            onReact: onReact,
            onShowAllReactions: onShowAllReactions,
          ),
          const SizedBox(height: 12),

          // 3. M3E Tonal Bento Quick Actions Strip (Reply / Copy / Forward / Save)
          if (quickActions.length >= 2) ...<Widget>[
            _QuickActionsBentoStrip(quickActions: quickActions),
            if (listActions.isNotEmpty) const SizedBox(height: 10),
          ] else ...<Widget>[
            // Too few quick actions -> keep unified vertical list cleanly.
            for (int i = 0; i < allActions.length; i++) ...<Widget>[
              _ActionListTile(
                icon: allActions[i].icon,
                leading: allActions[i].leading,
                title: allActions[i].title,
                subtitle: allActions[i].subtitle,
                enabled: allActions[i].enabled,
                onTap: allActions[i].onTap,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(i == 0 ? 22 : 6),
                  bottom: Radius.circular(i == allActions.length - 1 ? 22 : 6),
                ),
              ),
              if (i < allActions.length - 1) const SizedBox(height: 2),
            ],
          ],

          // 4. Secondary Actions Group (M3E Contained Asymmetric)
          if (quickActions.length >= 2)
            for (int i = 0; i < listActions.length; i++) ...<Widget>[
              _ActionListTile(
                icon: listActions[i].icon,
                leading: listActions[i].leading,
                title: listActions[i].title,
                subtitle: listActions[i].subtitle,
                enabled: listActions[i].enabled,
                onTap: listActions[i].onTap,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(i == 0 ? 22 : 6),
                  bottom: Radius.circular(i == listActions.length - 1 ? 22 : 6),
                ),
              ),
              if (i < listActions.length - 1) const SizedBox(height: 2),
            ],

          // 5. Destructive Action (standalone tonal superellipse tile)
          ..._buildDestructiveActions(context, scheme),
        ],
      ),
    );
  }

  List<_MessageActionSpec> _collectStandardActions(
    BuildContext context,
    ColorScheme scheme, {
    required bool inSavedChat,
  }) {
    final List<_MessageActionSpec> list = <_MessageActionSpec>[];

    // Reply
    list.add(
      _MessageActionSpec(
        icon: Icons.reply_rounded,
        title: context.l10n.chatReply,
        isQuickCandidate: true,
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
        _MessageActionSpec(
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
          _MessageActionSpec(
            icon: Icons.copy_rounded,
            title: context.l10n.chatCopyText,
            subtitle: context.l10n.chatCopyBlockedSecretChat,
            enabled: false,
            onTap: () {},
          ),
        );
      } else {
        list.add(
          _MessageActionSpec(
            icon: Icons.copy_rounded,
            title: context.l10n.chatCopyText,
            isQuickCandidate: true,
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
        _MessageActionSpec(
          icon: Icons.forward_rounded,
          title: context.l10n.chatResendTo,
          subtitle: context.l10n.chatForwardBlockedSecretChat,
          enabled: false,
          onTap: () {},
        ),
      );
    } else {
      list.add(
        _MessageActionSpec(
          icon: Icons.forward_rounded,
          title: context.l10n.chatResendTo,
          isQuickCandidate: true,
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
      if (!inSavedChat) {
        list.add(
          _MessageActionSpec(
            icon: Icons.bookmark_border,
            leading: const ProductivityIcon('bookmark'),
            title: context.l10n.chatSaveToSaved,
            subtitle: message.hasMedia
                ? context.l10n.chatSaveToSavedMediaHint
                : null,
            isQuickCandidate: true,
            onTap: () => Navigator.of(
              context,
            ).pop(const MessageActionResult(MessageActionType.saveToSaved)),
          ),
        );
      }
      list.add(
        _MessageActionSpec(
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
        _MessageActionSpec(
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
        _MessageActionSpec(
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
          padding: const EdgeInsets.only(top: 10),
          child: _ActionListTile(
            icon: Icons.delete_outline_rounded,
            title: context.l10n.chatDelete,
            color: scheme.onErrorContainer,
            tileColor: scheme.errorContainer,
            iconContainerColor: scheme.error.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              Navigator.of(
                context,
              ).pop(const MessageActionResult(MessageActionType.delete));
              onDelete?.call();
            },
          ),
        ),
      );
    } else {
      list.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _ActionListTile(
            icon: Icons.flag_outlined,
            title: context.l10n.reportMessage,
            color: scheme.onErrorContainer,
            tileColor: scheme.errorContainer.withValues(alpha: 0.72),
            iconContainerColor: scheme.error.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              Navigator.of(
                context,
              ).pop(const MessageActionResult(MessageActionType.report));
              onReport?.call();
            },
          ),
        ),
      );
    }

    return list;
  }
}

class _MessageActionSpec {
  const _MessageActionSpec({
    required this.icon,
    required this.title,
    required this.onTap,
    this.leading,
    this.subtitle,
    this.enabled = true,
    this.isQuickCandidate = false,
  });

  final IconData icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final bool enabled;
  final bool isQuickCandidate;
  final VoidCallback onTap;
}

class _QuickActionsBentoStrip extends StatelessWidget {
  const _QuickActionsBentoStrip({required this.quickActions});

  final List<_MessageActionSpec> quickActions;

  @override
  Widget build(BuildContext context) {
    final double scaledFont = MediaQuery.textScalerOf(context).scale(12);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool useTwoByTwo =
            quickActions.length > 2 &&
            (constraints.maxWidth < 330 || scaledFont > 17);
        if (!useTwoByTwo) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < quickActions.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _MessageQuickTile(
                      spec: quickActions[i],
                      accent: i == 0,
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        final List<_MessageActionSpec> firstRow = quickActions.sublist(0, 2);
        final List<_MessageActionSpec> secondRow = quickActions.sublist(2);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < firstRow.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _MessageQuickTile(
                        spec: firstRow[i],
                        accent: i == 0,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  for (int i = 0; i < secondRow.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _MessageQuickTile(spec: secondRow[i]),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MessageQuickTile extends StatefulWidget {
  const _MessageQuickTile({required this.spec, this.accent = false});

  final _MessageActionSpec spec;
  final bool accent;

  @override
  State<_MessageQuickTile> createState() => _MessageQuickTileState();
}

class _MessageQuickTileState extends State<_MessageQuickTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color bg = widget.accent
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh;
    final Color fg = widget.accent
        ? scheme.onPrimaryContainer
        : scheme.onSurface;

    return M3PressScale(
      pressed: _pressed,
      scale: 0.96,
      child: Material(
        color: bg,
        shape: AppRadii.superellipse(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: () {
            HapticService.tap();
            widget.spec.onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconTheme(
                    data: IconThemeData(color: fg, size: 22),
                    child:
                        widget.spec.leading ??
                        Icon(widget.spec.icon, size: 22, color: fg),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.spec.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: textTheme.labelSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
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
        // Strip leading mic emoji so it doesn't duplicate the mic icon badge.
        previewText = context.l10n.chatPreviewVoice.replaceFirst(
          RegExp(r'^🎤\s*'),
          '',
        );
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
          memCacheWidth: 96,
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
      final String url = message.mediaUrl!;
      final bool isEncryptedOrStream =
          message.isE2ee || url.startsWith('nios-stream://');
      if (isEncryptedOrStream) {
        thumbnail = Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.image_rounded, size: 20, color: scheme.primary),
        );
      } else {
        thumbnail = ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CachedNetworkImage(
            imageUrl: url,
            width: 38,
            height: 38,
            memCacheWidth: 96,
            fit: BoxFit.cover,
            errorWidget: (_, _, _) =>
                Icon(Icons.image_rounded, size: 20, color: scheme.primary),
          ),
        );
      }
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

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: AppShape.cardBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: <Widget>[
            Container(
              width: 3.5,
              height: 34,
              decoration: BoxDecoration(
                color: isMine ? scheme.primary : scheme.secondary,
                borderRadius: BorderRadius.circular(99),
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    formatMessageTime(message.resolvedSentAt),
                    style: textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.72),
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (thumbnail != null) ...<Widget>[
              const SizedBox(width: 10),
              thumbnail,
            ],
          ],
        ),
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
    return Material(
      color: scheme.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: constraints.maxWidth),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                              child: MediaQuery.withClampedTextScaling(
                                maxScaleFactor: 1.3,
                                child: Text(
                                  reaction.emoji,
                                  style: const TextStyle(fontSize: 22),
                                ),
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
                        child: Material(
                          color: scheme.primaryContainer,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              TriSync.pop(ref: ref, context: context);
                              Navigator.of(context).pop(
                                const MessageActionResult(
                                  MessageActionType.showAllReactions,
                                ),
                              );
                              onShowAllReactions?.call();
                            },
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Center(
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 20,
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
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

class _ActionListTile extends StatefulWidget {
  const _ActionListTile({
    required this.icon,
    required this.title,
    required this.onTap,
    required this.borderRadius,
    this.color,
    this.tileColor,
    this.iconContainerColor,
    this.subtitle,
    this.enabled = true,
    this.leading,
  });

  final IconData icon;
  final Widget? leading;
  final String title;
  final VoidCallback onTap;
  final BorderRadius borderRadius;
  final Color? color;
  final Color? tileColor;
  final Color? iconContainerColor;
  final String? subtitle;
  final bool enabled;

  @override
  State<_ActionListTile> createState() => _ActionListTileState();
}

class _ActionListTileState extends State<_ActionListTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color fg = !widget.enabled
        ? scheme.onSurface.withValues(alpha: 0.38)
        : (widget.color ?? scheme.onSurface);

    return M3PressScale(
      pressed: _pressed && widget.enabled,
      scale: 0.985,
      child: Material(
        color: widget.tileColor ?? scheme.surfaceContainerHigh,
        shape: RoundedSuperellipseBorder(borderRadius: widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: widget.enabled
              ? () {
                  HapticService.tap();
                  widget.onTap();
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color:
                        widget.iconContainerColor ??
                        scheme.surfaceContainerHighest,
                    shape: AppRadii.superellipse(11),
                  ),
                  child: SizedBox(
                    width: 34,
                    height: 34,
                    child: Center(
                      child: IconTheme(
                        data: IconThemeData(color: fg, size: 19),
                        child:
                            widget.leading ??
                            Icon(widget.icon, color: fg, size: 19),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        widget.title,
                        style: textTheme.bodyMedium?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.subtitle != null) ...<Widget>[
                        const SizedBox(height: 1),
                        Text(
                          widget.subtitle!,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.72,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
