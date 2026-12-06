import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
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

  bool get _isRu => context.l10n.localeName.startsWith('ru');

  @override
  void initState() {
    super.initState();
    _load();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tickCode());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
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
        _error = _isRu
            ? 'Управление NiosID и Authenticator доступно только в мобильном приложении Android/iOS.'
            : 'NiosID and Authenticator management is only available in the Android/iOS app.';
      });
      return;
    }
    final token = ref.read(authProvider).session?.accessToken ?? '';
    if (token.isEmpty) {
      setState(() {
        _loading = false;
        _error = _isRu ? 'Требуется авторизация' : 'Sign in required';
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
      _tickCode();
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
    final isRu = _isRu;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(isRu ? 'Резервные коды NiosID' : 'NiosID Recovery Codes'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isRu
                    ? 'Сохраните эти 8 одноразовых кодов. Они понадобятся при потере телефона и больше не будут показаны.'
                    : 'Save these 8 one-time recovery codes. They will not be shown again.',
              ),
              const SizedBox(height: 12),
              DecoratedBox(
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
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              HapticService.confirm();
              Clipboard.setData(ClipboardData(text: joined));
              AppToast.showSuccess(
                ctx,
                isRu ? 'Коды скопированы' : 'Codes copied',
              );
            },
            icon: const Icon(Icons.copy_rounded),
            label: Text(isRu ? 'Скопировать' : 'Copy'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(isRu ? 'Сохранил' : 'Saved'),
          ),
        ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final nextCtrl = TextEditingController();
    final isRu = _isRu;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isRu ? 'Смена пароля NiosID' : 'Change NiosID Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: isRu ? 'Текущий пароль' : 'Current password',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nextCtrl,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: isRu
                      ? 'Новый пароль (от 10 симв., A-Z, 0-9)'
                      : 'New password (10+ chars, A-Z, 0-9)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(context.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isRu ? 'Сменить' : 'Update'),
            ),
          ],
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
          AppToast.showSuccess(
            context,
            isRu ? 'Пароль NiosID обновлён' : 'NiosID password updated',
          );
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
    final isRu = _isRu;
    return SettingsShell(
      title: context.l10n.settingsNiosIdSecurity,
      isEmbedded: widget.isEmbedded,
      onRefresh: _load,
      children: [
        if (_loading)
          const SettingsSection(children: [SettingsSkeleton(rows: 4)])
        else if (_error != null)
          SettingsErrorSection(
            title: context.l10n.settingsNiosIdSecurity,
            message: _error!,
            onRetry: _load,
          )
        else if (_status != null && _status!['warmed'] != true)
          _buildWarmupHero(scheme, _status!, isRu)
        else if (_overview != null)
          ..._buildManagementSections(scheme, _overview!, isRu),
      ],
    );
  }

  Widget _buildWarmupHero(
    ColorScheme scheme,
    Map<String, dynamic> status,
    bool isRu,
  ) {
    final int sec = (status['seconds_remaining'] as num?)?.toInt() ?? 0;
    final int days = sec ~/ 86400;
    final int hours = (sec % 86400) ~/ 3600;
    return SettingsHeroCard(
      leadingIcon: Icons.lock_clock_rounded,
      label: isRu ? 'Карантин сессии · 14 дней' : 'Session Warmup · 14 days',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isRu
                ? 'Управление NiosID и привязка Authenticator открываются через 14 дней после входа с нового устройства.'
                : 'NiosID management and Authenticator enrollment unlock 14 days after signing in on a new device.',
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
                isRu
                    ? 'Осталось примерно: $days дн. $hours ч.'
                    : 'Remaining: ~${days}d ${hours}h',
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
    bool isRu,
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
              isRu
                  ? 'Фирменный одноразовый код NiosID. Стандартный Google Authenticator несовместим.'
                  : 'Native NiosID one-time codes (NIOS-AUTH-V1). Standard TOTP apps are incompatible.',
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
                    AppToast.showSuccess(
                      context,
                      isRu ? 'Код скопирован' : 'Code copied',
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            formattedCode,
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
                        Text(
                          isRu ? '$_secondsLeftс' : '${_secondsLeft}s',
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
                    ? (isRu
                          ? 'Включить NiosAuth на этом устройстве'
                          : 'Enable NiosAuth on this device')
                    : (isRu
                          ? 'Перевыпустить ключ на этом устройстве'
                          : 'Rotate key on this device'),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      if (devices.isNotEmpty)
        SettingsSection(
          title: isRu
              ? 'Устройства Authenticator (${devices.length})'
              : 'Authenticator devices (${devices.length})',
          accentIcon: Icons.smartphone_rounded,
          children: [
            for (final d in devices)
              SettingsListItem(
                icon: Icons.smartphone_rounded,
                title: d['device_name']?.toString() ?? 'Device',
                subtitle: d['platform']?.toString(),
                type: SettingsListItemType.action,
                trailing: IconButton(
                  icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
                  onPressed: () async {
                    final ok = await _confirmDanger(
                      title: isRu
                          ? 'Отвязать устройство?'
                          : 'Remove authenticator device?',
                      subtitle: d['device_name']?.toString() ?? '',
                      confirmLabel: context.l10n.commonDelete,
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
        title: isRu ? 'Аккаунт NiosID' : 'NiosID Account',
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
            title: isRu ? 'Сменить пароль NiosID' : 'Change NiosID password',
            onTap: _showChangePasswordDialog,
          ),
        ],
      ),
      SettingsSection(
        title: isRu
            ? 'Активные сессии NiosID (${sessions.length})'
            : 'Active NiosID sessions (${sessions.length})',
        accentIcon: Icons.devices_rounded,
        children: [
          for (final s in sessions)
            SettingsListItem(
              icon: Icons.devices_rounded,
              title: (s['device_name']?.toString().isNotEmpty ?? false)
                  ? s['device_name'].toString()
                  : (isRu ? 'Сессия NiosID' : 'NiosID session'),
              subtitle: s['last_active_at']?.toString(),
              type: SettingsListItemType.action,
              trailing: IconButton(
                icon: Icon(Icons.logout_rounded, color: scheme.error),
                onPressed: () async {
                  final ok = await _confirmDanger(
                    title: isRu ? 'Завершить сессию?' : 'Revoke session?',
                    subtitle: s['device_name']?.toString() ?? '',
                    confirmLabel: isRu ? 'Завершить' : 'Revoke',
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
              title: isRu
                  ? 'Завершить все сессии NiosID'
                  : 'Revoke all NiosID sessions',
              onTap: () async {
                final ok = await _confirmDanger(
                  title: isRu
                      ? 'Завершить все сессии NiosID?'
                      : 'Revoke all NiosID sessions?',
                  subtitle: isRu
                      ? 'Потребуется повторный вход на остальных устройствах.'
                      : 'Other devices will need to sign in again.',
                  confirmLabel: isRu ? 'Завершить все' : 'Revoke all',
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
          title: isRu
              ? 'Подключённые приложения (${apps.length})'
              : 'Connected apps (${apps.length})',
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
                      title: isRu
                          ? 'Отключить приложение?'
                          : 'Disconnect app?',
                      subtitle: a['name']?.toString() ?? '',
                      confirmLabel: isRu ? 'Отключить' : 'Disconnect',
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
                  child: Text(isRu ? 'Отключить' : 'Disconnect'),
                ),
              ),
          ],
        ),
      if (events.isNotEmpty)
        SettingsSection(
          title: isRu ? 'Журнал безопасности' : 'Security log',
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
