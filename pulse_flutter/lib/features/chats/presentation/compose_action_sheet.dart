import 'package:material_color_utilities/material_color_utilities.dart' show Blend;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/features/chats/domain/compose_action.dart';

Future<void> openComposeActions(BuildContext context) async {
  final bool isWide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;

  final ComposeActionId? selectedAction = isWide
      ? await AppModal.showDialog<ComposeActionId>(
          context: context,
          maxWidth: 440,
          builder: (dialogContext) => const _ComposeActionContent(),
        )
      : await AppModal.showSheet<ComposeActionId>(
          context: context,
          showDragHandle: true,
          builder: (sheetContext) => const _ComposeActionContent(),
        );

  if (selectedAction == null || !context.mounted) return;

  switch (selectedAction) {
    case ComposeActionId.message:
      context.push('/new-message');
    case ComposeActionId.group:
      context.push('/new-group/members');
    case ComposeActionId.channel:
      context.push('/new-channel');
    case ComposeActionId.secret:
      context.push('/new-message?mode=secret');
    case ComposeActionId.joinLink:
      context.push('/join');
  }
}

class _ComposeActionContent extends ConsumerWidget {
  const _ComposeActionContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final actions = buildComposeActions(
      context,
    ).where((action) => action.available);

    final List<ComposeActionDescriptor> visibleActions = actions.toList();
    final bool isDark = theme.brightness == Brightness.dark;
    final Color groupAccent = Color(
      Blend.harmonize(0xFF00897B, scheme.primary.toARGB32()),
    );
    final Color groupBg = Color.alphaBlend(
      groupAccent.withValues(alpha: isDark ? 0.24 : 0.16),
      scheme.surfaceContainerHigh,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 4, bottom: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text(
              context.l10n.inboxComposeTitle,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < visibleActions.length; i++) ...<Widget>[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 68,
                      color: scheme.outlineVariant.withValues(alpha: 0.22),
                    ),
                  Builder(
                    builder: (BuildContext context) {
                      final ComposeActionDescriptor action = visibleActions[i];
                      final (Color bg, Color fg) = switch (action.id) {
                        ComposeActionId.message => (
                          scheme.primaryContainer,
                          scheme.onPrimaryContainer,
                        ),
                        ComposeActionId.group => (groupBg, groupAccent),
                        ComposeActionId.channel => (
                          scheme.tertiaryContainer,
                          scheme.onTertiaryContainer,
                        ),
                        ComposeActionId.secret => (
                          scheme.secondaryContainer,
                          scheme.onSecondaryContainer,
                        ),
                        ComposeActionId.joinLink => (
                          scheme.surfaceContainerHighest,
                          scheme.onSurfaceVariant,
                        ),
                      };
                      return ListTile(
                        enabled: action.available,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        leading: Container(
                          width: 44,
                          height: 44,
                          decoration: ShapeDecoration(
                            color: bg,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Icon(action.icon, size: 22, color: fg),
                        ),
                        title: Text(
                          action.title,
                          style: textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: action.id == ComposeActionId.secret
                            ? Text(
                                action.subtitle,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              )
                            : null,
                        onTap: () {
                          if (ref.read(
                            uiSettingsProvider.select((s) => s.haptics),
                          )) {
                            HapticService.tap();
                          }
                          Navigator.of(context).pop(action.id);
                        },
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
