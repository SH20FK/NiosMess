import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/ai/ai_action.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';

/// Opens the AI assistant sheet. Resolves with the chosen action and, for
/// translations, the target language, or `null` when dismissed.
Future<(AiAction, String? targetLanguage)?> showAiActionsSheet(
  BuildContext context,
) => AppModal.showSheet<(AiAction, String? targetLanguage)>(
  context: context,
  builder: (BuildContext ctx) => const AiActionsSheet(),
);

class AiActionsSheet extends StatelessWidget {
  const AiActionsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme tt = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Header
            Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.primaryContainer,
                    shape: AppRadii.superellipse(12),
                  ),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: scheme.onPrimaryContainer,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  context.l10n.chatAiAssistant,
                  style: tt.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Consumer(
                  builder: (BuildContext context, WidgetRef ref, _) {
                    final usage = ref.watch(
                      authProvider.select((a) => a.profile?.aiUsage),
                    );
                    if (usage == null || !usage.isAvailable) {
                      return const SizedBox.shrink();
                    }
                    final double remainingPercent = usage.remainingPercent;
                    final String pctStr = remainingPercent.toStringAsFixed(
                      remainingPercent.truncateToDouble() == remainingPercent
                          ? 0
                          : 1,
                    );
                    return Material(
                      color: scheme.secondaryContainer,
                      shape: const StadiumBorder(),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              size: 14,
                              color: scheme.onSecondaryContainer,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$pctStr% символов',
                              style: tt.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 2-column action cards
            Row(
              children: <Widget>[
                Expanded(
                  child: _AiActionCard(
                    icon: Icons.spellcheck_rounded,
                    label: context.l10n.chatAiFixErrors,
                    scheme: scheme,
                    onTap: () {
                      HapticService.tap();
                      Navigator.of(context).pop((AiAction.correct, null));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AiActionCard(
                    icon: Icons.business_center_rounded,
                    label: context.l10n.chatAiFormal,
                    scheme: scheme,
                    onTap: () {
                      HapticService.tap();
                      Navigator.of(context).pop((AiAction.rewriteFormal, null));
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              context.l10n.chatAiTranslate,
              style: tt.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final (String flag, String name, String code)
                    in const <(String, String, String)>[
                      ('🇬🇧', 'English', 'en'),
                      ('🇪🇸', 'Español', 'es'),
                      ('🇨🇳', '中文', 'zh'),
                      ('🇷🇺', 'Русский', 'ru'),
                    ])
                  _TranslateLanguagePill(
                    label: '$flag $name',
                    onTap: () {
                      HapticService.tap();
                      Navigator.of(context).pop((AiAction.translate, code));
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TranslateLanguagePill extends StatelessWidget {
  const _TranslateLanguagePill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Material(
      color: scheme.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Text(
            label,
            style: textTheme.labelLarge?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _AiActionCard extends StatefulWidget {
  const _AiActionCard({
    required this.icon,
    required this.label,
    required this.scheme,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  State<_AiActionCard> createState() => _AiActionCardState();
}

class _AiActionCardState extends State<_AiActionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return M3PressScale(
      pressed: _pressed,
      scale: 0.96,
      child: Material(
        color: widget.scheme.surfaceContainerHigh,
        shape: AppShape.cardBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (bool highlighted) {
            if (_pressed != highlighted && mounted) {
              setState(() => _pressed = highlighted);
            }
          },
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: widget.scheme.primaryContainer,
                    shape: AppRadii.superellipse(12),
                  ),
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Icon(
                      widget.icon,
                      color: widget.scheme.onPrimaryContainer,
                      size: 19,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  widget.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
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
