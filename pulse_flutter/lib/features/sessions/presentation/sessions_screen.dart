import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/features/sessions/application/sessions_controller.dart';
import 'package:pulse_flutter/features/sessions/domain/session_model.dart';
import 'package:pulse_flutter/features/sessions/presentation/session_details_sheet.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/motion/m3_reveal.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({this.isEmbedded = false, super.key});
  final bool isEmbedded;

  Future<void> _terminateOthers(BuildContext context, WidgetRef ref) async {
    final owner = ref.read(authProvider).session;
    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      title: context.l10n.modalSessionsTitle,
      subtitle: context.l10n.modalSessionsBody,
      confirmLabel: context.l10n.modalSessionsConfirm,
      cancelLabel: context.l10n.commonCancel,
      icon: Icons.devices_other_rounded,
      destructive: true,
    );
    if (!context.mounted ||
        confirmed != true ||
        owner != ref.read(authProvider).session) {
      return;
    }
    final ok = await ref
        .read(sessionsControllerProvider.notifier)
        .terminateOtherSessions();
    if (!context.mounted || owner != ref.read(authProvider).session) return;
    if (ok) {
      AppToast.showSuccess(context, context.l10n.settingsSessionsEndedOthers);
    } else {
      AppToast.showError(context, context.l10n.settingsSessionsEndFailed);
    }
  }

  void _openDetails(
    BuildContext context,
    WidgetRef ref,
    AccountSession session,
  ) {
    final account = ref.read(authProvider).session;
    AppModal.showSheet<void>(
      context: context,
      builder: (_) => SessionDetailsSheet(
        session: session,
        accountId: account?.userId,
        accountToken: account?.accessToken,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sessionsControllerProvider);
    final ready = state is SessionsReady ? state : null;
    final pending =
        ready != null &&
        (ready.terminatingOthers || ready.revokingIds.isNotEmpty);
    final AppLocalizations l10n = context.l10n;
    final AccountSession? current = ready?.currentSession;
    final int otherCount = ready == null
        ? 0
        : current == null
        ? ready.otherSessions.length
        : ready.otherSessions.where((s) => s.id != current.id).length;
    final int totalSessions = ready == null
        ? 0
        : (current != null ? 1 : 0) + otherCount;
    final String currentDeviceLabel = _currentDeviceLabel(current);
    final String? currentDeviceSubtitle = _currentDeviceSubtitle(current);

    return SettingsShell(
      // The same name as the hub row that opens this screen.
      title: l10n.settingsDevicesTitle,
      isEmbedded: isEmbedded,
      hero: ready == null
          ? null
          : SettingsBentoHero(
              metrics: <SettingsBentoMetric>[
                SettingsBentoMetric(
                  icon: Icons.devices_rounded,
                  label: l10n.sessionsActiveLabel,
                  value: '$totalSessions',
                  subtitle: current == null
                      ? null
                      : otherCount == 0
                      ? l10n.settingsSessionsNoOtherDevices
                      : l10n.sessionsOtherCount(otherCount),
                  accent: current != null && otherCount == 0,
                ),
                SettingsBentoMetric(
                  icon: current != null
                      ? SessionDetailsSheet.platformIcon(current.platform)
                      : _fallbackPlatformIcon(),
                  label: l10n.settingsSessionsCurrentDevice,
                  value: currentDeviceLabel,
                  subtitle: currentDeviceSubtitle,
                  onTap: current != null && !pending
                      ? () => _openDetails(context, ref, current)
                      : null,
                ),
              ],
            ),
      onRefresh: () => ref.read(sessionsControllerProvider.notifier).load(),
      actions: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: IconButton.filledTonal(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: pending || state is SessionsLoading
                ? null
                : () => ref.read(sessionsControllerProvider.notifier).load(),
            tooltip: context.l10n.refreshAction,
          ),
        ),
      ],
      children: [
        M3Reveal(
          revealed: state is SessionsLoading,
          child: const SettingsSection(
            children: [SettingsSkeleton(rows: 3)],
          ),
        ),
        if (state is SessionsFailure)
          SettingsErrorSection(
            title: context.l10n.settingsDevicesTitle,
            message: context.l10n.settingsSessionsLoadFailed,
            onRetry: () => ref.read(sessionsControllerProvider.notifier).load(),
          ),
        if (ready != null) ...[
          if (ready.currentSession case final current?)
            SettingsSection(
              title: context.l10n.settingsSessionsCurrentDevice,
              children: [_deviceRow(context, ref, current, pending)],
            ),
          if (ready.otherSessions.isNotEmpty) ...[
            SettingsSection(
              title: context.l10n.settingsSessionsOthers,
              children: [
                for (final session in ready.otherSessions)
                  _deviceRow(context, ref, session, pending),
              ],
            ),
            SettingsSection(
              children: [
                SettingsListItem(
                  icon: Icons.logout_rounded,
                  title: context.l10n.sessionsTerminateAll,
                  type: SettingsListItemType.danger,
                  pending: ready.terminatingOthers,
                  enabled: ready.currentSessionId != null && !pending,
                  onTap: () => _terminateOthers(context, ref),
                ),
              ],
            ),
          ] else
            SettingsSection(
              children: [
                SettingsListItem(
                  icon: Icons.verified_user_outlined,
                  title: context.l10n.settingsSessionsNoOtherDevices,
                  subtitle: context.l10n.settingsSessionsEmptyDescription,
                  type: SettingsListItemType.value,
                ),
              ],
            ),
        ],
      ],
    );
  }

  static String _displayPlatform(String raw) {
    return switch (raw.trim().toLowerCase()) {
      'ios' => 'iOS',
      'android' => 'Android',
      'windows' => 'Windows',
      'macos' => 'macOS',
      'linux' => 'Linux',
      'web' => 'Web',
      _ => raw.trim(),
    };
  }

  static String _sessionTitle(AccountSession session) {
    final String name = session.deviceName.trim();
    final String platform = _displayPlatform(session.platform);
    if (name.isEmpty) return platform.isNotEmpty ? platform : 'NiosID';
    if (name.toLowerCase() == 'niosid' && platform.isNotEmpty) {
      return '$name ($platform)';
    }
    return name;
  }

  static String _currentDeviceLabel(AccountSession? current) {
    if (current != null) {
      return _sessionTitle(current);
    }
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'NiosMess',
    };
  }

  static String? _currentDeviceSubtitle(AccountSession? current) {
    if (current == null) return null;
    final String ip = current.ipAddress.trim();
    if (ip.isNotEmpty) return ip;
    final String platform = current.platform.trim();
    if (platform.isNotEmpty && platform != current.deviceName.trim()) {
      return platform;
    }
    return null;
  }

  static IconData _fallbackPlatformIcon() {
    if (kIsWeb) return Icons.public_rounded;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => Icons.smartphone_rounded,
      TargetPlatform.windows ||
      TargetPlatform.macOS ||
      TargetPlatform.linux => Icons.computer_rounded,
      TargetPlatform.fuchsia => Icons.devices_rounded,
    };
  }

  static String _formatSessionSubtitle(
    BuildContext context,
    AccountSession session,
  ) {
    final String ip = session.ipAddress.trim();
    if (session.isCurrent) {
      final String app = session.appName.trim();
      return <String>[
        if (app.isNotEmpty) app,
        if (ip.isNotEmpty) ip,
      ].join(' · ');
    }
    final String time = DateFormat.yMd(
      context.l10n.localeName,
    ).add_Hm().format(session.lastActiveAt.toLocal());
    return <String>[
      if (ip.isNotEmpty) ip,
      time,
    ].join(' · ');
  }

  Widget _deviceRow(
    BuildContext context,
    WidgetRef ref,
    AccountSession session,
    bool pending,
  ) => SettingsListItem(
    key: ValueKey('settings-session-${session.id}'),
    icon: SessionDetailsSheet.platformIcon(session.platform),
    title: _sessionTitle(session),
    subtitle: _formatSessionSubtitle(context, session),
    type: SettingsListItemType.nav,
    isSection: true,
    enabled: !pending,
    pending:
        ref.watch(sessionsControllerProvider) is SessionsReady &&
        (ref.read(sessionsControllerProvider) as SessionsReady).revokingIds
            .contains(session.id),
    onTap: () => _openDetails(context, ref, session),
  );
}
