import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/widgets/profile/profile_sheet_layout.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';

enum _QrCardPalette { theme, forest, contrast }

/// Expressive Material 3 contact QR card with rounded dots & eyes, centered
/// identity medallion, tappable `@username` pill, and scanner-safe palette
/// switcher (light high-contrast matrix surface preserved in every theme).
class MyQrCodeSheet extends ConsumerStatefulWidget {
  const MyQrCodeSheet({
    this.username,
    this.displayName,
    this.avatarUrl,
    super.key,
  });
  final String? username;
  final String? displayName;
  final String? avatarUrl;

  static Future<void> show(
    BuildContext context, {
    String? username,
    String? displayName,
    String? avatarUrl,
  }) => ProfileSheetLayout.show<void>(
    context,
    isDismissible: true,
    builder: (_) => MyQrCodeSheet(
      username: username,
      displayName: displayName,
      avatarUrl: avatarUrl,
    ),
  );

  @override
  ConsumerState<MyQrCodeSheet> createState() => _MyQrCodeSheetState();
}

class _MyQrCodeSheetState extends ConsumerState<MyQrCodeSheet> {
  _QrCardPalette _palette = _QrCardPalette.theme;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;
    final bool isRu = context.l10n.localeName.startsWith('ru');
    final auth = ref.watch(authProvider);

    final ownUsername = auth.profile?.username ?? auth.session?.username ?? '';
    final resolvedUsername = widget.username?.isNotEmpty == true
        ? widget.username!
        : ownUsername;
    final isSelf = resolvedUsername == ownUsername;
    final name = widget.displayName?.isNotEmpty == true
        ? widget.displayName!
        : isSelf
        ? auth.profile?.displayName ??
              auth.session?.displayName ??
              resolvedUsername
        : resolvedUsername;
    final avatar = widget.avatarUrl ?? (isSelf ? auth.profile?.avatarUrl : null);
    final url = resolvedUsername.isEmpty
        ? 'https://ni-os.ru'
        : Uri.https('ni-os.ru', '/u/$resolvedUsername').toString();

    final Color seedColor = switch (_palette) {
      _QrCardPalette.theme => scheme.primary,
      _QrCardPalette.forest => AppColors.brandForest,
      _QrCardPalette.contrast => const Color(0xFF1A1C1E),
    };
    final ColorScheme qrScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: Brightness.light,
    );
    final Color moduleColor = _palette == _QrCardPalette.contrast
        ? qrScheme.onSurface
        : qrScheme.primary;
    final Color eyeColor = _palette == _QrCardPalette.contrast
        ? qrScheme.onSurface
        : qrScheme.onPrimaryContainer;

    Future<void> copyUrl() async {
      HapticService.confirm();
      await Clipboard.setData(ClipboardData(text: url));
      if (context.mounted) {
        AppToast.showSuccess(context, context.l10n.settingsQrCopied);
      }
    }

    Future<void> copyHandle() async {
      if (resolvedUsername.isEmpty) return;
      HapticService.tap();
      await Clipboard.setData(ClipboardData(text: '@$resolvedUsername'));
      if (context.mounted) {
        AppToast.showSuccess(context, context.l10n.settingsQrCopied);
      }
    }

    return ProfileSheetLayout(
      title: isSelf
          ? context.l10n.settingsQrTitle
          : context.l10n.settingsQrProfileTitle,
      onClose: () => Navigator.of(context).pop(),
      actionLabel: context.l10n.settingsQrCopy,
      onSubmit: copyUrl,
      secondaryAction: TextButton.icon(
        onPressed: () {
          HapticService.tap();
          SharePlus.instance.share(ShareParams(text: url));
        },
        icon: const Icon(Icons.share_outlined),
        label: Text(
          context.l10n.groupProfileShare,
          textAlign: TextAlign.center,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Expressive Identity + QR Hero Card (tonal surface, optical nested radii)
          DecoratedBox(
            decoration: ShapeDecoration(
              color: scheme.surfaceContainerHigh,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  PulseAvatar(
                    name: name,
                    avatarUrl: avatar,
                    radius: 28,
                    fallbackColor: scheme.primaryContainer,
                    textColor: scheme.onPrimaryContainer,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  if (resolvedUsername.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Material(
                      color: scheme.primaryContainer,
                      shape: const StadiumBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: copyHandle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                '@$resolvedUsername',
                                style: textTheme.labelMedium?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.copy_rounded,
                                size: 13,
                                color: scheme.onPrimaryContainer,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  // Scanner-safe light surface QR matrix with rounded modules & center medallion
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 236),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: qrScheme.surface,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Semantics(
                            image: true,
                            label: url,
                            child: ExcludeSemantics(
                              child: RepaintBoundary(
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: <Widget>[
                                    QrImageView(
                                      data: url,
                                      errorCorrectionLevel:
                                          QrErrorCorrectLevel.H,
                                      backgroundColor: qrScheme.surface,
                                      eyeStyle: QrEyeStyle(
                                        eyeShape: QrEyeShape.circle,
                                        color: eyeColor,
                                      ),
                                      dataModuleStyle: QrDataModuleStyle(
                                        dataModuleShape:
                                            QrDataModuleShape.circle,
                                        color: moduleColor,
                                      ),
                                      padding: EdgeInsets.zero,
                                    ),
                                    // Centered NiosMess medallion (safe with Level-H ECC)
                                    DecoratedBox(
                                      decoration: ShapeDecoration(
                                        color: qrScheme.surface,
                                        shape: RoundedSuperellipseBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
                                        child: DecoratedBox(
                                          decoration: ShapeDecoration(
                                            color: moduleColor,
                                            shape: RoundedSuperellipseBorder(
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                            ),
                                          ),
                                          child: SizedBox(
                                            width: 28,
                                            height: 28,
                                            child: Center(
                                              child: Text(
                                                'N',
                                                style: textTheme.titleSmall
                                                    ?.copyWith(
                                                      color: qrScheme.surface,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Compact QR palette selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _QrPaletteChip(
                label: isRu ? 'Тема' : 'Theme',
                selected: _palette == _QrCardPalette.theme,
                swatch: scheme.primary,
                onTap: () {
                  HapticService.selection();
                  setState(() => _palette = _QrCardPalette.theme);
                },
              ),
              const SizedBox(width: 8),
              _QrPaletteChip(
                label: isRu ? 'Лес' : 'Forest',
                selected: _palette == _QrCardPalette.forest,
                swatch: AppColors.brandForest,
                onTap: () {
                  HapticService.selection();
                  setState(() => _palette = _QrCardPalette.forest);
                },
              ),
              const SizedBox(width: 8),
              _QrPaletteChip(
                label: isRu ? 'Контраст' : 'Contrast',
                selected: _palette == _QrCardPalette.contrast,
                swatch: scheme.onSurface,
                onTap: () {
                  HapticService.selection();
                  setState(() => _palette = _QrCardPalette.contrast);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            context.l10n.settingsQrHint,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _QrPaletteChip extends StatelessWidget {
  const _QrPaletteChip({
    required this.label,
    required this.selected,
    required this.swatch,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color swatch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected
          ? scheme.secondaryContainer
          : scheme.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox(width: 10, height: 10),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: textTheme.labelMedium?.copyWith(
                  color: selected
                      ? scheme.onSecondaryContainer
                      : scheme.onSurfaceVariant,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
