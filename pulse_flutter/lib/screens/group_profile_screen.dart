import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/constants/app_constants.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/chat_member_model.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/widgets/chat/auto_delete_bottom_sheet.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
import 'package:pulse_flutter/widgets/profile/profile_ambient_mesh.dart';
import 'package:pulse_flutter/widgets/profile/profile_shared_media_tab_view.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_scaffold_body.dart';

class GroupProfileScreen extends ConsumerWidget {
  const GroupProfileScreen({required this.chatId, super.key});

  final int chatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ApiChatSummary? chat = ref.watch(chatByIdProvider(chatId));

    final Color canopyColor = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.055),
      scheme.surfaceContainerLow,
    );

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      appBar: AppBar(
        title: const Text(''),
        scrolledUnderElevation: 0,
        backgroundColor: chat != null
            ? canopyColor
            : scheme.surfaceContainerLowest,
        elevation: 0,
        systemOverlayStyle: scheme.brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        leadingWidth: 72,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: IconButton.filledTonal(
              icon: const Icon(Icons.arrow_back_rounded, size: 22),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: () {
                HapticService.tap();
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/main/chats');
                }
              },
              style: IconButton.styleFrom(
                minimumSize: const Size(48, 48),
                fixedSize: const Size(48, 48),
                backgroundColor: scheme.surfaceContainerHigh.withValues(
                  alpha: 0.9,
                ),
                foregroundColor: scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
      body: chat == null
          ? PulseScaffoldBody(
              maxWidth: 760,
              child: Center(child: Text(context.l10n.chatNotFound)),
            )
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    0,
                    0,
                    28 + MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  children: <Widget>[
                    _buildHeroStage(context, scheme, textTheme, chat),
                    const SizedBox(height: AppSpacing.lg),
                    _buildActionDock(context, scheme, chat),
                    _buildInfoSection(context, scheme, textTheme, chat),
                    const SizedBox(height: AppSpacing.xl),
                    ProfileSharedMediaTabView(chatId: chat.id),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildHeroStage(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    ApiChatSummary chat,
  ) {
    final bool isChannel = chat.chatType == 'channel';
    final IconData typeIcon = isChannel
        ? Icons.campaign_rounded
        : Icons.groups_rounded;
    final String typeLabel = isChannel
        ? context.l10n.groupTypeChannel
        : context.l10n.groupTypeGroup;
    final Color canopyColor = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.055),
      scheme.surfaceContainerLow,
    );

    return Material(
      color: canopyColor,
      shape: const RoundedSuperellipseBorder(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppRadii.xl + 4),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(child: ProfileAmbientMesh(scheme: scheme)),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppConstants.screenHorizontalPadding,
                8,
                AppConstants.screenHorizontalPadding,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surface,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Hero(
                  tag: 'chat_avatar_${chat.id}',
                  child: PulseAvatar(
                    name: chat.name,
                    avatarUrl: chat.avatarUrl,
                    radius: 48,
                    fallbackColor: scheme.primaryContainer,
                    textColor: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              chat.name,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: scheme.onSurface,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                Material(
                  color: scheme.secondaryContainer,
                  shape: const StadiumBorder(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          typeIcon,
                          size: 15,
                          color: scheme.onSecondaryContainer,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          typeLabel,
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (chat.membersCount > 0)
                  Material(
                    color: scheme.surfaceContainerHigh,
                    shape: const StadiumBorder(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: Text(
                        isChannel
                            ? context.l10n.groupProfileSubscribersCount(
                                chat.membersCount,
                              )
                            : context.l10n.groupProfileMembersCount(
                                chat.membersCount,
                              ),
                        style: AppTypography.tabular(
                          (textTheme.labelMedium ?? const TextStyle()).copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (chat.membersCount > 0) ...<Widget>[
              const SizedBox(height: 14),
              _MemberPreview(
                chatId: chat.topicParentId ?? chat.id,
                ringColor: canopyColor,
                onTap: () {
                  HapticService.tap();
                  context.push('/chat/${chat.topicParentId ?? chatId}/members');
                },
              ),
            ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionDock(
    BuildContext context,
    ColorScheme scheme,
    ApiChatSummary chat,
  ) {
    final Widget membersButton = _ExpressiveDockButton(
      icon: Icons.people_rounded,
      label: context.l10n.chatMembers,
      isPrimary: true,
      onPressed: () =>
          context.push('/chat/${chat.topicParentId ?? chatId}/members'),
    );
    final Widget shareButton = _ExpressiveDockButton(
      icon: Icons.share_rounded,
      label: context.l10n.groupProfileShare,
      isPrimary: false,
      onPressed: () {
        final String rawLink =
            chat.privateInviteUrl ??
            chat.inviteLink ??
            chat.shareLink ??
            AppConstants.chatShareUrl(chatId);
        final String canonical = AppUrlLauncher.formatCanonicalInviteUrl(
          rawLink,
        );
        Clipboard.setData(
          ClipboardData(text: canonical.isNotEmpty ? canonical : rawLink),
        );
        AppToast.showInfo(context, context.l10n.groupProfileLinkCopied);
      },
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.screenHorizontalPadding,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final bool stackVertically =
              constraints.maxWidth < 340 || textScale >= 1.45;
          if (stackVertically) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                membersButton,
                const SizedBox(height: 10),
                shareButton,
              ],
            );
          }
          return Row(
            children: <Widget>[
              Expanded(child: membersButton),
              const SizedBox(width: 10),
              Expanded(child: shareButton),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInfoSection(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    ApiChatSummary chat,
  ) {
    final List<Widget Function(BorderRadius radius)> builders =
        <Widget Function(BorderRadius radius)>[];

    if (chat.description.trim().isNotEmpty) {
      builders.add(
        (BorderRadius radius) => _GroupInfoTile(
          borderRadius: radius,
          icon: Icons.info_outline_rounded,
          label: context.l10n.profileDescription,
          value: chat.description.trim(),
          valueStyle: textTheme.bodyMedium?.copyWith(
            color: scheme.onSurface,
            height: 1.45,
          ),
          maxLines: 12,
        ),
      );
    }

    if (chat.username != null && chat.username!.trim().isNotEmpty) {
      final String handle = '@${chat.username!.trim()}';
      builders.add(
        (BorderRadius radius) => _GroupInfoTile(
          borderRadius: radius,
          icon: Icons.alternate_email_rounded,
          iconContainerColor: scheme.secondaryContainer,
          iconColor: scheme.onSecondaryContainer,
          label: context.l10n.groupProfilePublicLink,
          value: handle,
          valueStyle: textTheme.bodyLarge?.copyWith(
            color: scheme.primary,
            fontWeight: FontWeight.w600,
          ),
          trailingIcon: Icons.copy_rounded,
          onTap: () {
            HapticService.tap();
            Clipboard.setData(ClipboardData(text: handle));
            AppToast.showInfo(context, context.l10n.groupProfileLinkCopied);
          },
        ),
      );
    }

    final String? rawInvite = chat.privateInviteUrl;
    if ((chat.isPrivate || chat.inviteToken != null) &&
        rawInvite != null &&
        rawInvite.isNotEmpty) {
      final String inviteLink = AppUrlLauncher.formatCanonicalInviteUrl(
        rawInvite,
      );
      builders.add(
        (BorderRadius radius) => _GroupInfoTile(
          borderRadius: radius,
          icon: Icons.lock_outline_rounded,
          iconContainerColor: scheme.tertiaryContainer,
          iconColor: scheme.onTertiaryContainer,
          label: context.l10n.groupProfilePrivateInviteLink,
          value: inviteLink,
          valueStyle: textTheme.bodyMedium?.copyWith(
            color: scheme.primary,
            fontWeight: FontWeight.w600,
          ),
          trailingIcon: Icons.copy_rounded,
          onTap: () {
            HapticService.tap();
            Clipboard.setData(ClipboardData(text: inviteLink));
            AppToast.showInfo(context, context.l10n.groupProfileLinkCopied);
          },
        ),
      );
    }

    final int targetChatId = chat.topicParentId ?? chatId;
    if (!chat.isSecret && chat.chatType == 'group') {
      builders.add(
        (BorderRadius radius) => _GroupInfoTile(
          borderRadius: radius,
          icon: Icons.tag_rounded,
          iconContainerColor: scheme.tertiaryContainer,
          iconColor: scheme.onTertiaryContainer,
          label: context.l10n.inboxTopicsTitle,
          value: context.l10n.groupProfileTopicThreads,
          trailingIcon: Icons.chevron_right_rounded,
          onTap: () {
            HapticService.tap();
            context.push('/chat/$targetChatId/topics');
          },
        ),
      );
    }

    if (chat.chatType == 'group' || chat.chatType == 'channel') {
      builders.add(
        (BorderRadius radius) => _GroupInfoTile(
          borderRadius: radius,
          icon: Icons.tune_rounded,
          iconContainerColor: scheme.secondaryContainer,
          iconColor: scheme.onSecondaryContainer,
          label: context.l10n.chatManage,
          value: context.l10n.groupProfileManageSubtitle,
          trailingIcon: Icons.chevron_right_rounded,
          onTap: () {
            HapticService.tap();
            context.push('/chat/$targetChatId/manage');
          },
        ),
      );
    }

    final String autoDeleteStatus =
        chat.formattedAutoDeleteDuration ?? context.l10n.autoDeleteOff;
    final bool autoDeleteActive =
        chat.autoDeleteSeconds != null && chat.autoDeleteSeconds! > 0;
    builders.add(
      (BorderRadius radius) => _GroupInfoTile(
        borderRadius: radius,
        icon: Icons.auto_delete_rounded,
        iconContainerColor: autoDeleteActive
            ? scheme.primaryContainer
            : scheme.surfaceContainerHigh,
        iconColor: autoDeleteActive
            ? scheme.onPrimaryContainer
            : scheme.onSurfaceVariant,
        label: context.l10n.autoDeleteTitle,
        value: autoDeleteStatus,
        valueStyle: textTheme.bodyMedium?.copyWith(
          color: autoDeleteActive ? scheme.primary : scheme.onSurface,
          fontWeight: autoDeleteActive ? FontWeight.w700 : FontWeight.w500,
        ),
        trailingIcon: Icons.chevron_right_rounded,
        onTap: () {
          HapticService.tap();
          AutoDeleteBottomSheet.show(
            context,
            chatId: chat.id,
            currentAutoDeleteSeconds: chat.autoDeleteSeconds,
          );
        },
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConstants.screenHorizontalPadding,
        AppSpacing.lg,
        AppConstants.screenHorizontalPadding,
        0,
      ),
      child: Column(
        children: List<Widget>.generate(builders.length, (int index) {
          final bool isFirst = index == 0;
          final bool isLast = index == builders.length - 1;
          final Radius topRadius = Radius.circular(isFirst ? 22 : 6);
          final Radius bottomRadius = Radius.circular(isLast ? 22 : 6);
          final BorderRadius radius = BorderRadius.vertical(
            top: topRadius,
            bottom: bottomRadius,
          );
          return Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
            child: builders[index](radius),
          );
        }),
      ),
    );
  }
}

class _ExpressiveDockButton extends StatefulWidget {
  const _ExpressiveDockButton({
    required this.icon,
    required this.label,
    required this.isPrimary,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool isPrimary;
  final VoidCallback onPressed;

  @override
  State<_ExpressiveDockButton> createState() => _ExpressiveDockButtonState();
}

class _ExpressiveDockButtonState extends State<_ExpressiveDockButton> {
  final WidgetStatesController _statesController = WidgetStatesController();
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _statesController.addListener(_handleStateChange);
  }

  void _handleStateChange() {
    final bool pressed = _statesController.value.contains(WidgetState.pressed);
    if (pressed != _pressed && mounted) {
      setState(() => _pressed = pressed);
    }
  }

  @override
  void dispose() {
    _statesController.removeListener(_handleStateChange);
    _statesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ButtonStyle style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll<Size>(Size.fromHeight(48)),
      elevation: const WidgetStatePropertyAll<double>(0),
      backgroundColor: WidgetStatePropertyAll<Color>(
        widget.isPrimary ? scheme.primary : scheme.surfaceContainerHigh,
      ),
      foregroundColor: WidgetStatePropertyAll<Color>(
        widget.isPrimary ? scheme.onPrimary : scheme.onSurface,
      ),
      shape: WidgetStatePropertyAll<OutlinedBorder>(
        RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(_pressed ? 16 : AppRadii.xl),
        ),
      ),
    );

    void handleTap() {
      HapticService.tap();
      widget.onPressed();
    }

    return M3PressScale(
      pressed: _pressed,
      child: widget.isPrimary
          ? FilledButton.icon(
              statesController: _statesController,
              style: style,
              onPressed: handleTap,
              icon: Icon(widget.icon, size: 19),
              label: Text(widget.label, overflow: TextOverflow.ellipsis),
            )
          : FilledButton.tonalIcon(
              statesController: _statesController,
              style: style,
              onPressed: handleTap,
              icon: Icon(widget.icon, size: 19),
              label: Text(widget.label, overflow: TextOverflow.ellipsis),
            ),
    );
  }
}

class _GroupInfoTile extends StatelessWidget {
  const _GroupInfoTile({
    required this.borderRadius,
    required this.icon,
    required this.label,
    required this.value,
    this.iconContainerColor,
    this.iconColor,
    this.valueStyle,
    this.trailingIcon,
    this.onTap,
    this.maxLines = 3,
  });

  final BorderRadius borderRadius;
  final IconData icon;
  final Color? iconContainerColor;
  final Color? iconColor;
  final String label;
  final String value;
  final TextStyle? valueStyle;
  final IconData? trailingIcon;
  final VoidCallback? onTap;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: maxLines > 4
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: <Widget>[
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: iconContainerColor ?? scheme.surfaceContainerHigh,
                  shape: AppRadii.superellipse(14),
                ),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    icon,
                    size: 20,
                    color: iconColor ?? scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      label,
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      style:
                          valueStyle ??
                          textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
                      maxLines: maxLines,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (trailingIcon != null) ...<Widget>[
                const SizedBox(width: 8),
                Icon(trailingIcon, size: 20, color: scheme.onSurfaceVariant),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberPreview extends ConsumerWidget {
  const _MemberPreview({
    required this.chatId,
    required this.ringColor,
    required this.onTap,
  });

  final int chatId;
  final Color ringColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<ApiChatMember> members =
        ref.watch(chatMembersProvider(chatId)).value ?? const <ApiChatMember>[];

    if (members.isEmpty) {
      return const SizedBox.shrink();
    }

    const int maxShown = 5;
    final int previewCount = members.length < maxShown
        ? members.length
        : maxShown;
    final bool hasOverflow = members.length > previewCount;
    const double avatarSize = 36; // 16px radius + 2px cutout ring on each side
    const double step = 24;
    final double stackWidth = (previewCount - 1) * step + avatarSize;

    final List<Widget> stackChildren = <Widget>[
      for (int index = 0; index < previewCount; index++)
        Positioned(
          left: index * step,
          top: 0,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ringColor,
              shape: BoxShape.circle,
            ),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: PulseAvatar(
                name: members[index].displayName.isNotEmpty
                    ? members[index].displayName
                    : members[index].username,
                avatarUrl: members[index].avatarUrl,
                radius: 16,
                fallbackColor: scheme.primaryContainer,
                textColor: scheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
    ];

    return Semantics(
      button: true,
      label: context.l10n.chatMembers,
      child: Material(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.72),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: stackWidth,
                  height: avatarSize,
                  child: Stack(clipBehavior: Clip.none, children: stackChildren),
                ),
                if (hasOverflow) ...<Widget>[
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.secondaryContainer,
                        shape: const StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            '+${members.length - previewCount}',
                            style: AppTypography.tabular(
                              (Theme.of(context).textTheme.labelSmall ??
                                      const TextStyle())
                                  .copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onSecondaryContainer,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
