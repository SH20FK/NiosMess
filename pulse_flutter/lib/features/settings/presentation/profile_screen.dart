import 'package:pulse_flutter/widgets/app_refresh_indicator.dart';
import 'package:pulse_flutter/core/platform/client_capabilities.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_color_utilities/material_color_utilities.dart'
    show Blend, Hct, TonalPalette;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/profile/my_qr_code_sheet.dart';
import 'package:pulse_flutter/widgets/settings/settings_profile_card.dart';
import 'package:pulse_flutter/widgets/motion/m3_entrance.dart';
import 'package:pulse_flutter/widgets/motion/m3_spring_switcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/constants/app_constants.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/storage/local_storage_service.dart';
import 'package:pulse_flutter/core/utils/file_type_detector.dart';
import 'package:pulse_flutter/models/settings/settings_node.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/settings_navigation_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/features/account_deletion/presentation/account_deletion_screen.dart';
import 'package:pulse_flutter/screens/blocked_users_screen.dart';
import 'package:pulse_flutter/screens/privacy_rule_detail_screen.dart';
import 'package:pulse_flutter/screens/e2ee_settings_screen.dart';
import 'package:pulse_flutter/screens/sessions_screen.dart';
import 'package:pulse_flutter/screens/settings_about_screen.dart';
import 'package:pulse_flutter/screens/settings_account_screen.dart';
import 'package:pulse_flutter/screens/settings_niosid_screen.dart';
import 'package:pulse_flutter/screens/settings_password_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_screen.dart';
import 'package:pulse_flutter/screens/settings_chats_screen.dart';
import 'package:pulse_flutter/screens/settings_language_region_screen.dart';
import 'package:pulse_flutter/screens/settings_notifications_screen.dart';
import 'package:pulse_flutter/screens/settings_privacy_screen.dart';
import 'package:pulse_flutter/screens/settings_security_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_accent_screen.dart';
import 'package:pulse_flutter/screens/settings_appearance_shape_screen.dart';
import 'package:pulse_flutter/screens/settings_plus_store_screen.dart';
import 'package:pulse_flutter/screens/settings_storage_screen.dart';
import 'package:pulse_flutter/screens/settings_plus_screen.dart';
import 'package:pulse_flutter/screens/settings_system_device_screen.dart';
import 'package:pulse_flutter/services/settings/settings_registry.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';
import 'package:pulse_flutter/features/settings/application/settings_anchor_controller.dart';
import 'package:pulse_flutter/features/settings/application/settings_health_controller.dart';
import 'package:pulse_flutter/features/settings/domain/settings_issue.dart';
import 'package:pulse_flutter/features/settings/presentation/settings_issue_card.dart';
import 'package:pulse_flutter/core/services/push_notification_service.dart';
import 'package:pulse_flutter/features/sessions/application/sessions_controller.dart';
import 'package:pulse_flutter/providers/push_permission_provider.dart';


part 'widgets/settings_hub/settings_hub_sections.dart';
part 'widgets/settings_hub/settings_hub_desktop.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({this.initialSection, this.initialAnchor, super.key});

  final SettingsSectionId? initialSection;

  /// A row of [initialSection] to scroll to and highlight: a link to one
  /// setting opened in a browser.
  final String? initialAnchor;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final SearchController _searchController = SearchController();

  // Whether the last layout showed two panes. Set while building, read by
  // callbacks that run after it.
  bool _wide = false;

  // The section row the keyboard focus is on, if it is in the list.
  SettingsSectionId? _focusedSection;

  // A screen opened under a section while two panes are shown: it takes the
  // place of that section beside the list instead of covering the window.
  ({SettingsSectionId section, String route})? _subpage;

  bool get _browser => ref.read(clientCapabilitiesProvider).browserWorkspace;
  SettingsSectionId get _webSection =>
      widget.initialSection == SettingsSectionId.systemDevice
      ? SettingsSectionId.about
      : widget.initialSection ?? SettingsSectionId.account;
  void _selectSection(SettingsSectionId section) {
    // Choosing a section, even the open one, shows the section itself.
    _closeSubpage();
    if (_browser) {
      context.go('/main/settings?section=${section.name}');
    } else {
      ref
          .read(desktopSelectedSettingsSectionProvider.notifier)
          .setSelectedSection(section);
    }
  }

  void _openSection(SettingsNavNode node) {
    if (_browser && node.sectionId != null) {
      _selectSection(node.sectionId!);
    } else {
      context.push(node.route);
    }
  }

  // Escape on the settings tab goes one level up: from a screen opened under
  // a section to the section, from a section reached through another one to
  // that one, from anything else to the chats.
  void _keyBack() {
    if (_wide && _subpage != null) {
      _closeSubpage();
      return;
    }
    if (_browser && !_wide && widget.initialSection != null) {
      context.go('/main/settings');
      return;
    }
    final SettingsSectionId? current = !_wide
        ? null
        : _browser
        ? _webSection
        : ref.read(desktopSelectedSettingsSectionProvider);
    final SettingsSectionId? parent = switch (current) {
      SettingsSectionId.e2ee => SettingsSectionId.privacy,
      SettingsSectionId.systemDevice => SettingsSectionId.about,
      _ => null,
    };
    if (parent != null) {
      _selectSection(parent);
    } else {
      context.go('/main/chats');
    }
  }

  // Arrow keys in the list of sections: the neighbour of the focused row
  // opens beside the list and the focus moves onto it.
  void _stepSection(int delta) {
    final List<SettingsNavNode> sections =
        SettingsRegistry.getTopLevelSections();
    final SettingsSectionId current =
        _focusedSection ??
        (_browser
            ? _webSection
            : ref.read(desktopSelectedSettingsSectionProvider));
    final int index = sections.indexWhere((n) => n.sectionId == current);
    final int next = index + delta;
    if (index >= 0 && next >= 0 && next < sections.length) {
      final SettingsSectionId? id = sections[next].sectionId;
      if (id != null) _selectSection(id);
    }
    // Past either end the focus still leaves the list: to the search above
    // or to the row below.
    primaryFocus?.focusInDirection(
      delta > 0 ? TraversalDirection.down : TraversalDirection.up,
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialSection != null &&
        !ref.read(clientCapabilitiesProvider).browserWorkspace) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref
            .read(desktopSelectedSettingsSectionProvider.notifier)
            .setSelectedSection(widget.initialSection!);
        if (!_wide) {
          final List<SettingsNavNode> sections =
              SettingsRegistry.getTopLevelSections();
          final SettingsNavNode? target = sections
              .where((s) => s.sectionId == widget.initialSection)
              .firstOrNull;
          if (target != null && mounted) {
            context.push(target.route);
          }
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(authProvider.notifier).refreshProfile();
    });
    _requestInitialAnchor();
  }

  // A link to one setting: the address names the section and the row. The
  // row is highlighted once the section is on screen.
  void _requestInitialAnchor() {
    final String? anchor = widget.initialAnchor;
    if (anchor == null || anchor.isEmpty || widget.initialSection == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final SettingsSectionId section = _webSection;
      final String route =
          SettingsRegistry.getAllNodes()
              .whereType<SettingsNavNode>()
              .where((SettingsNavNode node) => node.sectionId == section)
              .firstOrNull
              ?.route ??
          '/main/settings';
      ref
          .read(settingsAnchorControllerProvider.notifier)
          .request(route: route, anchor: anchor);
    });
  }

  @override
  void didUpdateWidget(ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // In a browser the section comes from the address: back and forward
    // change it without asking the hub.
    if (oldWidget.initialSection != widget.initialSection) _subpage = null;
    if (oldWidget.initialAnchor != widget.initialAnchor ||
        oldWidget.initialSection != widget.initialSection) {
      _requestInitialAnchor();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _logout() async {
    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      title: context.l10n.profileLogoutConfirmTitle,
      subtitle: context.l10n.secretLogoutWarning,
      confirmLabel: context.l10n.profileLogout,
      cancelLabel: context.l10n.commonCancel,
      icon: Icons.logout_rounded,
      destructive: true,
    );
    if (confirmed != true) return;

    final AuthNotifier notifier = ref.read(authProvider.notifier);
    await notifier.logout();
    if (mounted) context.go('/login');
  }

  String _getSectionBadgeValue(
    SettingsNavNode node,
    ThemeMode themeMode,
    LocalStorageSnapshot? snapshot,
  ) {
    if (node.id == 'appearance') {
      return themeMode == ThemeMode.dark
          ? context.l10n.commonDark
          : themeMode == ThemeMode.light
          ? context.l10n.commonLight
          : context.l10n.commonSystem;
    } else if (node.id == 'storage') {
      if (_browser) return '';
      return snapshot != null
          ? FileTypeDetector.formatFileSize(snapshot.totalBytes)
          : '—';
    } else if (node.id == 'language') {
      final bool isRussian =
          Localizations.localeOf(context).languageCode == 'ru';
      return isRussian
          ? context.l10n.languageRussian
          : context.l10n.languageEnglish;
    } else if (node.id == 'about') {
      return AppConstants.appVersionWithPrefix;
    } else if (node.id == 'devices') {
      // Nothing until the list has arrived: a dash would read as "none".
      final int sessionCount = ref.watch(
        sessionsControllerProvider.select(
          (SessionsState s) => s is SessionsReady ? s.sessions.length : 0,
        ),
      );
      return sessionCount > 0 ? '$sessionCount' : '';
    } else if (node.id == 'notifications') {
      final bool enabled = ref.watch(
        uiSettingsProvider.select((UiSettingsState s) => s.notifications),
      );
      // A switch that is on while the system refuses is still "off" for the
      // user: nothing arrives.
      final bool refused =
          PushNotificationService.supportsPush &&
          ref.watch(pushPermissionProvider).value == false;
      return enabled && !refused
          ? context.l10n.commonEnabled
          : context.l10n.commonDisabled;
    }
    return '';
  }


  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsKeyCommandProvider, (_, next) {
      if (next == null) return;
      switch (next.command) {
        case SettingsKeyCommand.search:
          // A compact page of one section has no search field.
          if (_searchController.isAttached) _searchController.openView();
        case SettingsKeyCommand.back:
          _keyBack();
      }
    });
    // Another screen may switch the section itself; whatever was open under
    // the old one goes with it.
    ref.listen(
      desktopSelectedSettingsSectionProvider,
      (_, _) => _closeSubpage(),
    );
    final (
      String? profileDisplayName,
      String? sessionDisplayName,
      String? profileUsername,
      String? sessionUsername,
      String? avatarUrl,
    ) = ref.watch(
      authProvider.select(
        (AuthState a) => (
          a.profile?.displayName,
          a.session?.displayName,
          a.profile?.username,
          a.session?.username,
          a.profile?.avatarUrl,
        ),
      ),
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ThemeMode themeMode = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.themeMode),
    );

    final String displayName =
        profileDisplayName ??
        sessionDisplayName ??
        context.l10n.profileGuestName;
    final String username = profileUsername ?? sessionUsername ?? '';

    final LocalStorageSnapshot? storageSnapshot = ref
        .watch(storageSnapshotProvider)
        .value;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final bool browser = ref.watch(
          clientCapabilitiesProvider.select((c) => c.browserWorkspace),
        );
        // One rule for Windows and the web, counted from the room the open
        // section needs and not from the window: the app rail is already
        // taken out of these constraints.
        final bool isWide = Breakpoints.settingsTwoPane(
          Size(
            width,
            constraints.maxHeight.isFinite
                ? constraints.maxHeight
                : MediaQuery.sizeOf(context).height,
          ),
        );
        _wide = isWide;
        if (browser && !isWide && widget.initialSection != null) {
          final section = _webSection;
          final node = SettingsRegistry.getAllNodes()
              .whereType<SettingsNavNode>()
              .where((n) => n.sectionId == section)
              .firstOrNull;
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: context.l10n.commonBack,
                onPressed: () => context.go('/main/settings'),
              ),
              title: Text(
                node?.title(context.l10n) ?? context.l10n.tabSettings,
              ),
            ),
            // The same cross-fade between sections as beside the list.
            body: SettingsHeadingScope(
              showEmbeddedHeading: false,
              child: _animatedDetail(section),
            ),
          );
        }

        if (isWide) {
          return _buildDesktopMasterDetail(
            context,
            avatarUrl,
            scheme,
            themeMode,
            storageSnapshot,
            displayName,
            username,
            width: width,
          );
        }

        return _buildMobileHub(
          avatarUrl,
          scheme,
          themeMode,
          storageSnapshot,
          displayName,
          username,
        );
      },
    );
  }
}
