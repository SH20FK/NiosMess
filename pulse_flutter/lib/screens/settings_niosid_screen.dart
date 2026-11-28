import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/services/security/nios_auth_totp.dart';
import 'package:pulse_flutter/services/security/nios_id_security_service.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

class SettingsNiosIdScreen extends ConsumerStatefulWidget {
  const SettingsNiosIdScreen({super.key});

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
        _error = 'Управление NiosID и Authenticator доступно только в мобильном приложении Android/iOS.';
      });
      return;
    }
    final token = ref.read(authProvider).session?.accessToken ?? '';
    if (token.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Требуется авторизация';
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
      final List<String> codes = (res['recovery_codes'] as List? ?? const <dynamic>[])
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
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Резервные коды NiosID'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Сохраните эти 8 одноразовых кодов. Они понадобятся, если вы потеряете телефон. После закрытия окна они больше не будут показаны.',
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  joined,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 15),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: joined));
              AppToast.showSuccess(ctx, 'Коды скопированы');
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Скопировать'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Сохранил'),
          ),
        ],
      ),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final nextCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Смена пароля NiosID'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Текущий пароль'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nextCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Новый пароль (от 10 симв., A-Z, 0-9)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Сменить'),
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
      if (mounted) AppToast.showSuccess(context, 'Пароль NiosID обновлён');
    } catch (e) {
      if (mounted) AppToast.showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SettingsShell(
      title: 'NiosID и Authenticator',
      children: [
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: AppLoadingIndicator()),
          )
        else if (_error != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error!, style: TextStyle(color: scheme.error)),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Повторить')),
                ],
              ),
            ),
          )
        else if (_status != null && _status!['warmed'] != true)
          _buildWarmupLockCard(scheme, _status!)
        else if (_overview != null)
          ..._buildManagementSections(scheme, _overview!),
      ],
    );
  }

  Widget _buildWarmupLockCard(ColorScheme scheme, Map<String, dynamic> status) {
    final int sec = (status['seconds_remaining'] as num?)?.toInt() ?? 0;
    final int days = sec ~/ 86400;
    final int hours = (sec % 86400) ~/ 3600;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.lock_clock_rounded, size: 32, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Сессия на карантине (14 дней)',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Для защиты аккаунта управление NiosID и привязка NiosMess Authenticator открываются только спустя 14 дней после входа с этого устройства.\n\nОсталось примерно: $days дн. $hours ч.',
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildManagementSections(
    ColorScheme scheme,
    Map<String, dynamic> overview,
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
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_user_rounded, color: scheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'NiosMess Authenticator',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Фирменный алгоритм NIOS-AUTH-V1. Стандартный Google Authenticator несовместим с вашим NiosID.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              if (_localCred != null) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: _currentCode));
                    AppToast.showSuccess(context, 'Код скопирован');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(14),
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
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 3,
                                ),
                          ),
                        ),
                        Text(
                          '$_secondsLeftс',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _secondsLeft <= 5
                                ? scheme.error
                                : scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.copy_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 4,
                    width: double.infinity,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: (_secondsLeft / 30).clamp(0.0, 1.0),
                      child: Container(
                        color: _secondsLeft <= 5
                            ? scheme.error
                            : scheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: _enrolling ? null : _enrollDevice,
                icon: const Icon(Icons.phonelink_lock_rounded),
                label: Text(
                  _localCred == null
                      ? 'Включить NiosAuth на этом устройстве'
                      : 'Перевыпустить ключ на этом устройстве',
                ),
              ),
              if (devices.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Привязанные устройства (${devices.length}):',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                for (final d in devices)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(Icons.smartphone_rounded),
                    title: Text(d['device_name']?.toString() ?? 'Device'),
                    subtitle: Text(d['platform']?.toString() ?? ''),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () async {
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
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      SettingsSection(
        title: 'Аккаунт NiosID',
        children: [
          ListTile(
            title: Text(identity['name']?.toString() ?? ''),
            subtitle: Text(
              '${identity['email'] ?? ''} • Регион: ${identity['region'] ?? '—'}',
            ),
            trailing: TextButton(
              onPressed: _showChangePasswordDialog,
              child: const Text('Сменить пароль'),
            ),
          ),
        ],
      ),
      SettingsSection(
        title: 'Активные сессии NiosID (${sessions.length})',
        children: [
          for (final s in sessions)
            ListTile(
              dense: true,
              leading: const Icon(Icons.devices_rounded),
              title: Text(
                (s['device_name']?.toString().isNotEmpty ?? false)
                    ? s['device_name'].toString()
                    : 'Сессия NiosID',
              ),
              subtitle: Text('Активна: ${s['last_active_at'] ?? ''}'),
              trailing: IconButton(
                icon: const Icon(Icons.logout_rounded),
                onPressed: () async {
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
            ListTile(
              title: Text(
                'Завершить все сессии NiosID',
                style: TextStyle(color: scheme.error),
              ),
              onTap: () async {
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
          title: 'Подключённые приложения (${apps.length})',
          children: [
            for (final a in apps)
              ListTile(
                dense: true,
                title: Text(a['name']?.toString() ?? a['id'].toString()),
                subtitle: Text((a['scopes'] as List? ?? const []).join(', ')),
                trailing: TextButton(
                  onPressed: () async {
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
                  child: const Text('Отключить'),
                ),
              ),
          ],
        ),
      if (events.isNotEmpty)
        SettingsSection(
          title: 'Журнал безопасности',
          children: [
            for (final e in events.take(10))
              ListTile(
                dense: true,
                title: Text('${e['event_type']} (${e['outcome']})'),
                subtitle: Text('${e['detail'] ?? ''} • ${e['created_at'] ?? ''}'),
              ),
          ],
        ),
    ];
  }
}
