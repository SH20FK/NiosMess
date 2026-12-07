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

    return SettingsShell(
      // The same name as the hub row that opens this screen.
      title: l10n.settingsDevicesTitle,
      isEmbedded: isEmbedded,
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
      'unknown' || '' => '',
      _ => raw.trim(),
    };
  }

  static String _sessionTitle(AccountSession session) {
    final String name = session.deviceName.trim();
    final String platform = _displayPlatform(session.platform);
    final String resolvedPlatform =
        platform.isEmpty && session.isCurrent ? _currentDeviceFallbackPlatform() : platform;
    if (name.isEmpty) {
      return resolvedPlatform.isNotEmpty ? resolvedPlatform : 'NiosID';
    }
    if (name.toLowerCase() == 'niosid' && resolvedPlatform.isNotEmpty) {
      return '$name ($resolvedPlatform)';
    }
    return name;
  }

  static String _currentDeviceFallbackPlatform() {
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
