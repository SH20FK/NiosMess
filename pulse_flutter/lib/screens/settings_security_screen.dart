import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/features/security/application/app_lock_controller.dart';
import 'package:pulse_flutter/features/settings/domain/settings_control.dart';
import 'package:pulse_flutter/features/settings/presentation/settings_row.dart';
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
    final bool isRu = l.localeName.startsWith('ru');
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
            label: isRu ? 'Защита входа' : 'Device Guard',
            value: appLockEnabled
                ? (isRu ? 'Блок вкл.' : 'Lock On')
                : (isAndroid && guard.recentsBlur
                    ? (isRu ? 'Экран скрыт' : 'Screen Hidden')
                    : (isRu ? 'Базовая' : 'Standard')),
            subtitle: isAndroid
                ? (guard.screenshotAlerts
                    ? (isRu ? 'Детектор скринов вкл.' : 'Screenshot alerts on')
                    : (isRu ? 'Детектор скринов выкл.' : 'Screenshot alerts off'))
                : null,
            accent: strongGuard,
          ),
          SettingsBentoMetric(
            icon: Icons.enhanced_encryption_rounded,
            label: l.settingsSecretChatsTitle,
            value: 'E2EE',
            subtitle: isRu ? 'Ключи и сессии' : 'Keys & sessions',
            onTap: openSecretChats,
          ),
        ],
      ),
      children: <Widget>[
        // App lock, its timeout and the Nios ID page.
        const AccountSecuritySection(),
        SettingsSection(
          title: isRu ? 'Секретные чаты и шифрование' : 'Encryption & Chats',
          accentIcon: Icons.enhanced_encryption_rounded,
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
            title: isRu ? 'Защита экрана и системы' : 'Screen & OS Privacy',
            accentIcon: Icons.visibility_off_outlined,
            children: <Widget>[
              SettingsRow(
                anchor: 'security.recentsBlur',
                leading: const Icon(Icons.blur_on_rounded),
                title: isRu
                    ? 'Скрывать в «Недавних»'
                    : 'Hide in Recents switcher',
                subtitle: isRu
                    ? 'Закрывает превью чатов при сворачивании, не блокируя скриншоты внутри'
                    : 'Blanks the app preview in Recents without blocking in-app screenshots',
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
                title: isRu
                    ? 'Детектор скриншотов (Android 14+)'
                    : 'Screenshot detection (Android 14+)',
                subtitle: isRu
                    ? 'Определяет системные скриншоты без доступа к галерее'
                    : 'Detects screen captures via system callback without gallery access',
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
                title: isRu
                    ? 'Виджеты и ярлыки чатов'
                    : 'Home widgets & chat shortcuts',
                subtitle: isRu
                    ? 'Показывать недавние чаты в виджетах Material You и меню «Поделиться»'
                    : 'Publish recent chats to Material You widgets and Android Direct Share',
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
}
