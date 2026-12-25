import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_m3shapes/flutter_m3shapes.dart';

/// Visual presentation style for [AppLogoMark].
enum AppLogoMarkStyle {
  /// Solid M3 Expressive cookie container with crisp onPrimary glyph.
  m3e,

  /// Bare high-contrast vector mark with no outer container.
  pure,

  /// Soft translucent tonal cookie container with primary glyph.
  tonal,
}

class AppLogoMark extends StatelessWidget {
  const AppLogoMark({
    super.key,
    this.size = 88,
    this.backgroundColor,
    this.markColor,
    this.style = AppLogoMarkStyle.m3e,
  });

  final double size;
  final Color? backgroundColor;
  final Color? markColor;
  final AppLogoMarkStyle style;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (style == AppLogoMarkStyle.pure) {
      return SizedBox.square(
        dimension: size,
        child: Center(
          child: SvgPicture.asset(
            'assets/svg/niosmess_logo_tintable.svg',
            width: size * 0.86,
            height: size * 0.86,
            colorFilter: ColorFilter.mode(
              markColor ?? scheme.onSurface,
              BlendMode.srcIn,
            ),
          ),
        ),
      );
    }

    final bool isTonal = style == AppLogoMarkStyle.tonal;
    return M3Container.c9SidedCookie(
      width: size,
      height: size,
      color: backgroundColor ??
          (isTonal
              ? scheme.surfaceContainerHigh.withValues(alpha: 0.72)
              : scheme.primary),
      child: Center(
        child: SvgPicture.asset(
          'assets/svg/niosmess_logo_tintable.svg',
          width: size * (isTonal ? 0.62 : 0.6),
          height: size * (isTonal ? 0.62 : 0.6),
          colorFilter: ColorFilter.mode(
            markColor ?? (isTonal ? scheme.primary : scheme.onPrimary),
            BlendMode.srcIn,
          ),
        ),
      ),
    );
  }
}
