import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/theme/app_symbols.dart';
import 'package:pulse_flutter/widgets/motion/animated_symbol_icon.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/widgets/feed_poll_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/router/app_navigation.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/post_model.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/niosgram_provider.dart';
import 'package:pulse_flutter/providers/niosgram_saved_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/vector_illustrations.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/theme/markdown_theme.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';
import 'package:pulse_flutter/screens/niosgram_video_screen.dart';


part 'post_card_media.dart';
part 'post_card_actions.dart';

class PostCardFormatCount {
  const PostCardFormatCount._();

  static String format(int n) {
    String compact(double value, String suffix) {
      final String formatted = value.toStringAsFixed(1);
      final String trimmed = formatted.endsWith('.0')
          ? formatted.substring(0, formatted.length - 2)
          : formatted;
      return '$trimmed$suffix';
    }

    if (n >= 1000000) return compact(n / 1000000, 'M');
    if (n >= 1000) return compact(n / 1000, 'K');
    return '$n';
  }
}

class PostCard extends ConsumerStatefulWidget {
  const PostCard({
    required this.post,
    this.isBookmarked = false,
    this.onLike,
    this.onDislike,
    this.onComment,
    this.onShare,
    this.onBookmark,
    this.onAuthorTap,
    this.onMediaTap,
    this.onChanged,
    this.onDeleted,
    super.key,
  });

  final NgPost post;
  final bool isBookmarked;
  final VoidCallback? onLike;
  final VoidCallback? onDislike;
  final VoidCallback? onComment;
  final VoidCallback? onShare;
  final ValueChanged<bool>? onBookmark;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onMediaTap;
  final VoidCallback? onChanged, onDeleted;

  @override
  ConsumerState<PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<PostCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _heartController;
  late final Animation<double> _heartScale;
  late final Animation<double> _heartOpacity;
  bool _showHeart = false;
  bool _contentExpanded = false;
  late bool _isBookmarked;
  static final List<CustomEmojiSyntax> _inlineSyntaxes =
      List<CustomEmojiSyntax>.unmodifiable(<CustomEmojiSyntax>[
        CustomEmojiSyntax(),
      ]);
  static final Map<String, MarkdownElementBuilder> _markdownBuilders =
      Map<String, MarkdownElementBuilder>.unmodifiable(
        <String, MarkdownElementBuilder>{
          'nios-emoji': CustomEmojiMarkdownBuilder(),
        },
      );

  MarkdownStyleSheet? _markdownStyle;
  String? _cachedMarkdownText;
  MarkdownStyleSheet? _cachedMarkdownStyle;
  TextScaler? _cachedTextScaler;
  Widget? _cachedMarkdownWidget;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MarkdownStyleSheet.fromTheme builds dozens of text styles; recomputing it
    // on every card rebuild re-parsed the styles for the whole feed.
    final ThemeData theme = Theme.of(context);
    _markdownStyle = buildMarkdownStyleSheet(theme).copyWith(
      p: theme.textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.45),
      code: TextStyle(
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        fontFamily: 'monospace',
        fontSize: 13,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _isBookmarked = widget.isBookmarked;
    _heartController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    // The heart pops in on the fast spatial spring (its overshoot is the
    // bounce) and leaves by fading: opacity never overshoots.
    _heartScale = _heartController.drive(
      Tween<double>(begin: 0.5, end: 1.0).chain(
        CurveTween(
          curve: const Interval(0.0, 0.6, curve: M3SpringCurves.spatialFast),
        ),
      ),
    );
    _heartOpacity = _heartController.drive(
      TweenSequence<double>(<TweenSequenceItem<double>>[
        TweenSequenceItem<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          weight: 15,
        ),
        TweenSequenceItem<double>(
          tween: ConstantTween<double>(1.0),
          weight: 45,
        ),
        TweenSequenceItem<double>(
          tween: Tween<double>(
            begin: 1.0,
            end: 0.0,
          ).chain(CurveTween(curve: M3SpringCurves.effectsSlow)),
          weight: 40,
        ),
      ]),
    );
  }

  @override
  void didUpdateWidget(PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.post.id != widget.post.id) _contentExpanded = false;
    if (oldWidget.isBookmarked != widget.isBookmarked) {
      _isBookmarked = widget.isBookmarked;
    }
  }

  @override
  void dispose() {
    _heartController.dispose();
    super.dispose();
  }

  void _onDoubleTapLike() {
    final UiSettingsState settings = ref.read(uiSettingsProvider);
    if (settings.haptics) HapticService.reaction();
    _handleLike(triggerHaptic: false, ensureSelected: true);
    if (!mounted) return;
    if (context.reduceMotion) return;
    setState(() => _showHeart = true);
    _heartController.forward(from: 0.0).then((_) {
      if (mounted) setState(() => _showHeart = false);
    });
  }

  void _handleLike({bool triggerHaptic = true, bool ensureSelected = false}) {
    if (ensureSelected && widget.post.myReaction == true) return;
    if (triggerHaptic) {
      final UiSettingsState settings = ref.read(uiSettingsProvider);
      if (settings.haptics) HapticService.reaction();
    }
    if (widget.onLike != null) {
      widget.onLike!();
    } else {
      ref
          .read(niosgramProvider.notifier)
          .reactPost(widget.post.id, true, ensureSelected: ensureSelected)
          .then((_) {
            if (mounted) widget.onChanged?.call();
          });
    }
  }

  void _handleDislike() {
    final UiSettingsState settings = ref.read(uiSettingsProvider);
    if (settings.haptics) HapticService.reaction();
    if (widget.onDislike != null) {
      widget.onDislike!();
      return;
    }
    final notifier = ref.read(niosgramProvider.notifier);
    final postId = widget.post.id;
    AppToast.showAction(
      context,
      message: context.l10n.niosgramPostHidden,
      actionLabel: context.l10n.chatAiUndo,
      onAction: () => notifier.undoHidePost(postId),
      duration: const Duration(seconds: 5),
    );
    notifier.hidePost(widget.post);
  }

  void _handleComment() {
    if (widget.onComment != null) {
      widget.onComment!();
    } else {
      context.push('/niosgram/post/${widget.post.id}/comments');
    }
  }

  Future<void> _handleShare() async {
    final UiSettingsState settings = ref.read(uiSettingsProvider);
    if (settings.haptics) HapticService.tap();
    if (widget.onShare != null) {
      widget.onShare!();
      return;
    }
    final account = ref.read(authProvider).session;
    final choice = await AppModal.showSheet<int>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.forum_outlined),
              title: Text(context.l10n.niosgramSendToChat),
              onTap: () => Navigator.pop(sheetContext, 1),
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded),
              title: Text(context.l10n.niosgramCopyLink),
              onTap: () => Navigator.pop(sheetContext, 2),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(context.l10n.niosgramShareExternal),
              onTap: () => Navigator.pop(sheetContext, 3),
            ),
          ],
        ),
      ),
    );
    if (!mounted ||
        ref.read(authProvider.notifier).isLoggingOut ||
        ref.read(authProvider).session?.userId != account?.userId ||
        ref.read(authProvider).session?.accessToken != account?.accessToken) {
      return;
    }
    final link = niosgramPostShareUrl(widget.post.id);
    if (choice == 1) {
      await _sendToChat(link);
    } else if (choice == 2) {
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) AppToast.showInfo(context, context.l10n.niosgramCopied);
    } else if (choice == 3) {
      await SharePlus.instance.share(ShareParams(text: link));
    }
  }

  Future<void> _sendToChat(String link) async {
    final session = ref.read(authProvider).session;
    bool active() =>
        mounted &&
        !ref.read(authProvider.notifier).isLoggingOut &&
        ref.read(authProvider).session?.userId == session?.userId &&
        ref.read(authProvider).session?.accessToken == session?.accessToken;
    if (session == null || !active()) return;
    try {
      final chats = (await ref.read(
        chatsProvider.future,
      )).where((chat) => !chat.isBlocked && !chat.topicClosed).toList();
      if (!mounted || !active()) return;
      if (chats.isEmpty) {
        AppToast.showInfo(context, context.l10n.niosgramNoChats);
        return;
      }
      final target = await AppModal.showSheet<ApiChatSummary>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.6,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    context.l10n.chatForwardTo,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: chats.length,
                    itemBuilder: (_, index) {
                      final chat = chats[index];
                      return ListTile(
                        leading: PulseAvatar(
                          name: chat.name,
                          avatarUrl: chat.avatarUrl,
                          radius: 20,
                        ),
                        title: Text(
                          chat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => Navigator.pop(sheetContext, chat),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (!mounted || !active() || target == null) return;
      final lease = ref.listenManual(
        chatMessagesProvider(target.id),
        (_, _) {},
      );
      try {
        await ref.read(chatMessagesProvider(target.id).future);
        if (!mounted || !active()) return;
        var saved = false;
        await ref
            .read(chatMessagesProvider(target.id).notifier)
            .send(link, requestAi: false, onLocalSaved: () => saved = true);
        if (!mounted || !active()) return;
        if (!saved) throw StateError('POST_LINK_NOT_SAVED');
        AppToast.showSuccess(context, context.l10n.niosgramLinkAddedToChat);
      } finally {
        lease.close();
      }
    } catch (_) {
      if (mounted && active()) {
        AppToast.showError(context, context.l10n.niosgramSendLinkFailed);
      }
    }
  }

  Future<void> _handleBookmark() async {
    final UiSettingsState settings = ref.read(uiSettingsProvider);
    if (settings.haptics) HapticService.tap();
    if (widget.onBookmark != null) {
      setState(() => _isBookmarked = !_isBookmarked);
      widget.onBookmark!(_isBookmarked);
      return;
    }
    try {
      await ref.read(niosgramSavedProvider.notifier).toggle(widget.post);
    } catch (_) {
      if (mounted) AppToast.showError(context, context.l10n.niosgramSaveFailed);
    }
  }

  void _handleAuthorTap() {
    if (widget.onAuthorTap != null) {
      widget.onAuthorTap!();
    } else {
      context.push('/profile/${widget.post.author.username}');
    }
  }

  void _handleMediaTap() {
    if (widget.onMediaTap != null) {
      widget.onMediaTap!();
    } else {
      final List<String> list = widget.post.mediaUrls.isNotEmpty
          ? widget.post.mediaUrls
          : (widget.post.mediaUrl != null && widget.post.mediaUrl!.isNotEmpty
                ? <String>[widget.post.mediaUrl!]
                : const <String>[]);
      if (list.isNotEmpty) {
        _openFullScreen(
          context,
          ApiConstants.resolve(list.first),
          widget.post.id,
        );
      }
    }
  }

  Widget _buildPostContent(BuildContext context, NgPost post) {
    final collapsible =
        post.content.length > 400 || '\n'.allMatches(post.content).length > 6;
    final TextScaler textScaler = MediaQuery.textScalerOf(context);
    final bool cacheHit =
        _cachedMarkdownWidget != null &&
        _cachedMarkdownText == post.content &&
        identical(_cachedMarkdownStyle, _markdownStyle) &&
        _cachedTextScaler == textScaler;
    final Widget markdown = cacheHit
        ? _cachedMarkdownWidget!
        : (_cachedMarkdownWidget = MarkdownBody(
            data: post.content,
            inlineSyntaxes: _inlineSyntaxes,
            builders: _markdownBuilders,
            // Cached in didChangeDependencies: fromTheme() builds dozens of styles.
            styleSheet: _markdownStyle,
            onTapLink: (text, href, title) {
              if (!mounted || href == null) return;
              AppUrlLauncher.openUrl(this.context, href);
            },
          ));
    if (!cacheHit) {
      _cachedMarkdownText = post.content;
      _cachedMarkdownStyle = _markdownStyle;
      _cachedTextScaler = textScaler;
    }
    final body = GestureDetector(
      key: ValueKey('niosgram_post_content_${post.id}'),
      behavior: HitTestBehavior.opaque,
      onDoubleTap: _onDoubleTapLike,
      child: SizedBox(width: double.infinity, child: markdown),
    );
    if (!collapsible) return body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: context.reduceMotion ? Duration.zero : M3Durations.medium1,
          curve: M3SpringCurves.expressiveDecel,
          alignment: Alignment.topCenter,
          child: _contentExpanded
              ? body
              : SizedBox(
                  height: 210,
                  child: Stack(
                    children: <Widget>[
                      ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minHeight: 0,
                          maxHeight: double.infinity,
                          child: body,
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 36,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: <Color>[
                                  Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerLow
                                      .withValues(alpha: 0.0),
                                  Theme.of(
                                    context,
                                  ).colorScheme.surfaceContainerLow,
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            visualDensity: VisualDensity.compact,
          ),
          onPressed: () => setState(() => _contentExpanded = !_contentExpanded),
          child: Text(
            _contentExpanded
                ? context.l10n.niosgramReadLess
                : context.l10n.niosgramReadMore,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(
      niosgramSavedIdsProvider.select((ids) => ids.contains(widget.post.id)),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isOwn = ref.watch(
      authProvider.select(
        (a) => (a.profile?.id ?? a.session?.userId) == widget.post.author.id,
      ),
    );
    final NgPost post = widget.post;
    final List<String> effectiveMediaUrls = post.mediaUrls.isNotEmpty
        ? post.mediaUrls
        : (post.mediaUrl != null && post.mediaUrl!.isNotEmpty
              ? <String>[post.mediaUrl!]
              : const <String>[]);
    final List<ApiBadge> statusBadges = <ApiBadge>[];
    bool hasNonStatusBadge = false;
    for (final ApiBadge badge in post.author.badges) {
      if (BadgeResolver.isStatusBadge(badge)) {
        if (statusBadges.length < 2) statusBadges.add(badge);
      } else {
        hasNonStatusBadge = true;
      }
    }

    return RepaintBoundary(
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: scheme.surfaceContainerLow,
        clipBehavior: Clip.none,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(28),
        ),
        child: Stack(
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // ── Header ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      GestureDetector(
                        onTap: _handleAuthorTap,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            PulseAvatar(
                              name: post.author.displayName,
                              avatarUrl: post.author.avatarUrl,
                              radius: 20,
                            ),
                            if (hasNonStatusBadge)
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: BadgeChip(
                                  id: post.author.badges.first.id,
                                  name: post.author.badges.first.name,
                                  icon: post.author.badges.first.icon,
                                  color: post.author.badges.first.color,
                                  mode: BadgeDisplayMode.avatarBadge,
                                  interactive: false,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: _handleAuthorTap,
                          behavior: HitTestBehavior.opaque,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              // Display Name + Status Badges (Verified, Founder, Admin)
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      post.author.displayName.isNotEmpty
                                          ? post.author.displayName
                                          : post.author.username,
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: scheme.onSurface,
                                        letterSpacing: -0.2,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (statusBadges.isNotEmpty) ...<Widget>[
                                    const SizedBox(width: 4),
                                    Flexible(
                                      fit: FlexFit.loose,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: statusBadges
                                              .map(
                                                (ApiBadge b) => Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        left: 2,
                                                      ),
                                                  child: BadgeChip(
                                                    id: b.id,
                                                    name: b.name,
                                                    icon: b.icon,
                                                    color: b.color,
                                                    mode: BadgeDisplayMode
                                                        .statusIcon,
                                                    interactive: false,
                                                  ),
                                                ),
                                              )
                                              .toList(growable: false),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              // Handle + Dot + Relative Time Badge (Overflow-safe inline text)
                              Text.rich(
                                TextSpan(
                                  children: <InlineSpan>[
                                    TextSpan(
                                      text: '@${post.author.username}',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                    TextSpan(
                                      text: '  •  ',
                                      style: TextStyle(
                                        color: scheme.outlineVariant,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    TextSpan(
                                      text: formatRelativeTime(post.createdAt),
                                      style: textTheme.labelSmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                      _PostMenu(
                        post: post,
                        isOwn: isOwn,
                        onChanged: widget.onChanged,
                        onDeleted: widget.onDeleted,
                        isBookmarked: widget.onBookmark == null
                            ? saved
                            : _isBookmarked,
                        onBookmark: _handleBookmark,
                        onNotInterested: _handleDislike,
                      ),
                    ],
                  ),
                ),

                // ── Content ─────────────────────────────────────────
                if (post.content.isNotEmpty)
                  Padding(
                    key: ValueKey('niosgram_post_content_frame_${post.id}'),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildPostContent(context, post),
                    ),
                  ),

                if (post.poll != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: FeedPollCard(postId: post.id, poll: post.poll!),
                  ),
                // ── Media Viewport ──────────────────────────────────
                if (effectiveMediaUrls.isNotEmpty)
                  _PostMediaViewport(
                    post: post,
                    mediaUrls: effectiveMediaUrls,
                    onDoubleTapLike: _onDoubleTapLike,
                    onMediaTap: _handleMediaTap,
                  ),

                // ── Action bar ──────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: <Widget>[
                      _ActionChip(
                        label: context.l10n.niosgramLikeAction,
                        icon: AppSymbols.favorite,
                        activeIcon: AppSymbols.favorite,
                        count: post.likesCount,
                        active: post.myReaction == true,
                        activeColor: scheme.error,
                        celebrateOnActivate: true,
                        onTap: _handleLike,
                        scheme: scheme,
                      ),
                      _ActionChip(
                        label: context.l10n.niosgramCommentAction,
                        icon: Icons.chat_bubble_outline_rounded,
                        activeIcon: Icons.chat_bubble_rounded,
                        count: post.commentsCount,
                        active: false,
                        activeColor: scheme.primary,
                        onTap: _handleComment,
                        scheme: scheme,
                      ),
                      _ActionChip(
                        label: context.l10n.niosgramShareAction,
                        icon: Icons.share_outlined,
                        activeIcon: Icons.share_rounded,
                        count: 0,
                        active: false,
                        activeColor: scheme.onSurfaceVariant,
                        onTap: _handleShare,
                        scheme: scheme,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_showHeart)
              Positioned.fill(
                child: Center(
                  child: FadeTransition(
                    opacity: _heartOpacity,
                    child: ScaleTransition(
                      scale: _heartScale,
                      child: Icon(
                        Icons.favorite_rounded,
                        color: scheme.error,
                        size: 100,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _postMediaHeroTag(int postId, int index) =>
    'post_media_${postId}_$index';

void _openFullScreen(
  BuildContext context,
  String url,
  int postId, {
  int index = 0,
}) {
  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      barrierLabel: context.l10n.semanticsClose,
      transitionDuration: M3Durations.effectsSlow,
      reverseTransitionDuration: M3Durations.effectsDefault,
      pageBuilder: (_, _, _) =>
          _FullScreenImage(url: url, heroTag: _postMediaHeroTag(postId, index)),
      transitionsBuilder: (_, Animation<double> a1, _, Widget child) {
        return FadeTransition(
          opacity: a1.drive(CurveTween(curve: M3SpringCurves.effectsSlow)),
          child: child,
        );
      },
    ),
  );
}

String niosgramPostShareUrl(int postId) =>
    '${AppUrlLauncher.webOrigin}/web/#/niosgram/post/$postId';

final RegExp _feedVideoExtRegex = RegExp(r'\.(mp4|webm|mov|mkv|avi|3gp)$');

bool _isFeedVideo(String url, NgPost post, int index) {
  final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
  return _feedVideoExtRegex.hasMatch(path) || (index == 0 && post.isVideo);
}

Widget _feedVideoTile(BuildContext context, String url) {
  final scheme = Theme.of(context).colorScheme;
  return Material(
    color: scheme.surfaceContainerHighest,
    child: InkWell(
      onTap: () => pushAppRoute<void>(
        context,
        Uri(
          path: '/niosgram/video',
          queryParameters: <String, String>{'url': url},
        ).toString(),
        fallback: (_) => NiosgramVideoScreen(url: url),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.play_circle_outline_rounded,
              size: 52,
              color: scheme.primary,
            ),
            const SizedBox(height: 8),
            Text(context.l10n.niosgramPlayVideo),
          ],
        ),
      ),
    ),
  );
}

Widget _feedImage(BuildContext context, String url) {
  final scheme = Theme.of(context).colorScheme;
  final provider = CachedNetworkImageProvider(ApiConstants.resolve(url));
  return Image(
    image: ResizeImage(
      provider,
      width: 900,
      height: 900,
      policy: ResizeImagePolicy.fit,
    ),
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    frameBuilder: (context, child, frame, _) =>
        frame == null ? _MediaPlaceholderShimmer(scheme: scheme) : child,
    errorBuilder: (_, _, _) => _MediaErrorPlaceholder(scheme: scheme),
  );
}

