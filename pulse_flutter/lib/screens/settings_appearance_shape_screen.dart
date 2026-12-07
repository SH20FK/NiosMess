import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/features/settings/presentation/settings_row.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

/// The geometry page of the appearance settings: the two radii the interface
/// listens to and the outline of the avatars. The UI radius rounds every card,
/// dialog and system panel; the message radius shapes the chat bubbles; the
/// avatar shape reaches every avatar through `PulseAvatar`, so one choice
/// covers the chat list, the messages and the profiles.
class SettingsAppearanceShapeScreen extends ConsumerWidget {
  const SettingsAppearanceShapeScreen({this.isEmbedded = false, super.key});

  final bool isEmbedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final double uiCornerRadius = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.uiCornerRadius),
    );
    final double messageBubbleRadius = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.messageBubbleRadius),
    );
    final AvatarShape avatarShape = ref.watch(
      uiSettingsProvider.select((UiSettingsState s) => s.avatarShape),
    );
    // The hero shows the avatar of the account that is signed in, so the
    // choice is answered by the photo and initials the user knows.
    final String avatarName = ref.watch(
      authProvider.select(
        (AuthState s) =>
            s.profile?.displayName ?? s.session?.displayName ?? '',
      ),
    );
    final String? avatarUrl = ref.watch(
      authProvider.select((AuthState s) => s.profile?.avatarUrl),
    );

    final AppLocalizations l10n = context.l10n;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final String avatarShapeLabel = avatarShape == AvatarShape.circle
        ? l10n.appearanceAvatarShapeCircle
        : l10n.appearanceAvatarShapeSquircle;

    final String screenTitle = l10n.appearanceShapeAndCorners;

    return SettingsShell(
      title: screenTitle,
      isEmbedded: isEmbedded,
      hero: SettingsHeroCard(
        label: screenTitle,
        leadingIcon: Icons.rounded_corner_rounded,
        child: Row(
          children: <Widget>[
            PulseAvatar(
              radius: 26,
              name: avatarName.isEmpty ? 'NiosMess' : avatarName,
              avatarUrl: avatarUrl,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    avatarShapeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: <Widget>[
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.primaryContainer,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(
                              (uiCornerRadius * 0.6).clamp(6.0, 14.0),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            l10n.appearanceShapeUiPill(uiCornerRadius.toInt()),
                            style: text.labelSmall?.copyWith(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.secondaryContainer,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(
                              (messageBubbleRadius * 0.6).clamp(6.0, 14.0),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            l10n.appearanceShapeChatPill(
                              messageBubbleRadius.toInt(),
                            ),
                            style: text.labelSmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      children: [
        SettingsSection(
          children: [
            SettingsAnchor(
              id: 'avatar_shape',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SettingsListItem.value(
                    icon: Icons.person_rounded,
                    title: l10n.appearanceAvatarShape,
                    subtitle: l10n.appearanceAvatarShapeDesc,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: SettingsChoiceButtons<AvatarShape>(
                      showSelectedIcon: false,
                      segments: <ButtonSegment<AvatarShape>>[
                        ButtonSegment<AvatarShape>(
                          value: AvatarShape.circle,
                          label: Text(context.l10n.appearanceAvatarShapeCircle),
                          icon: const Icon(
                            Icons.circle_outlined,
                            size: 18,
                          ),
                        ),
                        ButtonSegment<AvatarShape>(
                          value: AvatarShape.squircle,
                          label: Text(
                            context.l10n.appearanceAvatarShapeSquircle,
                          ),
                          icon: const Icon(
                            Icons.rounded_corner_rounded,
                            size: 18,
                          ),
                        ),
                      ],
                      selected: <AvatarShape>{avatarShape},
                      onSelectionChanged: (Set<AvatarShape> selected) {
                        ref
                            .read(uiSettingsProvider.notifier)
                            .setAvatarShape(selected.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SettingsSection(
          children: [
            SettingsAnchor(
              id: 'ui_corner_radius',
              child: _SliderSettingTile(
                icon: Icons.rounded_corner_rounded,
                title: context.l10n.appearanceUiRounding,
                subtitle: context.l10n.appearanceUiRoundingDesc,
                value: uiCornerRadius,
                min: 8.0,
                max: 28.0,
                divisions: 20,
                // The corners follow the thumb, so the page and the preview
                // round while it is dragged instead of after it is released.
                onChanged: (double val) {
                  ref.read(uiSettingsProvider.notifier).setUiCornerRadius(val);
                },
              ),
            ),
            _SliderSettingTile(
              icon: Icons.chat_bubble_outline_rounded,
              title: context.l10n.appearanceMessageRounding,
              subtitle: context.l10n.appearanceMessageRoundingDesc,
              value: messageBubbleRadius,
              min: 8.0,
              max: 28.0,
              divisions: 20,
              // The bubbles in the hero above change with the thumb, the
              // same live answer the UI radius gives to the page itself.
              onChanged: (double val) {
                ref
                    .read(uiSettingsProvider.notifier)
                    .setMessageBubbleRadius(val);
              },
            ),
          ],
        ),
      ],
    );
  }
}

class _SliderSettingTile extends StatefulWidget {
  const _SliderSettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;
  @override
  State<_SliderSettingTile> createState() => _SliderSettingTileState();
}

class _SliderSettingTileState extends State<_SliderSettingTile> {
  bool _isDragging = false;
  late double _localValue;
  @override
  void initState() {
    super.initState();
    _localValue = widget.value;
  }

  @override
  void didUpdateWidget(covariant _SliderSettingTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging) _localValue = widget.value;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SettingsListItem.value(
        icon: widget.icon,
        title: widget.title,
        subtitle: widget.subtitle,
        value: '${_localValue.toInt()} dp',
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: SliderTheme(
          data: SliderTheme.of(context).copyWith(trackHeight: 16),
          child: Slider(
            value: _localValue.clamp(widget.min, widget.max),
            min: widget.min,
            max: widget.max,
            divisions: widget.divisions,
            label: '${_localValue.toInt()} dp',
            onChangeStart: (_) => setState(() => _isDragging = true),
            onChangeEnd: (_) => setState(() => _isDragging = false),
            onChanged: (value) {
              setState(() => _localValue = value);
              // Applied while dragging: the corners of the page and of the
              // preview move with the thumb.
              widget.onChanged(value);
            },
          ),
        ),
      ),
    ],
  );
}
