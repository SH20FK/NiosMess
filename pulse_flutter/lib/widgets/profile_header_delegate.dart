import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/widgets/profile/profile_ambient_mesh.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';

class ProfileHeaderDelegate extends SliverPersistentHeaderDelegate {
  const ProfileHeaderDelegate({
    required this.name,
    required this.username,
    required this.avatarUrl,
    required this.onBack,
    this.badges = const <ApiBadge>[],
    this.statusText,
    this.isOnline = false,
    this.onQr,
    this.onMore,
    this.isMe = false,
    this.topInset = 0.0,
    this.textScale = 1.0,
    this.heroTag,
  });

  final String name;
  final String username;
  final String? avatarUrl;
  final List<ApiBadge> badges;
  final String? statusText;
  final bool isOnline;
  final VoidCallback onBack;
  final VoidCallback? onQr;
  final VoidCallback? onMore;
  final bool isMe;
  final double topInset;
  final double textScale;
  final String? heroTag;

  @override
  double get minExtent => AppHeights.appBar + topInset;

  @override
  double get maxExtent =>
      246.0 + ((textScale - 1.0).clamp(0.0, 1.2) * 76.0) + topInset;

  Widget _buildFadedLayer(double opacity, Widget child) {
    if (opacity <= 0.0) return const SizedBox.shrink();
    if (opacity >= 0.98) return child;
    // The boundary goes inside the opacity: the layer then fades a cached
    // raster instead of re-recording the header on every scrolled pixel.
    return Opacity(opacity: opacity, child: RepaintBoundary(child: child));
  }

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    final double maxShrink = (maxExtent - minExtent).clamp(0.1, 1000.0);
    final double progress = (shrinkOffset / maxShrink).clamp(0.0, 1.0);

    final Color onlineTextColor = scheme.brightness == Brightness.dark
        ? AppColors.statusOnline
        : const Color(0xFF15803D);

    // Smooth continuous crossfade without dead animation gap
    final double expandedOpacity = (1.0 - progress * 1.8).clamp(0.0, 1.0);
    final double collapsedOpacity = ((progress - 0.45) * 1.8).clamp(0.0, 1.0);

    final Color expandedCanopy = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.055),
      scheme.surfaceContainerLow,
    );
    final Color headerBackground = Color.lerp(
      expandedCanopy,
      scheme.surfaceContainer,
      progress,
    )!;
    final double bottomRadius = ((1.0 - progress * 1.4).clamp(0.0, 1.0)) * 32.0;

    final Widget avatar = DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: PulseAvatar(
          name: name,
          avatarUrl: avatarUrl,
          radius: 48,
          fallbackColor: scheme.primaryContainer,
          textColor: scheme.onPrimaryContainer,
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: scheme.brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Material(
        color: headerBackground,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(bottomRadius),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // ── Living Theme Mesh Canopy ─────────────────────────────
            if (expandedOpacity > 0.0)
              Positioned.fill(
                child: ProfileAmbientMesh(
                  scheme: scheme,
                  intensity: expandedOpacity,
                ),
              ),

            // ── Expanded Content (Avatar + Name + Status) ────────────
            if (expandedOpacity > 0.0)
              Positioned.fill(
                child: _buildFadedLayer(
                  expandedOpacity,
                  OverflowBox(
                    minHeight: maxExtent,
                    maxHeight: maxExtent,
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, topInset + 18, 20, 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                        // Hero Avatar
                        Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.bottomRight,
                          children: <Widget>[
                            if (heroTag != null && heroTag!.isNotEmpty)
                              Hero(tag: heroTag!, child: avatar)
                            else
                              avatar,
                            if (badges.isNotEmpty)
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: BadgeChip(
                                  id: badges.first.id,
                                  name: badges.first.name,
                                  icon: badges.first.icon,
                                  color: badges.first.color,
                                  mode: BadgeDisplayMode.avatarBadge,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Display Name + Badges
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Flexible(
                                child: Text(
                                  name,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                              if (badges
                                  .where(BadgeResolver.isStatusBadge)
                                  .isNotEmpty) ...[
                                const SizedBox(width: 6),
                                ...badges
                                    .where(BadgeResolver.isStatusBadge)
                                    .take(2)
                                    .map(
                                      (ApiBadge b) => Padding(
                                        padding: const EdgeInsets.only(left: 2),
                                        child: BadgeChip(
                                          id: b.id,
                                          name: b.name,
                                          icon: b.icon,
                                          color: b.color,
                                          mode: BadgeDisplayMode.statusIcon,
                                        ),
                                      ),
                                    ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Username & Online Status Pills
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            if (username.isNotEmpty)
                              Material(
                                color: scheme.secondaryContainer.withValues(
                                  alpha: 0.72,
                                ),
                                shape: const StadiumBorder(),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  child: Text(
                                    '@$username',
                                    style: textTheme.labelMedium?.copyWith(
                                      color: scheme.onSecondaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            if (statusText != null)
                              Material(
                                color: isOnline
                                    ? AppColors.statusOnline.withValues(
                                        alpha: 0.14,
                                      )
                                    : scheme.surfaceContainerHigh,
                                shape: const StadiumBorder(),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (isOnline) ...[
                                        Container(
                                          width: 6,
                                          height: 6,
                                          margin: const EdgeInsets.only(
                                            right: 5,
                                          ),
                                          decoration: const BoxDecoration(
                                            color: AppColors.statusOnline,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                      Text(
                                        statusText!,
                                        style: textTheme.labelMedium?.copyWith(
                                          color: isOnline
                                              ? onlineTextColor
                                              : scheme.onSurfaceVariant,
                                          fontWeight: isOnline
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                ),
              ),

            // ── Collapsed Content (AppBar Title + Mini Avatar) ────────
            if (collapsedOpacity > 0.0)
              Positioned(
                left: 72,
                right: (isMe || onMore == null) && onQr == null
                    ? 16
                    : (onQr != null && !isMe && onMore != null ? 124 : 72),
                top: topInset,
                height: AppHeights.appBar,
                child: _buildFadedLayer(
                  collapsedOpacity,
                  Row(
                    children: <Widget>[
                      PulseAvatar(
                        name: name,
                        avatarUrl: avatarUrl,
                        radius: 18,
                        fallbackColor: scheme.primaryContainer,
                        textColor: scheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (statusText != null || username.isNotEmpty)
                              Text(
                                statusText ?? '@$username',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: isOnline
                                      ? onlineTextColor
                                      : scheme.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: isOnline
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // ── Back Button ───────────────────────────────────────────
            Positioned(
              left: 12,
              top: topInset + (AppHeights.appBar - 48) / 2,
              child: IconButton.filledTonal(
                onPressed: () {
                  HapticService.tap();
                  onBack();
                },
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: const Icon(Icons.arrow_back_rounded, size: 22),
                style: IconButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  fixedSize: const Size(48, 48),
                  backgroundColor: scheme.surfaceContainerHigh.withValues(
                    alpha: 0.9,
                  ),
                  foregroundColor: scheme.onSurface,
                ),
              ),
            ),

            // ── Trailing Actions (QR + More) ──────────────────────────
            if (onQr != null || (!isMe && onMore != null))
              Positioned(
                right: 12,
                top: topInset + (AppHeights.appBar - 48) / 2,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (onQr != null) ...<Widget>[
                      IconButton.filledTonal(
                        onPressed: () {
                          HapticService.tap();
                          onQr!();
                        },
                        tooltip: context.l10n.profileShareQr,
                        icon: const Icon(Icons.qr_code_2_rounded, size: 20),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          fixedSize: const Size(48, 48),
                          backgroundColor: scheme.primaryContainer.withValues(
                            alpha: 0.92,
                          ),
                          foregroundColor: scheme.onPrimaryContainer,
                        ),
                      ),
                      if (!isMe && onMore != null) const SizedBox(width: 6),
                    ],
                    if (!isMe && onMore != null)
                      IconButton.filledTonal(
                        onPressed: () {
                          HapticService.tap();
                          onMore!();
                        },
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).moreButtonTooltip,
                        icon: const Icon(Icons.more_vert_rounded, size: 22),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          fixedSize: const Size(48, 48),
                          backgroundColor: scheme.surfaceContainerHigh
                              .withValues(alpha: 0.9),
                          foregroundColor: scheme.onSurface,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant ProfileHeaderDelegate oldDelegate) {
    return name != oldDelegate.name ||
        username != oldDelegate.username ||
        avatarUrl != oldDelegate.avatarUrl ||
        badges != oldDelegate.badges ||
        statusText != oldDelegate.statusText ||
        isOnline != oldDelegate.isOnline ||
        isMe != oldDelegate.isMe ||
        topInset != oldDelegate.topInset ||
        textScale != oldDelegate.textScale ||
        heroTag != oldDelegate.heroTag ||
        onQr != oldDelegate.onQr ||
        onMore != oldDelegate.onMore;
  }
}
