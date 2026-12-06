import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/navigation/direct_chat_navigator.dart';
import 'package:pulse_flutter/core/services/favorite_contacts_service.dart';
import 'package:pulse_flutter/core/storage/cache_service.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/bot_detector.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/privacy_model.dart';
import 'package:pulse_flutter/models/api/profile_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/chat_muted_provider.dart';
import 'package:pulse_flutter/providers/privacy_provider.dart';
import 'package:pulse_flutter/repositories/auth_repository.dart';
import 'package:pulse_flutter/repositories/report_repository.dart';
import 'package:pulse_flutter/screens/calls/outgoing_call_screen.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
import 'package:pulse_flutter/widgets/profile/my_qr_code_sheet.dart';
import 'package:pulse_flutter/widgets/profile/profile_shared_media_tab_view.dart';
import 'package:pulse_flutter/widgets/profile/working_hours_widget.dart';
import 'package:pulse_flutter/widgets/profile_header_delegate.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class PublicProfileScreen extends ConsumerStatefulWidget {
  const PublicProfileScreen({required this.username, super.key});

  final String username;

  @override
  ConsumerState<PublicProfileScreen> createState() =>
      _PublicProfileScreenState();
}

class _PublicProfileScreenState extends ConsumerState<PublicProfileScreen> {
  ApiProfile? _profile;
  bool _loading = false;
  String? _error;
  int? _resolvedChatId;
  ActionPhase _messagePhase = ActionPhase.idle;
  bool _isMutedLocally = false;

  @override
  void initState() {
    super.initState();
    _checkCacheAndLoad();
  }

  @override
  void didUpdateWidget(covariant PublicProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username.toLowerCase() != widget.username.toLowerCase()) {
      setState(() {
        _profile = null;
        _resolvedChatId = null;
        _error = null;
        _messagePhase = ActionPhase.idle;
      });
      _checkCacheAndLoad();
    }
  }

  void _checkCacheAndLoad() {
    final String targetUser = widget.username.trim().toLowerCase();

    // 1. If self profile, redirect to main profile tab
    final auth = ref.read(authProvider);
    final String? myUsername =
        auth.profile?.username ?? auth.session?.username;
    if (myUsername != null &&
        myUsername.trim().toLowerCase() == targetUser) {
      _profile = auth.profile;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/main/profile');
      });
      return;
    }

    // 2. Try local cache box strictly for this username
    final cached =
        ref.read(cacheServiceProvider).getCachedProfile(widget.username);
    if (cached != null && cached.username.trim().toLowerCase() == targetUser) {
      _profile = cached;
    }

    // 3. Find existing direct chat in local state (zero network requests).
    // A regular chat wins over a secret one; a secret-only chat is still
    // reused so "Написать" does not create a duplicate.
    final List<ApiChatSummary> chats =
        ref.read(chatsProvider).value ?? const <ApiChatSummary>[];
    final ApiChatSummary? existingChat = findDirectChatWithUser(
      chats,
      targetUser,
    );
    if (existingChat != null) {
      _resolvedChatId = existingChat.id;
      _profile ??= ApiProfile(
        id: existingChat.id,
        username: existingChat.username!,
        displayName: existingChat.name,
        bio: '',
        avatarUrl: existingChat.avatarUrl,
        isOnline: existingChat.isOnline,
      );
    }

    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (_profile == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final ApiProfile profile = await ref
          .read(authRepositoryProvider)
          .getPublicProfile(widget.username);

      if (!mounted) return;
      if (profile.username.trim().toLowerCase() ==
          widget.username.trim().toLowerCase()) {
        // If profile is mine, redirect to self profile tab
        final auth = ref.read(authProvider);
        final int? myId = auth.profile?.id ?? auth.session?.userId;
        if (myId != null && myId == profile.id) {
          if (mounted) context.go('/main/profile');
          return;
        }

        // Check matching chat in local provider (regular chat preferred).
        final List<ApiChatSummary> chats =
            ref.read(chatsProvider).value ?? const <ApiChatSummary>[];
        final int? matchedChatId =
            findDirectChatWithUser(chats, profile.username)?.id ??
            _resolvedChatId;

        setState(() {
          _profile = profile;
          _resolvedChatId = matchedChatId;
          _loading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (_profile == null) {
          final String errStr = e.toString().toLowerCase();
          if (errStr.contains('timed out') ||
              errStr.contains('socketexception')) {
            _error = context.l10n.profileNetworkError;
          } else {
            _error = context.l10n.profileLoadFailed;
          }
        }
      });
    }
  }

  Future<void> _handleMessageTap(ApiProfile profile) async {
    HapticService.tap();
    if (_messagePhase == ActionPhase.pending) return;

    setState(() {
      _messagePhase = ActionPhase.pending;
    });

    final int? chatId = await navigateToDirectChat(
      context,
      ref,
      username: profile.username,
      userId: profile.id,
      knownChatId: _resolvedChatId,
    );

    if (!mounted) return;

    setState(() {
      if (chatId != null && chatId > 0) {
        _resolvedChatId = chatId;
        _messagePhase = ActionPhase.idle;
      } else {
        _messagePhase = ActionPhase.idle;
        AppToast.showError(context, context.l10n.profileLoadFailed);
      }
    });
  }

  Future<void> _handleSecretChatTap(ApiProfile profile) async {
    HapticService.tap();
    AppToast.showInfo(context, context.l10n.profileConnectingDirect);

    final int? chatId = await navigateToDirectChat(
      context,
      ref,
      username: profile.username,
      userId: profile.id,
      isSecret: true,
      displayName: profile.displayName,
      avatarUrl: profile.avatarUrl,
    );

    if (!mounted) return;
    if (chatId == null) {
      AppToast.showError(context, context.l10n.secretCreateFailed);
    }
  }

  void _handleCallTap(ApiProfile profile, {required bool isVideo}) {
    HapticService.tap();
    context.push(
      '/call/outgoing',
      extra: OutgoingCallArgs(
        username: profile.username,
        displayName: profile.displayName,
        avatarUrl: profile.avatarUrl,
        chatId: _resolvedChatId,
        isVideo: isVideo,
      ),
    );
  }

  Future<void> _toggleMute(ApiProfile profile) async {
    int? targetChatId = _resolvedChatId;
    if (targetChatId == null || targetChatId <= 0) {
      final List<ApiChatSummary> chats =
          ref.read(chatsProvider).value ?? const <ApiChatSummary>[];
      targetChatId = findDirectChatWithUser(chats, profile.username)?.id;
    }
    if (targetChatId != null && targetChatId > 0) {
      await ref.read(chatMutedProvider(targetChatId).notifier).toggle();
      final bool nowMuted =
          ref.read(chatMutedProvider(targetChatId)).value ?? false;
      if (mounted) {
        setState(() {
          _resolvedChatId = targetChatId;
          _isMutedLocally = nowMuted;
        });
        HapticService.tap();
        AppToast.showSuccess(
          context,
          nowMuted
              ? context.l10n.profileMuteNotifications
              : context.l10n.profileUnmuteNotifications,
        );
      }
    } else {
      setState(() => _isMutedLocally = !_isMutedLocally);
      HapticService.tap();
      AppToast.showSuccess(
        context,
        _isMutedLocally
            ? context.l10n.profileMuteNotifications
            : context.l10n.profileUnmuteNotifications,
      );
    }
  }

  void _handleShareQrTap(ApiProfile profile) {
    HapticService.tap();
    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext ctx) => MyQrCodeSheet(
        username: profile.username,
        displayName: profile.displayName,
        avatarUrl: profile.avatarUrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AuthState auth = ref.watch(authProvider);
    final AppRadiiTheme radii = AppRadii.of(context);

    if (_loading && _profile == null) {
      return Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppBar(
          title: Text(context.l10n.profileTitle),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/main/chats');
              }
            },
          ),
        ),
        body: Center(
          child: AppLoadingIndicator(color: scheme.primary),
        ),
      );
    }

    if (_error != null && _profile == null) {
      return Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppBar(
          title: Text(context.l10n.profileTitle),
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/main/chats');
              }
            },
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.person_off_rounded,
                  size: 56,
                  color: scheme.error,
                ),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  style: textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.tonalIcon(
                  onPressed: _loadProfile,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.l10n.commonRetry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final ApiProfile profile = _profile!;
    final bool isMe = auth.profile?.id == profile.id;

    final List<ApiChatSummary> chats =
        ref.watch(chatsProvider).value ?? const <ApiChatSummary>[];
    final ApiChatSummary? matchingChat = findDirectChatWithUser(
      chats,
      profile.username,
    );

    final bool isOnline = profile.isOnline || (matchingChat?.isOnline ?? false);
    final String statusText = _computeStatusText(profile, isOnline);

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          // ── Collapsing Hero Header ─────────────────────────────────
          SliverPersistentHeader(
            pinned: true,
            delegate: ProfileHeaderDelegate(
              name: profile.displayName,
              username: profile.username,
              avatarUrl: profile.avatarUrl,
              badges: profile.badges,
              statusText: statusText,
              isOnline: isOnline,
              isMe: isMe,
              topInset: MediaQuery.paddingOf(context).top,
              heroTag: _resolvedChatId != null
                  ? 'chat_avatar_$_resolvedChatId'
                  : (profile.username.isNotEmpty
                        ? 'profile_avatar_${profile.username}'
                        : null),
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/main/chats');
                }
              },
              onQr: () => _handleShareQrTap(profile),
              onMore: isMe ? null : () => _showMoreActionsMenu(profile),
            ),
          ),

          // ── Body Content ───────────────────────────────────────────
          SliverToBoxAdapter(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints:
                    const BoxConstraints(maxWidth: Breakpoints.medium),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 12,
                    bottom: 32 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      // ── Blocked Banner ───────────────────────────────
                      if (!isMe) ...[
                        Builder(
                          builder: (BuildContext ctx) {
                            final bool isBlockedByMe = ref
                                    .watch(privacyProvider)
                                    .isUserBlocked(profile.id) ||
                                profile.isBlockedByMe;
                            final bool isBlockedByUser =
                                profile.isBlockedByUser;
                            if (isBlockedByMe || isBlockedByUser) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: _buildBlockedBanner(
                                  ctx,
                                  profile,
                                  scheme,
                                  textTheme,
                                  radii,
                                  isBlockedByMe: isBlockedByMe,
                                  isBlockedByUser: isBlockedByUser,
                                ),
                              );
                            }
                            return const SizedBox.shrink();
                          },
                        ),
                      ],

                      // ── Primary & Secondary Actions Hierarchy ─────────
                      if (!isMe) ...[
                        _buildActionHierarchy(
                            context, profile, scheme, textTheme, radii),
                        const SizedBox(height: 20),
                      ],

                      // ── About & Bio Section ──────────────────────────
                      _buildAboutCard(context, profile, scheme, textTheme, radii,
                          isMe: isMe),
                      const SizedBox(height: 20),

                      // ── Shared Media Gallery Tabs ────────────────────
                      ProfileSharedMediaTabView(
                        chatId: _resolvedChatId,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _computeStatusText(ApiProfile profile, bool isOnline) {
    if (isOnline) {
      return context.l10n.profileOnline;
    }
    if (profile.lastSeen != null) {
      final Duration diff = DateTime.now().difference(profile.lastSeen!);
      final bool isRu =
          Localizations.localeOf(context).languageCode == 'ru';
      final String minUnit = isRu ? ' мин' : 'm';
      final String hourUnit = isRu ? ' ч' : 'h';
      if (diff.inMinutes < 60) {
        final int m = diff.inMinutes.clamp(1, 59);
        return '${context.l10n.profileLastSeen} $m$minUnit';
      }
      if (diff.inHours < 24) {
        return '${context.l10n.profileLastSeen} ${diff.inHours}$hourUnit';
      }
      return '${context.l10n.profileLastSeen} ${DateFormat.yMMMMd(Localizations.localeOf(context).languageCode).format(profile.lastSeen!)}';
    }
    return context.l10n.profileOffline;
  }

  // ── M3 Expressive Bento Action Strip (4 quick tiles + E2EE shortcut) ──
  Widget _buildActionHierarchy(
    BuildContext context,
    ApiProfile profile,
    ColorScheme scheme,
    TextTheme textTheme,
    AppRadiiTheme radii,
  ) {
    final bool isMuted = _resolvedChatId != null
        ? (ref.watch(chatMutedProvider(_resolvedChatId!)).value ??
              _isMutedLocally)
        : _isMutedLocally;
    final bool isRu = context.l10n.localeName.startsWith('ru');
    final bool isBot = BotDetector.isBot(profile.username);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 4-Tile Bento Quick Action Row (Chat / Call / Video / Mute)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _buildSecondaryActionButton(
                  icon: Icons.chat_bubble_rounded,
                  label: context.l10n.profileMessage,
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                  borderRadius: BorderRadius.circular(20),
                  loading: _messagePhase == ActionPhase.pending,
                  onTap: () {
                    HapticService.tap();
                    _handleMessageTap(profile);
                  },
                  scheme: scheme,
                  textTheme: textTheme,
                ),
              ),
              if (!isBot) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSecondaryActionButton(
                    icon: Icons.call_rounded,
                    label: context.l10n.profileCall,
                    backgroundColor: scheme.surfaceContainer,
                    foregroundColor: scheme.onSurface,
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      HapticService.tap();
                      _handleCallTap(profile, isVideo: false);
                    },
                    scheme: scheme,
                    textTheme: textTheme,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSecondaryActionButton(
                    icon: Icons.videocam_rounded,
                    label: context.l10n.profileVideo,
                    backgroundColor: scheme.surfaceContainer,
                    foregroundColor: scheme.onSurface,
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      HapticService.tap();
                      _handleCallTap(profile, isVideo: true);
                    },
                    scheme: scheme,
                    textTheme: textTheme,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: _buildSecondaryActionButton(
                  icon: isMuted
                      ? Icons.notifications_off_rounded
                      : Icons.notifications_active_outlined,
                  label: isMuted
                      ? (isRu ? 'Без звука' : 'Muted')
                      : (isRu ? 'Звук' : 'Sound'),
                  backgroundColor: isMuted
                      ? scheme.secondaryContainer
                      : scheme.surfaceContainer,
                  foregroundColor: isMuted
                      ? scheme.onSecondaryContainer
                      : scheme.onSurface,
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _toggleMute(profile),
                  scheme: scheme,
                  textTheme: textTheme,
                ),
              ),
            ],
          ),
        ),
        if (!isBot) ...<Widget>[
          const SizedBox(height: 10),
          // Bento Secret Chat Shortcut Pill Card
          Material(
            color: scheme.surfaceContainer,
            shape: AppRadii.superellipse(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _handleSecretChatTap(profile),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.tertiaryContainer,
                        shape: AppRadii.superellipse(12),
                      ),
                      child: SizedBox.square(
                        dimension: 36,
                        child: Icon(
                          Icons.enhanced_encryption_rounded,
                          size: 19,
                          color: scheme.onTertiaryContainer,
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
                            context.l10n.profileSecretChat,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            'Double Ratchet E2EE',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSecondaryActionButton({
    required IconData icon,
    required String label,
    required Color backgroundColor,
    required Color foregroundColor,
    required BorderRadius borderRadius,
    required VoidCallback onTap,
    required ColorScheme scheme,
    required TextTheme textTheme,
    bool loading = false,
  }) {
    return _ProfileSecondaryActionTile(
      icon: icon,
      label: label,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      borderRadius: borderRadius,
      loading: loading,
      onTap: onTap,
      textTheme: textTheme,
    );
  }

  // ── About & Bio Section ─────────────────────────────────────────────
  Widget _buildAboutCard(
    BuildContext context,
    ApiProfile profile,
    ColorScheme scheme,
    TextTheme textTheme,
    AppRadiiTheme radii, {
    bool isMe = false,
  }) {
    final String currentLocale = Localizations.localeOf(context).languageCode;
    final List<ApiBadge> infoBadges = profile.badges
        .where((b) => !BadgeResolver.isStatusBadge(b))
        .toList(growable: false);
    final bool hasWorkingHours =
        profile.workingHours != null && profile.workingHours!.isNotEmpty;

    final List<
      ({
        IconData icon,
        Color badgeBg,
        Color badgeFg,
        String label,
        String value,
        VoidCallback? onTap,
      })
    >
    infoEntries = [
      (
        icon: Icons.alternate_email_rounded,
        badgeBg: scheme.secondaryContainer,
        badgeFg: scheme.onSecondaryContainer,
        label: context.l10n.profileUsernameLabel,
        value: '@${profile.username}',
        onTap: () {
          Clipboard.setData(ClipboardData(text: '@${profile.username}'));
          HapticService.confirm();
          AppToast.showInfo(context, context.l10n.profileUsernameCopied);
        },
      ),
      if (profile.createdAt != null)
        (
          icon: Icons.calendar_today_rounded,
          badgeBg: scheme.surfaceContainerHigh,
          badgeFg: scheme.onSurfaceVariant,
          label: context.l10n.profileRegistrationDate,
          value: formatProfileCalendarDate(
            profile.createdAt!,
            localeCode: currentLocale,
          ),
          onTap: null,
        ),
      if (profile.phoneNumber != null && profile.phoneNumber!.isNotEmpty)
        (
          icon: Icons.phone_rounded,
          badgeBg: scheme.primaryContainer,
          badgeFg: scheme.onPrimaryContainer,
          label: context.l10n.profilePhoneNumber,
          value: profile.phoneNumber!,
          onTap: () {
            Clipboard.setData(ClipboardData(text: profile.phoneNumber!));
            HapticService.confirm();
            AppToast.showInfo(context, context.l10n.profilePhoneCopied);
          },
        ),
      if (profile.birthday != null && profile.birthday!.isNotEmpty)
        (
          icon: Icons.cake_rounded,
          badgeBg: scheme.tertiaryContainer,
          badgeFg: scheme.onTertiaryContainer,
          label: context.l10n.profileBirthday,
          value: profile.birthday!,
          onTap: null,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (profile.bio.trim().isNotEmpty) ...<Widget>[
          DecoratedBox(
            decoration: ShapeDecoration(
              color: scheme.surfaceContainerLow,
              shape: AppRadii.superellipse(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.l10n.profileBioHeader,
                    style: textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    profile.bio.trim(),
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // M3E Contained Asymmetric Info Group
        for (int i = 0; i < infoEntries.length; i++) ...<Widget>[
          _buildInfoRow(
            icon: infoEntries[i].icon,
            badgeBackgroundColor: infoEntries[i].badgeBg,
            badgeForegroundColor: infoEntries[i].badgeFg,
            label: infoEntries[i].label,
            value: infoEntries[i].value,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(i == 0 ? 22 : 6),
              bottom: Radius.circular(i == infoEntries.length - 1 ? 22 : 6),
            ),
            scheme: scheme,
            textTheme: textTheme,
            onTap: infoEntries[i].onTap,
          ),
          if (i < infoEntries.length - 1) const SizedBox(height: 2),
        ],

        if (hasWorkingHours || infoBadges.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: scheme.surfaceContainerLow,
              shape: AppRadii.superellipse(22),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (hasWorkingHours)
                    WorkingHoursWidget(
                      workingHours: profile.workingHours,
                      isEditable: isMe,
                    ),
                  if (hasWorkingHours && infoBadges.isNotEmpty)
                    const SizedBox(height: 14),
                  if (infoBadges.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: infoBadges
                          .map(
                            (ApiBadge badge) => BadgeChip(
                              id: badge.id,
                              name: badge.name,
                              icon: badge.icon,
                              color: badge.color,
                              showName: true,
                              mode: BadgeDisplayMode.infoLabel,
                            ),
                          )
                          .toList(growable: false),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildInfoRow({
    required IconData icon,
    required Color badgeBackgroundColor,
    required Color badgeForegroundColor,
    required String label,
    required String value,
    required BorderRadius borderRadius,
    required ColorScheme scheme,
    required TextTheme textTheme,
    VoidCallback? onTap,
  }) {
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: <Widget>[
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: badgeBackgroundColor,
                  shape: AppRadii.superellipse(14),
                ),
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: Center(
                    child: Icon(icon, size: 19, color: badgeForegroundColor),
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
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(
                  Icons.copy_rounded,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBlockedBanner(
    BuildContext context,
    ApiProfile profile,
    ColorScheme scheme,
    TextTheme textTheme,
    AppRadiiTheme radii, {
    required bool isBlockedByMe,
    required bool isBlockedByUser,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: ShapeDecoration(
        color: scheme.errorContainer,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: scheme.error,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.block_rounded,
              color: scheme.onError,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isBlockedByMe
                      ? context.l10n.profileBlockedByMeTitle
                      : context.l10n.profileBlockedByUserTitle,
                  style: textTheme.titleSmall?.copyWith(
                    color: scheme.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isBlockedByMe
                      ? context.l10n.profileBlockedByMeDesc
                      : context.l10n.profileBlockedByUserDesc,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ],
            ),
          ),
          if (isBlockedByMe) ...[
            const SizedBox(width: 8),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => _showUnblockDialog(profile),
              child: Text(context.l10n.unblockAction),
            ),
          ],
        ],
      ),
    );
  }

  // ── "⋮" Actions Menu ───────────────────────────────────────────────
  void _showMoreActionsMenu(ApiProfile profile) {
    final bool isBlocked =
        ref.read(privacyProvider).isUserBlocked(profile.id) ||
            profile.isBlockedByMe;
    final bool isSupport =
        BotDetector.isSupport(profile.username, userId: profile.id);
    final bool isFavorite =
        ref.read(favoriteContactsProvider).contains(profile.id);

    final List<ApiChatSummary> chats =
        ref.read(chatsProvider).value ?? const <ApiChatSummary>[];
    final int? effectiveChatId =
        _resolvedChatId ??
        findDirectChatWithUser(chats, profile.username)?.id;
    final bool isMuted = effectiveChatId != null
        ? (ref.read(chatMutedProvider(effectiveChatId)).value ?? false)
        : _isMutedLocally;

    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        final ColorScheme sheetScheme = Theme.of(ctx).colorScheme;
        final TextTheme sheetTheme = Theme.of(ctx).textTheme;
        final List<
          ({
            IconData icon,
            Color badgeBg,
            Color badgeFg,
            Color textFg,
            String label,
            VoidCallback onTap,
          })
        >
        standardActions = [
          (
            icon: Icons.lock_rounded,
            badgeBg: sheetScheme.primaryContainer,
            badgeFg: sheetScheme.onPrimaryContainer,
            textFg: sheetScheme.onSurface,
            label: context.l10n.profileSecretChat,
            onTap: () {
              Navigator.of(ctx).pop();
              _handleSecretChatTap(profile);
            },
          ),
          (
            icon: isMuted
                ? Icons.notifications_active_rounded
                : Icons.notifications_off_rounded,
            badgeBg: sheetScheme.surfaceContainerHighest,
            badgeFg: sheetScheme.onSurfaceVariant,
            textFg: sheetScheme.onSurface,
            label: isMuted
                ? context.l10n.profileUnmuteNotifications
                : context.l10n.profileMuteNotifications,
            onTap: () async {
              Navigator.of(ctx).pop();
              int? targetChatId = _resolvedChatId;
              if (targetChatId == null || targetChatId <= 0) {
                final List<ApiChatSummary> chats =
                    ref.read(chatsProvider).value ?? const <ApiChatSummary>[];
                targetChatId = findDirectChatWithUser(
                  chats,
                  profile.username,
                )?.id;
              }
              if (targetChatId != null && targetChatId > 0) {
                await ref
                    .read(chatMutedProvider(targetChatId).notifier)
                    .toggle();
                final bool nowMuted =
                    ref.read(chatMutedProvider(targetChatId)).value ?? false;
                if (mounted) {
                  setState(() {
                    _resolvedChatId = targetChatId;
                    _isMutedLocally = nowMuted;
                  });
                  HapticService.tap();
                  AppToast.showSuccess(
                    context,
                    nowMuted
                        ? context.l10n.profileMuteNotifications
                        : context.l10n.profileUnmuteNotifications,
                  );
                }
              } else {
                setState(() {
                  _isMutedLocally = !_isMutedLocally;
                });
                HapticService.tap();
                AppToast.showSuccess(
                  context,
                  _isMutedLocally
                      ? context.l10n.profileMuteNotifications
                      : context.l10n.profileUnmuteNotifications,
                );
              }
            },
          ),
          (
            icon: isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
            badgeBg: sheetScheme.secondaryContainer,
            badgeFg: sheetScheme.onSecondaryContainer,
            textFg: sheetScheme.onSurface,
            label: isFavorite
                ? context.l10n.profileRemoveFromFavorites
                : context.l10n.profileAddToFavorites,
            onTap: () {
              Navigator.of(ctx).pop();
              ref
                  .read(favoriteContactsProvider.notifier)
                  .toggleFavorite(profile.id);
              HapticService.confirm();
              AppToast.showSuccess(
                context,
                isFavorite
                    ? context.l10n.profileRemoveFromFavorites
                    : context.l10n.profileAddToFavorites,
              );
            },
          ),
          (
            icon: Icons.group_rounded,
            badgeBg: sheetScheme.surfaceContainerHighest,
            badgeFg: sheetScheme.onSurfaceVariant,
            textFg: sheetScheme.onSurface,
            label: context.l10n.profileCommonGroups,
            onTap: () {
              Navigator.of(ctx).pop();
              _showCommonGroupsDialog(profile);
            },
          ),
          (
            icon: Icons.qr_code_rounded,
            badgeBg: sheetScheme.surfaceContainerHighest,
            badgeFg: sheetScheme.onSurfaceVariant,
            textFg: sheetScheme.onSurface,
            label: context.l10n.profileShareQr,
            onTap: () {
              Navigator.of(ctx).pop();
              _handleShareQrTap(profile);
            },
          ),
        ];

        final List<
          ({
            IconData icon,
            Color tileBg,
            Color badgeBg,
            Color badgeFg,
            Color textFg,
            String label,
            VoidCallback onTap,
          })
        >
        moderationActions = [
          if (!isSupport) ...[
            if (isBlocked)
              (
                icon: Icons.lock_open_rounded,
                tileBg: sheetScheme.primaryContainer.withValues(alpha: 0.65),
                badgeBg: sheetScheme.primary.withValues(alpha: 0.14),
                badgeFg: sheetScheme.primary,
                textFg: sheetScheme.onPrimaryContainer,
                label: context.l10n.unblockUserPrompt(profile.username),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showUnblockDialog(profile);
                },
              )
            else
              (
                icon: Icons.block_rounded,
                tileBg: sheetScheme.errorContainer,
                badgeBg: sheetScheme.error.withValues(alpha: 0.14),
                badgeFg: sheetScheme.onErrorContainer,
                textFg: sheetScheme.onErrorContainer,
                label: context.l10n.blockUserPrompt(profile.username),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showBlockDialog(profile);
                },
              ),
            (
              icon: Icons.flag_rounded,
              tileBg: sheetScheme.errorContainer.withValues(alpha: 0.72),
              badgeBg: sheetScheme.error.withValues(alpha: 0.14),
              badgeFg: sheetScheme.onErrorContainer,
              textFg: sheetScheme.onErrorContainer,
              label: context.l10n.reportUser,
              onTap: () {
                Navigator.of(ctx).pop();
                _showReportUserDialog(profile);
              },
            ),
          ],
        ];

        Widget buildSheetTile({
          required IconData icon,
          required Color tileBg,
          required Color badgeBg,
          required Color badgeFg,
          required Color textFg,
          required String label,
          required BorderRadius borderRadius,
          required VoidCallback onTap,
        }) {
          return Material(
            color: tileBg,
            shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                HapticService.tap();
                onTap();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: <Widget>[
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: badgeBg,
                        shape: AppRadii.superellipse(11),
                      ),
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: Icon(icon, size: 19, color: badgeFg),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        style: sheetTheme.bodyMedium?.copyWith(
                          color: textFg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < standardActions.length; i++) ...<Widget>[
                  buildSheetTile(
                    icon: standardActions[i].icon,
                    tileBg: sheetScheme.surfaceContainerHigh,
                    badgeBg: standardActions[i].badgeBg,
                    badgeFg: standardActions[i].badgeFg,
                    textFg: standardActions[i].textFg,
                    label: standardActions[i].label,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(i == 0 ? 22 : 6),
                      bottom: Radius.circular(
                        i == standardActions.length - 1 ? 22 : 6,
                      ),
                    ),
                    onTap: standardActions[i].onTap,
                  ),
                  if (i < standardActions.length - 1) const SizedBox(height: 2),
                ],
                if (moderationActions.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  for (int i = 0; i < moderationActions.length; i++) ...<Widget>[
                    buildSheetTile(
                      icon: moderationActions[i].icon,
                      tileBg: moderationActions[i].tileBg,
                      badgeBg: moderationActions[i].badgeBg,
                      badgeFg: moderationActions[i].badgeFg,
                      textFg: moderationActions[i].textFg,
                      label: moderationActions[i].label,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(i == 0 ? 20 : 6),
                        bottom: Radius.circular(
                          i == moderationActions.length - 1 ? 20 : 6,
                        ),
                      ),
                      onTap: moderationActions[i].onTap,
                    ),
                    if (i < moderationActions.length - 1)
                      const SizedBox(height: 2),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showCommonGroupsDialog(ApiProfile profile) {
    // Truthfully display empty state when no verified mutual groups exist (ППРФ-2)
    const List<ApiChatSummary> commonGroups = <ApiChatSummary>[];

    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        final TextTheme dialogTheme = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  context.l10n.profileCommonGroups,
                  style: dialogTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                if (commonGroups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        context.l10n.profileNoCommonGroups,
                        style: dialogTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  ...commonGroups.take(6).map(
                        (ApiChatSummary g) => ListTile(
                          leading: const Icon(Icons.group_rounded),
                          title: Text(g.name),
                          subtitle: Text(
                              context.l10n.chatMemberCount(g.membersCount)),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            context.push('/chat/${g.id}');
                          },
                        ),
                      ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showUnblockDialog(ApiProfile profile) async {
    final confirmed = await showAppConfirmDialog(
      context: context, title: context.l10n.unblockAction,
      subtitle: context.l10n.unblockUserConfirmDesc(profile.username),
      confirmLabel: context.l10n.unblockAction, cancelLabel: context.l10n.commonCancel,
      icon: Icons.lock_open_rounded,
    );
    if (confirmed != true || !mounted) return;
    final success = await ref.read(privacyProvider.notifier).unblockUser(profile.id);
    if (!mounted) return;
    if (success) {
      AppToast.showSuccess(context, context.l10n.userUnblockedToast(profile.username));
      setState(() => _profile = _profile?.copyWith(
        isBlockedByMe: false, isBlocked: profile.isBlockedByUser));
    } else {
      AppToast.showError(context, context.l10n.userUnblockFailed);
    }
  }

  Future<void> _showBlockDialog(ApiProfile profile) async {
    final confirmed = await showAppConfirmDialog(
      context: context, title: context.l10n.profileBlock,
      subtitle: context.l10n.blockUserConfirmDesc(profile.username),
      confirmLabel: context.l10n.profileBlock, cancelLabel: context.l10n.commonCancel,
      destructive: true, icon: Icons.block_rounded,
    );
    if (confirmed != true || !mounted) return;
    final success = await ref.read(privacyProvider.notifier).blockUser(profile.id,
      user: BlockedUser(id: profile.id, username: profile.username,
        displayName: profile.displayName, avatarUrl: profile.avatarUrl));
    if (!mounted) return;
    if (success) {
      AppToast.showSuccess(context, context.l10n.userBlockedToast(profile.username));
      setState(() => _profile = _profile?.copyWith(isBlockedByMe: true, isBlocked: true));
    } else {
      AppToast.showError(context, context.l10n.userBlockFailed);
    }
  }

  void _showReportUserDialog(ApiProfile profile) {
    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        final ColorScheme sheetScheme = Theme.of(ctx).colorScheme;
        final TextTheme sheetTheme = Theme.of(ctx).textTheme;
        final List<(String code, IconData icon, String label)> reasons =
            <(String, IconData, String)>[
              ('spam', Icons.report_gmailerrorred_rounded, context.l10n.reportReasonSpam),
              ('scam', Icons.report_problem_rounded, context.l10n.reportReasonScam),
              ('illegal', Icons.gavel_rounded, context.l10n.reportReasonInappropriate),
              ('copyright', Icons.copyright_rounded, context.l10n.reportReasonCopyright),
              ('doxing', Icons.privacy_tip_rounded, context.l10n.reportReasonDoxxing),
              ('swatting', Icons.warning_amber_rounded, context.l10n.reportReasonThreats),
            ];
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  context.l10n.reportSelectReason,
                  style: sheetTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                for (int i = 0; i < reasons.length; i++) ...<Widget>[
                  Material(
                    color: sheetScheme.surfaceContainerHigh,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(i == 0 ? 22 : 6),
                        bottom: Radius.circular(i == reasons.length - 1 ? 22 : 6),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        HapticService.tap();
                        Navigator.of(ctx).pop();
                        _submitUserReport(profile, reasons[i].$1);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            DecoratedBox(
                              decoration: ShapeDecoration(
                                color: sheetScheme.errorContainer,
                                shape: AppRadii.superellipse(12),
                              ),
                              child: SizedBox(
                                width: 36,
                                height: 36,
                                child: Icon(
                                  reasons[i].$2,
                                  color: sheetScheme.onErrorContainer,
                                  size: 19,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                reasons[i].$3,
                                style: sheetTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: sheetScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (i < reasons.length - 1) const SizedBox(height: 2),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submitUserReport(ApiProfile profile, String reason) async {
    final int? chatId =
        (_resolvedChatId != null && _resolvedChatId! > 0) ? _resolvedChatId : null;
    // The server requires a positive chat_id for a report, so reporting from a
    // public profile is only possible once a direct chat exists.
    if (chatId == null) {
      if (!mounted) return;
      HapticService.destructive();
      AppToast.showError(context, context.l10n.reportNeedsChat);
      return;
    }
    try {
      await ref.read(reportRepositoryProvider).report(
            chatId: chatId,
            reportedUserId: profile.id,
            reason: reason,
          );
      if (!mounted) return;
      HapticService.confirm();
      AppToast.showSuccess(context, context.l10n.reportSentSuccess);
    } catch (e) {
      if (!mounted) return;
      HapticService.destructive();
      AppToast.showError(context, e);
    }
  }
}

class _ProfileSecondaryActionTile extends StatefulWidget {
  const _ProfileSecondaryActionTile({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderRadius,
    required this.onTap,
    required this.textTheme,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final BorderRadius borderRadius;
  final VoidCallback onTap;
  final TextTheme textTheme;
  final bool loading;

  @override
  State<_ProfileSecondaryActionTile> createState() =>
      _ProfileSecondaryActionTileState();
}

class _ProfileSecondaryActionTileState
    extends State<_ProfileSecondaryActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return M3PressScale(
      pressed: _pressed,
      scale: 0.96,
      child: Material(
        color: widget.backgroundColor,
        shape: RoundedSuperellipseBorder(borderRadius: widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: widget.loading ? null : widget.onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  SizedBox.square(
                    dimension: 22,
                    child: Center(
                      child: widget.loading
                          ? AppLoadingIndicator(
                              size: 18,
                              color: widget.foregroundColor,
                            )
                          : Icon(
                              widget.icon,
                              size: 21,
                              color: widget.foregroundColor,
                            ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: widget.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.12,
                      color: widget.foregroundColor,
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
