import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/theme/avatar_shape.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/network/api_constants.dart';
import 'package:pulse_flutter/core/identity/nios_mark.dart';
import 'package:pulse_flutter/providers/token_provider.dart';
import 'package:pulse_flutter/providers/ui_settings_provider.dart';
import 'package:pulse_flutter/shared/widgets/pulse_skeleton.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_sticker_player.dart';

class PulseAvatar extends ConsumerWidget {
  const PulseAvatar({
    required this.name,
    this.id,
    this.avatarUrl,
    this.radius = 24,
    this.fallbackColor,
    this.textColor,
    this.borderColor,
    this.borderWidth = 0,
    this.shape,
    super.key,
  });

  static Color _colorFromName(String seed, ColorScheme scheme) =>
      NiosMark.resolveColor(seed, scheme);

  static final RegExp _videoUrlPattern = RegExp(
    r'\.(mp4|webm|mov)$',
    caseSensitive: false,
  );
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  final String name;
  final String? id;
  final String? avatarUrl;
  final double radius;
  final Color? fallbackColor;
  final Color? textColor;
  final Color? borderColor;
  final double borderWidth;

  /// Outline of this avatar. Left null it follows the Appearance → Shape
  /// setting; a screen that draws a circle around the avatar (a call ring, a
  /// presence radar) pins [AvatarShape.circle] instead.
  final AvatarShape? shape;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AvatarShape avatarShape = shape ?? _shapeFromSettings(ref);
    final double size = radius * 2;
    final Color background =
        fallbackColor ?? _colorFromName(id ?? name, scheme);
    final Color foreground =
        textColor ??
        (scheme.brightness == Brightness.dark
            ? scheme.onPrimary
            : scheme.onPrimaryContainer);
    final String initials = _initials(name);
    final String url = ApiConstants.resolve(avatarUrl);

    final Widget fallback = _fallbackAvatar(
      initials: initials,
      background: background,
      foreground: foreground,
      textTheme: textTheme,
      shape: avatarShape,
      size: size,
    );

    final Widget child;
    if (url.isEmpty) {
      child = fallback;
    } else if (_videoUrlPattern.hasMatch(Uri.tryParse(url)?.path ?? '')) {
      child = avatarShape.clip(
        StickerVideoPlayer(url: url, placeholder: fallback, fit: BoxFit.cover),
        size,
      );
    } else if (kIsWeb) {
      // In Flutter Web, Image.network avoids CanvasKit black texture rendering bugs
      child = avatarShape.clip(
        Image.network(
          url,
          headers: cachedAuthHeaders(url),
          width: size,
          height: size,
          cacheWidth: size > 0 ? (size * 2).ceil() : null,
          cacheHeight: size > 0 ? (size * 2).ceil() : null,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return _ShimmerPlaceholder(
              radius: radius,
              background: background,
              foreground: foreground,
              initials: initials,
              textTheme: textTheme,
              shape: avatarShape,
            );
          },
        ),
        size,
      );
    } else {
      child = avatarShape.clip(
        CachedNetworkImage(
          imageUrl: url,
          cacheKey: accountScopedAvatarCacheKey(
            url,
            ApiConstants.isAuthenticatedMediaUrl(url)
                ? ref.watch(authProvider.select((s) => s.session?.userId))
                : null,
          ),
          httpHeaders: cachedAuthHeaders(url),
          memCacheWidth: (size * 2).toInt(),
          memCacheHeight: (size * 2).toInt(),
          placeholder: (context, url) => _ShimmerPlaceholder(
            radius: radius,
            background: background,
            foreground: foreground,
            initials: initials,
            textTheme: textTheme,
            shape: avatarShape,
          ),
          errorWidget: (context, url, error) => fallback,
          fadeInDuration: const Duration(milliseconds: 300),
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
        size,
      );
    }

    final Widget avatar = borderWidth <= 0
        ? SizedBox(width: size, height: size, child: child)
        : SizedBox(
            width: size,
            height: size,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: avatarShape.borderFor(
                  size,
                  side: BorderSide(
                    color: borderColor ?? scheme.surface,
                    width: borderWidth,
                  ),
                ),
              ),
              child: child,
            ),
          );

    return Semantics(
      label: context.l10n.semanticsAvatar(name),
      image: true,
      excludeSemantics: true,
      child: avatar,
    );
  }

  Widget _fallbackAvatar({
    required String initials,
    required Color background,
    required Color foreground,
    required TextTheme textTheme,
    required AvatarShape shape,
    required double size,
  }) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: background,
          shape: shape.borderFor(size),
        ),
        child: Center(
          child: Text(
            initials,
            maxLines: 1,
            style: textTheme.titleMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  /// Avatar shape from settings, with a circle when the widget is rendered
  /// outside a `ProviderScope` (isolated test harnesses, a bare overlay above
  /// the root navigator). Production always has the root scope; the fallback
  /// only keeps such a context from throwing during layout.
  AvatarShape _shapeFromSettings(WidgetRef ref) {
    try {
      return ref.watch(
        uiSettingsProvider.select((UiSettingsState s) => s.avatarShape),
      );
    } on StateError {
      return AvatarShape.circle;
    }
  }

  String _initials(String raw) {
    final List<String> parts = raw
        .trim()
        .split(_whitespacePattern)
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    if (parts.length == 1) {
      return parts.first.characters.take(1).toString().toUpperCase();
    }
    return (parts.first.characters.take(1).toString() +
            parts.last.characters.take(1).toString())
        .toUpperCase();
  }
}

class _ShimmerPlaceholder extends StatelessWidget {
  const _ShimmerPlaceholder({
    required this.radius,
    required this.background,
    required this.foreground,
    required this.initials,
    required this.textTheme,
    required this.shape,
  });
  final double radius;
  final Color background;
  final Color foreground;
  final String initials;
  final TextTheme textTheme;
  final AvatarShape shape;

  @override
  Widget build(BuildContext context) {
    final double size = radius * 2;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PulseSkeletonBox(
            width: size,
            height: size,
            color: background.withValues(alpha: 0.65),
            shape: shape.borderFor(size),
          ),
          Padding(
            padding: const EdgeInsets.all(2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                initials,
                maxLines: 1,
                style: textTheme.titleMedium?.copyWith(
                  color: foreground.withValues(alpha: 0.72),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
