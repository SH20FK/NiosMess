import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/widgets/chat/ws_cached_image.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class MediaCarousel extends StatefulWidget {
  const MediaCarousel({
    required this.urls,
    required this.scheme,
    required this.textStyle,
    required this.isMine,
    required this.onOpenMedia,
    required this.onLongPressMedia,
    required this.chatId,
    required this.isE2ee,
    this.e2eeFileKey,
    this.radius = 12.0,
    super.key,
  });

  final List<String> urls;
  final ColorScheme scheme;
  final TextStyle textStyle;
  final bool isMine;
  final VoidCallback? onOpenMedia;
  final VoidCallback? onLongPressMedia;
  final int chatId;
  final bool isE2ee;
  final String? e2eeFileKey;
  final double radius;

  @override
  State<MediaCarousel> createState() => MediaCarouselState();
}

class MediaCarouselState extends State<MediaCarousel> {
  final PageController _controller = PageController(viewportFraction: 1.0);
  final ValueNotifier<int> _pageNotifier = ValueNotifier<int>(0);

  @override
  void dispose() {
    _controller.dispose();
    _pageNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double rad = widget.radius;
    return InkWell(
      onTap: widget.onOpenMedia,
      onLongPress: widget.onLongPressMedia,
      borderRadius: BorderRadius.circular(rad),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(rad),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260),
          child: SizedBox(
            height: 196,
            child: Stack(
              children: <Widget>[
                PageView.builder(
                  controller: _controller,
                  itemCount: widget.urls.length,
                  onPageChanged: (int index) => _pageNotifier.value = index,
                  itemBuilder: (BuildContext context, int index) {
                    return WsCachedImage(
                      e2eeFileKey: widget.e2eeFileKey,
                      mediaUrl: widget.urls[index],
                      chatId: widget.chatId,
                      isE2ee: widget.isE2ee,
                      width: double.infinity,
                      height: 196,
                      fit: BoxFit.cover,
                      placeholder: (BuildContext context) => SizedBox(
                        width: double.infinity,
                        height: 196,
                        child: Center(
                          child: AppLoadingIndicator(
                            color: widget.isMine
                                ? widget.scheme.onPrimary
                                : widget.scheme.primary,
                          ),
                        ),
                      ),
                      errorWidget: (BuildContext context, Object error) =>
                          Container(
                            width: double.infinity,
                            height: 196,
                            alignment: Alignment.center,
                            color: widget.isMine
                                ? widget.scheme.onPrimary.withValues(
                                    alpha: 0.12,
                                  )
                                : widget.scheme.surfaceContainerHigh,
                            child: Semantics(
                              label: context.l10n.chatImageUnavailable,
                              child: Text(
                                context.l10n.chatImageUnavailable,
                                style: widget.textStyle,
                              ),
                            ),
                          ),
                    );
                  },
                ),
                if (widget.urls.length > 1)
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: ValueListenableBuilder<int>(
                      valueListenable: _pageNotifier,
                      builder: (BuildContext context, int page, Widget? _) {
                        return DecoratedBox(
                          decoration: ShapeDecoration(
                            color: widget.scheme.surfaceContainerHigh.withValues(
                              alpha: 0.90,
                            ),
                            shape: const StadiumBorder(),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            child: Text(
                              '${page + 1}/${widget.urls.length}',
                              style: AppTypography.tabular(
                                Theme.of(context).textTheme.labelSmall ??
                                    const TextStyle(fontSize: 12),
                              ).copyWith(
                                color: widget.scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      },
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

