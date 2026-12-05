import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

/// Semantic color resolved for an [InlineKeyboardButtonStyle] under Material 3 Expressive.
class InlineButtonColors {
  const InlineButtonColors({
    required this.background,
    required this.foreground,
    required this.ripple,
  });

  final Color background;
  final Color foreground;
  final Color ripple;

  static InlineButtonColors resolve(
    InlineKeyboardButtonStyle style,
    ColorScheme scheme,
  ) {
    final bool isDark = scheme.brightness == Brightness.dark;

    switch (style) {
      case InlineKeyboardButtonStyle.primary:
        return InlineButtonColors(
          background: scheme.primaryContainer,
          foreground: scheme.onPrimaryContainer,
          ripple: scheme.primary.withValues(alpha: 0.14),
        );

      case InlineKeyboardButtonStyle.success:
        const Color successBase = Color(0xFF1B8A6B);
        return InlineButtonColors(
          background: Color.alphaBlend(
            successBase.withValues(alpha: isDark ? 0.28 : 0.18),
            scheme.surfaceContainerHigh,
          ),
          foreground: isDark
              ? const Color(0xFF8BE0C4)
              : const Color(0xFF0A4E3B),
          ripple: successBase.withValues(alpha: 0.16),
        );

      case InlineKeyboardButtonStyle.warning:
        const Color warningBase = Color(0xFFD97706);
        return InlineButtonColors(
          background: Color.alphaBlend(
            warningBase.withValues(alpha: isDark ? 0.26 : 0.16),
            scheme.surfaceContainerHigh,
          ),
          foreground: isDark
              ? const Color(0xFFFCD34D)
              : const Color(0xFF78350F),
          ripple: warningBase.withValues(alpha: 0.16),
        );

      case InlineKeyboardButtonStyle.danger:
        return InlineButtonColors(
          background: scheme.errorContainer,
          foreground: scheme.onErrorContainer,
          ripple: scheme.error.withValues(alpha: 0.16),
        );

      case InlineKeyboardButtonStyle.defaultStyle:
        return InlineButtonColors(
          background: scheme.surfaceContainerHigh,
          foreground: scheme.onSurface,
          ripple: scheme.onSurface.withValues(alpha: 0.10),
        );
    }
  }
}

/// Renders Telegram-style inline keyboard rows as an M3E connected button matrix.
class InlineKeyboardView extends StatelessWidget {
  const InlineKeyboardView({
    required this.replyMarkup,
    this.isMine = false,
    this.onCallbackQuery,
    this.maxLabelLines = 2,
    super.key,
  });

  final InlineKeyboardMarkup replyMarkup;
  final bool isMine;
  final FutureOr<void> Function(String)? onCallbackQuery;
  final int maxLabelLines;

  @override
  Widget build(BuildContext context) {
    if (replyMarkup.inlineKeyboard.isEmpty) {
      return const SizedBox.shrink();
    }

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final double maxBubbleWidth = MediaQuery.sizeOf(context).width > 600
        ? 520.0
        : MediaQuery.sizeOf(context).width * 0.78;

    return Container(
      constraints: BoxConstraints(minWidth: 80.0, maxWidth: maxBubbleWidth),
      margin: const EdgeInsets.only(top: 5),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final columns = (constraints.maxWidth / (96 * scale.clamp(1, 2)))
              .floor()
              .clamp(1, 4);
          final rows = <List<InlineKeyboardButton>>[];
          for (final row in replyMarkup.inlineKeyboard) {
            for (var offset = 0; offset < row.length; offset += columns) {
              rows.add(
                row.sublist(offset, (offset + columns).clamp(0, row.length)),
              );
            }
          }
          final int rowCount = rows.length;
          return Column(
            crossAxisAlignment: isMine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(rowCount, (int rowIdx) {
              final List<InlineKeyboardButton> row = rows[rowIdx];
              if (row.isEmpty) return const SizedBox.shrink();
              final bool isFirstRow = rowIdx == 0;
              final bool isLastRow = rowIdx == rowCount - 1;

              return Padding(
                padding: EdgeInsets.only(bottom: isLastRow ? 0 : 3),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.max,
                    children: List<Widget>.generate(row.length, (int colIdx) {
                      final InlineKeyboardButton btn = row[colIdx];
                      final bool isFirstCol = colIdx == 0;
                      final bool isLastCol = colIdx == row.length - 1;
                      final BorderRadius radius = BorderRadius.only(
                        topLeft: Radius.circular(
                          isFirstRow && isFirstCol ? 16 : 7,
                        ),
                        topRight: Radius.circular(
                          isFirstRow && isLastCol ? 16 : 7,
                        ),
                        bottomLeft: Radius.circular(
                          isLastRow && isFirstCol ? 16 : 7,
                        ),
                        bottomRight: Radius.circular(
                          isLastRow && isLastCol ? 16 : 7,
                        ),
                      );
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: isFirstCol ? 0 : 1.5,
                            right: isLastCol ? 0 : 1.5,
                          ),
                          child: _InlineButton(
                            key: ValueKey((
                              btn.text,
                              btn.callbackData,
                              btn.url,
                            )),
                            button: btn,
                            borderRadius: radius,
                            scheme: scheme,
                            textTheme: textTheme,
                            onCallbackQuery: onCallbackQuery,
                            maxLabelLines: maxLabelLines,
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

class _InlineButton extends ConsumerStatefulWidget {
  const _InlineButton({
    required this.button,
    required this.borderRadius,
    required this.scheme,
    required this.textTheme,
    required this.onCallbackQuery,
    required this.maxLabelLines,
    super.key,
  });

  final InlineKeyboardButton button;
  final BorderRadius borderRadius;
  final ColorScheme scheme;
  final TextTheme textTheme;
  final FutureOr<void> Function(String)? onCallbackQuery;
  final int maxLabelLines;

  @override
  ConsumerState<_InlineButton> createState() => _InlineButtonState();
}

class _InlineButtonState extends ConsumerState<_InlineButton> {
  static String? _extractMiniAppUsername(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return null;
    if (uri.scheme == 'nios' && uri.host == 'miniapp') {
      final seg = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (seg.isNotEmpty) return seg.first.replaceFirst(RegExp(r'^@+'), '');
    }
    if ((uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.toLowerCase() == 'ni-os.ru' &&
        uri.pathSegments.length >= 2 &&
        uri.pathSegments[0].toLowerCase() == 'miniapps') {
      return uri.pathSegments[1].replaceFirst(RegExp(r'^@+'), '');
    }
    return null;
  }

  bool _busy = false;
  bool _pressed = false;

  Future<void> _handlePress() async {
    if (_busy) return;
    setState(() => _busy = true);
    if (ref.read(uiSettingsProvider).haptics) HapticService.tap();
    try {
      if (widget.button.isMiniApp) {
        context.push('/miniapps/${widget.button.miniApp!.trim()}');
        return;
      }
      if (widget.button.isUrl) {
        final rawUrl = widget.button.url!.trim();
        final miniAppBot = _extractMiniAppUsername(rawUrl);
        if (miniAppBot != null) {
          context.push('/miniapps/$miniAppBot');
          return;
        }
        final launched = await AppUrlLauncher.openUrl(
          context,
          rawUrl,
        );
        if (!launched && mounted) {
          AppToast.showError(context, context.l10n.commonError);
        }
      } else if (widget.button.isCallback) {
        await widget.onCallbackQuery?.call(widget.button.callbackData!);
      }
    } catch (error) {
      if (mounted) AppToast.showError(context, error, onRetry: _handlePress);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final InlineButtonColors colors = InlineButtonColors.resolve(
      widget.button.buttonStyle,
      widget.scheme,
    );
    final bool enabled =
        !_busy && !(widget.button.isCallback && widget.onCallbackQuery == null);

    return Tooltip(
      message: widget.button.text,
      waitDuration: const Duration(milliseconds: 700),
      child: M3PressScale(
        pressed: _pressed || _busy,
        scale: 0.965,
        child: Material(
          color: colors.background,
          shape: RoundedSuperellipseBorder(borderRadius: widget.borderRadius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onHighlightChanged: (bool highlighted) {
              if (_pressed != highlighted && mounted) {
                setState(() => _pressed = highlighted);
              }
            },
            onTap: enabled ? _handlePress : null,
            splashColor: colors.ripple,
            highlightColor: colors.ripple.withValues(alpha: 0.45),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_busy) ...[
                    const AppLoadingIndicator(size: 16),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      widget.button.text,
                      maxLines: widget.maxLabelLines,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: widget.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colors.foreground,
                        letterSpacing: 0.05,
                        height: 1.15,
                      ),
                    ),
                  ),
                  if (widget.button.isUrl) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_outward_rounded,
                      size: 13,
                      color: colors.foreground.withValues(alpha: 0.8),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
