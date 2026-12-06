import 'package:pulse_flutter/widgets/app_refresh_indicator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/constants/app_constants.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/network/api_exception.dart';
import 'package:pulse_flutter/core/services/call_history_service.dart';
import 'package:pulse_flutter/core/services/favorite_contacts_service.dart';
import 'package:pulse_flutter/core/storage/cache_service.dart';
import 'package:pulse_flutter/core/storage/contacts_cache_sync.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/utils/app_error_formatter.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/bot_detector.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/models/api/search_models.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/search_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:pulse_flutter/screens/calls/outgoing_call_screen.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/widgets/common/user_search_picker_sheet.dart';
import 'package:pulse_flutter/widgets/contacts/call_log_view.dart';
import 'package:pulse_flutter/widgets/contacts/online_presence_radar.dart';
import 'package:pulse_flutter/widgets/profile/my_qr_code_sheet.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/widgets/nav/m3_route_tab_switcher.dart';
import 'package:pulse_flutter/widgets/profile/responsive_profile_sheet.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/shared/widgets/pulse_skeleton.dart';

enum _ContactsMainTab { contacts, calls }

class ContactsScreen extends ConsumerStatefulWidget {
  const ContactsScreen({super.key});

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  _ContactsMainTab _selectedTab = _ContactsMainTab.contacts;
  final TabTransitionController _tabTransition = TabTransitionController();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _openingUsername;
  List<ApiChatSummary>? _cachedDirectContacts;
  List<ApiChatSummary>? _lastGroupedInput;
  Map<String, List<ApiChatSummary>>? _lastGroupedOutput;
  late final ContactsCacheSync _contactsCache;

  @override
  void initState() {
    super.initState();
    final CacheService cache = ref.read(cacheServiceProvider);
    _cachedDirectContacts = cache.getCachedContacts();
    _contactsCache = ContactsCacheSync(save: cache.saveContacts);
  }

  @override
  void dispose() {
    _contactsCache.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<ApiChatSummary> _recentDirectChats(List<ApiChatSummary> chats) {
    return chats
        .where((ApiChatSummary c) => c.chatType == 'direct')
        .toList(growable: false);
  }

  Map<String, List<ApiChatSummary>> _groupAlphabetically(
    List<ApiChatSummary> chats,
  ) {
    if (identical(_lastGroupedInput, chats) && _lastGroupedOutput != null) {
      return _lastGroupedOutput!;
    }
    final Map<String, List<ApiChatSummary>> grouped =
        <String, List<ApiChatSummary>>{};

    for (final ApiChatSummary chat in chats) {
      final String trimmed = chat.name.trim();
      final String letter =
          trimmed.isEmpty ? '#' : trimmed[0].toUpperCase();
      final String key =
          RegExp(r'^[A-ZА-ЯЁ]').hasMatch(letter) ? letter : '#';
      grouped.putIfAbsent(key, () => <ApiChatSummary>[]).add(chat);
    }

    final List<String> sortedKeys = grouped.keys.toList()
      ..sort((String a, String b) {
        if (a == '#') return 1;
        if (b == '#') return -1;
        return a.compareTo(b);
      });

    final Map<String, List<ApiChatSummary>> result =
        <String, List<ApiChatSummary>>{};
    for (final String k in sortedKeys) {
      final List<ApiChatSummary> list = grouped[k]!;
      list.sort((ApiChatSummary a, ApiChatSummary b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      result[k] = list;
    }
    _lastGroupedInput = chats;
    _lastGroupedOutput = result;
    return result;
  }

  Future<void> _openDirectChat(String username) async {
    final String normalized = username.trim();
    if (normalized.isEmpty) return;

    setState(() => _openingUsername = normalized);
    try {
      final result = await ref
          .read(chatRepositoryProvider)
          .openDirectChatByUsername(normalized);
      if (result == null || result.chatId <= 0) {
        throw ApiException(
          statusCode: 0,
          message: 'Could not open direct chat',
        );
      }
      await ref.read(chatsProvider.notifier).refresh();
      if (!mounted) return;
      context.push('/chat/${result.chatId}');
    } catch (error) {
      if (!mounted) return;
      AppToast.showError(context, error);
    } finally {
      if (mounted) setState(() => _openingUsername = null);
    }
  }

  void _showContactQuickActions(ApiChatSummary chat) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool hasUsername =
        chat.username != null && chat.username!.isNotEmpty;

    Widget buildSheetBentoTile({
      required IconData icon,
      required String label,
      required Color bg,
      required Color fg,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: Material(
          color: bg,
          shape: AppRadii.superellipse(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, size: 21, color: fg),
                    const SizedBox(height: 5),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.12,
                        color: fg,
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

    AppModal.showSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.surfaceContainerLow,
                  shape: AppRadii.superellipse(22),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Row(
                    children: <Widget>[
                      PulseAvatar(
                        radius: 23,
                        name: chat.name,
                        avatarUrl: chat.avatarUrl,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              chat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (hasUsername)
                              Text(
                                '@${chat.username}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Consumer(
                        builder: (BuildContext context, WidgetRef ref, _) {
                          final bool isFav = ref.watch(
                            favoriteContactsProvider.select(
                              (Set<int> favs) => favs.contains(chat.id),
                            ),
                          );
                          return IconButton.filledTonal(
                            onPressed: () {
                              if (ref.read(uiSettingsProvider).haptics) {
                                HapticService.tap();
                              }
                              ref
                                  .read(favoriteContactsProvider.notifier)
                                  .toggleFavorite(chat.id);
                            },
                            style: IconButton.styleFrom(
                              backgroundColor: isFav
                                  ? scheme.primaryContainer
                                  : scheme.surfaceContainerHigh,
                              foregroundColor: isFav
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant,
                            ),
                            icon: Icon(
                              isFav
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                            ),
                            tooltip: isFav
                                ? context.l10n.profileRemoveFromFavorites
                                : context.l10n.profileAddToFavorites,
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    buildSheetBentoTile(
                      icon: Icons.chat_bubble_rounded,
                      label: context.l10n.contactsChat,
                      bg: scheme.primaryContainer,
                      fg: scheme.onPrimaryContainer,
                      onTap: () {
                        HapticService.tap();
                        Navigator.of(ctx).pop();
                        context.push('/chat/${chat.id}');
                      },
                    ),
                    if (hasUsername) ...<Widget>[
                      const SizedBox(width: 8),
                      buildSheetBentoTile(
                        icon: Icons.call_rounded,
                        label: context.l10n.callsQuickPeople,
                        bg: scheme.surfaceContainerHigh,
                        fg: scheme.onSurface,
                        onTap: () {
                          HapticService.tap();
                          Navigator.of(ctx).pop();
                          if (BotDetector.isBot(chat.username)) {
                            AppToast.showError(
                              context,
                              context.l10n.callsBotForbidden,
                            );
                            return;
                          }
                          context.push(
                            '/call/dm/${chat.username}?isVideo=0',
                            extra: OutgoingCallArgs(
                              username: chat.username!,
                              displayName: chat.name,
                              avatarUrl: chat.avatarUrl,
                              chatId: chat.id,
                              isVideo: false,
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      buildSheetBentoTile(
                        icon: Icons.videocam_rounded,
                        label: context.l10n.callsFilterVideo,
                        bg: scheme.surfaceContainerHigh,
                        fg: scheme.onSurface,
                        onTap: () {
                          HapticService.tap();
                          Navigator.of(ctx).pop();
                          if (BotDetector.isBot(chat.username)) {
                            AppToast.showError(
                              context,
                              context.l10n.callsBotForbidden,
                            );
                            return;
                          }
                          context.push(
                            '/call/dm/${chat.username}?isVideo=1',
                            extra: OutgoingCallArgs(
                              username: chat.username!,
                              displayName: chat.name,
                              avatarUrl: chat.avatarUrl,
                              chatId: chat.id,
                              isVideo: true,
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      buildSheetBentoTile(
                        icon: Icons.person_rounded,
                        label: context.l10n.profileTitle,
                        bg: scheme.surfaceContainerHigh,
                        fg: scheme.onSurface,
                        onTap: () {
                          HapticService.tap();
                          Navigator.of(ctx).pop();
                          openResponsiveProfile(
                            context,
                            username: chat.username!,
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAuthenticated =
        ref.watch(authProvider.select((a) => a.isAuthenticated));
    final bool compact =
        ref.watch(uiSettingsProvider.select((s) => s.compactMode));
    final bool haptics =
        ref.watch(uiSettingsProvider.select((s) => s.haptics));
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AsyncValue<List<ApiChatSummary>> chatsAsync = ref.watch(chatsProvider);
    final int missedCalls = ref.watch(missedCallsCountProvider);

    ref.listen<AsyncValue<List<ApiChatSummary>>>(chatsProvider, (prev, next) {
      final List<ApiChatSummary>? freshChats = next.asData?.value;
      if (freshChats == null) return;
      final List<ApiChatSummary> direct = _recentDirectChats(freshChats);
      _cachedDirectContacts = direct;
      // The list gains a new instance on every message in any chat. Only a
      // real contact change (id, name, username, avatar, badges) is persisted.
      _contactsCache.submit(direct);
    });

    return Scaffold(
      backgroundColor: scheme.surfaceContainerLowest,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          _selectedTab == _ContactsMainTab.contacts
              ? context.l10n.tabContacts
              : context.l10n.tabCalls,
          style: textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: scheme.onSurface,
          ),
        ),
        centerTitle: false,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        actions: <Widget>[
          IconButton.filledTonal(
            style: IconButton.styleFrom(
              backgroundColor: scheme.primaryContainer,
              foregroundColor: scheme.onPrimaryContainer,
            ),
            onPressed: () {
              if (haptics) {
                HapticService.tap();
              }
              MyQrCodeSheet.show(context);
            },
            icon: const Icon(Icons.qr_code_2_rounded, size: 20),
            tooltip: 'QR-код',
          ),
          const SizedBox(width: 4),
          IconButton.filledTonal(
            style: IconButton.styleFrom(
              backgroundColor: scheme.surfaceContainerHigh,
              foregroundColor: scheme.onSurfaceVariant,
            ),
            onPressed: () {
              if (haptics) {
                HapticService.tap();
              }
              UserSearchPickerSheet.show(
                context,
                title: context.l10n.addToContacts,
                onUserSelected: (ApiSearchUser user) {
                  _openDirectChat(user.username);
                },
              );
            },
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
            tooltip: context.l10n.addToContacts,
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        bottom: false,
        // A wide window does not stretch contacts edge to edge.
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
          children: <Widget>[
            // Top Segmented Switcher
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.screenHorizontalPadding,
                vertical: 6,
              ),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<_ContactsMainTab>(
                  segments: <ButtonSegment<_ContactsMainTab>>[
                    ButtonSegment<_ContactsMainTab>(
                      value: _ContactsMainTab.contacts,
                      label: Text(context.l10n.tabContacts),
                      icon: const Icon(Icons.people_alt_rounded, size: 18),
                    ),
                    ButtonSegment<_ContactsMainTab>(
                      value: _ContactsMainTab.calls,
                      label: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(context.l10n.tabCalls),
                          if (missedCalls > 0) ...<Widget>[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.error,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$missedCalls',
                                style: textTheme.labelSmall?.copyWith(
                                  color: scheme.onError,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      icon: const Icon(Icons.phone_rounded, size: 18),
                    ),
                  ],
                  selected: <_ContactsMainTab>{_selectedTab},
                  onSelectionChanged: (Set<_ContactsMainTab> newSelection) {
                    if (haptics) {
                      HapticService.tap();
                    }
                    setState(() => _selectedTab = newSelection.first);
                  },
                  style: ButtonStyle(
                    backgroundColor:
                        WidgetStateProperty.resolveWith<Color?>((states) {
                      if (states.contains(WidgetState.selected)) {
                        return scheme.primaryContainer;
                      }
                      return scheme.surfaceContainerHigh;
                    }),
                    side: const WidgetStatePropertyAll<BorderSide>(
                      BorderSide.none,
                    ),
                    shape: WidgetStatePropertyAll<OutlinedBorder>(
                      RoundedSuperellipseBorder(
                        borderRadius: AppRadii.lgRadius,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Content: Calls or Contacts (M3RouteTabSwitcher preserves scroll position and animates cleanly)
            Expanded(
              child: M3RouteTabSwitcher(
                index: _selectedTab.index,
                controller: _tabTransition,
                duration: M3Durations.medium1,
                slideDistance: 10.0,
                children: <Widget>[
                  _buildContactsTab(
                    isAuthenticated: isAuthenticated,
                    chatsAsync: chatsAsync,
                    compact: compact,
                    textTheme: textTheme,
                    scheme: scheme,
                    haptics: haptics,
                  ),
                  const CallLogView(
                    key: PageStorageKey<String>('calls_tab_view'),
                  ),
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

  Widget _buildContactsTab({
    required bool isAuthenticated,
    required AsyncValue<List<ApiChatSummary>> chatsAsync,
    required bool compact,
    required TextTheme textTheme,
    required ColorScheme scheme,
    required bool haptics,
  }) {
    if (!isAuthenticated) {
      return EmptyStateWidget(
        icon: Icons.lock_outline_rounded,
        title: context.l10n.contactsNotAuth,
      );
    }

    final List<ApiChatSummary> direct = _cachedDirectContacts ??
        (chatsAsync.asData?.value != null
            ? _recentDirectChats(chatsAsync.asData!.value)
            : const <ApiChatSummary>[]);

    return AppRefreshIndicator(
      onRefresh: () async {
        if (_searchQuery.trim().isNotEmpty) {
          ref
              .read(debouncedSearchProvider.notifier)
              .search(_searchQuery.trim());
        } else {
          await ref.read(chatsProvider.notifier).refresh();
        }
      },
      child: CustomScrollView(
        key: const PageStorageKey<String>('contacts_scroll_view'),
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        slivers: <Widget>[
          // Search Bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.screenHorizontalPadding,
                vertical: 8,
              ),
              child: SearchBar(
                controller: _searchController,
                onChanged: (String value) {
                  setState(() => _searchQuery = value);
                  if (value.trim().isNotEmpty) {
                    ref.read(debouncedSearchProvider.notifier).search(value);
                  } else {
                    ref.read(debouncedSearchProvider.notifier).clear();
                  }
                },
                hintText: context.l10n.contactsSearchHint,
                leading: const Icon(Icons.search_rounded),
                elevation: const WidgetStatePropertyAll<double>(0.0),
                backgroundColor:
                    WidgetStatePropertyAll<Color>(scheme.surfaceContainerHigh),
                trailing: <Widget>[
                  if (_searchQuery.isNotEmpty)
                    IconButton(
                      onPressed: () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                        ref.read(debouncedSearchProvider.notifier).clear();
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
            ),
          ),

          // If searching: show search results
          if (_searchQuery.trim().isNotEmpty)
            ..._buildSearchResultsSlivers(compact, textTheme, scheme)
          else ...<Widget>[
            // Quick Action Buttons Row
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.screenHorizontalPadding,
                  vertical: 8,
                ),
                child: Row(
                  children: <Widget>[
                    _quickActionCard(
                      icon: Icons.qr_code_2_rounded,
                      label: 'QR-код',
                      scheme: scheme,
                      textTheme: textTheme,
                      accent: true,
                      onTap: () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        MyQrCodeSheet.show(context);
                      },
                    ),
                    const SizedBox(width: 8),
                    _quickActionCard(
                      icon: Icons.person_add_alt_1_rounded,
                      label: context.l10n.callsQuickAdd,
                      scheme: scheme,
                      textTheme: textTheme,
                      onTap: () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        UserSearchPickerSheet.show(
                          context,
                          title: context.l10n.addToContacts,
                          onUserSelected: (ApiSearchUser user) {
                            _openDirectChat(user.username);
                          },
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    _quickActionCard(
                      icon: Icons.call_outlined,
                      label: context.l10n.tabCalls,
                      scheme: scheme,
                      textTheme: textTheme,
                      onTap: () {
                        if (ref.read(uiSettingsProvider).haptics) {
                          HapticService.tap();
                        }
                        setState(() => _selectedTab = _ContactsMainTab.calls);
                      },
                    ),
                  ],
                ),
              ),
            ),

            // Online Presence Radar
            if (direct.isNotEmpty)
              SliverToBoxAdapter(
                child: OnlinePresenceRadar(directChats: direct),
              ),

            // Favorites section
            ..._buildFavoritesSlivers(direct, compact, textTheme, scheme),

            // Alphabetical Directory
            ..._buildAddressBookSlivers(
              direct,
              chatsAsync,
              compact,
              textTheme,
              scheme,
            ),
          ],

          SliverPadding(
            padding: EdgeInsets.only(
              bottom: 24 + MediaQuery.viewPaddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickActionCard({
    required IconData icon,
    required String label,
    required ColorScheme scheme,
    required TextTheme textTheme,
    required VoidCallback onTap,
    bool accent = false,
  }) {
    final Color bg = accent ? scheme.primaryContainer : scheme.surfaceContainer;
    final Color fg = accent ? scheme.onPrimaryContainer : scheme.onSurface;
    return Expanded(
      child: Material(
        color: bg,
        shape: AppRadii.superellipse(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 22, color: accent ? fg : scheme.primary),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                      height: 1.12,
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

  List<Widget> _buildFavoritesSlivers(
    List<ApiChatSummary> direct,
    bool compact,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    final Set<int> favIds = ref.watch(favoriteContactsProvider);
    final List<ApiChatSummary> favChats = direct
        .where((ApiChatSummary c) => favIds.contains(c.id))
        .toList(growable: false);

    if (favChats.isEmpty) {
      return const <Widget>[];
    }

    return <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.screenHorizontalPadding,
            16,
            AppConstants.screenHorizontalPadding,
            8,
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.star_rounded, size: 18, color: scheme.primary),
              const SizedBox(width: 6),
              Text(
                'Избранные',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '(${favChats.length})',
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppConstants.screenHorizontalPadding,
        ),
        sliver: SliverList.separated(
          itemCount: favChats.length,
          separatorBuilder: (_, _) => SizedBox(height: compact ? 6 : 8),
          itemBuilder: (BuildContext context, int index) {
            final ApiChatSummary chat = favChats[index];
            return _contactCard(
              chat: chat,
              isFavorite: true,
              compact: compact,
              textTheme: textTheme,
              scheme: scheme,
            );
          },
        ),
      ),
    ];
  }

  List<Widget> _buildAddressBookSlivers(
    List<ApiChatSummary> direct,
    AsyncValue<List<ApiChatSummary>> chatsAsync,
    bool compact,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    if (direct.isEmpty) {
      if (chatsAsync.isLoading) {
        return const <Widget>[
          SliverFillRemaining(
            child: ChatListSkeleton(count: 4),
          ),
        ];
      }
      // An inbox that failed to load has no contacts to show, but it is not an
      // empty address book: keep the distinction and offer a real retry.
      if (chatsAsync.hasError) {
        return <Widget>[
          SliverFillRemaining(
            child: EmptyStateWidget(
              icon: Icons.error_outline_rounded,
              iconColor: scheme.error,
              title: context.l10n.inboxRefreshFailed,
              actionLabel: context.l10n.commonRetry,
              onAction: () => ref.read(chatsProvider.notifier).refresh(),
            ),
          ),
        ];
      }
      return <Widget>[
        SliverFillRemaining(
          child: EmptyStateWidget(
            icon: Icons.people_outline_rounded,
            title: context.l10n.contactsNoRecentFull,
          ),
        ),
      ];
    }

    final Map<String, List<ApiChatSummary>> grouped =
        _groupAlphabetically(direct);
    final Set<int> favIds = ref.watch(favoriteContactsProvider);
    final List<Widget> slivers = <Widget>[];

    slivers.add(
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppConstants.screenHorizontalPadding,
            18,
            AppConstants.screenHorizontalPadding,
            8,
          ),
          child: Row(
            children: <Widget>[
              Text(
                'Все контакты',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${direct.length}',
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    for (final MapEntry<String, List<ApiChatSummary>> entry
        in grouped.entries) {
      // Sticky section header letter
      slivers.add(
        SliverPersistentHeader(
          pinned: true,
          delegate: _StickyAlphabetHeaderDelegate(
            letter: entry.key,
            scheme: scheme,
            textTheme: textTheme,
          ),
        ),
      );

      // Section items
      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.screenHorizontalPadding,
          ),
          sliver: SliverList.separated(
            itemCount: entry.value.length,
            separatorBuilder: (_, _) => SizedBox(height: compact ? 6 : 8),
            itemBuilder: (BuildContext context, int index) {
              final ApiChatSummary chat = entry.value[index];
              final bool isFav = favIds.contains(chat.id);
              return _contactCard(
                chat: chat,
                isFavorite: isFav,
                compact: compact,
                textTheme: textTheme,
                scheme: scheme,
              );
            },
          ),
        ),
      );
    }

    return slivers;
  }

  Widget _contactCard({
    required ApiChatSummary chat,
    required bool isFavorite,
    required bool compact,
    required TextTheme textTheme,
    required ColorScheme scheme,
  }) {
    final List<ApiBadge> badges =
        chat.partnerBadges.take(2).toList(growable: false);
    final int hiddenBadgeCount = chat.partnerBadges.length - badges.length;
    final bool haptics =
        ref.watch(uiSettingsProvider.select((s) => s.haptics));

    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () {
          if (chat.username != null && chat.username!.isNotEmpty) {
            openResponsiveProfile(context, username: chat.username!);
          } else {
            context.push('/chat/${chat.id}');
          }
        },
        onLongPress: () {
          if (haptics) {
            HapticService.confirm();
          }
          _showContactQuickActions(chat);
        },
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: compact ? 8 : 11,
          ),
          child: Row(
            children: <Widget>[
              // Avatar
              PulseAvatar(
                radius: 22,
                name: chat.name,
                avatarUrl: chat.avatarUrl,
              ),
              const SizedBox(width: 12),

              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            chat.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (badges.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 6),
                          Wrap(
                            spacing: 3,
                            children: <Widget>[
                              ...badges.map(
                                (ApiBadge badge) => BadgeChip(
                                  id: badge.id,
                                  name: badge.name,
                                  icon: badge.icon,
                                  color: badge.color,
                                  interactive: false,
                                  mode: BadgeResolver.isStatusBadge(badge)
                                      ? BadgeDisplayMode.statusIcon
                                      : BadgeDisplayMode.infoLabel,
                                ),
                              ),
                              if (hiddenBadgeCount > 0)
                                BadgeOverflowChip(count: hiddenBadgeCount),
                            ],
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      chat.username != null && chat.username!.isNotEmpty
                          ? '@${chat.username}'
                          : (chat.lastMessage?.content ?? context.l10n.contactsChat),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              // Action buttons: Voice call, Video call, Chat
              if (chat.username != null && chat.username!.isNotEmpty) ...<Widget>[
                IconButton(
                  onPressed: () {
                    if (haptics) {
                      HapticService.reaction();
                    }
                    if (BotDetector.isBot(chat.username)) {
                      AppToast.showError(
                          context, context.l10n.callsBotForbidden);
                      return;
                    }
                    context.push(
                      '/call/dm/${chat.username}?isVideo=0',
                      extra: OutgoingCallArgs(
                        username: chat.username!,
                        displayName: chat.name,
                        avatarUrl: chat.avatarUrl,
                        chatId: chat.id,
                        isVideo: false,
                      ),
                    );
                  },
                  icon: const Icon(Icons.phone_outlined, size: 20),
                  tooltip: context.l10n.callsOutgoingShort,
                  color: scheme.primary,
                ),
                IconButton(
                  onPressed: () {
                    if (haptics) {
                      HapticService.reaction();
                    }
                    if (BotDetector.isBot(chat.username)) {
                      AppToast.showError(
                          context, context.l10n.callsBotForbidden);
                      return;
                    }
                    context.push(
                      '/call/dm/${chat.username}?isVideo=1',
                      extra: OutgoingCallArgs(
                        username: chat.username!,
                        displayName: chat.name,
                        avatarUrl: chat.avatarUrl,
                        chatId: chat.id,
                        isVideo: true,
                      ),
                    );
                  },
                  icon: const Icon(Icons.videocam_outlined, size: 20),
                  tooltip: context.l10n.callsFilterVideo,
                  color: scheme.secondary,
                ),
              ] else ...<Widget>[
                IconButton(
                  onPressed: () {
                    if (haptics) {
                      HapticService.reaction();
                    }
                    context.push('/chat/${chat.id}');
                  },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                  tooltip: context.l10n.contactsChat,
                  color: scheme.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSearchResultsSlivers(
    bool compact,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    final AsyncValue<ApiSearchResult> resultsAsync =
        ref.watch(debouncedSearchProvider);
    final bool haptics =
        ref.watch(uiSettingsProvider.select((s) => s.haptics));

    return resultsAsync.when(
      data: (ApiSearchResult results) {
        if (results.isEmpty) {
          return <Widget>[
            SliverFillRemaining(
              child: EmptyStateWidget(
                icon: Icons.search_off_rounded,
                title: context.l10n.contactsNoMatches,
              ),
            ),
          ];
        }

        final List<Widget> slivers = <Widget>[];

        if (results.users.isNotEmpty) {
          slivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.screenHorizontalPadding,
                  vertical: 4,
                ),
                child: _resultHeader(
                  context,
                  context.l10n.contactsUsers,
                  results.users.length,
                ),
              ),
            ),
          );
          slivers.add(
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.screenHorizontalPadding,
              ),
              sliver: SliverList.separated(
                itemCount: results.users.length,
                separatorBuilder: (_, _) => SizedBox(height: compact ? 6 : 8),
                itemBuilder: (BuildContext context, int index) {
                  final ApiSearchUser user = results.users[index];
                  final bool opening = _openingUsername == user.username;
                  return _userTile(
                    user,
                    opening,
                    compact,
                    textTheme,
                    scheme,
                    haptics,
                  );
                },
              ),
            ),
          );
        }

        if (results.chats.isNotEmpty) {
          slivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.screenHorizontalPadding,
                  vertical: 4,
                ),
                child: _resultHeader(
                  context,
                  context.l10n.contactsChats,
                  results.chats.length,
                ),
              ),
            ),
          );
          slivers.add(
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.screenHorizontalPadding,
              ),
              sliver: SliverList.separated(
                itemCount: results.chats.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (BuildContext context, int index) {
                  final ApiSearchChat chat = results.chats[index];
                  return _chatTile(chat, textTheme, scheme, haptics);
                },
              ),
            ),
          );
        }

        if (results.messages.isNotEmpty) {
          slivers.add(
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.screenHorizontalPadding,
                  vertical: 4,
                ),
                child: _resultHeader(
                  context,
                  context.l10n.contactsMessages,
                  results.messages.length,
                ),
              ),
            ),
          );
          slivers.add(
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.screenHorizontalPadding,
              ),
              sliver: SliverList.separated(
                itemCount: results.messages.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (BuildContext context, int index) {
                  final ApiSearchMessage message = results.messages[index];
                  return _messageTile(message, textTheme, scheme);
                },
              ),
            ),
          );
        }

        return slivers;
      },
      loading: () => const <Widget>[
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: AppConstants.screenHorizontalPadding,
          ),
          sliver: SliverToBoxAdapter(child: ChatListSkeleton(count: 4)),
        ),
      ],
      error: (Object error, StackTrace _) => <Widget>[
        SliverFillRemaining(
          child: EmptyStateWidget(
            icon: Icons.error_outline_rounded,
            iconColor: scheme.error,
            title: AppErrorFormatter.format(error).toString(),
            actionLabel: context.l10n.commonRetry,
            onAction: () => ref
                .read(debouncedSearchProvider.notifier)
                .search(_searchQuery.trim()),
          ),
        ),
      ],
    );
  }

  Widget _userTile(
    ApiSearchUser user,
    bool opening,
    bool compact,
    TextTheme textTheme,
    ColorScheme scheme,
    bool haptics,
  ) {
    final List<ApiBadge> visibleBadges =
        user.badges.take(3).toList(growable: false);
    final int hiddenBadgeCount = user.badges.length - visibleBadges.length;

    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => openResponsiveProfile(context, username: user.username),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: compact ? 8 : 12,
          ),
          child: Row(
            children: <Widget>[
              PulseAvatar(
                radius: 22,
                name: user.displayName.isEmpty ? user.username : user.displayName,
                avatarUrl: user.avatarUrl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            user.displayName.isEmpty
                                ? '@${user.username}'
                                : user.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (visibleBadges.isNotEmpty) ...<Widget>[
                          const SizedBox(width: 6),
                          Wrap(
                            spacing: 3,
                            children: <Widget>[
                              ...visibleBadges.map(
                                (ApiBadge badge) => BadgeChip(
                                  id: badge.id,
                                  name: badge.name,
                                  icon: badge.icon,
                                  color: badge.color,
                                  interactive: false,
                                ),
                              ),
                              if (hiddenBadgeCount > 0)
                                BadgeOverflowChip(count: hiddenBadgeCount),
                            ],
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${user.username}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (opening)
                const AppLoadingIndicator(size: 20)
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      onPressed: () {
                        if (haptics) {
                          HapticService.reaction();
                        }
                        if (BotDetector.isBot(user.username)) {
                          AppToast.showError(
                              context, context.l10n.callsBotForbidden);
                          return;
                        }
                        context.push(
                          '/call/dm/${user.username}?isVideo=0',
                          extra: OutgoingCallArgs(
                            username: user.username,
                            displayName: user.displayName.isEmpty
                                ? user.username
                                : user.displayName,
                            avatarUrl: user.avatarUrl,
                            isVideo: false,
                          ),
                        );
                      },
                      icon: const Icon(Icons.phone_outlined, size: 20),
                      tooltip: context.l10n.callsOutgoingShort,
                      color: scheme.primary,
                    ),
                    IconButton(
                      onPressed: () {
                        if (haptics) {
                          HapticService.reaction();
                        }
                        _openDirectChat(user.username);
                      },
                      icon: const Icon(Icons.chat_bubble_outline_rounded,
                          size: 20),
                      tooltip: context.l10n.contactsChat,
                      color: scheme.primary,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chatTile(
    ApiSearchChat chat,
    TextTheme textTheme,
    ColorScheme scheme,
    bool haptics,
  ) {
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () {
          if (haptics) {
            HapticService.reaction();
          }
          context.push('/chat/${chat.id}');
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: <Widget>[
              PulseAvatar(
                radius: 18,
                name: chat.name,
                avatarUrl: chat.avatarUrl,
                fallbackColor: scheme.secondaryContainer,
                textColor: scheme.onSecondaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(chat.name, style: textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      '@${chat.username ?? '-'} • ${context.l10n.contactsMembersCount(chat.membersCount)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageTile(
    ApiSearchMessage message,
    TextTheme textTheme,
    ColorScheme scheme,
  ) {
    return Material(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () =>
            context.push('/chat/${message.chatId}?highlight=${message.id}'),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                message.senderDisplayName,
                style: textTheme.labelLarge?.copyWith(color: scheme.primary),
              ),
              const SizedBox(height: 3),
              Text(
                message.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultHeader(BuildContext context, String title, int count) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyAlphabetHeaderDelegate extends SliverPersistentHeaderDelegate {
  _StickyAlphabetHeaderDelegate({
    required this.letter,
    required this.scheme,
    required this.textTheme,
  });

  final String letter;
  final ColorScheme scheme;
  final TextTheme textTheme;

  @override
  double get minExtent => 40;

  @override
  double get maxExtent => 40;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: scheme.surface,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.screenHorizontalPadding,
        vertical: 6,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              letter,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: scheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              color: scheme.outlineVariant.withValues(alpha: 0.2),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyAlphabetHeaderDelegate oldDelegate) {
    return oldDelegate.letter != letter || oldDelegate.scheme != scheme;
  }
}
