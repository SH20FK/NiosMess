import 'dart:async';
import 'dart:collection';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Lookahead image pre-decoder for **public** feeds (e.g. NiosGram).
///
/// Never call this for private/E2EE chat attachments — decrypted pixels must
/// not enter the global `PaintingBinding.instance.imageCache`.
class PredictiveImagePredecoder {
  PredictiveImagePredecoder({
    this.maxInFlight = 2,
    this.lookahead = 4,
    this.maxWarmedEntries = 128,
    this.highVelocityCutoffPxPerSec = 2600.0,
  });

  final int maxInFlight;
  final int lookahead;
  final int maxWarmedEntries;
  final double highVelocityCutoffPxPerSec;

  int _epoch = 0;
  int _lastDirection = 0;
  int _inFlight = 0;
  final Queue<({String url, int qWidth, int epoch})> _queue =
      Queue<({String url, int qWidth, int epoch})>();
  final LinkedHashSet<String> _warmed = LinkedHashSet<String>();

  @visibleForTesting
  int get queuedCount => _queue.length;

  @visibleForTesting
  int get epoch => _epoch;

  void onScroll({
    required BuildContext context,
    required double delta,
    required List<String> nextUrls,
    required int qWidth,
    double velocityPxPerSec = 0.0,
    void Function(String url, int qWidth)? onPredecode,
  }) {
    final int dir = delta > 1.0 ? 1 : (delta < -1.0 ? -1 : 0);
    if (dir == 0) return;

    if (dir != _lastDirection) {
      _lastDirection = dir;
      _epoch++;
      _queue.clear();
    }

    if (lookahead <= 0 ||
        maxInFlight <= 0 ||
        velocityPxPerSec.abs() > highVelocityCutoffPxPerSec) {
      return;
    }

    for (final String url in nextUrls.take(lookahead)) {
      if (url.isEmpty) continue;
      final String key = '$url@$qWidth';
      if (_warmed.add(key)) {
        _queue.addLast((url: url, qWidth: qWidth, epoch: _epoch));
        if (_warmed.length > maxWarmedEntries) {
          _warmed.remove(_warmed.first);
        }
      }
    }
    _pump(context, onPredecode: onPredecode);
  }

  void _pump(
    BuildContext context, {
    void Function(String url, int qWidth)? onPredecode,
  }) {
    while (_inFlight < maxInFlight && _queue.isNotEmpty) {
      final ({String url, int qWidth, int epoch}) job = _queue.removeFirst();
      if (job.epoch != _epoch || !context.mounted) continue;
      if (onPredecode != null) {
        onPredecode(job.url, job.qWidth);
        continue;
      }
      _inFlight++;
      final ImageProvider provider = ResizeImage(
        CachedNetworkImageProvider(job.url),
        width: job.qWidth,
        policy: ResizeImagePolicy.fit,
      );
      unawaited(
        precacheImage(provider, context, onError: (_, _) {}).whenComplete(() {
          _inFlight--;
          if (context.mounted) {
            _pump(context);
          }
        }),
      );
    }
  }

  void reset() {
    _epoch++;
    _queue.clear();
    _lastDirection = 0;
  }

  void clearAll() {
    reset();
    _warmed.clear();
  }
}
