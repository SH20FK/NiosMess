import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pulse_flutter/core/media/fullscreen_image_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ImageCache cache = PaintingBinding.instance.imageCache;

  // Mirrors what PhotoView does when it resolves the viewer's provider: the
  // provider itself becomes the ImageCache key right away (pending entry),
  // before the decode finishes. A never-completing frame keeps the entry
  // pending, so the test never touches a real codec.
  void seedPending(Uint8List bytes) {
    cache.putIfAbsent(
      MemoryImage(bytes),
      () => OneFrameImageStreamCompleter(Completer<ImageInfo>().future),
    );
  }

  void resetCache() {
    cache
      ..clear()
      ..clearLiveImages();
  }

  setUp(resetCache);
  tearDown(resetCache);

  group('evictFullscreenImageBytes', () {
    test('evicts exactly the decoded full-resolution key', () {
      final Uint8List decoded = Uint8List.fromList(<int>[1, 2, 3, 4]);
      // Same contents, different buffer: a separate decode, so a separate entry.
      final Uint8List twin = Uint8List.fromList(<int>[1, 2, 3, 4]);
      final Uint8List unrelated = Uint8List.fromList(<int>[9, 8, 7]);

      seedPending(decoded);
      seedPending(twin);
      seedPending(unrelated);
      expect(cache.containsKey(MemoryImage(decoded)), isTrue);
      expect(cache.containsKey(MemoryImage(unrelated)), isTrue);

      expect(evictFullscreenImageBytes(decoded), isTrue);

      expect(cache.containsKey(MemoryImage(decoded)), isFalse);
      // Equal contents but a different buffer must survive: nothing "similar"
      // is purged, only the exact image the viewer decoded.
      expect(cache.containsKey(MemoryImage(twin)), isTrue);
      expect(cache.containsKey(MemoryImage(unrelated)), isTrue);
    });

    test('does nothing when the image was never decoded', () {
      final Uint8List decoded = Uint8List.fromList(<int>[5, 5, 5]);
      final Uint8List neverDecoded = Uint8List.fromList(<int>[6, 6, 6]);
      seedPending(decoded);

      expect(cache.containsKey(MemoryImage(neverDecoded)), isFalse);
      expect(evictFullscreenImageBytes(neverDecoded), isFalse);
      // The untouched live entry proves the no-op did not clear the cache.
      expect(cache.containsKey(MemoryImage(decoded)), isTrue);

      // Second call for the same bytes finds nothing left to evict.
      expect(evictFullscreenImageBytes(decoded), isTrue);
      expect(evictFullscreenImageBytes(decoded), isFalse);
    });
  });
}
