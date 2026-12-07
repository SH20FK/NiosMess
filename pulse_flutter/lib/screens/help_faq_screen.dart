import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/widgets/settings/settings_group_scope.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

/// Dedicated Help & FAQ Screen with real-time query filtering and support actions.
class HelpFaqScreen extends ConsumerStatefulWidget {
  const HelpFaqScreen({
    this.isEmbedded = false,
    super.key,
  });

  final bool isEmbedded;

  @override
  ConsumerState<HelpFaqScreen> createState() => _HelpFaqScreenState();
}

class _HelpFaqScreenState extends ConsumerState<HelpFaqScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final String text = _searchController.text.trim().toLowerCase();
    if (_searchQuery != text) {
      setState(() => _searchQuery = text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final l = context.l10n;

    final List<(String, String)> allFaqs = <(String, String)>[
      (l.aboutFaqQ1, l.aboutFaqA1),
      (l.aboutFaqQ2, l.aboutFaqA2),
      (l.aboutFaqQ3, l.aboutFaqA3),
      (l.aboutFaqQ4, l.aboutFaqA4),
      (l.aboutFaqQ5, l.aboutFaqA5),
      (l.aboutFaqQ6, l.aboutFaqA6),
      (l.aboutFaqQ7, l.aboutFaqA7),
      (l.aboutFaqQ8, l.aboutFaqA8),
      (l.aboutFaqQ9, l.aboutFaqA9),
      (l.aboutFaqQ10, l.aboutFaqA10),
    ];

    final List<(String, String)> filteredFaqs = _searchQuery.isEmpty
        ? allFaqs
        : allFaqs.where(((String, String) item) {
            final String q = item.$1.toLowerCase();
            final String a = item.$2.toLowerCase();
            return q.contains(_searchQuery) || a.contains(_searchQuery);
          }).toList();

    return SettingsShell(
      title: l.aboutFaqAction,
      isEmbedded: widget.isEmbedded,
      children: <Widget>[
        SearchBar(
          controller: _searchController,
          hintText: l.aboutSearchFaqHint,
          leading: Icon(Icons.search_rounded, color: scheme.onSurfaceVariant),
          trailing: <Widget>[
            if (_searchQuery.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close_rounded),
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                onPressed: () {
                  _searchController.clear();
                  HapticService.tap();
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        if (filteredFaqs.isEmpty)
          EmptyStateWidget(
            compact: true,
            icon: Icons.search_off_rounded,
            title: l.aboutNoFaqResults,
          )
        else
          SettingsSection(
            animateEntrance: false,
            children: <Widget>[
              for (final (String q, String a) in filteredFaqs)
                _ExpandableFaqTile(question: q, answer: a),
            ],
          ),
        SettingsSection(
          animateEntrance: false,
          children: <Widget>[
            SettingsListItem.nav(
              icon: Icons.support_agent_rounded,
              iconColor: scheme.onPrimaryContainer,
              iconContainerColor: scheme.primaryContainer,
              title: l.aboutContactSupportAction,
              subtitle: l.settingsHelpSupportSubtitle,
              onTap: () {
                HapticService.tap();
                context.push('/support');
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _ExpandableFaqTile extends StatefulWidget {
  const _ExpandableFaqTile({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;

  @override
  State<_ExpandableFaqTile> createState() => _ExpandableFaqTileState();
}

class _ExpandableFaqTileState extends State<_ExpandableFaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final SettingsGroupScope? group = SettingsGroupScope.maybeOf(context);

    return InkWell(
      customBorder: group != null
          ? RoundedSuperellipseBorder(borderRadius: group.borderRadius)
          : null,
      onTap: () {
        HapticService.selection();
        setState(() => _expanded = !_expanded);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.question,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0.0,
                    duration: M3Durations.short4,
                    curve: M3SpringCurves.spatialDefault,
                    child: Icon(
                      Icons.expand_more_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              AnimatedCrossFade(
                firstChild: const SizedBox(width: double.infinity, height: 0),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    widget.answer,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.45,
                      fontSize: 13,
                    ),
                  ),
                ),
                crossFadeState: _expanded
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: M3Durations.short4,
                firstCurve: M3SpringCurves.effectsDefault,
                secondCurve: M3SpringCurves.effectsDefault,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
