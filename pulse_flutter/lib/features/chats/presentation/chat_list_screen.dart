import 'package:pulse_flutter/widgets/app_refresh_indicator.dart';
import 'package:pulse_flutter/providers/encrypted_draft_sync_provider.dart';
import 'package:pulse_flutter/providers/chat_productivity_provider.dart';
import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/core/platform/client_capabilities.dart';
import 'package:pulse_flutter/core/storage/encrypted_message_cache.dart';
import 'package:pulse_flutter/core/storage/chat_cache_purge.dart';
import 'package:pulse_flutter/widgets/chat/chat_peek_preview_dialog.dart';
import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:pulse_flutter/models/live_location.dart';
import 'package:pulse_flutter/widgets/chat/ordinary_e2ee_notice.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:pulse_flutter/core/utils/draft_storage.dart';
import 'package:pulse_flutter/core/utils/message_preview_text.dart';
import 'package:pulse_flutter/providers/secret_chat_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/identity/nios_mark.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/utils/datetime_helpers.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/desktop_chat_provider.dart';
import 'package:pulse_flutter/providers/typing_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:pulse_flutter/features/chats/presentation/widgets/chat_tile/chat_tile.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/shared/widgets/pulse_skeleton.dart';
import 'package:pulse_flutter/providers/chat_filter_provider.dart';
import 'package:pulse_flutter/widgets/chat/chat_filter_bar.dart';
import 'package:pulse_flutter/widgets/chat/chat_list_header.dart';
import 'package:pulse_flutter/widgets/chat/inbox_compose_button.dart';
import 'package:pulse_flutter/widgets/chat/reorder_slide.dart';
import 'package:pulse_flutter/widgets/chat/swipe_action_row.dart';
import 'package:pulse_flutter/providers/chat_list_fab_provider.dart';
import 'package:pulse_flutter/providers/chat_list_scroll_provider.dart';
import 'package:pulse_flutter/features/chats/presentation/compose_action_sheet.dart';
import 'package:pulse_flutter/features/chats/application/inbox_rows.dart';
import 'package:pulse_flutter/features/chats/application/inbox_search_controller.dart';
import 'package:pulse_flutter/features/chats/presentation/inbox_search_results.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/chat/chat_actions_modal.dart';
import 'package:pulse_flutter/providers/chat_muted_provider.dart';
import 'package:pulse_flutter/features/chats/application/inbox_selection_controller.dart';
import 'package:pulse_flutter/models/chat_productivity.dart';
import 'package:pulse_flutter/widgets/common/app_action_menu_item.dart';
import 'package:pulse_flutter/widgets/motion/m3_entrance.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/widgets/motion/m3_animated_badge.dart';
import 'package:pulse_flutter/widgets/motion/m3_morphing_icon.dart';


part 'widgets/chat_list/chat_list_helpers.dart';
part 'widgets/chat_list/chat_list_actions.dart';

class ChatListScreen extends ConsumerStatefulWidget {
  const ChatListScreen({super.key});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen>
    with SingleTickerProviderStateMixin {
  static final RegExp _forwardedPattern = RegExp(r'^_fwd from\s+(.+?):');

  @override
  void initState() {
    super.initState();
    _filterTransition = AnimationController(
      vsync: this,
      duration: M3Durations.medium4,
      value: 1.0,
    );
    _filterFade = _filterTransition.drive(
      CurveTween(curve: M3SpringCurves.effectsFast),
    );
    ref.listenManual(authProvider.select((s) => s.session?.userId), (
      before,
      after,
    ) {
      if (before != after) _previewFormatter.clear();
    });
    ref.listenManual(chatListScrollToTopProvider, (_, _) => _scrollToTop());
    // A picked chat that left the list (deleted, left on another device)
    // leaves the selection too.
    ref.listenManual(visibleChatsProvider, (_, next) {
      final List<ApiChatSummary>? chats = next.value;
      if (chats == null) return;
      // The archive closes with its last chat, so a chat archived later does
      // not reopen it.
      if (mounted &&
          _archiveOpen &&
          !chats.any((ApiChatSummary chat) => chat.isArchived)) {
        setState(() => _archiveOpen = false);
      }
      if (ref.read(inboxSelectionProvider).isEmpty) return;
      ref.read(inboxSelectionProvider.notifier).retainAll(<int>{
        for (final ApiChatSummary chat in chats) chat.id,
      });
    });
    ref.listenManual(
      inboxSearchProvider.select((InboxSearchState s) => s.hasQuery),
      (_, _) {
        // Results and the chat list are different content: start at the top,
        // once the new slivers are laid out.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scrollController.hasClients) {
            _scrollController.jumpTo(0);
          }
        });
      },
    );
    // Another filter or folder replaces the list in place: the rows fade and
    // slide in together instead of snapping.
    ref.listenManual(chatFilterProvider, (
      ChatFilter? before,
      ChatFilter after,
    ) {
      _announceFilterChange(before == null ? 1 : after.index - before.index);
    });
    ref.listenManual<String?>(selectedChatFolderProvider, (
      String? before,
      String? after,
    ) {
      if (before == after) return;
      _announceFilterChange(after == null ? -1 : 1);
    });
    // The provider already fetches on first build and WebSocket push keeps data fresh.
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read once here: the provider listeners above must not touch an inherited
    // widget while another element is building.
    _reduceMotion = context.reduceMotion;
    if (_reduceMotion) _filterTransition.value = 1.0;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _filterTransition.dispose();
    _cursorMenuChat.dispose();
    super.dispose();
  }

  final ScrollController _scrollController = ScrollController();

  /// Cross-fade of the list when the filter (or the folder) swaps the rows.
  ///
  /// The timeline is owned here, not by a row: a row that is built later — for
  /// example after scrolling away and back — reads the current value instead
  /// of replaying the entrance.
  late final AnimationController _filterTransition;
  late final Animation<double> _filterFade;

  /// +1 when the new scope sits later in the rail, -1 when it sits earlier:
  /// the rows slide in from that side of travel.
  int _filterDirection = 1;
  bool _reduceMotion = false;

  // One menu anchor serves every row: a right click opens it at the pointer
  // with the actions of the chat under it.
  final MenuController _cursorMenu = MenuController();
  final GlobalKey _cursorMenuKey = GlobalKey(debugLabel: 'inbox-cursor-menu');
  final ValueNotifier<ApiChatSummary?> _cursorMenuChat =
      ValueNotifier<ApiChatSummary?>(null);

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition position = _scrollController.position;
    if (position.pixels <= 0) return;
    if (context.reduceMotion) {
      position.jumpTo(0);
      return;
    }
    // A long list is not replayed row by row: jump close, then glide home.
    final double near = position.viewportDimension * 1.5;
    if (position.pixels > near) position.jumpTo(near);
    unawaited(
      position.animateTo(
        0,
        duration: M3Durations.medium2,
        curve: M3SpringCurves.expressiveDecel,
      ),
    );
  }

  /// Restarts the row cross-fade after a filter or folder change.
  ///
  /// [direction] is +1 when the new scope sits later in the rail and -1 when it
  /// sits earlier. Under reduced motion the list is replaced in place.
  void _announceFilterChange(int direction) {
    _filterDirection = direction >= 0 ? 1 : -1;
    if (!mounted || _reduceMotion) {
      _filterTransition.value = 1.0;
      return;
    }
    _filterTransition.forward(from: 0.0);
  }

  final _previewFormatter = MessagePreviewFormatter();
  bool _retrying = false;
  final Set<int> _markingRead = {};

  /// The list shows the archive instead of the inbox.
  bool _archiveOpen = false;

  /// Rows of the last scope the list rendered, with their id→slot map.
  ///
  /// A rebuild that leaves the chat snapshot, the filter, the folder and the
  /// archive alone reuses them instead of walking every chat again; the
  /// delegate's child lookup then costs nothing.
  final InboxRowsCache _inboxRows = InboxRowsCache();

  Future<void> _retryChats() async {
    if (_retrying) return;
    setState(() => _retrying = true);
    try {
      await ref.read(chatsProvider.notifier).refreshOrThrow();
    } catch (_) {
      if (mounted) {
        AppToast.showError(
          context,
          context.l10n.inboxRefreshFailed,
          onRetry: _retryChats,
        );
      }
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _markRead(ApiChatSummary chat) async {
    if (!_markingRead.add(chat.id)) return;
    try {
      if (chat.isSecret) {
        // Secret receipts go through the chat's own engine.
        await ref
            .read(chatMessagesProvider(chat.id).notifier)
            .markRead(reportFailure: true);
      } else {
        await ref.read(chatsProvider.notifier).markReadFromInbox(chat.id);
      }
    } catch (error) {
      if (mounted) {
        AppToast.showError(context, error, onRetry: () => _markRead(chat));
      }
    } finally {
      _markingRead.remove(chat.id);
    }
  }

  void _resetInboxFilters() {
    if (ref.read(uiSettingsProvider).haptics) HapticService.tap();
    ref.read(chatFilterProvider.notifier).updateFilter(ChatFilter.all);
    ref.read(selectedChatFolderProvider.notifier).select(null);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(encryptedDraftSyncProvider);
    final bool compact = ref.watch(
      uiSettingsProvider.select((s) => s.compactMode),
    );
    final bool isAuthenticated = ref.watch(
      authProvider.select((s) => s.isAuthenticated),
    );
    // Presence is watched by each row: an online/offline push must not rebuild
    // the whole list.
    final AsyncValue<List<ApiChatSummary>> chatsAsync = ref
        .watch(visibleChatsProvider.select(_PresenceBlindChats.new))
        .chats;
    final filter = ref.watch(chatFilterProvider);
    final browserWorkspace = ref
        .watch(clientCapabilitiesProvider)
        .browserWorkspace;
    final int? desktopChatId = browserWorkspace
        ? int.tryParse(
            GoRouterState.of(context).uri.queryParameters['chat'] ?? '',
          )
        : ref.watch(desktopSelectedChatProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // With a query typed into the header, results replace the chat list.
    final bool searching = ref.watch(
      inboxSearchProvider.select((InboxSearchState s) => s.hasQuery),
    );
    final bool selecting = ref.watch(
      inboxSelectionProvider.select((Set<int> s) => s.isNotEmpty),
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        // Bound only while picking or inside the archive, so Escape is not
        // swallowed otherwise.
        if (selecting)
          const SingleActivator(LogicalKeyboardKey.escape): _endSelection
        else if (_archiveOpen)
          const SingleActivator(LogicalKeyboardKey.escape): _toggleArchiveView,
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            ref.read(inboxSearchProvider.notifier).open(),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            ref.read(inboxSearchProvider.notifier).open(),
      },
      child: Focus(
        child: Scaffold(
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(
              ChatListHeader.heightFor(context, compact: compact),
            ),
            child: ChatListHeader(
              selectionBar: InboxSelectionBar(
                onMarkRead: _markSelectedRead,
                onToggleMute: _toggleSelectedMute,
                onDelete: _deleteSelected,
              ),
            ),
          ),
          backgroundColor: Colors.transparent,
          // The list is the builder's child: opening the menu for another
          // chat rebuilds the anchor, not the rows.
          body: ValueListenableBuilder<ApiChatSummary?>(
            valueListenable: _cursorMenuChat,
            builder: _buildCursorMenu,
            child: AppRefreshIndicator(
              onRefresh: () async {
                if (ref.read(uiSettingsProvider).haptics) {
                  HapticService.confirm();
                }
                await _retryChats();
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleScrollNotification,
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: <Widget>[
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          // 8 dp around the 48 dp rail; its pills start on
                          // the 16 dp column of the header title.
                          const SizedBox(height: 8),
                          RepaintBoundary(
                            child: ChatFilterBar(compact: compact),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                    if (searching)
                      const InboxSearchResults()
                    else ...<Widget>[
                      const SliverToBoxAdapter(child: OrdinaryE2eeNotice()),
                      ..._buildChatSlivers(
                        isAuthenticated,
                        chatsAsync,
                        compact,
                        scheme,
                        filter,
                        desktopChatId,
                      ),
                    ],
                    const _ComposerClearance(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCursorMenu(
    BuildContext context,
    ApiChatSummary? chat,
    Widget? list,
  ) {
    return MenuAnchor(
      key: _cursorMenuKey,
      controller: _cursorMenu,
      menuChildren: chat == null
          ? const <Widget>[]
          : _cursorMenuItems(context, chat),
      child: list,
    );
  }

  /// The same actions as the long-press sheet, in the same order.
  List<Widget> _cursorMenuItems(BuildContext context, ApiChatSummary chat) {
    final bool muted = ref.read(chatMutedProvider(chat.id)).value ?? false;
    final List<ChatActionDescriptor> rows = ChatActionsModal.actionsFor(
      context,
      chat: chat,
      isMuted: muted,
    );
    return <Widget>[
      for (final (int index, ChatActionDescriptor row)
          in rows.indexed) ...<Widget>[
        if (row.isDestructive) const Divider(height: 8),
        // The menu is mounted anew on every opening, so the rows rise into
        // place one after another each time.
        M3Entrance(
          key: ValueKey<String>('chat-cursor-menu-${row.result.name}'),
          delay: Duration(milliseconds: 20 * index),
          offsetY: 6,
          child: AppActionMenuItem(
            label: row.label,
            icon: row.icon,
            isDisabled: !row.enabled,
            isDestructive: row.isDestructive,
            onPressed: () => unawaited(_runChatAction(chat, row.result)),
          ).toMenuItem(context),
        ),
      ],
    ];
  }

  /// Opens the menu of [chat] at [globalPosition]. Returns `false` when the
  /// anchor is not laid out yet, so the caller can fall back to the sheet.
  bool _openCursorMenu(ApiChatSummary chat, Offset globalPosition) {
    final RenderObject? box = _cursorMenuKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    _cursorMenuChat.value = chat;
    _cursorMenu.open(position: box.globalToLocal(globalPosition));
    return true;
  }

  double _scrollDistance = 0.0;
  static const double _kScrollHysteresis = 28.0;

  bool _handleScrollNotification(ScrollNotification notification) {
    // The cursor menu belongs to a row that is about to move away.
    if (notification is ScrollStartNotification && _cursorMenu.isOpen) {
      _cursorMenu.close();
    }
    // Only the inbox list itself drives the header scrim; nested or
    // horizontal scrollables (the filter rail) must not raise it.
    if (notification.depth == 0 && notification.metrics.axis == Axis.vertical) {
      ref
          .read(chatListScrolledProvider.notifier)
          .setScrolled(
            notification.metrics.pixels > ChatListHeader.scrimOffset,
          );
    }
    if (notification.metrics.pixels <= 0) {
      ref.read(chatListFabVisibleProvider.notifier).show();
      _scrollDistance = 0.0;
      return false;
    }
    if (notification is ScrollUpdateNotification) {
      // Only a real drag moves the composer in and out. Ballistic updates —
      // flings and the overscroll bounce — flip their deltas back and forth
      // and used to flicker the scrim on the bounce.
      if (notification.dragDetails == null) return false;
      final double delta = notification.scrollDelta ?? 0.0;
      if (delta > 0) {
        // Scrolling downwards: hide FAB after exceeding threshold
        if (_scrollDistance < 0) _scrollDistance = 0;
        _scrollDistance += delta;
        if (_scrollDistance > _kScrollHysteresis) {
          ref.read(chatListFabVisibleProvider.notifier).hide();
        }
      } else if (delta < 0) {
        // Scrolling upwards: reveal FAB smoothly after threshold
        if (_scrollDistance > 0) _scrollDistance = 0;
        _scrollDistance += delta;
        if (_scrollDistance < -_kScrollHysteresis) {
          ref.read(chatListFabVisibleProvider.notifier).show();
        }
      }
    } else if (notification is ScrollEndNotification) {
      _scrollDistance = 0.0;
    }
    return false;
  }

  Widget _savedShortcut(ColorScheme scheme, bool compact) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
    sliver: SliverToBoxAdapter(
      child: ChatTile(
        key: const ValueKey('saved-chat-shortcut'),
        title: context.l10n.savedMessagesTitle,
        subtitle: context.l10n.savedMessagesSubtitle,
        formattedTime: '',
        unreadCount: 0,
        avatarText: context.l10n.savedMessagesTitle,
        avatarColor: scheme.primaryContainer,
        isSaved: true,
        compact: compact,
        borderRadius: BorderRadius.circular(24),
        onTap: () => openSavedMessages(context, ref),
      ),
    ),
  );

  List<Widget> _buildChatSlivers(
    bool isAuthenticated,
    AsyncValue<List<ApiChatSummary>> chatsAsync,
    bool compact,
    ColorScheme scheme,
    ChatFilter filter,
    int? desktopChatId,
  ) {
    if (!isAuthenticated) {
      return <Widget>[
        SliverFillRemaining(
          child: EmptyStateWidget(
            title: context.l10n.chatListNotAuthenticated,
            icon: Icons.lock_outline_rounded,
          ),
        ),
      ];
    }

    final List<ApiChatSummary>? cachedChats = chatsAsync.asData?.value;
    if (cachedChats != null && cachedChats.isNotEmpty) {
      return _buildChatItemsSlivers(
        chats: cachedChats,
        compact: compact,
        scheme: scheme,
        filter: filter,
        desktopChatId: desktopChatId,
      );
    }

    return chatsAsync.when(
      data: (List<ApiChatSummary> chats) => _buildChatItemsSlivers(
        chats: chats,
        compact: compact,
        scheme: scheme,
        filter: filter,
        desktopChatId: desktopChatId,
      ),
      loading: () => <Widget>[
        if (filter == ChatFilter.all &&
            ref.watch(selectedChatFolderProvider) == null)
          _savedShortcut(scheme, compact),
        SliverFillRemaining(
          child: ChatListSkeleton(outerInset: 0, compact: compact),
        ),
      ],
      error: (Object error, StackTrace stack) => <Widget>[
        if (filter == ChatFilter.all &&
            ref.watch(selectedChatFolderProvider) == null)
          _savedShortcut(scheme, compact),
        SliverFillRemaining(
          child: EmptyStateWidget(
            title: context.l10n.inboxRefreshFailed,
            actionLabel: context.l10n.commonRetry,
            onAction: _retryChats,
            isBusy: _retrying,
            icon: Icons.error_outline_rounded,
          ),
        ),
      ],
    );
  }

  List<Widget> _buildChatItemsSlivers({
    required List<ApiChatSummary> chats,
    required bool compact,
    required ColorScheme scheme,
    required ChatFilter filter,
    required int? desktopChatId,
  }) {
    final List<ChatFolder> folders =
        ref.watch(chatFoldersProvider).value ?? const <ChatFolder>[];
    final String? selected = ref.watch(selectedChatFolderProvider);
    final ChatFolder? folder = folders
        .where((ChatFolder f) => f.id == selected)
        .firstOrNull;
    // The rows and their id→slot map are memoized on the scope below, so a
    // rebuild for any other reason reuses them instead of walking every chat.
    final InboxRows rows = _inboxRows.resolve(
      chats: chats,
      filter: filter,
      folder: folder,
      archiveOpen: _archiveOpen,
    );
    final bool hasActiveFolder = folder != null;
    final bool canResetFilters = filter != ChatFilter.all || hasActiveFolder;
    // Each row watches its own pick; the list only follows the mode itself.
    final bool selecting = ref.watch(
      inboxSelectionProvider.select((Set<int> s) => s.isNotEmpty),
    );

    final bool mainInbox =
        !rows.isArchive && !hasActiveFolder && filter == ChatFilter.all;
    // The self-chat leads the main inbox when it is there at all.
    final bool showSavedShortcut = mainInbox && !rows.hasSaved;
    // The archive is entered from the main inbox and left from its own top.
    final Widget? archiveRow =
        rows.archived.isNotEmpty && (mainInbox || rows.isArchive)
        ? _archiveRow(rows, rows.isArchive, compact)
        : null;

    if (rows.isEmpty) {
      // An account without chats gets a way forward; an empty filter only
      // offers the way back to every chat.
      final bool noChatsAtAll = !canResetFilters;
      return <Widget>[
        ?archiveRow,
        if (showSavedShortcut) _savedShortcut(scheme, compact),
        SliverFillRemaining(
          // A filter that matched nothing fades in like the rows do.
          child: FadeTransition(
            opacity: _filterFade,
            child: EmptyStateWidget(
              // A filter that matched nothing is a passing state and gets the
              // quiet variant; the full-size one is for an account without chats.
              compact: !noChatsAtAll,
              title: noChatsAtAll
                  ? context.l10n.inboxEmptyTitle
                  : filter == ChatFilter.unread
                  ? context.l10n.inboxNoUnread
                  : context.l10n.inboxCategoryEmpty,
              subtitle: noChatsAtAll
                  ? context.l10n.inboxEmptyHint
                  : context.l10n.inboxFilterResetHint,
              actionLabel: noChatsAtAll
                  ? context.l10n.inboxComposeTitle
                  : context.l10n.inboxResetFilters,
              onAction: noChatsAtAll
                  ? () => openComposeActions(context)
                  : _resetInboxFilters,
              icon: noChatsAtAll
                  ? Icons.forum_outlined
                  : filter == ChatFilter.unread
                  ? Icons.mark_chat_read_outlined
                  : Icons.filter_list_off_rounded,
            ),
          ),
        ),
      ];
    }

    return <Widget>[
      ?archiveRow,
      if (showSavedShortcut) _savedShortcut(scheme, compact),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (BuildContext context, int index) {
              final ApiChatSummary chat = rows[index];
              final bool isFeatured = chat.isSaved || chat.isPinned;
              final bool prevFeatured =
                  index > 0 && (rows[index - 1].isSaved || rows[index - 1].isPinned);
              final bool nextFeatured =
                  index < rows.length - 1 &&
                  (rows[index + 1].isSaved || rows[index + 1].isPinned);

              final bool isGroupTop =
                  index == 0 || (isFeatured != prevFeatured);
              final bool isGroupBottom =
                  index == rows.length - 1 || (isFeatured != nextFeatured);

              final BorderRadius rowRadius = BorderRadius.vertical(
                top: Radius.circular(isGroupTop ? 24 : 5),
                bottom: Radius.circular(isGroupBottom ? 24 : 5),
              );
              final double bottomGap = index == rows.length - 1
                  ? 0
                  : isGroupBottom
                  ? 10
                  : 2;

              final Widget item = SwipeActionRow(
                key: ValueKey<String>('chat_${chat.id}'),
                // Rows do not travel while chats are being picked.
                enabled: !selecting,
                // 35% (~119 dp on a 340 dp row) leaves room for the whole
                // label; 40% used to trigger on a clipped label.
                threshold: 0.35,
                onArmed: () {
                  if (ref.read(uiSettingsProvider).haptics) {
                    HapticService.selection();
                  }
                },
                // Towards the end edge: read. A chat with nothing to read is
                // marked unread instead when the server keeps that mark;
                // otherwise the row does not travel.
                background: _SwipeBackdrop(
                  icon: chat.hasUnread
                      ? Icons.done_all_rounded
                      : Icons.mark_chat_unread_outlined,
                  label: chat.hasUnread
                      ? context.l10n.deliveryRead
                      : context.l10n.inboxSwipeUnread,
                  borderRadius: rowRadius,
                ),
                onTriggered: chat.hasUnread
                    ? () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        unawaited(_markRead(chat));
                      }
                    : chat.hasInboxState
                    ? () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        unawaited(
                          _setInboxState(<ApiChatSummary>[chat], unread: true),
                        );
                      }
                    : null,
                // Towards the start edge: to the archive or back. Against a
                // server without the archive it mutes or unmutes, as before.
                // The saved chat has neither.
                endBackground: chat.hasInboxState
                    ? _SwipeBackdrop(
                        icon: chat.isArchived
                            ? Icons.unarchive_outlined
                            : Icons.archive_outlined,
                        label: chat.isArchived
                            ? context.l10n.inboxSwipeUnarchive
                            : context.l10n.inboxArchive,
                        atEnd: true,
                        borderRadius: rowRadius,
                      )
                    : _MuteSwipeBackdrop(
                        chatId: chat.id,
                        borderRadius: rowRadius,
                      ),
                onEndTriggered: chat.isSaved
                    ? null
                    : () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        unawaited(
                          chat.hasInboxState
                              ? _toggleArchive(chat)
                              : _toggleMute(chat),
                        );
                      },
                child: Consumer(
                  builder: (BuildContext context, WidgetRef ref, _) {
                    final int typingCount = chat.isSaved
                        ? 0
                        : ref.watch(
                            typingProvider(
                              chat.id,
                            ).select((TypingState s) => s.typingUserIds.length),
                          );
                    final bool isTyping = typingCount > 0;
                    String? draft;
                    if (chat.isSecret) {
                      ref.watch(secretChatRevisionProvider);
                      draft =
                          ref
                                  .watch(secretChatEngineProvider)
                                  ?.chat(chat.id)['draft']
                              as String?;
                    } else {
                      draft = ref.watch(
                        liveDraftMapProvider.select(
                          (value) => value.value?[chat.id],
                        ),
                      );
                    }
                    final hasDraft = draft?.trim().isNotEmpty == true;
                    final bool picked = ref.watch(
                      inboxSelectionProvider.select(
                        (Set<int> s) => s.contains(chat.id),
                      ),
                    );
                    return ChatTile(
                      title: chat.isSaved
                          ? context.l10n.savedMessagesTitle
                          : chat.name,
                      draftLabel: hasDraft && !isTyping
                          ? context.l10n.inboxDraftLabel
                          : null,
                      enableHaptics: ref.watch(
                        uiSettingsProvider.select((s) => s.haptics),
                      ),
                      // Typing is live and short-lived, so it wins over the
                      // draft and the last message.
                      subtitle: isTyping
                          ? (typingCount > 1
                                ? context.l10n.chatTypingMultiple
                                : context.l10n.chatTyping)
                          : hasDraft
                          ? messagePreviewText(draft!)
                          : _chatPreview(chat),
                      isTyping: isTyping,
                      formattedTime: formatRelativeTime(
                        chat.lastMessage?.sentAt ?? chat.lastActivity,
                        localeCode: context.l10n.localeName,
                      ),
                      deliveryIcon:
                          chat.lastMessage != null &&
                              chat.lastMessage!.senderId ==
                                  ref.read(authProvider).session?.userId
                          ? (chat.lastMessage!.isFailed
                                ? Icons.error_outline_rounded
                                : chat.lastMessage!.isSending ||
                                      chat.lastMessage!.id <= 0
                                ? Icons.schedule_rounded
                                : chat.lastMessage!.isRead
                                ? Icons.done_all_rounded
                                : Icons.done_rounded)
                          : null,
                      unreadCount: chat.unreadCount,
                      markedUnread: chat.markedUnread,
                      isPinned: chat.isPinned,
                      avatarText: chat.isSaved
                          ? context.l10n.savedMessagesTitle
                          : chat.name,
                      avatarUrl: chat.avatarUrl,
                      avatarColor: _avatarColor(chat.id, scheme),
                      subtitleIcon: hasDraft || isTyping
                          ? null
                          : _chatPreviewIcon(chat),
                      subtitlePrefix: hasDraft || isTyping
                          ? null
                          : _chatPreviewAuthor(chat),
                      compact: compact,
                      // Presence has its own subscription: the list snapshot
                      // this row was built from is blind to it.
                      isOnline:
                          !chat.isSaved &&
                          chat.chatType == 'direct' &&
                          ref.watch(chatOnlineProvider(chat.id)),
                      isSecret: chat.isSecret,
                      isSaved: chat.isSaved,
                      partnerBadges: chat.partnerBadges,
                      isMuted:
                          ref.watch(chatMutedProvider(chat.id)).value ?? false,
                      deliveryLabel:
                          chat.lastMessage?.senderId ==
                              ref.read(authProvider).session?.userId
                          ? chat.lastMessage?.isFailed == true
                                ? context.l10n.inboxSendFailed
                                : chat.lastMessage?.isSending == true ||
                                      (chat.lastMessage?.id ?? 1) <= 0
                                ? context.l10n.inboxWaitingToSend
                                : null
                          : null,
                      chatId: chat.id,
                      borderRadius: rowRadius,
                      keyMismatch: chat.keyMismatch,
                      isSelected: desktopChatId == chat.id,
                      isPicked: picked,
                      // Delete on a focused row asks before it removes.
                      onDeleteRequested: selecting
                          ? null
                          : () => unawaited(_leaveChat(context, chat)),
                      onTap: () {
                        if (selecting) {
                          _togglePick(chat.id);
                          return;
                        }
                        if (ref
                            .read(clientCapabilitiesProvider)
                            .browserWorkspace) {
                          context.go('/main/chats?chat=${chat.id}');
                        } else if (Breakpoints.twoPane(
                          MediaQuery.sizeOf(context),
                        )) {
                          ref
                              .read(desktopSelectedChatProvider.notifier)
                              .setSelectedChat(chat.id);
                        } else {
                          context.push('/chat/${chat.id}');
                        }
                      },
                      // While chats are being picked, any press on a row
                      // picks it; the menu returns when the mode ends.
                      onLongPress: () {
                        if (selecting) {
                          _togglePick(chat.id);
                        } else {
                          unawaited(_showChatContextMenu(context, chat));
                        }
                      },
                      onSecondaryTapDown: (Offset position) {
                        if (selecting) {
                          _togglePick(chat.id);
                        } else {
                          unawaited(
                            _showChatContextMenu(
                              context,
                              chat,
                              anchor: position,
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
              );

              return RepaintBoundary(
                key: ValueKey<int>(chat.id),
                child: _FilterRowTransition(
                  // Past the first rows the list is not staggered: they hold a
                  // constant timeline, so a long list pays nothing per row.
                  progress: index < _FilterRowTransition.staggeredRows
                      ? _filterTransition
                      : kAlwaysCompleteAnimation,
                  index: index,
                  direction: _filterDirection,
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottomGap),
                    // A chat that changes place (new message, pin) slides to
                    // its new slot; switching filter or folder does not.
                    child: ReorderSlide(
                      index: index,
                      scope: (filter, selected, rows.isArchive),
                      gap: 2,
                      child: item,
                    ),
                  ),
                ),
              );
            },
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: false,
            findChildIndexCallback: (Key key) {
              if (key is! ValueKey<int>) return null;
              return rows.slotOf(key.value);
            },
            childCount: rows.length,
          ),
        ),
      ),
    ];
  }


  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }
}
