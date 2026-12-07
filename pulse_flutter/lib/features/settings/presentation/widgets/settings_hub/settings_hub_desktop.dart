part of '../../profile_screen.dart';

extension _SettingsHubDesktop on _ProfileScreenState {
  Widget _animatedDetail(SettingsSectionId section, {bool pane = false}) {
    // A screen opened under this section takes its place in the pane.
    final String? route = pane && _subpage?.section == section
        ? _subpage!.route
        : null;
    // Same layout builder as before: the outgoing pane must keep its size but
    // must not take focus or taps while it fades out.
    final Widget switcher = M3SpringSwitcher(
      type: M3SwitcherType.fade,
      duration: M3Durations.medium1,
      reverseDuration: M3Durations.short3,
      layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
        fit: StackFit.expand,
        children: [
          for (final old in previous)
            ExcludeFocus(child: IgnorePointer(child: old)),
          ?current,
        ],
      ),
      child: KeyedSubtree(
        key: route == null
            ? ValueKey(section)
            : ValueKey<String>('${section.name}:$route'),
        child: route == null
            ? _buildDetailPane(section)
            : _buildSubpage(section, route),
      ),
    );
    if (!pane) return switcher;
    return SettingsPaneScope(
      onOpen: (String target) => _openSubpage(section, target),
      onClose: _closeSubpage,
      child: switcher,
    );
  }

  bool _openSubpage(SettingsSectionId section, String route) {
    if (_subpageFor(route) == null) return false;
    _updateState(() => _subpage = (section: section, route: route));
    return true;
  }

  void _closeSubpage() {
    if (_subpage != null) _updateState(() => _subpage = null);
  }

  // Screens that open under a section. Anything else is pushed as a page.
  ({Widget page, bool fullWidth})? _subpageFor(String route) {
    final Uri uri = Uri.parse(route);
    const String rule = '/settings/privacy/rule/';
    if (uri.path.startsWith(rule) && uri.path.length > rule.length) {
      return (
        page: PrivacyRuleDetailScreen(
          ruleKey: uri.path.substring(rule.length),
          isEmbedded: true,
        ),
        fullWidth: false,
      );
    }
    return switch (uri.path) {
      '/settings/security' => (
        page: const SettingsSecurityScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/appearance/accent' => (
        page: const SettingsAppearanceAccentScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/appearance/shape' => (
        page: const SettingsAppearanceShapeScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/plus/store' => (
        page: const SettingsPlusStoreScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/privacy/blocked-users' => (
        page: const BlockedUsersScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/account/delete' => (
        page: const AccountDeletionScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/account/password' => (
        page: const SettingsPasswordScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/system-device' => (
        page: const SettingsSystemDeviceScreen(isEmbedded: true),
        fullWidth: false,
      ),
      '/settings/niosid' => (
        page: const SettingsNiosIdScreen(isEmbedded: true),
        fullWidth: false,
      ),
      _ => null,
    };
  }

  // The path stays in sight: the section is a link above the screen that was
  // opened under it, and the screen keeps its own heading.
  Widget _buildSubpage(SettingsSectionId section, String route) {
    final ({Widget page, bool fullWidth}) sub = _subpageFor(route)!;
    final String parent =
        SettingsRegistry.getAllNodes()
            .whereType<SettingsNavNode>()
            .where((SettingsNavNode node) => node.sectionId == section)
            .firstOrNull
            ?.title(context.l10n) ??
        context.l10n.tabSettings;
    final Widget back = Align(
      alignment: AlignmentDirectional.centerStart,
      child: Tooltip(
        message: context.l10n.commonBack,
        child: FilledButton.tonalIcon(
          key: const ValueKey<String>('settings-subpage-back'),
          onPressed: _closeSubpage,
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
          label: Text(parent),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          child: sub.fullWidth
              ? back
              // Over the same column the screen below lays out in: pinned to
              // the list of sections on a wide window, not centred.
              : Align(
                  alignment: Alignment.topLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: back,
                  ),
                ),
        ),
        Expanded(child: sub.page),
      ],
    );
  }

  Widget _buildDesktopMasterDetail(
    BuildContext context,
    String? avatarUrl,
    ColorScheme scheme,
    ThemeMode themeMode,
    LocalStorageSnapshot? storageSnapshot,
    String displayName,
    String username, {
    required double width,
  }) {
    final selected = _browser
        ? _webSection
        : ref.watch(desktopSelectedSettingsSectionProvider);
    return Material(
      color: scheme.surface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const ValueKey('settings-master-pane'),
            // The same share on Windows and the web, and never so wide that
            // the section beside it drops under its own minimum.
            width: (width * .27).clamp(Breakpoints.settingsNavMinWidth, 340.0),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(
                right: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: .35),
                ),
              ),
            ),
            // Navigation that stays on screen: the search on top, the
            // sections under it, who is signed in at the foot. The open
            // section carries its own heading beside the list; here the
            // headlines only name the groups.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    14,
                    AppSpacing.lg,
                    14,
                    AppSpacing.md,
                  ),
                  child: _buildSearchAnchor(isWide: true),
                ),
                Expanded(
                  child: SettingsPaneScrollbar(
                    builder: (context, controller) => ListView(
                      key: const PageStorageKey('settings-navigation-scroll'),
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      children: [
                        ..._sectionGroups(
                          themeMode,
                          storageSnapshot,
                          selected: selected,
                        ),
                        _logoutAction(dense: true),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    AppSpacing.sm,
                    14,
                    AppSpacing.lg + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: _profileCard(
                    avatarUrl,
                    displayName,
                    username,
                    wide: true,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ColoredBox(
              color: scheme.surface,
              child: _animatedDetail(selected, pane: true),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailPane(SettingsSectionId section) {
    switch (section) {
      case SettingsSectionId.account:
        return const SettingsAccountScreen(isEmbedded: true);
      case SettingsSectionId.appearance:
        return const SettingsAppearanceScreen(isEmbedded: true);
      case SettingsSectionId.chats:
        return const SettingsChatsScreen(isEmbedded: true);
      case SettingsSectionId.privacy:
        return const SettingsPrivacyScreen(isEmbedded: true);
      case SettingsSectionId.security:
        return const SettingsSecurityScreen(isEmbedded: true);
      case SettingsSectionId.storage:
        return const SettingsStorageScreen(isEmbedded: true);
      case SettingsSectionId.languageRegion:
        return const SettingsLanguageRegionScreen(isEmbedded: true);
      case SettingsSectionId.notifications:
        return const SettingsNotificationsScreen(isEmbedded: true);
      case SettingsSectionId.systemDevice:
        if (kIsWeb) return const SettingsAboutScreen(isEmbedded: true);
        return const SettingsSystemDeviceScreen(isEmbedded: true);
      case SettingsSectionId.about:
        return const SettingsAboutScreen(isEmbedded: true);
      case SettingsSectionId.e2ee:
        return const E2eeSettingsScreen(isEmbedded: true);
      case SettingsSectionId.sessions:
        return const SessionsScreen(isEmbedded: true);
      case SettingsSectionId.plus:
        return const SettingsPlusScreen(isEmbedded: true);
    }
  }


}
