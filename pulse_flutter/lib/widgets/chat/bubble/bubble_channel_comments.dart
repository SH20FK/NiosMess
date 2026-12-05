import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';

class ChannelCommentsBar extends StatelessWidget {
  const ChannelCommentsBar({
    required this.commentsCount,
    required this.scheme,
    required this.textTheme,
    required this.onTap,
    this.borderRadius = 8.0,
    super.key,
  });

  final int commentsCount;
  final ColorScheme scheme;
  final TextTheme textTheme;
  final VoidCallback onTap;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final String label = commentsCount > 0
        ? context.l10n.commentsCount(commentsCount)
        : context.l10n.commentsHint;

    final ShapeDecoration decoration = ShapeDecoration(
      color: scheme.surface.withValues(alpha: 0.48),
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );

    return Material(
      color: Colors.transparent,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticService.tap();
          onTap();
        },
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: decoration,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 15,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: scheme.primary.withValues(alpha: 0.75),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

