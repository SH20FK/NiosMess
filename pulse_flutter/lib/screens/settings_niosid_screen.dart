import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/services/security/nios_auth_totp.dart';
import 'package:pulse_flutter/services/security/nios_id_security_service.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

/// Material 3 Expressive NiosID & Authenticator management screen.
/// Uses [SettingsShell], [SettingsHeroCard], [SettingsSection], [SettingsListItem],
/// [SettingsSkeleton], [SettingsErrorSection], and [showAppConfirmDialog].
class SettingsNiosIdScreen extends ConsumerStatefulWidget {
  const SettingsNiosIdScreen({this.isEmbedded = false, super.key});

  final bool isEmbedded;

  @override
  ConsumerState<SettingsNiosIdScreen> createState() =>
      _SettingsNiosIdScreenState();
}

class _SettingsNiosIdScreenState extends ConsumerState<SettingsNiosIdScreen> {
  Timer? _ticker;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _status;
  Map<String, dynamic>? _overview;
  NiosAuthLocalCredential? _localCred;
  String _currentCode = '------';
  int _secondsLeft = 30;
  bool _enrolling = false;
  bool _tickerEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool enabled = TickerMode.valuesOf(context).enabled;
    if (_tickerEnabled != enabled) {
      _tickerEnabled = enabled;
      _syncTicker();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    if (_localCred != null && _tickerEnabled) {
      _ticker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => _tickCode(),
      );
      _tickCode();
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _tickCode() {
    if (!mounted) return;
    final cred = _localCred;
    final rem = NiosAuthTotp.secondsRemaining();
    String nextCode = '------';
    if (cred != null) {
      try {
        nextCode = NiosAuthTotp.computeCode(
          secretB64: cred.secretB64,
          identityId: cred.identityId,
          deviceId: cred.deviceId,
        );
      } catch (_) {}
    }
    if (rem != _secondsLeft || nextCode != _currentCode) {
      setState(() {
        _secondsLeft = rem;
        _currentCode = nextCode;
      });
    }
  }

  Future<void> _load() async {
    if (!NiosIdSecurityService.isMobileSupported) {
      setState(() {
        _loading = false;
        _error = context.l10n.niosIdMobileOnlyError;
      });
      return;
    }
    final token = ref.read(authProvider).session?.accessToken ?? '';
    if (token.isEmpty) {
      setState(() {
        _loading = false;
        _error = context.l10n.niosIdSignInRequired;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await NiosIdSecurityService.fetchStatus(token);
      final cred = await NiosIdSecurityService.loadLocalCredential();
      Map<String, dynamic>? overview;
      if (status['warmed'] == true) {
        overview = await NiosIdSecurityService.fetchOverview(token);
      }
      if (!mounted) return;
      setState(() {
        _status = status;
        _overview = overview;
        _localCred = cred;
        _loading = false;
      });
      _syncTicker();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _enrollDevice() async {
    final token = ref.read(authProvider).session?.accessToken ?? '';
    if (token.isEmpty || _enrolling) return;
    setState(() => _enrolling = true);
    try {
      final platformLabel =
          defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android';
      final res = await NiosIdSecurityService.enrollAuthenticator(
        token,
        deviceName: 'NiosMess ($platformLabel)',
      );
      if (!mounted) return;
      final List<String> codes =
          (res['recovery_codes'] as List? ?? const <dynamic>[])
              .map((dynamic e) => e.toString())
              .toList();
      await _showRecoveryCodesDialog(codes);
      await _load();
    } catch (e) {
      if (mounted) AppToast.showError(context, e);
    } finally {
      if (mounted) setState(() => _enrolling = false);
    }
  }

  Future<void> _showRecoveryCodesDialog(List<String> codes) async {
    if (codes.isEmpty) return;
    final joined = codes.join('\n');
    final l10n = context.l10n;
    await AppModal.showDialog<void>(
      context: context,
      wrapSurface: false,
      builder: (ctx) => AppDialog(
        title: l10n.niosIdRecoveryCodesTitle,
        subtitle: l10n.niosIdRecoveryCodesHint,
        icon: Icons.key_rounded,
        actions: [
          AppDialogAction(
            label: l10n.niosIdCopyAction,
            onPressed: () {
              HapticService.confirm();
              Clipboard.setData(ClipboardData(text: joined));
              AppToast.showSuccess(ctx, l10n.niosIdCodesCopied);
            },
          ),
          AppDialogAction(
            label: l10n.niosIdSavedConfirm,
            isPrimary: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              width: double.infinity,
              child: SelectableText(
                joined,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final nextCtrl = TextEditingController();
    final l10n = context.l10n;
    try {
      final ok = await AppModal.showDialog<bool>(
        context: context,
        wrapSurface: false,
        builder: (ctx) => AppDialog(
          title: l10n.niosIdChangePasswordTitle,
          icon: Icons.password_rounded,
          actions: [
            AppDialogAction(
              label: l10n.commonCancel,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            AppDialogAction(
              label: l10n.niosIdUpdatePasswordAction,
              isPrimary: true,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
          child: AppDialogFormContent(
            fields: [
              AppDialogField(
                controller: currentCtrl,
                label: l10n.niosIdCurrentPasswordLabel,
                obscureText: true,
              ),
              AppDialogField(
                controller: nextCtrl,
                label: l10n.niosIdNewPasswordLabel,
                obscureText: true,
              ),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      final token = ref.read(authProvider).session?.accessToken ?? '';
      try {
        await NiosIdSecurityService.changePassword(
          token,
          currentPassword: currentCtrl.text,
          newPassword: nextCtrl.text,
        );
        if (mounted) {
          AppToast.showSuccess(context, l10n.niosIdPasswordUpdated);
        }
      } catch (e) {
        if (mounted) AppToast.showError(context, e);
      }
    } finally {
      currentCtrl.dispose();
      nextCtrl.dispose();
    }
  }

  Future<bool> _confirmDanger({
    required String title,
    required String subtitle,
    required String confirmLabel,
  }) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      cancelLabel: context.l10n.commonCancel,
      destructive: true,
    );
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    return SettingsShell(
      title: l10n.settingsNiosIdSecurity,
      isEmbedded: widget.isEmbedded,
      onRefresh: _load,
      children: [
        if (_loading)
          const SettingsSection(children: [SettingsSkeleton(rows: 4)])
        else if (_error != null)
          SettingsErrorSection(
            title: l10n.settingsNiosIdSecurity,
            message: _error!,
            onRetry: _load,
          )
        else if (_status != null && _status!['warmed'] != true)
          _buildWarmupHero(scheme, _status!, l10n)
        else if (_overview != null)
          ..._buildManagementSections(scheme, _overview!, l10n),
      ],
    );
  }

  Widget _buildWarmupHero(
    ColorScheme scheme,
    Map<String, dynamic> status,
    AppLocalizations l10n,
  ) {
    final int sec = (status['seconds_remaining'] as num?)?.toInt() ?? 0;
    final int days = sec ~/ 86400;
    final int hours = (sec % 86400) ~/ 3600;
    return SettingsHeroCard(
      leadingIcon: Icons.lock_clock_rounded,
      label: l10n.niosIdSessionWarmupLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.niosIdSessionWarmupDesc,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: ShapeDecoration(
              color: scheme.primaryContainer,
              shape: const StadiumBorder(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                l10n.niosIdSessionWarmupRemaining(days, hours),
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildManagementSections(
    ColorScheme scheme,
    Map<String, dynamic> overview,
    AppLocalizations l10n,
  ) {
    final identity =
        overview['identity'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final devices = (overview['devices'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    final sessions = (overview['sessions'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    final apps = (overview['apps'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    final events = (overview['events'] as List? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    final token = ref.read(authProvider).session?.accessToken ?? '';
    final String formattedCode = _currentCode.length == 6
        ? '${_currentCode.substring(0, 3)} ${_currentCode.substring(3)}'
        : _currentCode;

    return [
      SettingsHeroCard(
        leadingIcon: Icons.verified_user_rounded,
        label: 'NiosMess Authenticator · NIOS-AUTH-V1',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.niosIdTotpHint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            if (_localCred != null) ...[
              Material(
                color: scheme.primaryContainer.withValues(alpha: 0.55),
                shape: RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    HapticService.confirm();
                    Clipboard.setData(ClipboardData(text: _currentCode));
                    AppToast.showSuccess(context, l10n.niosIdCodeCopied);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                formattedCode,
                                maxLines: 1,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(
                                      fontFamily: 'monospace',
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 3,
                                      color: scheme.onPrimaryContainer,
                                    ),
                              ),
                            ),
                          ),
                        ),
                        Text(
                          l10n.niosIdSecondsLeft(_secondsLeft),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: _secondsLeft <= 5
                                    ? scheme.error
                                    : scheme.primary,
                              ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: scheme.onPrimaryContainer,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  height: 4,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: (_secondsLeft / 30).clamp(0.0, 1.0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _secondsLeft <= 5
                              ? scheme.error
                              : scheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            FilledButton.icon(
              onPressed: _enrolling ? null : _enrollDevice,
              icon: const Icon(Icons.phonelink_lock_rounded),
              label: Text(
                _localCred == null
                    ? l10n.niosIdEnableAuthDevice
                    : l10n.niosIdRotateAuthDevice,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      if (devices.isNotEmpty)
        SettingsSection(
          title: l10n.niosIdAuthDevicesCount(devices.length),
          accentIcon: Icons.smartphone_rounded,
          children: [
            for (final d in devices)
              SettingsListItem(
                icon: Icons.smartphone_rounded,
                title: d['device_name']?.toString() ?? 'Device',
                subtitle: d['platform']?.toString(),
                type: SettingsListItemType.action,
                trailing: IconButton(
                  tooltip: context.l10n.commonDelete,
                  icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
                  onPressed: () async {
                    final ok = await _confirmDanger(
                      title: l10n.niosIdRemoveAuthDeviceTitle,
                      subtitle: d['device_name']?.toString() ?? '',
                      confirmLabel: l10n.commonDelete,
                    );
                    if (!ok || !mounted) return;
                    try {
                      await NiosIdSecurityService.removeDevice(
                        token,
                        d['id'].toString(),
                      );
                      if (_localCred?.deviceId == d['id']?.toString()) {
                        await NiosIdSecurityService.clearLocalCredential();
                      }
                      await _load();
                    } catch (e) {
                      if (mounted) AppToast.showError(context, e);
                    }
                  },
                ),
              ),
          ],
        ),
      SettingsSection(
        title: l10n.niosIdAccountSection,
        accentIcon: Icons.badge_outlined,
        children: [
          SettingsListItem.value(
            icon: Icons.person_outline_rounded,
            title: identity['name']?.toString().isNotEmpty == true
                ? identity['name'].toString()
                : 'NiosID',
            subtitle:
                '${identity['email'] ?? ''} · ${identity['region'] ?? '—'}',
          ),
          SettingsListItem.nav(
            icon: Icons.password_rounded,
            title: l10n.niosIdChangePasswordItem,
            onTap: _showChangePasswordDialog,
          ),
        ],
      ),
      SettingsSection(
        title: l10n.niosIdActiveSessionsCount(sessions.length),
        accentIcon: Icons.devices_rounded,
        children: [
          for (final s in sessions)
            SettingsListItem(
              icon: Icons.devices_rounded,
              title: (s['device_name']?.toString().isNotEmpty ?? false)
                  ? s['device_name'].toString()
                  : l10n.niosIdSessionFallbackName,
              subtitle: s['last_active_at']?.toString(),
              type: SettingsListItemType.action,
              trailing: IconButton(
                tooltip: l10n.niosIdRevokeSessionTooltip,
                icon: Icon(Icons.logout_rounded, color: scheme.error),
                onPressed: () async {
                  final ok = await _confirmDanger(
                    title: l10n.niosIdRevokeSessionTitle,
                    subtitle: s['device_name']?.toString() ?? '',
                    confirmLabel: l10n.niosIdRevokeAction,
                  );
                  if (!ok || !mounted) return;
                  try {
                    await NiosIdSecurityService.revokeSession(
                      token,
                      s['id'].toString(),
                    );
                    await _load();
                  } catch (e) {
                    if (mounted) AppToast.showError(context, e);
                  }
                },
              ),
            ),
          if (sessions.length > 1)
            SettingsListItem.danger(
              icon: Icons.logout_rounded,
              title: l10n.niosIdRevokeAllSessionsItem,
              onTap: () async {
                final ok = await _confirmDanger(
                  title: l10n.niosIdRevokeAllSessionsTitle,
                  subtitle: l10n.niosIdRevokeAllSessionsSubtitle,
                  confirmLabel: l10n.niosIdRevokeAllAction,
                );
                if (!ok || !mounted) return;
                try {
                  await NiosIdSecurityService.revokeAllSessions(token);
                  await _load();
                } catch (e) {
                  if (mounted) AppToast.showError(context, e);
                }
              },
            ),
        ],
      ),
      if (apps.isNotEmpty)
        SettingsSection(
          title: l10n.niosIdConnectedAppsCount(apps.length),
          accentIcon: Icons.extension_outlined,
          children: [
            for (final a in apps)
              SettingsListItem(
                icon: Icons.apps_rounded,
                title: a['name']?.toString() ?? a['id'].toString(),
                subtitle: (a['scopes'] as List? ?? const []).join(', '),
                type: SettingsListItemType.action,
                trailing: TextButton(
                  onPressed: () async {
                    final ok = await _confirmDanger(
                      title: l10n.niosIdDisconnectAppTitle,
                      subtitle: a['name']?.toString() ?? '',
                      confirmLabel: l10n.niosIdDisconnectAction,
                    );
                    if (!ok || !mounted) return;
                    try {
                      await NiosIdSecurityService.disconnectApp(
                        token,
                        a['id'].toString(),
                      );
                      await _load();
                    } catch (e) {
                      if (mounted) AppToast.showError(context, e);
                    }
                  },
                  child: Text(l10n.niosIdDisconnectAction),
                ),
              ),
          ],
        ),
      if (events.isNotEmpty)
        SettingsSection(
          title: l10n.niosIdSecurityLogSection,
          accentIcon: Icons.history_rounded,
          children: [
            for (final e in events.take(10))
              SettingsListItem.value(
                icon: Icons.shield_outlined,
                title: '${e['event_type']} (${e['outcome']})',
                subtitle: '${e['detail'] ?? ''} · ${e['created_at'] ?? ''}',
              ),
          ],
        ),
    ];
  }
}
