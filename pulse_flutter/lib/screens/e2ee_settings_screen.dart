import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/storage/cache_service.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/secret_chat_provider.dart';
import 'package:pulse_flutter/repositories/auth_repository.dart';
import 'package:pulse_flutter/services/ordinary_e2ee/ordinary_e2ee_service.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/settings/ordinary_e2ee_settings.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

class E2eeSettingsScreen extends ConsumerStatefulWidget {
  const E2eeSettingsScreen({this.isEmbedded = false, super.key});

  final bool isEmbedded;

  @override
  ConsumerState<E2eeSettingsScreen> createState() => _E2eeSettingsScreenState();
}

class _E2eeSettingsScreenState extends ConsumerState<E2eeSettingsScreen> {
  bool _loading = true;
  int _generation = 0;
  ProviderSubscription<(int?, String?)>? _accountSubscription;
  bool _hasKey = false;
  String? _fingerprint;
  String? _error;

  @override
  void initState() {
    super.initState();
    _accountSubscription = ref.listenManual(
      authProvider.select((a) => (a.session?.userId, a.session?.accessToken)),
      (_, _) {
        _generation++;
        if (mounted) {
          setState(() {
            _loading = true;
            _hasKey = false;
            _fingerprint = null;
            _error = null;
          });
        }
        _checkKey();
      },
    );
    _checkKey();
  }

  bool _current(int generation) => mounted && generation == _generation;

  @override
  void dispose() {
    _generation++;
    _accountSubscription?.close();
    super.dispose();
  }

  Future<void> _checkKey() async {
    final generation = _generation;
    try {
      final secret = await ref.read(secretChatCoordinatorProvider.future);
      final hasKey = secret != null;
      final fp = secret == null
          ? null
          : base64Decode(secret.engine.edPublicKey)
                .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
                .join();
      if (!_current(generation)) return;
      setState(() {
        _hasKey = hasKey;
        _fingerprint = fp;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (_current(generation)) {
        setState(() {
          _loading = false;
          _error = context.l10n.secretCreateFailed;
        });
      }
    }
  }

  /// Pull to refresh re-reads the same local identity the page was opened
  /// with. The key lives on the device, so there is nothing to fetch; the
  /// gesture must still do what it does on every neighbouring page.
  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _error = null);
    await _checkKey();
  }

  /// The failure card's retry. Unlike the gesture, it starts the provider
  /// again: a failed future is cached, so re-reading it alone would raise the
  /// same error without ever opening the account.
  Future<void> _retry() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    ref.invalidate(secretChatCoordinatorProvider);
    await _checkKey();
  }

  Future<void> _generateKey() async {
    if (_loading) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    if (!mounted) return;

    try {
      final secret = await ref.read(secretChatCoordinatorProvider.future);
      if (!_current(generation)) return;
      if (secret == null) throw StateError('Secret account unavailable');
      await secret.register();
      if (!_current(generation)) return;
      await _checkKey();
      if (!_current(generation)) return;
      setState(() {
        _hasKey = true;
        _loading = false;
      });
      if (!mounted) return;
      AppToast.showSuccess(context, context.l10n.e2eeKeyGenerated);
    } catch (_) {
      if (!_current(generation)) return;
      setState(() {
        _loading = false;
        _error = context.l10n.secretCreateFailed;
      });
    }
  }

  Future<void> _eraseSecretChats() async {
    if (_loading) return;
    final generation = _generation;
    final bool? confirmed = await showAppConfirmDialog(
      context: context,
      title: context.l10n.e2eeEraseConfirmTitle,
      subtitle: context.l10n.e2eeEraseConfirmBody,
      confirmLabel: context.l10n.e2eeEraseConfirm,
      cancelLabel: context.l10n.commonCancel,
      icon: Icons.delete_sweep_rounded,
      destructive: true,
    );
    if (confirmed != true || !_current(generation)) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    if (!mounted) return;

    try {
      final secret = await ref.read(secretChatCoordinatorProvider.future);
      if (!_current(generation)) return;
      if (secret == null) throw StateError('Secret account unavailable');
      final result = await ref
          .read(authRepositoryProvider)
          .eraseSecret(secret.engine.publicKey);
      if (!_current(generation)) return;
      await SecretChatCoordinator.eraseAccount(secret.userId);
      if (!_current(generation)) return;
      final cache = ref.read(cacheServiceProvider);
      await cache.saveChats(
        cache.getCachedChats().where((chat) => !chat.isSecret).toList(),
      );
      if (!_current(generation)) return;
      ref.invalidate(secretChatCoordinatorProvider);
      ref.invalidate(chatsProvider);
      setState(() {
        _hasKey = false;
        _fingerprint = null;
        _loading = false;
      });
      if (!mounted) return;
      AppToast.showSuccess(
        context,
        context.l10n.e2eeEraseDone(
          result.deletedChatsCount,
          result.deletedFilesCount,
        ),
      );
    } catch (_) {
      if (!_current(generation)) return;
      setState(() {
        _loading = false;
        _error = context.l10n.secretCreateFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final AppLocalizations l10n = context.l10n;
    final bool isRu = l10n.localeName.startsWith('ru');

    return SettingsShell(
      title: l10n.e2eeScreenTitle,
      isEmbedded: widget.isEmbedded,
      hero: SettingsBentoHero(
        metrics: <SettingsBentoMetric>[
          SettingsBentoMetric(
            icon: _hasKey ? Icons.verified_user_rounded : Icons.vpn_key_outlined,
            label: l10n.e2eeDeviceKey,
            value: _loading
                ? '…'
                : _hasKey
                ? (isRu ? 'Активен' : 'Ready')
                : (isRu ? 'Не создан' : 'Not set'),
            accent: !_loading && _hasKey,
            warning: !_loading && !_hasKey && _error == null,
            onTap: !_loading && !_hasKey ? _generateKey : null,
          ),
          SettingsBentoMetric(
            icon: Icons.enhanced_encryption_rounded,
            label: isRu ? 'Протокол' : 'Protocol',
            value: 'Double Ratchet',
            subtitle: 'X25519 + Ed25519',
          ),
        ],
      ),
      onRefresh: _refresh,
      children: [
        // The failure used to be a red sentence only; a live region announces
        // it when it appears, and the retry sits where the reader already is.
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: SettingsErrorSection(
              title: context.l10n.commonError,
              message: _error!,
              onRetry: _retry,
            ),
          ),
        // Secret chats: the key of this device is the page's own subject, so
        // its state lives here and nowhere else — not in a summary card
        // above the sections.
        SettingsSection(
          title: context.l10n.e2eeDeviceKey,
          accentIcon: Icons.vpn_key_rounded,
          children: [
            if (_loading)
              const SettingsSkeleton(rows: 2)
            else if (!_hasKey)
              SettingsListItem.nav(
                icon: Icons.vpn_key_outlined,
                title: context.l10n.e2eeNoKeyPair,
                subtitle: context.l10n.e2eeGenerateKeyPair,
                iconColor: scheme.onSurfaceVariant,
                onTap: _generateKey,
              )
            else ...[
              SettingsListItem.value(
                icon: Icons.verified_user_outlined,
                title: context.l10n.e2eeKeyPairReady,
              ),
              if (_fingerprint != null)
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.surfaceContainerHigh,
                      shape: AppRadii.superellipse(AppRadii.of(context).md),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: SelectableText(
                        _fingerprint!,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 0.8,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
        if (_hasKey)
          SettingsSection(
            title: context.l10n.settingsDangerZone,
            accentIcon: Icons.delete_sweep_rounded,
            accentColor: scheme.errorContainer,
            accentForeground: scheme.onErrorContainer,
            children: [
              SettingsListItem(
                icon: Icons.delete_sweep_rounded,
                title: context.l10n.e2eeEraseTitle,
                subtitle: context.l10n.e2eeEraseSubtitle,
                type: SettingsListItemType.danger,
                enabled: !_loading,
                onTap: _eraseSecretChats,
              ),
            ],
          ),
        SettingsSection(
          title: context.l10n.e2eeHowItWorks,
          accentIcon: Icons.info_outline_rounded,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Text(
                context.l10n.secretDescription,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
        // Personal chats, encrypted on top of the ordinary transport: the
        // widget brings its own sections and logic, untouched.
        OrdinaryE2eeSettings(key: ObjectKey(ref.watch(ordinaryE2eeProvider))),
      ],
    );
  }
}

