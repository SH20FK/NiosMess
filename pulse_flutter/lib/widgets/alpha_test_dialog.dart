import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/about/morphing_brand_mark.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AlphaTestDialog {
  static const String _key = 'alpha_test_acknowledged';

  static Future<void> markAcknowledged() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_key, true)) {
      throw StateError('alpha_ack_write_failed');
    }
  }

  static Future<void> showIfFirstLaunch(BuildContext context) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if ((prefs.getBool(_key) ?? false) || !context.mounted) return;
    await show(context, requireAcknowledgement: true);
  }

  static Future<void> show(
    BuildContext context, {
    bool requireAcknowledgement = false,
  }) => AppModal.showSheet<void>(
    context: context,
    isDismissible: !requireAcknowledgement,
    enableDrag: !requireAcknowledgement,
    showDragHandle: !requireAcknowledgement,
    builder: (_) => const _AlphaTestContent(),
  );
}

class _AlphaTestContent extends StatefulWidget {
  const _AlphaTestContent();

  @override
  State<_AlphaTestContent> createState() => _AlphaTestContentState();
}

class _AlphaTestContentState extends State<_AlphaTestContent> {
  bool _saving = false;
  bool _pressed = false;

  Future<void> _acknowledge() async {
    if (_saving) return;
    HapticService.confirm();
    setState(() => _saving = true);
    try {
      await AlphaTestDialog.markAcknowledged();
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.showError(context, context.l10n.commonError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool reduceMotion = context.reduceMotion;
    final BorderRadius ctaRadius = BorderRadius.circular(_pressed ? 16 : 27);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Brand Mark + Expressive Alpha Pill ──
          Center(
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: MorphingBrandMark(size: 68),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: AppRadii.fullRadius,
                    border: Border.all(
                      color: scheme.surfaceContainerLow,
                      width: 2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.science_rounded,
                        size: 12,
                        color: scheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'ALPHA',
                        style: TextStyle(
                          fontFamily: AppFonts.headline,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── Title & Body ──
          Semantics(
            namesRoute: true,
            header: true,
            child: Text(
              context.l10n.alphaDialogTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: AppFonts.headline,
                fontSize: 24,
                height: 1.18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: scheme.onSurface,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            context.l10n.alphaDialogBody,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),

          // ── Feedback Section (M3E Contained Asymmetric List 20dp / 4dp) ──
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              context.l10n.alphaDialogReportTo,
              style: textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          _DeveloperContactTile(
            handle: '@hello_sanlsan',
            avatarAsset: 'assets/developers/Sanlsan_clean.png',
            isTop: true,
            scheme: scheme,
            textTheme: textTheme,
            onTap: () {
              HapticService.tap();
              AppUrlLauncher.openUrl(context, 'https://t.me/hello_sanlsan');
            },
          ),
          const SizedBox(height: 2),
          _DeveloperContactTile(
            handle: '@sh20fk',
            avatarAsset: 'assets/developers/SH20FK_clean.png',
            isTop: false,
            scheme: scheme,
            textTheme: textTheme,
            onTap: () {
              HapticService.tap();
              AppUrlLauncher.openUrl(context, 'https://t.me/sh20fk');
            },
          ),
          const SizedBox(height: 24),

          // ── Full-Width Press-Morphing Primary Button ──
          GestureDetector(
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: AnimatedScale(
              scale: _pressed && !reduceMotion ? 0.97 : 1.0,
              duration: reduceMotion ? Duration.zero : M3Durations.short3,
              curve: M3SpringCurves.spatialFast,
              child: SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: _saving ? null : _acknowledge,
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    elevation: 0,
                    shape: RoundedSuperellipseBorder(borderRadius: ctaRadius),
                  ),
                  child: _saving
                      ? AppLoadingIndicator(size: 20, color: scheme.onPrimary)
                      : Text(
                          context.l10n.alphaDialogUnderstood,
                          style: TextStyle(
                            fontFamily: AppFonts.ui,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimary,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeveloperContactTile extends StatelessWidget {
  const _DeveloperContactTile({
    required this.handle,
    required this.avatarAsset,
    required this.isTop,
    required this.scheme,
    required this.textTheme,
    required this.onTap,
  });

  final String handle;
  final String avatarAsset;
  final bool isTop;
  final ColorScheme scheme;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.vertical(
      top: Radius.circular(isTop ? 20 : 4),
      bottom: Radius.circular(isTop ? 4 : 20),
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHigh,
        shape: RoundedSuperellipseBorder(borderRadius: borderRadius),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: borderRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.asset(
                        avatarAsset,
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 40,
                          height: 40,
                          color: scheme.primaryContainer,
                          child: Icon(
                            Icons.person_rounded,
                            size: 20,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: scheme.surfaceContainerHigh,
                            width: 1.8,
                          ),
                        ),
                        child: Center(
                          child: SvgPicture.asset(
                            'assets/svg/telegram_logo.svg',
                            width: 10,
                            height: 10,
                            colorFilter: ColorFilter.mode(
                              scheme.onPrimary,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        handle,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      Text(
                        'Telegram',
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.north_east_rounded,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
