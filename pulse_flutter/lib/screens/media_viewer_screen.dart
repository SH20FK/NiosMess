import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb, listEquals;
import 'package:flutter/services.dart'
    show SystemChrome, SystemUiMode, SystemUiOverlayStyle;
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/media/fullscreen_image_cache.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/motion/nios_dismissible.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/core/theme/app_surfaces.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/utils/app_error_formatter.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:pulse_flutter/widgets/m3_file_preview_bottom_sheet.dart';
import 'package:pulse_flutter/widgets/media/cinematic_video_player.dart';
import 'package:pulse_flutter/widgets/media/media_hero.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:share_plus/share_plus.dart';
import 'package:universal_io/io.dart';
import 'package:url_launcher/url_launcher.dart';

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

/// Full-screen cinematic Material 3 Expressive viewer for photos, videos, and
/// multi-item chat albums:
/// - Always uses a dark cinema surface harmonized with the active theme seed.
/// - Smooth Hero open & Back close + frictionless vertical drag-to-dismiss
///   without double-Hero flicker or per-frame full-tree rebuilds.
/// - Zoom-aware photo gestures (double-tap 1x <-> 2.4x, pinch up to 4x, 90°
///   rotate) that cleanly yield vertical drags when zoomed.
/// - Custom [CinematicVideoPlayer] with ±10s double-tap, hold-for-2x speed,
///   auto-hiding controls, and immersive system bars.
/// - Interactive bottom filmstrip when viewing albums (> 1 item).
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

  /// Optional playlist for swipeable multi-media gallery.
  final List<MediaViewerItem>? playlist;
  final int initialIndex;

  @override
  ConsumerState<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends ConsumerState<MediaViewerScreen> {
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
            heroTag: widget.heroTag,
            filePath: widget.filePath,
            mediaName: widget.mediaName,
          ),
        ];

  late int _currentIndex = _hasPlaylist
      ? widget.initialIndex.clamp(0, _playlistItems.length - 1)
      : 0;
  late final PageController _pageController = PageController(
    initialPage: _currentIndex,
  );
  final ScrollController _filmstripController = ScrollController();

  final Map<int, GlobalKey<CinematicVideoPlayerState>> _videoKeys =
      <int, GlobalKey<CinematicVideoPlayerState>>{};

  bool _showChrome = true;
  bool _isPhotoZoomed = false;
  bool _isVideoScrubbing = false;
  bool _dismissedByDrag = false;
  bool _isSaving = false;
  bool _isSharing = false;
  int _photoQuarterTurns = 0;

  int? _cachedCinemaSeedArgb;
  ThemeData? _cachedCinemaTheme;

  ThemeData _resolveCinemaTheme(ThemeData parentTheme) {
    if (parentTheme.brightness == Brightness.dark) {
      return parentTheme;
    }
    final int seedArgb = parentTheme.colorScheme.primary.toARGB32();
    if (_cachedCinemaTheme != null && _cachedCinemaSeedArgb == seedArgb) {
      return _cachedCinemaTheme!;
    }
    final ColorScheme cinemaScheme = AppSurfaces.neutralize(
      ColorScheme.fromSeed(
        seedColor: parentTheme.colorScheme.primary,
        brightness: Brightness.dark,
      ),
    );
    final ThemeData theme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: cinemaScheme,
      scaffoldBackgroundColor: cinemaScheme.surface,
      textTheme: AppTypography.build(cinemaScheme),
      extensions: parentTheme.extensions.values,
    );
    _cachedCinemaSeedArgb = seedArgb;
    _cachedCinemaTheme = theme;
    return theme;
  }

  bool get _isMobilePlatform =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  GlobalKey<CinematicVideoPlayerState> _videoKeyFor(int index) =>
      _videoKeys.putIfAbsent(index, GlobalKey<CinematicVideoPlayerState>.new);

  void _setChromeVisible(bool visible) {
    if (_showChrome == visible) return;
    setState(() => _showChrome = visible);
    if (_isMobilePlatform) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          visible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
        ),
      );
    }
  }

  void _toggleChrome() => _setChromeVisible(!_showChrome);

  void _pauseActiveVideo() {
    _videoKeys[_currentIndex]?.currentState?.pauseForDismiss();
  }

  void _onDragDismissStart() {
    _pauseActiveVideo();
    if (!_dismissedByDrag) {
      setState(() => _dismissedByDrag = true);
    }
  }

  void _dismiss() {
    _pauseActiveVideo();
    if (_isMobilePlatform) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/main/chats');
    }
  }

  void _jumpToPage(int index) {
    if (index == _currentIndex) return;
    HapticService.selection();
    _pageController.animateToPage(
      index,
      duration: context.reduceMotion ? Duration.zero : M3Durations.medium1,
      curve: M3SpringCurves.expressiveDecel,
    );
  }

  void _scrollFilmstripTo(int index) {
    if (!_filmstripController.hasClients) return;
    const double itemExtent = 54.0;
    final double target = (index * itemExtent - 120).clamp(
      0.0,
      _filmstripController.position.maxScrollExtent,
    );
    unawaited(
      _filmstripController.animateTo(
        target,
        duration: context.reduceMotion ? Duration.zero : M3Durations.short4,
        curve: Curves.easeOutCubic,
      ),
    );
  }

  String _sanitizeFileName(String name) =>
      name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

  Uint8List? _fileKey([String? rawKey]) {
    final String? b64 = rawKey ?? widget.e2eeFileKey;
    if (b64 == null || b64.isEmpty) return null;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  Future<void> _shareCurrentMedia() async {
    if (_isSharing) return;
    final MediaViewerItem current = _playlistItems[_currentIndex];
    if (kIsWeb) {
      if (!mounted) return;
      AppToast.showInfo(context, context.l10n.mediaViewerDownloadWeb);
      return;
    }
    HapticService.tap();
    setState(() => _isSharing = true);
    try {
      final String fileName = _sanitizeFileName(
        current.mediaName ?? current.title ?? 'shared_media',
      );
      if (current.url.startsWith('nios-stream://')) {
        final Uint8List? key = _fileKey(current.e2eeFileKey);
        if (key == null) throw StateError('Secret file key missing');
        await WsMediaFetcher.withSecretStreamExport(
          filePath: current.url,
          e2eeFileKey: key,
          consume: (String path) async {
            await SharePlus.instance.share(
              ShareParams(files: <XFile>[XFile(path)], text: current.title),
            );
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
        bytes = await ref
            .read(chatRepositoryProvider)
            .downloadMedia(current.filePath!);
      } else {
        bytes = await ref
            .read(chatRepositoryProvider)
            .downloadMedia(current.url);
      }
      final Directory tempDir = await getTemporaryDirectory();
      final File tempFile = File('${tempDir.path}/$fileName');
      await tempFile.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(tempFile.path)],
          text: current.title,
        ),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _downloadCurrentMedia() async {
    if (_isSaving) return;
    final MediaViewerItem current = _playlistItems[_currentIndex];
    HapticService.tap();
    setState(() => _isSaving = true);
    if (kIsWeb) {
      try {
        await saveM3File(
          context: context,
          fileName: _sanitizeFileName(
            current.mediaName ?? current.title ?? 'download',
          ),
          fileSize: 0,
          mediaUrl: current.url,
          e2eeFileKey: current.e2eeFileKey,
          wsClient: ref.read(webSocketClientProvider),
        );
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
      return;
    }
    try {
      final String fileName = _sanitizeFileName(
        current.mediaName ?? current.title ?? 'download',
      );
      if (current.url.startsWith('nios-stream://')) {
        final Uint8List? key = _fileKey(current.e2eeFileKey);
        if (key == null) throw StateError('Secret file key missing');
        bool saved = false;
        await WsMediaFetcher.withSecretStreamExport(
          filePath: current.url,
          e2eeFileKey: key,
          consume: (String path) async {
            if (Platform.isAndroid || Platform.isIOS) {
              final String? savedPath = await FlutterFileDialog.saveFile(
                params: SaveFileDialogParams(
                  sourceFilePath: path,
                  fileName: fileName,
                ),
              );
              saved = savedPath != null;
            } else {
              final Directory dir = await getApplicationDocumentsDirectory();
              await File(path).copy('${dir.path}/$fileName');
              saved = true;
            }
          },
        );
        if (saved && mounted) {
          AppToast.showSuccess(context, context.l10n.mediaSavedTo(fileName));
        }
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
        final Directory tempDir = await getTemporaryDirectory();
        final File tempFile = File('${tempDir.path}/$fileName');
        await tempFile.writeAsBytes(bytes);
        final SaveFileDialogParams params = SaveFileDialogParams(
          sourceFilePath: tempFile.path,
        );
        final String? savedPath = await FlutterFileDialog.saveFile(
          params: params,
        );
        if (savedPath != null && mounted) {
          AppToast.showSuccess(context, context.l10n.mediaSavedTo(fileName));
        }
      } else {
        final Directory dir = await getApplicationDocumentsDirectory();
        final File file = File('${dir.path}/$fileName');
        await file.writeAsBytes(bytes);
        if (mounted) {
          AppToast.showSuccess(context, context.l10n.mediaSavedTo(file.path));
        }
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, e);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    if (_isMobilePlatform) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    _pageController.dispose();
    _filmstripController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData cinemaTheme = _resolveCinemaTheme(Theme.of(context));
    final ColorScheme cinemaScheme = cinemaTheme.colorScheme;

    final MediaViewerItem currentItem = _playlistItems[_currentIndex];
    final bool isCurrentVideo = currentItem.mediaType == MediaType.video;
    final bool isCurrentImage = currentItem.mediaType == MediaType.image;
    final bool showFilmstrip = _playlistItems.length > 1;
    final bool reduceMotion = context.reduceMotion;

    final String primaryTitle = showFilmstrip
        ? '${_currentIndex + 1} / ${_playlistItems.length}'
        : ((currentItem.title ?? '').trim().isEmpty
              ? context.l10n.mediaViewerTitle
              : currentItem.title!.trim());
    final String? subtitle = showFilmstrip
        ? ((currentItem.mediaName ?? currentItem.title ?? '').trim().isEmpty
              ? null
              : (currentItem.mediaName ?? currentItem.title)!.trim())
        : ((currentItem.mediaName ?? '').trim().isEmpty ||
                  currentItem.mediaName == currentItem.title
              ? null
              : currentItem.mediaName!.trim());

    final bool canRoutePop = ModalRoute.of(context)?.canPop ?? false;
    final bool dismissEnabled = !_isPhotoZoomed && !_isVideoScrubbing;

    return Theme(
      data: cinemaTheme,
      child: PopScope(
        canPop: canRoutePop,
        onPopInvokedWithResult: (bool didPop, Object? _) {
          if (didPop) {
            _pauseActiveVideo();
            if (_isMobilePlatform) {
              unawaited(
                SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
              );
            }
            return;
          }
          _dismiss();
        },
        child: NiosDismissible(
          ref: ref,
          direction: NiosDismissDirection.vertical,
          enabled: dismissEnabled,
          onDismissStart: _onDragDismissStart,
          onDismissed: _dismiss,
          // Zero setState during drag: progress drives scrim & chrome opacity
          // directly inside AnimatedBuilder at 60-120 FPS.
          builder: (BuildContext ctx, Widget transformedBody, double progress) {
            final double dragAbs = progress.abs().clamp(0.0, 1.0);
            final double scrimAlpha = (1.0 - dragAbs * 1.15).clamp(0.0, 1.0);
            final bool chromeVisible = _showChrome && dragAbs < 0.02;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.light.copyWith(
                statusBarColor: Colors.transparent,
              ),
              child: Scaffold(
              backgroundColor: cinemaScheme.scrim.withValues(
                alpha: 0.96 * scrimAlpha,
              ),
              extendBodyBehindAppBar: true,
              body: Stack(
                children: <Widget>[
                  // ── Interactive Media Canvas ────────────────────────────
                  Positioned.fill(child: transformedBody),

                  // ── Top Floating Cinema Scrim + Header ──────────────────
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      ignoring: !chromeVisible,
                      child: AnimatedOpacity(
                        duration: reduceMotion
                            ? Duration.zero
                            : M3Durations.short3,
                        curve: M3SpringCurves.expressiveDecel,
                        opacity: chromeVisible ? 1.0 : 0.0,
                        child: _TopCinemaBar(
                          title: primaryTitle,
                          subtitle: subtitle,
                          isCounter: showFilmstrip,
                          onBack: _dismiss,
                        ),
                      ),
                    ),
                  ),

                  // ── Bottom Dock (Photo/File actions + Album Filmstrip) ──
                  if (!isCurrentVideo || showFilmstrip)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: IgnorePointer(
                        ignoring: !chromeVisible,
                        child: AnimatedOpacity(
                          duration: reduceMotion
                              ? Duration.zero
                              : M3Durations.short3,
                          curve: M3SpringCurves.expressiveDecel,
                          opacity: chromeVisible ? 1.0 : 0.0,
                          child: _BottomCinemaDock(
                            showScrim: !isCurrentVideo,
                            showActions: !isCurrentVideo,
                            showRotate: isCurrentImage,
                            isSaving: _isSaving,
                            isSharing: _isSharing,
                            onRotate: () {
                              HapticService.selection();
                              setState(
                                () => _photoQuarterTurns =
                                    (_photoQuarterTurns + 1) % 4,
                              );
                            },
                            onShare: _shareCurrentMedia,
                            onDownload: _downloadCurrentMedia,
                            filmstrip: showFilmstrip
                                ? _AlbumFilmstrip(
                                    items: _playlistItems,
                                    currentIndex: _currentIndex,
                                    controller: _filmstripController,
                                    fileKeyResolver: _fileKey,
                                    onSelect: _jumpToPage,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            );
          },
          child: _buildPager(cinemaScheme, showFilmstrip: showFilmstrip),
        ),
      ),
    );
  }

  Widget _buildPager(ColorScheme scheme, {required bool showFilmstrip}) {
    if (_playlistItems.length == 1) {
      return _buildItem(scheme, _playlistItems.first, 0, showFilmstrip: false);
    }

    return PageView.builder(
      controller: _pageController,
      physics: _isPhotoZoomed
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      itemCount: _playlistItems.length,
      onPageChanged: (int index) {
        setState(() {
          _currentIndex = index;
          _isPhotoZoomed = false;
          _isVideoScrubbing = false;
          _photoQuarterTurns = 0;
        });
        _scrollFilmstripTo(index);
      },
      itemBuilder: (BuildContext context, int index) => _buildItem(
        scheme,
        _playlistItems[index],
        index,
        showFilmstrip: showFilmstrip,
      ),
    );
  }

  Widget _buildItem(
    ColorScheme scheme,
    MediaViewerItem item,
    int index, {
    required bool showFilmstrip,
  }) {
    final Uint8List? key = _fileKey(item.e2eeFileKey);
    final String? effectiveHeroTag =
        (!_dismissedByDrag && index == _currentIndex) ? item.heroTag : null;

    switch (item.mediaType) {
      case MediaType.image:
        return _FullScreenImage(
          key: ValueKey<String>('page_${item.heroTag ?? item.url}_$index'),
          url: item.url,
          heroTag: effectiveHeroTag,
          e2eeFileKey: key,
          scheme: scheme,
          quarterTurns: index == _currentIndex ? _photoQuarterTurns : 0,
          onTap: _toggleChrome,
          onZoomChanged: (bool zoomed) {
            if (index == _currentIndex && _isPhotoZoomed != zoomed) {
              setState(() => _isPhotoZoomed = zoomed);
            }
          },
        );
      case MediaType.video:
        return MediaHero(
          tag: effectiveHeroTag,
          child: CinematicVideoPlayer(
            key: _videoKeyFor(index),
            url: item.url,
            e2eeFileKey: key,
            isActive: index == _currentIndex,
            showChrome: _showChrome,
            isSaving: _isSaving,
            extraBottomPadding: showFilmstrip ? 84 : 0,
            onChromeChanged: (bool visible) {
              if (index == _currentIndex) {
                _setChromeVisible(visible);
              }
            },
            onScrubbingChanged: (bool scrubbing) {
              if (index == _currentIndex && _isVideoScrubbing != scrubbing) {
                setState(() => _isVideoScrubbing = scrubbing);
              }
            },
            onShare: _shareCurrentMedia,
            onDownload: _downloadCurrentMedia,
          ),
        );
      case MediaType.pdf:
      case MediaType.other:
        return _buildFallback(scheme, item);
    }
  }

  Widget _buildFallback(ColorScheme scheme, MediaViewerItem item) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleChrome,
      child: Center(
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
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 44,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    context.l10n.mediaViewerCannotPreview,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _downloadCurrentMedia,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(context.l10n.mediaDownloadAndOpen),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () async {
                      final Uri? uri = Uri.tryParse(item.url);
                      if (uri == null || !uri.hasScheme) {
                        if (mounted) {
                          AppToast.showError(
                            context,
                            context.l10n.mediaViewerCannotPreview,
                          );
                        }
                        return;
                      }
                      try {
                        final bool opened = await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                        if (!opened && mounted) {
                          AppToast.showError(
                            context,
                            context.l10n.mediaViewerCannotPreview,
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          AppToast.showError(context, e);
                        }
                      }
                    },
                    icon: const Icon(Icons.open_in_browser_rounded),
                    label: Text(context.l10n.mediaViewerOpenExternal),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopCinemaBar extends StatelessWidget {
  const _TopCinemaBar({
    required this.title,
    required this.isCounter,
    required this.onBack,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool isCounter;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            scheme.scrim.withValues(alpha: 0.90),
            scheme.scrim.withValues(alpha: 0.64),
            scheme.scrim.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.72, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 24, 22),
          child: Row(
            children: <Widget>[
              Material(
                color: scheme.surfaceContainerHigh.withValues(alpha: 0.72),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: Icon(Icons.arrow_back_rounded, color: scheme.onSurface),
                  onPressed: onBack,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (isCounter)
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.surfaceContainerHigh.withValues(
                            alpha: 0.72,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            title,
                            maxLines: 1,
                            style: text.labelMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      )
                    else
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomCinemaDock extends StatelessWidget {
  const _BottomCinemaDock({
    required this.showScrim,
    required this.showActions,
    required this.showRotate,
    required this.isSaving,
    required this.isSharing,
    required this.onRotate,
    required this.onShare,
    required this.onDownload,
    this.filmstrip,
  });

  final bool showScrim;
  final bool showActions;
  final bool showRotate;
  final bool isSaving;
  final bool isSharing;
  final VoidCallback onRotate;
  final VoidCallback onShare;
  final VoidCallback onDownload;
  final Widget? filmstrip;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    final Widget content = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (filmstrip != null) ...<Widget>[
              filmstrip!,
              if (showActions) const SizedBox(height: 12),
            ],
            if (showActions)
              Center(
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: scheme.surfaceContainerHigh.withValues(alpha: 0.86),
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (!kIsWeb)
                            _DockActionButton(
                              icon: Icons.share_rounded,
                              label: context.l10n.aboutShareAction,
                              loading: isSharing,
                              onTap: onShare,
                            ),
                          _DockActionButton(
                            icon: Icons.download_rounded,
                            label: context.l10n.mediaActionSave,
                            loading: isSaving,
                            primary: true,
                            onTap: onDownload,
                          ),
                          if (showRotate)
                            _DockActionButton(
                              icon: Icons.rotate_right_rounded,
                              label: context.l10n.mediaActionRotate,
                              onTap: onRotate,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (!showScrim) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[
            scheme.scrim.withValues(alpha: 0.86),
            scheme.scrim.withValues(alpha: 0.42),
            scheme.scrim.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 0.6, 1.0],
        ),
      ),
      child: content,
    );
  }
}

class _DockActionButton extends StatelessWidget {
  const _DockActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.loading = false,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool loading;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color bg = primary ? scheme.primaryContainer : Colors.transparent;
    final Color fg = primary ? scheme.onPrimaryContainer : scheme.onSurface;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: loading ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (loading)
                    const AppLoadingIndicator(size: 16)
                  else
                    Icon(icon, size: 18, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AlbumFilmstrip extends StatelessWidget {
  const _AlbumFilmstrip({
    required this.items,
    required this.currentIndex,
    required this.controller,
    required this.fileKeyResolver,
    required this.onSelect,
  });

  final List<MediaViewerItem> items;
  final int currentIndex;
  final ScrollController controller;
  final Uint8List? Function([String? rawKey]) fileKeyResolver;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        controller: controller,
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (BuildContext context, int index) {
          final MediaViewerItem item = items[index];
          return _FilmstripThumb(
            item: item,
            selected: index == currentIndex,
            e2eeFileKey: fileKeyResolver(item.e2eeFileKey),
            onTap: () => onSelect(index),
          );
        },
      ),
    );
  }
}

class _FilmstripThumb extends ConsumerStatefulWidget {
  const _FilmstripThumb({
    required this.item,
    required this.selected,
    required this.e2eeFileKey,
    required this.onTap,
  });

  final MediaViewerItem item;
  final bool selected;
  final Uint8List? e2eeFileKey;
  final VoidCallback onTap;

  @override
  ConsumerState<_FilmstripThumb> createState() => _FilmstripThumbState();
}

class _FilmstripThumbState extends ConsumerState<_FilmstripThumb> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    if (widget.item.mediaType == MediaType.image) {
      _bytes = WsMediaFetcher.getMemoryCachedBytes(
        filePath: widget.item.url,
        e2eeFileKey: widget.e2eeFileKey,
      );
      if (_bytes == null) {
        unawaited(_loadThumb());
      }
    }
  }

  Future<void> _loadThumb() async {
    try {
      final Uint8List fetched = await WsMediaFetcher.fetchAndDecryptMedia(
        filePath: widget.item.url,
        wsClient: ref.read(webSocketClientProvider),
        e2eeFileKey: widget.e2eeFileKey,
      );
      if (mounted) {
        setState(() => _bytes = fetched);
      }
    } catch (_) {
      // Fallback icon renders cleanly.
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool reduceMotion = context.reduceMotion;

    return Semantics(
      button: true,
      selected: widget.selected,
      label:
          widget.item.title ??
          widget.item.mediaName ??
          context.l10n.mediaViewerTitle,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: reduceMotion ? Duration.zero : M3Durations.spatialFast,
          curve: M3SpringCurves.effectsFast,
          width: widget.selected ? 54 : 48,
          height: 48,
          padding: EdgeInsets.all(widget.selected ? 2 : 0),
          decoration: ShapeDecoration(
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: widget.selected ? scheme.primary : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: ColoredBox(
              color: scheme.surfaceContainerHighest,
              child: widget.item.mediaType == MediaType.video
                  ? Center(
                      child: Icon(
                        Icons.play_arrow_rounded,
                        size: 22,
                        color: scheme.onSurface,
                      ),
                    )
                  : _bytes != null
                  ? Image.memory(
                      _bytes!,
                      fit: BoxFit.cover,
                      cacheWidth: 120,
                      gaplessPlayback: true,
                    )
                  : Center(
                      child: Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fetches fullscreen media through the authenticated `/api/files/download`
/// endpoint (with optional E2EE decryption), supports double-tap smooth zoom,
/// pinch up to 4x, 90-degree rotation, and reports zoom state so vertical
/// swipe-to-dismiss never conflicts with panning a zoomed photo.
class _FullScreenImage extends ConsumerStatefulWidget {
  const _FullScreenImage({
    required this.url,
    required this.scheme,
    this.e2eeFileKey,
    this.heroTag,
    this.quarterTurns = 0,
    this.onTap,
    this.onZoomChanged,
    super.key,
  });

  final String url;
  final ColorScheme scheme;
  final Uint8List? e2eeFileKey;
  final String? heroTag;
  final int quarterTurns;
  final VoidCallback? onTap;
  final ValueChanged<bool>? onZoomChanged;

  @override
  ConsumerState<_FullScreenImage> createState() => _FullScreenImageState();
}

class _FullScreenImageState extends ConsumerState<_FullScreenImage> {
  final PhotoViewController _photoController = PhotoViewController();
  final PhotoViewScaleStateController _scaleStateController =
      PhotoViewScaleStateController();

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
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(covariant _FullScreenImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        !listEquals(oldWidget.e2eeFileKey, widget.e2eeFileKey)) {
      _loadGeneration++;
      _scaleStateController.reset();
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
        unawaited(_load());
      }
    }
  }

  Future<void> _load() async {
    final int generation = ++_loadGeneration;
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
    _photoController.dispose();
    _scaleStateController.dispose();
    final Uint8List? bytes = _bytes;
    _bytes = null;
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
      return const Center(child: AppLoadingIndicator(size: 36));
    }

    if (_error != null || _bytes == null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.broken_image_rounded,
                  size: 48,
                  color: widget.scheme.onSurfaceVariant.withValues(alpha: 0.6),
                ),
                const SizedBox(height: 16),
                Text(
                  AppErrorFormatter.format(_error).toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: widget.scheme.onSurfaceVariant),
                ),
                const SizedBox(height: 14),
                FilledButton.tonalIcon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(context.l10n.refreshAction),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PhotoView.customChild(
      controller: _photoController,
      scaleStateController: _scaleStateController,
      minScale: PhotoViewComputedScale.contained,
      initialScale: PhotoViewComputedScale.contained,
      maxScale: PhotoViewComputedScale.covered * 3.5,
      scaleStateCycle: (PhotoViewScaleState actual) =>
          actual == PhotoViewScaleState.initial
          ? PhotoViewScaleState.covering
          : PhotoViewScaleState.initial,
      scaleStateChangedCallback: (PhotoViewScaleState state) {
        widget.onZoomChanged?.call(state != PhotoViewScaleState.initial);
      },
      backgroundDecoration: const BoxDecoration(color: Colors.transparent),
      onTapUp: (_, _, _) => widget.onTap?.call(),
      child: Center(
        child: RotatedBox(
          quarterTurns: widget.quarterTurns,
          child: Image.memory(
            _bytes!,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            cacheWidth:
                (((MediaQuery.sizeOf(context).width *
                                MediaQuery.devicePixelRatioOf(context) *
                                1.5) /
                            256)
                        .ceil() *
                    256)
                .clamp(1024, 2560),
            errorBuilder: (_, _, _) => Center(
              child: Icon(
                Icons.broken_image_rounded,
                color: widget.scheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
