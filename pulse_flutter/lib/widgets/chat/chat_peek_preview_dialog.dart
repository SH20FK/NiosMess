import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';

/// Material 3 Expressive Peek & Pop preview dialog for a chat.
/// Shows the most recent locally cached messages WITHOUT opening the chat
/// screen or sending any `mark_read` receipt.
class ChatPeekPreviewDialog extends StatelessWidget {
  const ChatPeekPreviewDialog({
    super.key,
    required this.chat,
    required this.avatarColor,
    required this.messages,
    required this.currentUserId,
    required this.isMuted,
    required this.onOpenChat,
    required this.onMarkRead,
    required this.onToggleMute,
  });

  final ApiChatSummary chat;
  final Color avatarColor;
  final List<ApiMessage> messages;
  final int? currentUserId;
  final bool isMuted;
  final VoidCallback onOpenChat;
  final VoidCallback onMarkRead;
  final VoidCallback onToggleMute;

  static Future<void> show(
    BuildContext context, {
    required ApiChatSummary chat,
    required Color avatarColor,
    required List<ApiMessage> messages,
    required int? currentUserId,
    required bool isMuted,
    required VoidCallback onOpenChat,
    required VoidCallback onMarkRead,
    required VoidCallback onToggleMute,
  }) {
    HapticService.gestureThreshold();
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => ChatPeekPreviewDialog(
        chat: chat,
        avatarColor: avatarColor,
        messages: messages,
        currentUserId: currentUserId,
        isMuted: isMuted,
        onOpenChat: () {
          Navigator.of(dialogContext).pop();
          onOpenChat();
        },
        onMarkRead: () {
          Navigator.of(dialogContext).pop();
          onMarkRead();
        },
        onToggleMute: () {
          Navigator.of(dialogContext).pop();
          onToggleMute();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;
    final bool isRu = context.l10n.localeName.startsWith('ru');

    final List<ApiMessage> recent = messages.length > 8
        ? messages.sublist(messages.length - 8)
        : messages;

    return Dialog(
      backgroundColor: scheme.surfaceContainerHigh,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 540),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
              child: Row(
                children: <Widget>[
                  PulseAvatar(
                    radius: 20,
                    name: chat.name,
                    id: chat.id.toString(),
                    avatarUrl: chat.avatarUrl,
                    fallbackColor: avatarColor,
                    textColor: AppColors.avatarTextColorFor(
                      avatarColor,
                      scheme,
                    ),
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
                          isRu
                              ? 'Предпросмотр · без отметки о прочтении'
                              : 'Preview · stays unread',
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: context.l10n.commonCancel,
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.25),
            ),

            // Message preview body
            Flexible(
              child: chat.isSecret
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.lock_rounded,
                            size: 32,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isRu
                                ? 'Секретный чат защищён Double Ratchet'
                                : 'Secret chat protected by Double Ratchet',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    )
                  : recent.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        chat.lastMessage?.content.trim().isNotEmpty == true
                            ? chat.lastMessage!.content.trim()
                            : context.l10n.chatNoMessages,
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shrinkWrap: true,
                      itemCount: recent.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (BuildContext context, int index) {
                        final ApiMessage msg = recent[index];
                        final bool isMine =
                            currentUserId != null &&
                            msg.senderId == currentUserId;
                        final String text = msg.content.trim().isNotEmpty
                            ? msg.content.trim()
                            : msg.hasMedia
                            ? (isRu ? 'Медиафайл' : 'Media file')
                            : '…';
                        return Align(
                          alignment: isMine
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 290),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: ShapeDecoration(
                              color: isMine
                                  ? scheme.primaryContainer
                                  : scheme.surfaceContainerHighest,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Text(
                              text,
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyMedium?.copyWith(
                                color: isMine
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),

            Divider(
              height: 1,
              color: scheme.outlineVariant.withValues(alpha: 0.25),
            ),
            // Quick action footer
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(
                children: <Widget>[
                  IconButton.filledTonal(
                    onPressed: onToggleMute,
                    icon: Icon(
                      isMuted
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                      size: 20,
                    ),
                    tooltip: isMuted
                        ? (isRu ? 'Включить звук' : 'Unmute')
                        : (isRu ? 'Без звука' : 'Mute'),
                  ),
                  if (chat.hasUnread) ...<Widget>[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: onMarkRead,
                      icon: const Icon(Icons.done_all_rounded, size: 18),
                      label: Text(isRu ? 'Прочитано' : 'Read'),
                    ),
                  ],
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: onOpenChat,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(isRu ? 'Открыть' : 'Open'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
