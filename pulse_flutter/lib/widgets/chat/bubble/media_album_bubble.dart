import 'dart:convert';
import 'dart:async';
import 'dart:ui' as ui;
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/media/media_album.dart';
import 'package:pulse_flutter/core/media/media_playback_visibility.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/network/web_socket_client.dart';
import 'package:pulse_flutter/core/network/ws_media_fetcher.dart';
import 'package:pulse_flutter/models/settings/auto_download.dart';
import 'package:pulse_flutter/providers/connectivity_provider.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class MediaAlbumBubble extends ConsumerStatefulWidget {
  const MediaAlbumBubble({
    required this.url,
    required this.wsClient,
    this.fileKey,
    this.localBytes,
    this.encrypted = false,
    super.key,
  });
  final String url;
  final WebSocketClient wsClient;
  final String? fileKey;
  final Uint8List? localBytes;
  final bool encrypted;
  @override
  ConsumerState<MediaAlbumBubble> createState() => _MediaAlbumBubbleState();
}

class _MediaAlbumBubbleState extends ConsumerState<MediaAlbumBubble> {
  Future<List<AlbumImage>>? _images;
  bool _visible = false;
  Timer? _evictTimer;
  static const Duration _evictDelay = Duration(seconds: 4);
  Future<List<AlbumImage>> _read() async {
    final local = widget.localBytes;
    if (local != null) return compute(MediaAlbum.decode, local);
    final key = widget.fileKey;
    if (widget.encrypted && (key == null || key.isEmpty)) {
      throw StateError('album_key_unavailable');
    }
    final bytes = await WsMediaFetcher.fetchAndDecryptMedia(
      filePath: widget.url,
      wsClient: widget.wsClient,
      e2eeFileKey: key == null || key.isEmpty ? null : base64Decode(key),
    );
    return compute(MediaAlbum.decode, bytes);
  }

  void _load() {
    if (_images == null && mounted) {
      final pending = _read();
      setState(() {
        _images = pending;
      });
    }
  }

  void _visibility(bool visible) {
    _visible = visible;
    if (visible) {
      _evictTimer?.cancel();
      _evictTimer = null;
      if (widget.localBytes != null ||
          ref.read(
            autoDownloadAllowedProvider(AutoDownloadMediaType.photo),
          )) {
        _load();
      }
    } else if (_images != null) {
      // Keep decoded private albums scoped to the visible message/viewer,
      // but wait briefly so brief overscroll/fling bounces avoid re-decoding.
      _evictTimer?.cancel();
      _evictTimer = Timer(_evictDelay, () {
        _evictTimer = null;
        if (mounted && !_visible && _images != null) {
          setState(() => _images = null);
        }
      });
    }
  }

  @override
  void dispose() {
    _evictTimer?.cancel();
    _evictTimer = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MediaAlbumBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        oldWidget.fileKey != widget.fileKey ||
        oldWidget.localBytes != widget.localBytes) {
      _images = null;
      if (_visible &&
          (widget.localBytes != null ||
              ref.read(
                autoDownloadAllowedProvider(AutoDownloadMediaType.photo),
              ))) {
        _images = _read();
      }
    }
  }

  @override
  Widget build(BuildContext context) => MediaPlaybackVisibility(
    onChanged: _visibility,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: SizedBox(
        height: 230,
        child: _images == null
            ? Center(
                child: FilledButton.tonalIcon(
                  onPressed: _load,
                  style: FilledButton.styleFrom(shape: const StadiumBorder()),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(context.l10n.chatAlbumOpen),
                ),
              )
            : FutureBuilder<List<AlbumImage>>(
                future: _images,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          setState(() => _images = null);
                          _load();
                        },
                        style: FilledButton.styleFrom(
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(context.l10n.commonRetry),
                      ),
                    );
                  }
                  final images = snapshot.data;
                  if (images == null) {
                    return const Center(child: AppLoadingIndicator(size: 32));
                  }
                  final int rows = images.length > 2 ? 2 : 1;
                  final int cols = images.length == 1 ? 1 : 2;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Column(
                      children: [
                        for (var row = 0; row < rows; row++)
                          Expanded(
                            child: Row(
                              children: [
                                for (var col = 0; col < cols; col++)
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.all(1),
                                      child: row * cols + col >= images.length
                                          ? const SizedBox.shrink()
                                          : InkWell(
                                              onTap: () => _open(
                                                images,
                                                row * cols + col,
                                              ),
                                              child: Stack(
                                                fit: StackFit.expand,
                                                children: [
                                                  _AlbumPhoto(
                                                    bytes:
                                                        images[row * cols + col]
                                                            .bytes,
                                                    decodeWidth: 640,
                                                    fit: BoxFit.cover,
                                                  ),
                                                  if (row * cols + col == 3 &&
                                                      images.length > 4)
                                                    Center(
                                                      child: DecoratedBox(
                                                        decoration:
                                                            ShapeDecoration(
                                                              color: Theme.of(
                                                                context,
                                                              ).colorScheme.surfaceContainerHigh.withValues(alpha: 0.92),
                                                              shape:
                                                                  const StadiumBorder(),
                                                            ),
                                                        child: Padding(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 14,
                                                                vertical: 8,
                                                              ),
                                                          child: Text(
                                                            '+${images.length - 4}',
                                                            style: Theme.of(
                                                              context,
                                                            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
    ),
  );

  Future<void> _open(List<AlbumImage> images, int selected) async {
    final page = PageController(initialPage: selected);
    try {
      await AppModal.showDialog<void>(
        context: context,
        maxWidth: 1000,
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            SizedBox(
              height: MediaQuery.sizeOf(context).height * .62,
              child: PageView.builder(
                controller: page,
                itemCount: images.length,
                itemBuilder: (context, index) => InteractiveViewer(
                  child: _AlbumPhoto(
                    bytes: images[index].bytes,
                    decodeWidth: 2048,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: context.l10n.chatAlbumPrevious,
                  onPressed: () {
                    if ((page.page ?? 0) > 0) {
                      if (context.reduceMotion) {
                        page.jumpToPage((page.page ?? 0).round() - 1);
                      } else {
                        page.previousPage(
                        duration: M3Durations.medium1,
                        curve: M3SpringCurves.spatialDefault,
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text('${images.length}'),
                IconButton(
                  tooltip: context.l10n.chatAlbumNext,
                  onPressed: () {
                    if ((page.page ?? 0) < images.length - 1) {
                      if (context.reduceMotion) {
                        page.jumpToPage((page.page ?? 0).round() + 1);
                      } else {
                        page.nextPage(
                        duration: M3Durations.medium1,
                        curve: M3SpringCurves.spatialDefault,
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ],
        ),
      );
    } finally {
      page.dispose();
    }
  }
}

/// Private attachment pixels never enter Flutter's global ImageCache.
/// Their lifetime is exactly the visible tile or album viewer page.
class _AlbumPhoto extends StatefulWidget {
  const _AlbumPhoto({
    required this.bytes,
    required this.decodeWidth,
    required this.fit,
  });
  final Uint8List bytes;
  final int decodeWidth;
  final BoxFit fit;
  @override
  State<_AlbumPhoto> createState() => _AlbumPhotoState();
}

class _AlbumPhotoState extends State<_AlbumPhoto> {
  ui.Image? _image;
  bool _failed = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    unawaited(_decode());
  }

  @override
  void didUpdateWidget(covariant _AlbumPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bytes != widget.bytes ||
        oldWidget.decodeWidth != widget.decodeWidth) {
      _image?.dispose();
      _image = null;
      _failed = false;
      unawaited(_decode());
    }
  }

  Future<void> _decode() async {
    final generation = ++_generation;
    ui.Codec? codec;
    ui.ImmutableBuffer? buffer;
    ui.ImageDescriptor? descriptor;
    try {
      buffer = await ui.ImmutableBuffer.fromUint8List(widget.bytes);
      descriptor = await ui.ImageDescriptor.encoded(buffer);
      final longest = descriptor.width > descriptor.height
          ? descriptor.width
          : descriptor.height;
      final scale = longest > widget.decodeWidth
          ? widget.decodeWidth / longest
          : 1.0;
      codec = await descriptor.instantiateCodec(
        targetWidth: (descriptor.width * scale).round().clamp(
          1,
          widget.decodeWidth,
        ),
        targetHeight: (descriptor.height * scale).round().clamp(
          1,
          widget.decodeWidth,
        ),
      );
      final frame = await codec.getNextFrame();
      if (!mounted || generation != _generation) {
        frame.image.dispose();
        return;
      }
      setState(() => _image = frame.image);
    } catch (_) {
      if (mounted && generation == _generation) setState(() => _failed = true);
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer?.dispose();
    }
  }

  @override
  void dispose() {
    ++_generation;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _image != null
      ? RawImage(image: _image, fit: widget.fit)
      : Center(
          child: _failed
              ? const Icon(Icons.broken_image_outlined)
              : const AppLoadingIndicator(size: 24),
        );
}
