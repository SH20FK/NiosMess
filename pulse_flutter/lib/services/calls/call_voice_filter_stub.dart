import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:pulse_flutter/services/audio/voice_filter_preset.dart';

class LiveVoiceFilterHandle {
  const LiveVoiceFilterHandle({
    required this.track,
    required this.dispose,
  });

  final MediaStreamTrack track;
  final Future<void> Function() dispose;
}

/// Native `flutter_webrtc` does not expose a live Dart PCM audio hook;
/// Web overrides this with a real Web Audio API DSP graph.
Future<LiveVoiceFilterHandle?> createLiveVoiceFilterTrack(
  MediaStream rawStream,
  VoiceFilterPreset preset,
) async {
  return null;
}
