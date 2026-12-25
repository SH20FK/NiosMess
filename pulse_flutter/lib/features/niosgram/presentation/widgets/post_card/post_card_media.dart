part of 'post_card.dart';

// ── Full-screen image viewer ─────────────────────────────────────────
class _FullScreenImage extends StatefulWidget {
  const _FullScreenImage({required this.url, required this.heroTag});
  final String url;
  final String heroTag;

  @override
  State<_FullScreenImage> createState() => _FullScreenImageState();
}

class _FullScreenImageState extends State<_FullScreenImage> {
  bool _visible = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => setState(() => _showControls = !_showControls),
      child: ColoredBox(
        color: scheme.surface,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Hero(
                tag: widget.heroTag,
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 5.0,
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: _visible ? 1.0 : 0.0,
                      duration: context.reduceMotion
                          ? Duration.zero
                          : M3Durations.medium1,
                      child: CachedNetworkImage(
                        imageUrl: widget.url,
                        fit: BoxFit.contain,
                        memCacheWidth: 1600,
                        placeholder: (_, _) => const Center(
                          child: MediaPlaceholderIllustration(
                            width: 220,
                            height: 180,
                          ),
                        ),
                        errorWidget: (_, _, _) => Center(
                          child: MediaErrorIllustration(
                            width: 260,
                            height: 180,
                            message: context.l10n.niosgramFailedLoad,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 12,
              right: 12,
              child: SafeArea(
                bottom: false,
                child: IgnorePointer(
                  ignoring: !_showControls,
                  child: AnimatedOpacity(
                    opacity: _showControls ? 1 : 0,
                    curve: M3SpringCurves.expressiveDecel,
                    duration: context.reduceMotion
                        ? Duration.zero
                        : M3Durations.short3,
                    child: Material(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(24),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).closeButtonTooltip,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: Text(
                              context.l10n.mediaViewerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Media Viewport (Carousel & Video) ────────────────────────────────
class _PostMediaViewport extends StatefulWidget {
  const _PostMediaViewport({
    required this.post,
    required this.mediaUrls,
    required this.onDoubleTapLike,
    required this.onMediaTap,
  });

  final NgPost post;
  final List<String> mediaUrls;
  final VoidCallback onDoubleTapLike;
  final VoidCallback onMediaTap;

  @override
  State<_PostMediaViewport> createState() => _PostMediaViewportState();
}

class _PostMediaViewportState extends State<_PostMediaViewport> {
  int _currentPage = 0;
  final PageController _pageController = PageController();
  double? _singleImageAspectRatio;
  ImageStream? _aspectStream;
  ImageStreamListener? _aspectListener;

  @override
  void initState() {
    super.initState();
    _resolveSingleImageAspectRatio();
  }

  @override
  void didUpdateWidget(covariant _PostMediaViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String? oldFirst = oldWidget.mediaUrls.isNotEmpty
        ? oldWidget.mediaUrls.first
        : null;
    final String? newFirst = widget.mediaUrls.isNotEmpty
        ? widget.mediaUrls.first
        : null;
    if (oldFirst != newFirst ||
        oldWidget.mediaUrls.length != widget.mediaUrls.length ||
        oldWidget.post.isVideo != widget.post.isVideo) {
      _singleImageAspectRatio = null;
      _resolveSingleImageAspectRatio();
    }
  }

  void _disposeAspectListener() {
    if (_aspectStream != null && _aspectListener != null) {
      _aspectStream!.removeListener(_aspectListener!);
    }
    _aspectStream = null;
    _aspectListener = null;
  }

  void _resolveSingleImageAspectRatio() {
    _disposeAspectListener();
    if (widget.mediaUrls.length != 1) return;
    final String firstUrl = widget.mediaUrls.first;
    if (_isFeedVideo(firstUrl, widget.post, 0)) return;

    // Reuse the exact same ResizeImage key as `_feedImage` so each post photo
    // is decoded only once instead of full-resolution 12MP RGBA + 900px copy.
    final ImageProvider provider = ResizeImage(
      CachedNetworkImageProvider(ApiConstants.resolve(firstUrl)),
      width: 900,
      height: 900,
      policy: ResizeImagePolicy.fit,
    );
    final ImageStream stream = provider.resolve(ImageConfiguration.empty);
    final ImageStreamListener listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final int w = info.image.width;
        final int h = info.image.height;
        if (w > 0 && h > 0 && mounted) {
          final double clamped = (w / h).clamp(0.8, 1.9);
          if (_singleImageAspectRatio != clamped) {
            setState(() => _singleImageAspectRatio = clamped);
          }
        }
      },
      onError: (Object _, StackTrace? _) {},
    );
    _aspectStream = stream;
    _aspectListener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    _disposeAspectListener();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isMultiple = widget.mediaUrls.length > 1;
    final Color overlayForeground = const ColorScheme.dark().onSurface;
    final double aspectRatio = widget.post.isVideo
        ? (16 / 9)
        : (isMultiple ? 1.0 : (_singleImageAspectRatio ?? (4 / 3)));

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: GestureDetector(
        onDoubleTap: widget.onDoubleTapLike,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(16),
            ),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (isMultiple)
                    PageView.builder(
                      controller: _pageController,
                      itemCount: widget.mediaUrls.length,
                      onPageChanged: (int index) {
                        setState(() => _currentPage = index);
                      },
                      itemBuilder: (BuildContext context, int index) {
                        final String url = widget.mediaUrls[index];
                        if (_isFeedVideo(url, widget.post, index)) {
                          return _feedVideoTile(context, url);
                        }
                        return GestureDetector(
                          onTap: () => _openFullScreen(
                            context,
                            ApiConstants.resolve(url),
                            widget.post.id,
                            index: index,
                          ),
                          child: Hero(
                            tag: _postMediaHeroTag(widget.post.id, index),
                            child: _feedImage(context, url),
                          ),
                        );
                      },
                    )
                  else if (_isFeedVideo(widget.mediaUrls.first, widget.post, 0))
                    _feedVideoTile(context, widget.mediaUrls.first)
                  else
                    GestureDetector(
                      key: ValueKey('post-media-open-${widget.post.id}'),
                      onTap: widget.onMediaTap,
                      child: Hero(
                        tag: _postMediaHeroTag(widget.post.id, 0),
                        child: _feedImage(context, widget.mediaUrls.first),
                      ),
                    ),

                  // If video, render a subtle video badge
                  if (widget.post.isVideo)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.scrim.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.play_arrow_rounded,
                              color: overlayForeground,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.l10n.feedVideoBadge,
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    color: overlayForeground,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10,
                                    letterSpacing: 0.5,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Carousel dots indicator & counter
                  if (isMultiple) ...<Widget>[
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.scrim.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_currentPage + 1}/${widget.mediaUrls.length}',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: overlayForeground,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(
                          widget.mediaUrls.length,
                          (int idx) {
                            final bool active = idx == _currentPage;
                            return AnimatedContainer(
                              duration: context.reduceMotion
                                  ? Duration.zero
                                  : M3Durations.short4,
                              curve: M3SpringCurves.expressiveStandard,
                              margin: const EdgeInsets.symmetric(
                                horizontal: 2.5,
                              ),
                              width: active ? 16 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: active
                                    ? scheme.primary
                                    : overlayForeground.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Media Shimmer & Error Placeholders ───────────────────────────────
class _MediaPlaceholderShimmer extends StatelessWidget {
  const _MediaPlaceholderShimmer({required this.scheme});
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return const MediaPlaceholderIllustration(
      width: double.infinity,
      height: double.infinity,
      borderRadius: BorderRadius.zero,
      animate: true,
    );
  }
}

class _MediaErrorPlaceholder extends StatelessWidget {
  const _MediaErrorPlaceholder({required this.scheme});
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return MediaErrorIllustration(
      width: double.infinity,
      height: double.infinity,
      borderRadius: BorderRadius.zero,
      message: context.l10n.niosgramFailedLoad,
    );
  }
}
