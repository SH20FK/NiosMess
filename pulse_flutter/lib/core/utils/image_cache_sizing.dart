/// Shared image cache sizing helper so `ImageCache` keys stay bucketed on
/// a 256 px grid across resize steps, feed cards, chat bubbles, and pre-decode.
int quantizedCacheWidth(
  double logicalWidth,
  double devicePixelRatio, {
  int maxPx = 1536,
}) {
  if (!logicalWidth.isFinite || logicalWidth <= 0) {
    return 768.clamp(256, maxPx);
  }
  final double dpr =
      (devicePixelRatio.isFinite && devicePixelRatio > 0) ? devicePixelRatio : 1.0;
  final int physical = (logicalWidth * dpr).ceil();
  final int bucket = ((physical + 255) ~/ 256) * 256;
  return bucket.clamp(256, maxPx);
}
