import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

/// The account at the top of the settings hub: who is signed in, and the way
/// into the Account section. Changing the photo, the QR code and profile
/// editing live inside that section, not on the card.
class SettingsProfileCard extends StatelessWidget {
  const SettingsProfileCard({
    required this.displayName,
    required this.username,
    required this.onTap,
    this.avatarUrl,
    this.dense = false,
    super.key,
  });

  /// One low row at the foot of a navigation list: a small photo, a line
  /// for the name and a line for the username, no chevron.
  final bool dense;

  final String displayName;
  final String username;
  final String? avatarUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final Color foreground = scheme.onSurface;
    final Color secondary = scheme.onSurfaceVariant;
    return Semantics(
      container: true,
      button: true,
      child: PressableSurface(
        key: const ValueKey<String>('settings-profile-card'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(
          SettingsSection.outerRadius(context),
        ),
        color: scheme.surfaceContainerHigh,
        padding: EdgeInsets.all(dense ? AppSpacing.md : AppSpacing.lg),
        child: Semantics(
          label: username.isEmpty ? displayName : '$displayName, @$username',
          excludeSemantics: true,
          child: Row(
            children: <Widget>[
              if (dense)
                PulseAvatar(
                  name: displayName,
                  avatarUrl: avatarUrl,
                  radius: 16,
                  fallbackColor: scheme.primaryContainer,
                  textColor: scheme.onPrimaryContainer,
                )
              else
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.28),
                      width: 2,
                    ),
                  ),
                  child: PulseAvatar(
                    name: displayName,
                    avatarUrl: avatarUrl,
                    radius: 28,
                    fallbackColor: scheme.primaryContainer,
                    textColor: scheme.onPrimaryContainer,
                  ),
                ),
              SizedBox(width: dense ? AppSpacing.md : AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Builder(
                      builder: (BuildContext context) {
                        final String trimmedName = displayName.trim();
                        final bool singleWord = !trimmedName.contains(
                          RegExp(r'\s+'),
                        );
                        final TextStyle? nameStyle =
                            (dense ? text.titleSmall : text.titleLarge)
                                ?.copyWith(
                                  color: foreground,
                                  fontWeight: FontWeight.w700,
                                );
                        final Widget textWidget = Text(
                          displayName,
                          maxLines: dense || singleWord ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: nameStyle,
                        );
                        if (!dense &&
                            singleWord &&
                            trimmedName.length <= 20) {
                          return FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: textWidget,
                          );
                        }
                        return textWidget;
                      },
                    ),
                    if (username.isNotEmpty) ...<Widget>[
                      if (!dense) const SizedBox(height: 6),
                      if (dense)
                        Text(
                          '@$username',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(color: secondary),
                        )
                      else
                        DecoratedBox(
                          decoration: ShapeDecoration(
                            color: scheme.primaryContainer.withValues(
                              alpha: 0.72,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            child: Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelMedium?.copyWith(
                                color: scheme.onPrimaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (!dense) ...<Widget>[
                const SizedBox(width: AppSpacing.md),
                SizedBox.square(
                  dimension: 32,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: secondary,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
