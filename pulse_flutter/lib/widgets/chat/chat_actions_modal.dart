import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/chat_productivity.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';

enum ChatActionResult {
  preview,
  markRead,
  markUnread,
  togglePin,
  toggleMute,
  toggleArchive,
  addToFolder,
  select,
  leave,
}

/// Unified descriptor for actions inside [ChatActionsModal].
class ChatActionDescriptor {
  const ChatActionDescriptor({
    required this.result,
    required this.label,
    required this.icon,
    this.enabled = true,
    this.isDestructive = false,
    this.isActive = false,
  });

  final ChatActionResult result;
  final String label;
  final IconData icon;
  final bool enabled;
  final bool isDestructive;
  final bool isActive;
}

/// Unified Material 3 Expressive context actions modal for chats.
/// Replaces the legacy 7-row vertical list with a compact M3E Quick-Action
/// tile strip (Pin / Mute / Archive / Folder) + clean secondary list +
/// separated destructive action.
class ChatActionsModal {
  ChatActionsModal._();

  static const Set<ChatActionResult> _quickTileActions = <ChatActionResult>{
    ChatActionResult.togglePin,
    ChatActionResult.toggleMute,
    ChatActionResult.toggleArchive,
    ChatActionResult.addToFolder,
  };

  /// The sheet a long press opens (a centred dialog on wide windows). A right
  /// click gets a menu at the cursor instead; the inbox screen owns that one.
  static Future<ChatActionResult?> show(
    BuildContext context, {
    required ApiChatSummary chat,
    required Color avatarColor,
    bool isMuted = false,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;

    final String type = chat.isSecret
        ? context.l10n.secretTitle
        : chat.isBotChat || chat.chatType == 'bot'
        ? context.l10n.chatListFilterBots
        : switch (chat.chatType) {
            'channel' => context.l10n.groupTypeChannel,
            'group' => context.l10n.groupTypeGroup,
            _ => context.l10n.chatListFilterDirect,
          };
    final String subtitle = chat.unreadCount <= 0
        ? type
        : '${context.l10n.chatListUnreadCount(chat.unreadCount)} • $type';

    final Widget header = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: <Widget>[
          PulseAvatar(
            radius: 22,
            name: chat.name,
            id: chat.id.toString(),
            avatarUrl: chat.avatarUrl,
            fallbackColor: avatarColor,
            textColor: AppColors.avatarTextColorFor(avatarColor, scheme),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  chat.name,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            key: const ValueKey<ChatActionResult>(ChatActionResult.preview),
            onPressed: () {
              HapticService.tap();
              Navigator.of(context).pop(ChatActionResult.preview);
            },
            icon: const Icon(Icons.visibility_outlined, size: 20),
            tooltip: context.l10n.localeName.startsWith('ru')
                ? 'Предпросмотр без прочтения'
                : 'Preview unread',
          ),
        ],
      ),
    );

    final List<ChatActionDescriptor> all = actionsFor(
      context,
      chat: chat,
      isMuted: isMuted,
    );

    final List<ChatActionDescriptor> quickDescriptors = all
        .where(
          (ChatActionDescriptor d) =>
              !d.isDestructive && _quickTileActions.contains(d.result),
        )
        .toList(growable: false);

    final List<ChatActionDescriptor> listDescriptors = all
        .where(
          (ChatActionDescriptor d) =>
              !d.isDestructive && !_quickTileActions.contains(d.result),
        )
        .toList(growable: false);

    final ChatActionDescriptor destructiveDescriptor = all.last;

    final Widget quickStrip = Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < quickDescriptors.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _ChatQuickActionTile(
                key: ValueKey<ChatActionResult>(quickDescriptors[i].result),
                descriptor: quickDescriptors[i],
                onSelected: () {
                  HapticService.tap();
                  Navigator.of(context).pop(quickDescriptors[i].result);
                },
              ),
            ),
          ],
        ],
      ),
    );

    final Widget secondaryCard = DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final ChatActionDescriptor descriptor in listDescriptors)
              _ChatActionRow(
                key: ValueKey<ChatActionResult>(descriptor.result),
                descriptor: descriptor,
                onSelected: () {
                  HapticService.tap();
                  Navigator.of(context).pop(descriptor.result);
                },
              ),
          ],
        ),
      ),
    );

    final Widget destructiveTile = _ChatActionRow(
      key: ValueKey<ChatActionResult>(destructiveDescriptor.result),
      descriptor: destructiveDescriptor,
      onSelected: () {
        HapticService.destructive();
        Navigator.of(context).pop(ChatActionResult.leave);
      },
    );

    return AppModal.showActions<ChatActionResult>(
      context: context,
      header: header,
      actions: <Widget>[
        if (quickDescriptors.isNotEmpty) quickStrip,
        if (listDescriptors.isNotEmpty) secondaryCard,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Divider(
            height: 1,
            thickness: 1,
            indent: 12,
            endIndent: 12,
            color: scheme.outlineVariant.withValues(alpha: 0.22),
          ),
        ),
      ],
      destructiveAction: destructiveTile,
    );
  }

  /// Actions of [chat] in menu order, the destructive one last. The sheet and
  /// the cursor menu list the same rows.
  static List<ChatActionDescriptor> actionsFor(
    BuildContext context, {
    required ApiChatSummary chat,
    required bool isMuted,
  }) {
    final l10n = context.l10n;
    final bool canMarkUnread = chat.hasInboxState && !chat.hasUnread;
    final bool isDirect = chat.chatType != 'group' && chat.chatType != 'channel';
    return <ChatActionDescriptor>[
      ChatActionDescriptor(
        result: canMarkUnread
            ? ChatActionResult.markUnread
            : ChatActionResult.markRead,
        label: canMarkUnread ? l10n.inboxMarkUnread : l10n.chatListMarkRead,
        icon: canMarkUnread
            ? Icons.mark_chat_unread_outlined
            : Icons.done_all_rounded,
        enabled: canMarkUnread || chat.hasUnread,
      ),
      if (chat.hasInboxState && !chat.isArchived)
        ChatActionDescriptor(
          result: ChatActionResult.togglePin,
          label: chat.isPinned ? l10n.inboxUnpin : l10n.inboxPin,
          icon: chat.isPinned
              ? Icons.push_pin_rounded
              : Icons.push_pin_outlined,
          isActive: chat.isPinned,
        ),
      ChatActionDescriptor(
        result: ChatActionResult.toggleMute,
        label: isMuted
            ? l10n.profileUnmuteNotifications
            : l10n.profileMuteNotifications,
        icon: isMuted
            ? Icons.notifications_active_rounded
            : Icons.notifications_off_outlined,
        isActive: isMuted,
      ),
      if (chat.hasInboxState)
        ChatActionDescriptor(
          result: ChatActionResult.toggleArchive,
          label: chat.isArchived ? l10n.inboxUnarchive : l10n.inboxArchive,
          icon: chat.isArchived
              ? Icons.unarchive_outlined
              : Icons.archive_outlined,
          isActive: chat.isArchived,
        ),
      ChatActionDescriptor(
        result: ChatActionResult.addToFolder,
        label: l10n.inboxAddToFolder,
        icon: Icons.folder_outlined,
      ),
      ChatActionDescriptor(
        result: ChatActionResult.select,
        label: l10n.inboxSelect,
        icon: Icons.check_circle_outline_rounded,
      ),
      ChatActionDescriptor(
        result: ChatActionResult.leave,
        label: isDirect ? l10n.chatDelete : l10n.chatListLeave,
        icon: isDirect ? Icons.delete_outline_rounded : Icons.logout_rounded,
        isDestructive: true,
      ),
    ];
  }

  /// Folder picker for one chat. Returns the folder whose own list the chat
  /// is added to or taken out of.
  static Future<ChatFolder?> pickFolder(
    BuildContext context, {
    required ApiChatSummary chat,
    required List<ChatFolder> folders,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String type = chat.isBotChat ? 'bot' : chat.chatType;

    return AppModal.showActions<ChatFolder>(
      context: context,
      header: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        child: Text(
          context.l10n.inboxAddToFolder,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      actions: <Widget>[
        for (final ChatFolder folder in folders)
          Builder(
            key: ValueKey<String>('chat-folder-pick-${folder.id}'),
            builder: (BuildContext _) {
              final bool listed = folder.chatIds.contains(chat.id);
              final bool byRule = !listed && folder.types.contains(type);
              return _ChatActionRow(
                descriptor: ChatActionDescriptor(
                  result: ChatActionResult.addToFolder,
                  label: folder.title,
                  icon: listed || byRule
                      ? Icons.check_circle_rounded
                      : Icons.folder_outlined,
                  enabled: !byRule,
                ),
                title: CustomEmojiText(folder.title, maxLines: 1),
                onSelected: () => Navigator.of(context).pop(folder),
              );
            },
          ),
      ],
    );
  }
}

/// Compact M3E tonal quick-action tile used in the top strip of [ChatActionsModal].
class _ChatQuickActionTile extends StatelessWidget {
  const _ChatQuickActionTile({
    required this.descriptor,
    required this.onSelected,
    super.key,
  });

  final ChatActionDescriptor descriptor;
  final VoidCallback onSelected;

  String _shortLabel(BuildContext context) {
    final bool isRu = context.l10n.localeName.startsWith('ru');
    return switch (descriptor.result) {
      ChatActionResult.toggleMute =>
        descriptor.isActive
            ? (isRu ? 'Вкл. звук' : 'Unmute')
            : (isRu ? 'Без звука' : 'Mute'),
      ChatActionResult.togglePin =>
        descriptor.isActive
            ? (isRu ? 'Открепить' : 'Unpin')
            : (isRu ? 'Закрепить' : 'Pin'),
      ChatActionResult.toggleArchive =>
        descriptor.isActive
            ? (isRu ? 'Из архива' : 'Unarchive')
            : (isRu ? 'Архив' : 'Archive'),
      ChatActionResult.addToFolder => isRu ? 'В папку' : 'Folder',
      _ => descriptor.label,
    };
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final Color bg = descriptor.isActive
        ? scheme.primaryContainer
        : scheme.surfaceContainerHigh;
    final Color fg = descriptor.isActive
        ? scheme.onPrimaryContainer
        : scheme.onSurface;

    return Semantics(
      button: true,
      label: descriptor.label,
      child: Material(
        color: bg,
        shape: AppShape.controlBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: AppShape.controlBorder(),
          onTap: descriptor.enabled ? onSelected : null,
          child: SizedBox(
            height: 68,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(descriptor.icon, size: 22, color: fg),
                  const SizedBox(height: 5),
                  Text(
                    _shortLabel(context),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: textTheme.labelSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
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

/// One 48dp menu row: `labelLarge` copy, 20dp leading glyph, [AppShape.control]
/// corners, a press layer instead of fills. Destructive rows are error-tinted
/// only — no error container and no outline.
class _ChatActionRow extends StatelessWidget {
  const _ChatActionRow({
    required this.descriptor,
    required this.onSelected,
    this.title,
    super.key,
  });

  final ChatActionDescriptor descriptor;
  final VoidCallback onSelected;
  final Widget? title;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Color accent = descriptor.isDestructive
        ? scheme.error
        : scheme.onSurface;
    final Color foreground = descriptor.enabled
        ? accent
        : accent.withValues(alpha: 0.38);
    final TextStyle labelStyle = (textTheme.labelLarge ?? const TextStyle())
        .copyWith(color: foreground);
    final Widget? title = this.title;

    return Semantics(
      button: true,
      enabled: descriptor.enabled,
      child: InkWell(
        customBorder: AppShape.controlBorder(),
        canRequestFocus: descriptor.enabled,
        onTap: descriptor.enabled ? onSelected : null,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                Icon(descriptor.icon, size: 20, color: foreground),
                const SizedBox(width: 12),
                Expanded(
                  child: title != null
                      ? DefaultTextStyle.merge(
                          style: labelStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: title,
                        )
                      : Text(
                          descriptor.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labelStyle,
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
