import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/status_emoji_model.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:pulse_flutter/widgets/chat/ordinary_peer_key_notice.dart';
import 'package:pulse_flutter/widgets/chat/security_status_chip.dart';
import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/widgets/profile/responsive_profile_sheet.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/status_emoji_badge.dart';

class ChatDetailAppBar extends StatelessWidget implements PreferredSizeWidget {
  const ChatDetailAppBar({
    super.key,
    required this.chatId,
    this.managementChatId,
    required this.isDesktopSplit,
    required this.title,
    this.avatarUrl,
    required this.headerIcon,
    required this.typingSubtitle,
    this.directUsername,
    this.statusEmoji,
    this.isGroup = false,
    this.isChannel = false,
    this.isSecret = false,
    this.autoDeleteDuration,
    this.isVerified = false,
    this.isBot = false,
    this.isOnline = false,
    required this.onBack,
    this.onVoiceCall,
    this.onVideoCall,
    this.onSecurityTap,
    this.onAutoDeleteTap,
    this.onSearchTap,
    this.isSaved = false,
  });

  final int chatId;
  final int? managementChatId;
  final bool isDesktopSplit;
  final String title;
  final String? avatarUrl;
  final IconData headerIcon;
  final Widget typingSubtitle;
  final String? directUsername;
  final ApiStatusEmoji? statusEmoji;
  final bool isGroup;
  final bool isChannel;
  final bool isSecret;
  final String? autoDeleteDuration;
  final bool isVerified;
  final bool isBot;
  final bool isOnline;
  final VoidCallback onBack;
  final VoidCallback? onVoiceCall;
  final VoidCallback? onVideoCall;
  final VoidCallback? onSecurityTap;
  final VoidCallback? onAutoDeleteTap;
  final VoidCallback? onSearchTap;
  final bool isSaved;

  bool get _showCallButtons =>
      !isSaved &&
      !isSecret &&
      !isChannel &&
      !isBot &&
      (onVoiceCall != null || onVideoCall != null);

  @override
  Size get preferredSize => Size.fromHeight(isSecret ? 80 : kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;

    return AppBar(
      backgroundColor: scheme.surfaceContainerLow,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      centerTitle: false,
      leadingWidth: 52,
      toolbarHeight: isSecret ? 80 : AppHeights.appBar,
      leading: isDesktopSplit
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Center(
                child: IconButton.filledTonal(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () {
                    HapticService.tap();
                    onBack();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(38, 38),
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.onSurface,
                  ),
                ),
              ),
            ),
      titleSpacing: isDesktopSplit ? NavigationToolbar.kMiddleSpacing : 0,
      title: InkWell(
        onTap: () {
          HapticService.tap();
          if (directUsername != null) {
            openResponsiveProfile(context, username: directUsername!);
          } else if (isGroup || isChannel) {
            openResponsiveGroupProfile(
              context,
              chatId: managementChatId ?? chatId,
            );
          }
        },
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            children: <Widget>[
              Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  HeroMode(
                    enabled: !isDesktopSplit,
                    child: Hero(
                      tag: 'chat_avatar_$chatId',
                      child: isSaved
                          ? const SizedBox(
                              width: 38,
                              height: 38,
                              child: Center(
                                child: ProductivityIcon('bookmark', size: 26),
                              ),
                            )
                          : PulseAvatar(
                              radius: 19,
                              name: title,
                              id: chatId.toString(),
                              avatarUrl: avatarUrl,
                            ),
                    ),
                  ),
                  if (!isSaved && isOnline && !isGroup && !isChannel)
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: AppColors.statusOnline,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: scheme.surfaceContainerLow,
                            width: 2,
                          ),
                        ),
                      ),
                    )
                  else if (!isSaved && isSecret)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: scheme.surfaceContainerLow,
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          headerIcon,
                          size: 10,
                          color: scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(
                          child: CustomEmojiText(
                            title,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: isSecret ? 1.2 : null,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (statusEmoji != null) ...<Widget>[
                          StatusEmojiBadge(emoji: statusEmoji!, size: 16),
                        ],
                        if (isVerified) ...<Widget>[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: scheme.primary,
                          ),
                        ],
                        if (!isSecret &&
                            autoDeleteDuration != null) ...<Widget>[
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: onAutoDeleteTap,
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: isSecret
                                    ? scheme.secondaryContainer.withValues(
                                        alpha: 0.7,
                                      )
                                    : scheme.primaryContainer.withValues(
                                        alpha: 0.7,
                                      ),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.timer_outlined,
                                    size: 11,
                                    color: isSecret
                                        ? scheme.onSecondaryContainer
                                        : scheme.onPrimaryContainer,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    autoDeleteDuration!,
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: isSecret
                                          ? scheme.onSecondaryContainer
                                          : scheme.onPrimaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (isSecret)
                      Text(
                        context.l10n.secretTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.2,
                        ),
                      )
                    else if (!isGroup && !isChannel && !isBot)
                      OrdinaryPeerKeyNotice(
                        chatId: chatId,
                        child: typingSubtitle,
                      )
                    else
                      typingSubtitle,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        if (onSearchTap != null)
          IconButton(
            onPressed: () {
              HapticService.tap();
              onSearchTap!();
            },
            icon: Icon(AppSymbols.search, size: 22, color: scheme.onSurface),
            tooltip: context.l10n.chatSearchInChat,
          ),
        if (isSecret)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SecurityStatusChip(
              chatId: chatId,
              compact: true,
              onTap: onSecurityTap ?? () {},
            ),
          ),
        if (_showCallButtons)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: scheme.surfaceContainerHigh,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (onVoiceCall != null)
                    IconButton(
                      onPressed: () {
                        HapticService.tap();
                        onVoiceCall!();
                      },
                      icon: const Icon(Icons.phone_rounded, size: 18),
                      tooltip: context.l10n.callIncomingVoice,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 36,
                      ),
                      style: IconButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                      ),
                    ),
                  if (onVideoCall != null)
                    IconButton(
                      onPressed: () {
                        HapticService.tap();
                        onVideoCall!();
                      },
                      icon: const Icon(Icons.videocam_rounded, size: 18),
                      tooltip: context.l10n.callIncomingVideo,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 36,
                      ),
                      style: IconButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
