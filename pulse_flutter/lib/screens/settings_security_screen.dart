import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/features/security/application/app_lock_controller.dart';
import 'package:pulse_flutter/features/settings/domain/settings_control.dart';
import 'package:pulse_flutter/features/settings/presentation/settings_row.dart';
import 'package:pulse_flutter/providers/device_hardware_provider.dart';
import 'package:pulse_flutter/providers/settings_navigation_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/settings/account_security_section.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

/// What guards the app, apart from who is allowed to see what: the app lock
/// with its timeout, the entry into the secret chats, and Android screen &
/// launcher privacy switches (Recents Privacy Blur, Screenshot Detection,
/// Home Widgets / Direct Share).
class SettingsSecurityScreen extends ConsumerWidget {
  const SettingsSecurityScreen({this.isEmbedded = false, super.key});

  final bool isEmbedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppLocalizations l = context.l10n;
    final bool isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final ({bool recentsBlur, bool screenshotAlerts, bool homeWidgets}) guard =
        ref.watch(
          uiSettingsProvider.select(
            (UiSettingsState s) => (
              recentsBlur: s.privacyBlurInRecents,
              screenshotAlerts: s.screenshotAlertsEnabled,
              homeWidgets: s.homeWidgetsAndShortcutsEnabled,
            ),
          ),
        );
    final bool appLockEnabled = ref.watch(
      appLockProvider.select((s) => s.isEnabled),
    );
    final String? androidOsVersion = isAndroid
        ? ref.watch(deviceHardwareProvider).asData?.value.osVersion
        : null;
    final bool supportsScreenshotAlerts =
        isAndroid && _isAndroid14OrHigher(androidOsVersion);
    final bool strongGuard =
        appLockEnabled || (isAndroid && guard.recentsBlur);

    // The same three-way turn the Privacy screen takes: the web keeps one
    // address, a desktop pane switches its section, a phone pushes the page.
    void openSecretChats() {
      if (kIsWeb) {
        context.go('/main/settings?section=e2ee');
      } else if (isEmbedded) {
        ref
            .read(desktopSelectedSettingsSectionProvider.notifier)
            .setSelectedSection(SettingsSectionId.e2ee);
      } else {
        context.push('/settings/e2ee');
      }
    }

    return SettingsShell(
      title: l.settingsSecurityTitle,
      isEmbedded: isEmbedded,
      hero: SettingsBentoHero(
        metrics: <SettingsBentoMetric>[
          SettingsBentoMetric(
            icon: strongGuard
                ? Icons.verified_user_rounded
                : Icons.shield_outlined,
            label: l.securityDeviceGuardLabel,
            value: appLockEnabled
                ? l.securityGuardLockOn
                : (isAndroid && guard.recentsBlur
                    ? l.securityGuardScreenHidden
                    : l.securityGuardStandard),
            subtitle: supportsScreenshotAlerts
                ? (guard.screenshotAlerts
                    ? l.securityScreenshotAlertsOn
                    : l.securityScreenshotAlertsOff)
                : null,
            accent: strongGuard,
          ),
          SettingsBentoMetric(
            icon: Icons.enhanced_encryption_rounded,
            label: l.settingsSecretChatsTitle,
            value: 'E2EE',
            subtitle: l.securityKeysAndSessions,
            onTap: openSecretChats,
          ),
        ],
      ),
      children: <Widget>[
        // App lock, its timeout and the Nios ID page.
        const AccountSecuritySection(),
        SettingsSection(
          title: l.securityEncryptionChatsSection,
          children: <Widget>[
            SettingsRow(
              leading: Icon(
                Icons.enhanced_encryption_rounded,
                color: scheme.primary,
              ),
              title: l.settingsSecretChatsTitle,
              subtitle: l.settingsSecretChatsSubtitle,
              control: const NavigationControl(),
              onTap: openSecretChats,
            ),
          ],
        ),
        if (isAndroid)
          SettingsSection(
            title: l.securityScreenOsPrivacySection,
            accentIcon: Icons.visibility_off_outlined,
            children: <Widget>[
              SettingsRow(
                anchor: 'security.recentsBlur',
                leading: const Icon(Icons.blur_on_rounded),
                title: l.securityRecentsBlurTitle,
                subtitle: l.securityRecentsBlurSubtitle,
                control: ToggleControl(
                  value: guard.recentsBlur,
                  onChanged: ref
                      .read(uiSettingsProvider.notifier)
                      .setPrivacyBlurInRecents,
                ),
              ),
              SettingsRow(
                anchor: 'security.screenshotAlerts',
                leading: const Icon(Icons.screenshot_outlined),
                title: l.securityScreenshotAlertsTitle,
                subtitle: l.securityScreenshotAlertsSubtitle,
                control: ToggleControl(
                  value: guard.screenshotAlerts,
                  onChanged: ref
                      .read(uiSettingsProvider.notifier)
                      .setScreenshotAlertsEnabled,
                ),
              ),
              SettingsRow(
                anchor: 'security.homeWidgets',
                leading: const Icon(Icons.widgets_outlined),
                title: l.securityHomeWidgetsTitle,
                subtitle: l.securityHomeWidgetsSubtitle,
                control: ToggleControl(
                  value: guard.homeWidgets,
                  onChanged: ref
                      .read(uiSettingsProvider.notifier)
                      .setHomeWidgetsAndShortcutsEnabled,
                ),
              ),
            ],
          ),
      ],
    );
  }

  static bool _isAndroid14OrHigher(String? osVersion) {
    if (osVersion == null || osVersion.trim().isEmpty) return false;
    final RegExpMatch? apiMatch = RegExp(r'API\s*(\d+)').firstMatch(osVersion);
    if (apiMatch != null) {
      final int? api = int.tryParse(apiMatch.group(1)!);
      if (api != null) return api >= 34;
    }
    final RegExpMatch? majorMatch =
        RegExp(r'^(\d+)').firstMatch(osVersion.trim());
    if (majorMatch != null) {
      final int? major = int.tryParse(majorMatch.group(1)!);
      if (major != null) return major >= 14;
    }
    return false;
  }
}
