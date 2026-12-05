import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/widgets/media/media_hero.dart';
import 'package:pulse_flutter/widgets/m3_file_preview_bottom_sheet.dart';
import 'dart:convert';
import 'dart:async';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_view/photo_view.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:go_router/go_router.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/utils/app_error_formatter.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/core/media/fullscreen_image_cache.dart';
import 'package:pulse_flutter/core/media/media_playback_source.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/motion/nios_dismissible.dart';
import 'package:pulse_flutter/widgets/media/m3_video_controls.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:universal_io/io.dart';

enum MediaType { image, video, pdf, other }

class MediaViewerItem {
  const MediaViewerItem({
    required this.url,
    required this.mediaType,
    this.title,
    this.e2eeFileKey,
    this.heroTag,
    this.filePath,
    this.mediaName,
  });

  final String url;
  final MediaType mediaType;
  final String? title;
  final String? e2eeFileKey;
  final String? heroTag;
  final String? filePath;
  final String? mediaName;
}

class MediaViewerScreen extends ConsumerStatefulWidget {
  const MediaViewerScreen({
    required this.url,
    this.title,
    this.mediaType = MediaType.other,
    this.filePath,
    this.mediaName,
    this.e2eeFileKey,
    this.heroTag,
    this.playlist,
    this.initialIndex = 0,
    super.key,
  });

  final String url;
  final String? title;
  final MediaType mediaType;
  final String? filePath;

  /// Base64 per-file AES key for E2EE media (secret chats).
  final String? e2eeFileKey;
  final String? heroTag;
  final String? mediaName;

  /// Optional playlist for swipeable multi-media gallery
  final List<MediaViewerItem>? playlist;
  final int initialIndex;

  @override
  ConsumerState<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends ConsumerState<MediaViewerScreen> {
  VideoPlayerController? _videoController;
  MediaPlaybackSource? _playbackSource;
  ChewieController? _chewieController;
  bool _initialized = false;
  bool _videoUnavailable = false;

  late final bool _hasPlaylist =
      widget.playlist != null && widget.playlist!.isNotEmpty;
  late final List<MediaViewerItem> _playlistItems = _hasPlaylist
      ? widget.playlist!
      : <MediaViewerItem>[
          MediaViewerItem(
            url: widget.url,
            mediaType: widget.mediaType,
            title: widget.title,
            e2eeFileKey: widget.e2eeFileKey,
            filePath: widget.filePath,
            mediaName: widget.mediaName,
          ),
        ];
  late int _currentIndex = _hasPlaylist
      ? widget.initialIndex.clamp(0, _playlistItems.length - 1)
      : 0;
  late final PageController _pageController =
      PageController(initialPage: _currentIndex);

  double _dragProgress = 0.0;
  bool _showChrome = true;

  void _toggleChrome() {
    setState(() {
      _showChrome = !_showChrome;
    });
  }

  void _dismiss() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/main/chats');
    }
  }

  String _sanitizeFileName(String name) {
    return name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
  }

  Future<void> _shareCurrentMedia(BuildContext context, WidgetRef ref) async {
    final MediaViewerItem current = _playlistItems[_currentIndex];
    if (kIsWeb) {
      if (!context.mounted) return;
      AppToast.showInfo(context, context.l10n.mediaViewerDownloadWeb);
      return;
    }
    try {
      final String fileName = _sanitizeFileName(current.mediaName ?? current.title ?? 'shared_media');
      if (current.url.startsWith('nios-stream://')) {
        final key = _fileKey(current.e2eeFileKey);
        if (key == null) throw StateError('Secret file key missing');
        await WsMediaFetcher.withSecretStreamExport(
          filePath: current.url,
          e2eeFileKey: key,
          consume: (path) async {
            await SharePlus.instance.share(ShareParams(
              files: <XFile>[XFile(path)], text: current.title,
            ));
          },
        );
        return;
      }
      final List<int> bytes;
      final Uint8List? e2eeKey = _fileKey(current.e2eeFileKey);
      if (e2eeKey != null) {
        bytes = await WsMediaFetcher.fetchAndDecryptMedia(
          filePath: (current.filePath != null && current.filePath!.isNotEmpty)
              ? current.filePath!
              : current.url,
          wsClient: ref.read(webSocketClientProvider),
          e2eeFileKey: e2eeKey,
        );
      } else if (current.filePath != null && current.filePath!.isNotEmpty) {
        bytes = await ref.read(chatRepositoryProvider).downloadMedia(current.filePath!);
      } else {
        bytes = await ref.read(chatRepositoryProvider).downloadMedia(current.url);
      }
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$fileName');
      await tempFile.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(tempFile.path)],
          text: current.title,
        ),
      );
    } catch (e) {
      if (context.mounted) {
        AppToast.showError(context, e);
      }
    }
  }

  Uint8List? _fileKey([String? rawKey]) {
    final String? b64 = rawKey ?? widget.e2eeFileKey;
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!_hasPlaylist) {
      _initMedia();
    }
  }

  Future<void> _initMedia() async {
    if (widget.mediaType == MediaType.video) {
      if (WsMediaFetcher.isMediaKnownUnavailable(widget.url)) {
        _videoUnavailable = true;
        if (mounted) setState(() => _initialized = true);
        return;
      }
      try {
        final source = await WsMediaFetcher.acquirePlaybackSource(
          filePath: widget.url,
          wsClient: ref.read(webSocketClientProvider),
          e2eeFileKey: _fileKey(),
        );
        if (!mounted) {
          await source.close();
          return;
        }
        _playbackSource = source;
        _videoController = source.uri != null
            ? VideoPlayerController.networkUrl(source.uri!)
            : VideoPlayerController.file(File(source.filePath!));
        await _videoController!.initialize();
        _chewieController = ChewieController(
          videoPlayerController: _videoController!,
          customControls: M3VideoOverlayControls(
            controller: _videoController!,
            onVisibilityChanged: (visible) {
              if (mounted) setState(() => _showChrome = visible);
            },
          ),
          autoPlay: !kIsWeb,
          looping: false,
          placeholder: const AppLoadingIndicator(size: 32),
          allowedScreenSleep: false,
          deviceOrientationsAfterFullScreen: [
            DeviceOrientation.portraitUp,
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ],
        );
      } catch (e) {
        if (WsMediaFetcher.isUnavailableHttpError(e) ||
            WsMediaFetcher.isMediaKnownUnavailable(widget.url)) {
          _videoUnavailable = true;
        }
      }
    }
    if (mounted) setState(() => _initialized = true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _chewieController?.dispose();
    final controller = _videoController;
    final source = _playbackSource;
    unawaited(() async {
      await controller?.dispose();
      await source?.close();
    }());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final MediaViewerItem currentItem = _playlistItems[_currentIndex];
    final String displayTitle = _hasPlaylist
        ? '${_currentIndex + 1} / ${_playlistItems.length}'
        : ((currentItem.title ?? '').trim().isEmpty
            ? context.l10n.mediaViewerTitle
            : currentItem.title!.trim());

    final bool canRoutePop = ModalRoute.of(context)?.canPop ?? false;
    return PopScope(
      canPop: canRoutePop,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _dismiss();
      },
      child: NiosDismissible(
        ref: ref,
        onDismissed: _dismiss,
        onProgress: (double progress) {
          if ((_dragProgress - progress).abs() > 0.01) {
            setState(() => _dragProgress = progress);
          }
        },
        builder: (BuildContext ctx, Widget transformedBody, double progress) {
          final double scrimAlpha = (1.0 - progress.abs()).clamp(0.0, 1.0);
          final bool isInteractingWithDrag = progress.abs() > 0.001;

          return Scaffold(
            backgroundColor: scheme.scrim.withValues(alpha: 0.95 * scrimAlpha),
            extendBodyBehindAppBar: true,
            body: Stack(
              children: <Widget>[
                // ── Interactive Swipe-Down Body ──────────────────────────
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _toggleChrome,
                    child: transformedBody,
                  ),
                ),

            // ── Top Animated App Bar ─────────────────────────────────
            AnimatedPositioned(
              duration: context.reduceMotion
                  ? Duration.zero
                  : M3Durations.short4,
              curve: M3SpringCurves.spatialDefault,
              top: (_showChrome && !isInteractingWithDrag) ? 0 : -110,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh.withValues(alpha: 0.96),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                ),
                child: SafeArea(
                  bottom: false,
                  child: AppBar(
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    foregroundColor: scheme.onSurface,
                    leading: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: _dismiss,
                    ),
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(displayTitle,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (_hasPlaylist && (currentItem.mediaName ?? '').isNotEmpty)
                          Text(
                            currentItem.mediaName!,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                    actions: <Widget>[
                      if (!kIsWeb)
                        IconButton(
                          icon: const Icon(Icons.share_rounded),
                          tooltip: MaterialLocalizations.of(context).shareButtonLabel,
                          onPressed: () => _shareCurrentMedia(context, ref),
                        ),
                      IconButton(
                        icon: const Icon(Icons.download_rounded),
                        tooltip: context.l10n.mediaViewerDownload,
                        onPressed: () => _downloadCurrentMedia(context, ref),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          ],
        ),
      );
    },
    child: _buildBody(scheme),
  ),
);
  }

  Widget _buildBody(ColorScheme scheme) {
    if (_hasPlaylist) {
      return PageView.builder(
        controller: _pageController,
        physics: const BouncingScrollPhysics(),
        itemCount: _playlistItems.length,
        onPageChanged: (int index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemBuilder: (BuildContext context, int index) {
          final MediaViewerItem item = _playlistItems[index];
          final Uint8List? key = _fileKey(item.e2eeFileKey);

          if (item.mediaType == MediaType.image) {
            return _FullScreenImage(
              key: ValueKey('page_${item.heroTag ?? index}'),
              url: item.url,
              heroTag: item.heroTag,
              e2eeFileKey: key,
              scheme: scheme,
              onTap: _toggleChrome,
            );
          } else if (item.mediaType == MediaType.video) {
            return MediaHero(
              tag: item.heroTag,
              child: _InlineVideoPlayer(
                key: ValueKey('video_${item.heroTag ?? index}'),
                url: item.url,
                e2eeFileKey: key,
                isActive: _currentIndex == index,
                onVisibilityChanged: (visible) {
                  if (mounted && _currentIndex == index) {
                    setState(() => _showChrome = visible);
                  }
                },
              ),
            );
          } else {
            return _buildFallback(scheme, item);
          }
        },
      );
    }

    switch (widget.mediaType) {
      case MediaType.image:
        return _buildImageViewer(scheme);
      case MediaType.video:
        return _buildVideoPlayer(scheme);
      case MediaType.pdf:
      case MediaType.other:
        return _buildFallback(scheme, _playlistItems.first);
    }
  }

  Widget _buildImageViewer(ColorScheme scheme) {
    return _FullScreenImage(
      url: widget.url,
      heroTag: widget.heroTag,
      e2eeFileKey: _fileKey(),
      scheme: scheme,
      onTap: _toggleChrome,
    );
  }

  Widget _buildVideoPlayer(ColorScheme scheme) {
    if (_initialized && _chewieController == null) {
      if (_videoUnavailable) {
        return _buildUnavailableVideoView(context, scheme);
      }
      return _buildFallback(scheme, _playlistItems[_currentIndex]);
    }
    if (!_initialized) {
      return const Center(child: AppLoadingIndicator(size: 32));
    }

    return Center(
      child: Chewie(controller: _chewieController!),
    );
  }

  Widget _buildFallback(ColorScheme scheme, MediaViewerItem item) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.open_in_new_rounded,
              size: 48, color: scheme.onSurfaceVariant.withValues(alpha: 0.7)),
          const SizedBox(height: 16),
          Text(
            context.l10n.mediaViewerCannotPreview,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _downloadCurrentMedia(context, ref),
            icon: const Icon(Icons.download_rounded),
            label: Text(context.l10n.mediaDownloadAndOpen),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => launchUrl(Uri.parse(item.url),
                mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_browser_rounded),
            label: Text(context.l10n.mediaViewerOpenExternal),
            style: TextButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadCurrentMedia(BuildContext context, WidgetRef ref) async {
    final MediaViewerItem current = _playlistItems[_currentIndex];
    if (kIsWeb) {
      await saveM3File(context: context, fileName: _sanitizeFileName(current.mediaName ?? current.title ?? 'download'),
        fileSize: 0, mediaUrl: current.url, e2eeFileKey: current.e2eeFileKey,
        wsClient: ref.read(webSocketClientProvider));
      return;
    }
    try {
      final String fileName = _sanitizeFileName(current.mediaName ?? current.title ?? 'download');
      if (current.url.startsWith('nios-stream://')) {
        final key = _fileKey(current.e2eeFileKey);
        if (key == null) throw StateError('Secret file key missing');
        await WsMediaFetcher.withSecretStreamExport(
          filePath: current.url,
          e2eeFileKey: key,
          consume: (path) async {
            if (Platform.isAndroid || Platform.isIOS) {
              await FlutterFileDialog.saveFile(params:
                  SaveFileDialogParams(sourceFilePath: path, fileName: fileName));
            } else {
              final dir = await getApplicationDocumentsDirectory();
              await File(path).copy('${dir.path}/$fileName');
            }
          },
        );
        if (context.mounted) AppToast.showSuccess(context, context.l10n.mediaSavedTo(fileName));
        return;
      }
      final List<int> bytes;
      final Uint8List? e2eeKey = _fileKey(current.e2eeFileKey);
      if (e2eeKey != null) {
        bytes = await WsMediaFetcher.fetchAndDecryptMedia(
          filePath: (current.filePath != null && current.filePath!.isNotEmpty)
              ? current.filePath!
              : current.url,
          wsClient: ref.read(webSocketClientProvider),
          e2eeFileKey: e2eeKey,
        );
      } else if (current.filePath != null && current.filePath!.isNotEmpty) {
        bytes = await ref
            .read(chatRepositoryProvider)
            .downloadMedia(current.filePath!);
      } else {
        bytes = await ref
            .read(chatRepositoryProvider)
            .downloadMedia(current.url);
      }

      if (Platform.isAndroid || Platform.isIOS) {
        final tempDir = await getTemporaryDirectory();
        final tempFile = File('${tempDir.path}/$fileName');
        await tempFile.writeAsBytes(bytes);
        final params = SaveFileDialogParams(sourceFilePath: tempFile.path);
        final filePath = await FlutterFileDialog.saveFile(params: params);
        if (filePath != null && context.mounted) {
          AppToast.showSuccess(context, context.l10n.mediaSavedTo(fileName));
        }
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes);
        if (context.mounted) {
          AppToast.showSuccess(context, context.l10n.mediaSavedTo(file.path));
        }
      }
    } catch (e) {
      if (!context.mounted) return;
      AppToast.showError(context, e);
    }
  }
}

class _InlineVideoPlayer extends ConsumerStatefulWidget {
  const _InlineVideoPlayer({
    required this.url,
    this.e2eeFileKey,
    this.isActive = false,
    this.onVisibilityChanged,
    super.key,
  });

  final String url;
  final Uint8List? e2eeFileKey;
  final bool isActive;
  final ValueChanged<bool>? onVisibilityChanged;

  @override
  ConsumerState<_InlineVideoPlayer> createState() => _InlineVideoPlayerState();
}

class _InlineVideoPlayerState extends ConsumerState<_InlineVideoPlayer> {
  VideoPlayerController? _videoController;
  MediaPlaybackSource? _playbackSource;
  ChewieController? _chewieController;
  bool _initialized = false;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void didUpdateWidget(covariant _InlineVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      if (!widget.isActive) {
        _videoController?.pause();
      } else {
        _videoController?.play();
      }
    }
  }

  Future<void> _init() async {
    if (WsMediaFetcher.isMediaKnownUnavailable(widget.url)) {
      _unavailable = true;
      if (mounted) setState(() => _initialized = true);
      return;
    }
    try {
      final source = await WsMediaFetcher.acquirePlaybackSource(
        filePath: widget.url,
        wsClient: ref.read(webSocketClientProvider),
        e2eeFileKey: widget.e2eeFileKey,
      );
      if (!mounted) {
        await source.close();
        return;
      }
      _playbackSource = source;
      _videoController = source.uri != null
          ? VideoPlayerController.networkUrl(source.uri!)
          : VideoPlayerController.file(File(source.filePath!));
      await _videoController!.initialize();
      _chewieController = ChewieController(
        videoPlayerController: _videoController!,
        customControls: M3VideoOverlayControls(
          controller: _videoController!,
          onVisibilityChanged: widget.onVisibilityChanged,
        ),
        autoPlay: widget.isActive && !kIsWeb,
        looping: false,
        placeholder: const AppLoadingIndicator(size: 32),
        allowedScreenSleep: false,
      );
    } catch (e) {
      if (WsMediaFetcher.isUnavailableHttpError(e) ||
          WsMediaFetcher.isMediaKnownUnavailable(widget.url)) {
        _unavailable = true;
      }
    }
    if (mounted) setState(() => _initialized = true);
  }

  @override
  void dispose() {
    _chewieController?.dispose();
    final controller = _videoController;
    final source = _playbackSource;
    unawaited(() async {
      await controller?.dispose();
      await source?.close();
    }());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_initialized && _chewieController == null) {
      if (_unavailable) {
        return _buildUnavailableVideoView(
          context,
          Theme.of(context).colorScheme,
        );
      }
      return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(context.l10n.mediaViewerCannotPreview)));
    }
    if (!_initialized) {
      return const Center(child: AppLoadingIndicator(size: 32));
    }
    return Center(child: Chewie(controller: _chewieController!));
  }
}

Widget _buildUnavailableVideoView(BuildContext context, ColorScheme scheme) {
  final TextTheme textTheme = Theme.of(context).textTheme;
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: scheme.surfaceContainerHigh,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: scheme.surfaceContainerHighest,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: Icon(
                    Icons.cloud_off_rounded,
                    size: 28,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                context.l10n.chatVideoUnavailable,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.chatMediaRetentionExpired,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Fetches fullscreen media through the authenticated `/api/files/download`
/// endpoint (with optional E2EE decryption) instead of hitting the raw
/// `/api/media/...` URL, which is not served publicly.
class _FullScreenImage extends ConsumerStatefulWidget {
  const _FullScreenImage({
    required this.url,
    required this.scheme,
    this.e2eeFileKey,
    this.heroTag,
    this.onTap,
    super.key,
  });

  final String url;
  final ColorScheme scheme;
  final Uint8List? e2eeFileKey;
  final String? heroTag;
  final VoidCallback? onTap;

  @override
  ConsumerState<_FullScreenImage> createState() => _FullScreenImageState();
}

class _FullScreenImageState extends ConsumerState<_FullScreenImage> {
  Uint8List? _bytes;
  Object? _error;
  bool _isLoading = true;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    final Uint8List? cached = WsMediaFetcher.getMemoryCachedBytes(
      filePath: widget.url,
      e2eeFileKey: widget.e2eeFileKey,
    );
    if (cached != null) {
      _bytes = cached;
      _isLoading = false;
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant _FullScreenImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        !listEquals(oldWidget.e2eeFileKey, widget.e2eeFileKey)) {
      _loadGeneration++;
      final Uint8List? cached = WsMediaFetcher.getMemoryCachedBytes(
        filePath: widget.url,
        e2eeFileKey: widget.e2eeFileKey,
      );
      if (cached != null) {
        setState(() {
          _bytes = cached;
          _isLoading = false;
          _error = null;
        });
      } else {
        _load();
      }
    }
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    setState(() {
      _bytes = null;
      _isLoading = true;
      _error = null;
    });
    try {
      final Uint8List bytes = await WsMediaFetcher.fetchAndDecryptMedia(
        filePath: widget.url,
        wsClient: ref.read(webSocketClientProvider),
        e2eeFileKey: widget.e2eeFileKey,
      );
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _bytes = bytes;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _error = e;
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    final Uint8List? bytes = _bytes;
    _bytes = null;
    // Release the decoded full-resolution bitmap this viewer put into the
    // global ImageCache. The key is rebuilt from the same byte buffer, so only
    // this exact entry can be evicted; shared/other cached images are left
    // alone. Bytes stay in WsMediaFetcher's own cache, so reopening the photo
    // is still instant.
    if (bytes != null) {
      evictFullscreenImageBytes(bytes);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaHero(
    tag: widget.heroTag,
    child: _buildContent(context),
  );

  Widget _buildContent(BuildContext context) {
    if (_isLoading) {
      return const Center(child: AppLoadingIndicator(size: 32));
    }

    if (_error != null || _bytes == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.broken_image_rounded,
                size: 48,
                color: widget.scheme.onSurfaceVariant.withValues(alpha: 0.54),
              ),
              const SizedBox(height: 16),
              Text(
                AppErrorFormatter.format(_error).toString(),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: widget.scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PhotoView(
        imageProvider: MemoryImage(_bytes!),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 2.5,
        backgroundDecoration: const BoxDecoration(color: Colors.transparent),
        onTapUp: (context, details, controllerValue) => widget.onTap?.call(),
        loadingBuilder: (context, event) => const Center(
          child: AppLoadingIndicator(size: 32),
        ),
        errorBuilder: (context, error, stackTrace) => Center(
          child: Icon(
            Icons.broken_image_rounded,
            color: widget.scheme.onSurfaceVariant.withValues(alpha: 0.7),
          ),
        ),
    );
  }
}
