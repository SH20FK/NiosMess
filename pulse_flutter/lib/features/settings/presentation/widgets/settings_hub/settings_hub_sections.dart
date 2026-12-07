part of '../../profile_screen.dart';

extension _SettingsHubSections on _ProfileScreenState {
  Widget _buildSearchAnchor({required bool isWide}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return SearchAnchor(
      searchController: _searchController,
      isFullScreen: !isWide,
      viewElevation: 0,
      viewBackgroundColor: scheme.surface,
      dividerColor: Colors.transparent,
      builder: (BuildContext context, SearchController controller) {
        return SearchBar(
          controller: controller,
          hintText: context.l10n.settingsV2Search,
          elevation: const WidgetStatePropertyAll<double>(0.0),
          constraints: const BoxConstraints(minHeight: 52),
          backgroundColor: WidgetStatePropertyAll<Color>(
            scheme.surfaceContainerHigh,
          ),
          padding: const WidgetStatePropertyAll<EdgeInsets>(
            EdgeInsets.symmetric(horizontal: 14.0),
          ),
          leading: Icon(
            Icons.search_rounded,
            color: scheme.onSurfaceVariant,
            size: 20,
          ),
          trailing: <Widget>[
            if (controller.text.isNotEmpty)
              IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                icon: const Icon(Icons.clear_rounded, size: 18),
                onPressed: () => controller.clear(),
              ),
          ],
          onTap: () => controller.openView(),
          onChanged: (_) => controller.openView(),
        );
      },
      suggestionsBuilder: (BuildContext context, SearchController controller) {
        final List<SettingsSearchResult> results = SettingsRegistry.search(
          controller.text,
          context.l10n,
        );

        if (results.isEmpty) {
          return <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
              child: Center(
                child: Text(
                  controller.text.trim().isEmpty
                      ? context.l10n.settingsV2SearchEmpty
                      : context.l10n.settingsV2SearchNone,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ];
        }

        return <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: SettingsSection(
              animateEntrance: false,
              children: results.map((SettingsSearchResult result) {
                return SettingsListItem.nav(
                  icon: result.node.icon,
                  title: result.title,
                  subtitle: result.breadcrumb,
                  isSection: true,
                  onTap: () {
                    controller.closeView('');
                    controller.clear();
                    if (result.anchor != null && result.anchor!.isNotEmpty) {
                      ref
                          .read(settingsAnchorControllerProvider.notifier)
                          .request(
                            route: result.targetRoute,
                            anchor: result.anchor!,
                          );
                    }
                    if ((_browser || isWide) &&
                        result.targetSectionId != null) {
                      _selectSection(result.targetSectionId!);
                      if (_subpageFor(result.targetRoute) != null) {
                        _openSubpage(
                          result.targetSectionId!,
                          result.targetRoute,
                        );
                      }
                    } else {
                      context.push(result.targetRoute);
                    }
                  },
                );
              }).toList(),
            ),
          ),
        ];
      },
    );
  }

  // The hub rows in three labelled groups: who the user is, how the app
  // behaves, and the rest. The registry owns which rows there are and their
  // order; the partition only decides the headlines. Anything the registry
  // adds without a bucket lands under «Ещё».
  static const List<String> _personalHubIds = <String>['account', 'devices'];
  static const List<String> _appHubIds = <String>[
    'appearance',
    'chats',
    'notifications',
    'privacy',
    'security',
    'storage',
    'language',
  ];

  (Color bg, Color fg) _sectionIconTone(
    String id,
    ColorScheme scheme,
    Brightness brightness,
  ) {
    final int? seed = switch (id) {
      'account' => 0xFF3F51B5,
      'devices' => 0xFF00897B,
      'chats' => 0xFF0288D1,
      'notifications' => 0xFFE65100,
      'privacy' => 0xFF2E7D32,
      'security' => 0xFFC62828,
      'storage' => 0xFF00838F,
      'language' => 0xFF7B1FA2,
      _ => null,
    };
    if (seed == null) {
      return switch (id) {
        'appearance' => (scheme.primaryContainer, scheme.onPrimaryContainer),
        'plus' => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
        _ => (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
      };
    }
    final int harmonized = Blend.harmonize(seed, scheme.primary.toARGB32());
    final TonalPalette palette = TonalPalette.of(
      Hct.fromInt(harmonized).hue,
      36.0,
    );
    final bool isDark = brightness == Brightness.dark;
    return (
      Color(palette.get(isDark ? 30 : 90)),
      Color(palette.get(isDark ? 90 : 30)),
    );
  }

  List<Widget> _sectionGroups(
    ThemeMode themeMode,
    LocalStorageSnapshot? snapshot, {
    SettingsSectionId? selected,
  }) {
    final sections = SettingsRegistry.getTopLevelSections();
    // Beside an open section the list is navigation: low rows, and a problem
    // is a dot on the row of its section instead of a card above the list.
    final bool dense = selected != null;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final Brightness brightness = theme.brightness;
    final AppLocalizations l10n = context.l10n;
    final Map<SettingsSectionId, SettingsHealthIssue> marks =
        <SettingsSectionId, SettingsHealthIssue>{
          if (dense)
            // Reversed, so the first problem of a section is the one kept.
            for (final SettingsHealthIssue issue
                in ref.watch(settingsHealthProvider).reversed)
              issue.sectionId: issue,
        };

    // One group of the hub: its slice of the registry rows under one
    // headline. Only the first group staggers, so the screen rises once and
    // the groups after it follow instead of restarting the entrance.
    Widget groupOf(List<SettingsNavNode> nodes, String title, bool stagger) {
      final int selectedIndex = selected == null
          ? -1
          : nodes.indexWhere(
              (SettingsNavNode node) => node.sectionId == selected,
            );
      return SettingsSection(
        title: title,
        stagger: false,
        animateEntrance: false,
        // The open section rounds off on every side, not only recolours.
        selectedIndex: selectedIndex < 0 ? null : selectedIndex,
        children: <Widget>[
          for (final node in nodes)
            // Notes which row the keyboard is on, so the arrows step from it
            // and not from the open section.
            Focus(
              canRequestFocus: false,
              skipTraversal: true,
              includeSemantics: false,
              onFocusChange: (bool focused) {
                if (focused) {
                  _focusedSection = node.sectionId;
                } else if (_focusedSection == node.sectionId) {
                  _focusedSection = null;
                }
              },
              child: Builder(
                builder: (BuildContext context) {
                  final (Color iconBg, Color iconFg) = _sectionIconTone(
                    node.id,
                    scheme,
                    brightness,
                  );
                  final String? rawSubtitle = dense
                      ? null
                      : node.subtitle?.call(l10n);
                  final String? cleanSubtitle = rawSubtitle != null &&
                          rawSubtitle.endsWith('.') &&
                          !rawSubtitle.endsWith('...')
                      ? rawSubtitle.substring(0, rawSubtitle.length - 1)
                      : rawSubtitle;
                  return SettingsListItem.nav(
                    key: ValueKey('settings-destination-${node.id}'),
                    icon: node.icon,
                    iconColor: iconFg,
                    iconContainerColor: iconBg,
                    title: node.title(l10n),
                    // The hints belong to the single-column hub, where each row
                    // is a card of its own; beside an open section the list is
                    // navigation and stays low, as the comment above promises.
                    subtitle: cleanSubtitle,
                    value: _getSectionBadgeValue(node, themeMode, snapshot),
                    isSection: true,
                    isSelected: selected != null && node.sectionId == selected,
                    dense: dense,
                    attention: switch (marks[node.sectionId]) {
                      final SettingsHealthIssue issue => settingsIssueTitle(
                        l10n,
                        issue,
                      ),
                      null => null,
                    },
                    attentionColor: switch (marks[node.sectionId]?.severity) {
                      SettingsHealthSeverity.critical => scheme.error,
                      SettingsHealthSeverity.warning => scheme.tertiary,
                      SettingsHealthSeverity.advisory => scheme.primary,
                      null => null,
                    },
                    onTap: () {
                      if (selected != null && node.sectionId != null) {
                        // A marked row leads to the control that fixes the problem.
                        final SettingsHealthIssue? issue = marks[node.sectionId];
                        if (issue != null) {
                          ref
                              .read(settingsAnchorControllerProvider.notifier)
                              .request(route: issue.route, anchor: issue.anchor);
                        }
                        _selectSection(node.sectionId!);
                      } else {
                        _openSection(node);
                      }
                    },
                  );
                },
              ),
            ),
        ],
      );
    }

    final List<Widget> groups = <Widget>[
      groupOf(
        sections
            .where((SettingsNavNode n) => _personalHubIds.contains(n.id))
            .toList(growable: false),
        l10n.settingsHubGroupPersonal,
        true,
      ),
      groupOf(
        sections
            .where((SettingsNavNode n) => _appHubIds.contains(n.id))
            .toList(growable: false),
        l10n.settingsHubGroupApp,
        false,
      ),
      groupOf(
        sections
            .where(
              (SettingsNavNode n) =>
                  !_personalHubIds.contains(n.id) &&
                  !_appHubIds.contains(n.id),
            )
            .toList(growable: false),
        l10n.settingsHubGroupMore,
        false,
      ),
    ];
    // A group with no available rows collapses to nothing on its own, so an
    // orphan headline never shows.

    // On a phone the rows push screens, so the arrows keep their usual job.
    if (selected == null) return groups;
    return [
      CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              _stepSection(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              _stepSection(-1),
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: groups,
        ),
      ),
    ];
  }

  // Cards exist only in the single-column hub: a browser keeps the section
  // in the address, a phone pushes the screen.
  void _openIssue(SettingsHealthIssue issue) {
    ref
        .read(settingsAnchorControllerProvider.notifier)
        .request(route: issue.route, anchor: issue.anchor);
    if (_browser) {
      _selectSection(issue.sectionId);
    } else {
      context.push(issue.route);
    }
  }

  List<Widget> _healthIssues() => ref
      .watch(settingsHealthProvider)
      .take(2)
      .map(
        (SettingsHealthIssue issue) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SettingsIssueCard(
            issue: issue,
            onOpen: () => _openIssue(issue),
          ),
        ),
      )
      .toList();

  Widget _logoutAction({bool dense = false}) => SettingsSection(
    children: [
      SettingsListItem(
        icon: Icons.logout_rounded,
        title: context.l10n.profileLogout,
        type: SettingsListItemType.danger,
        dense: dense,
        onTap: _logout,
      ),
    ],
  );

  // Same rule as the rows below: two panes select Account in place, a phone
  // pushes the screen.
  void _openAccount({required bool wide}) {
    if (_browser || wide) {
      _selectSection(SettingsSectionId.account);
    } else {
      context.push('/settings/account');
    }
  }

  Widget _profileCard(
    String? avatarUrl,
    String displayName,
    String username, {
    required bool wide,
  }) {
    final Widget profileTile = SettingsProfileCard(
      displayName: displayName,
      username: username,
      avatarUrl: avatarUrl,
      dense: wide,
      onTap: () => _openAccount(wide: wide),
    );
    if (wide) {
      return profileTile;
    }

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final double radius = SettingsSection.outerRadius(context);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: profileTile),
          const SizedBox(width: AppSpacing.sm),
          Semantics(
            button: true,
            label: context.l10n.profileShareQr,
            excludeSemantics: true,
            child: PressableSurface(
              key: const ValueKey<String>('settings-hub-qr-tile'),
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(radius),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              onTap: () {
                MyQrCodeSheet.show(
                  context,
                  username: username,
                  displayName: displayName,
                  avatarUrl: avatarUrl,
                );
              },
              child: SizedBox(
                width: 56,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.qr_code_2_rounded,
                      size: 26,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'QR',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileHub(
    String? avatarUrl,
    ColorScheme scheme,
    ThemeMode themeMode,
    LocalStorageSnapshot? storageSnapshot,
    String displayName,
    String username,
  ) => Scaffold(
    backgroundColor: scheme.surfaceContainerLowest,
    body: AppRefreshIndicator(
      onRefresh: () => ref.read(authProvider.notifier).refreshProfile(),
      child: CustomScrollView(
        key: const PageStorageKey('settings-overview-scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar.large(
            expandedHeight: 112,
            toolbarHeight: (MediaQuery.textScalerOf(context).scale(20) + 28)
                .clamp(64, 112),
            automaticallyImplyLeading: false,
            centerTitle: false,
            pinned: true,
            backgroundColor: scheme.surfaceContainerLowest,
            surfaceTintColor: scheme.primary,
            shadowColor: Colors.transparent,
            scrolledUnderElevation: 1.0,
            title: Text(
              context.l10n.tabSettings,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: scheme.onSurface,
              ),
            ),
          ),
          SliverSafeArea(
            top: false,
            bottom: false,
            sliver: SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                108 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              sliver: SliverList(
                delegate: SliverChildListDelegate.fixed([
                  _profileCard(avatarUrl, displayName, username, wide: false),
                  const SizedBox(height: AppSpacing.lg),
                  _buildSearchAnchor(isWide: false),
                  const SizedBox(height: 20),
                  ..._healthIssues(),
                  ..._sectionGroups(themeMode, storageSnapshot),
                  _logoutAction(),
                ]),
              ),
            ),
          ),
        ],
      ),
    ),
  );


}
