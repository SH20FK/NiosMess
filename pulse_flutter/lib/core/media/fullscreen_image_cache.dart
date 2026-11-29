import 'dart:typed_data';

import 'package:flutter/painting.dart';

/// Drops the full-resolution [MemoryImage] decoded from [bytes] from Flutter's
/// global [ImageCache] (or [cache] when supplied) and reports whether an entry
/// was actually there.
///
/// The fullscreen media viewer hands `MemoryImage(bytes)` to `PhotoView`, and
/// the provider itself is the cache key: [MemoryImage] equality is the identity
/// of the underlying [Uint8List] plus [MemoryImage.scale]. Rebuilding the key
/// from the very same byte buffer therefore addresses exactly that one decoded
/// image, so avatars, thumbnails and other photos cached under different keys
/// are never touched.
///
/// Nothing is evicted unless the key is already known to the cache, which means
/// the bytes were never decoded (still loading, failed to load, or a frame was
/// never built). Evicting an unknown key would be a no-op anyway, but the guard
/// also keeps the contract explicit for callers who cannot tell.
///
/// The encoded bytes themselves stay in `WsMediaFetcher`'s memory cache, so
/// reopening the same photo is still instant - only the decoded bitmap leaves
/// the [ImageCache].
bool evictFullscreenImageBytes(Uint8List bytes, {ImageCache? cache}) {
  final ImageCache imageCache = cache ?? PaintingBinding.instance.imageCache;
  final MemoryImage key = MemoryImage(bytes);
  if (!imageCache.containsKey(key)) return false;
  imageCache.evict(key);
  return true;
}
