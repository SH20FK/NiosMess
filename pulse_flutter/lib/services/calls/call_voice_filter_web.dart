import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dart_webrtc/dart_webrtc.dart' as dwebrtc;
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:pulse_flutter/services/audio/voice_filter_preset.dart';
import 'package:web/web.dart' as web;

class LiveVoiceFilterHandle {
  const LiveVoiceFilterHandle({
    required this.track,
    required this.dispose,
  });

  final MediaStreamTrack track;
  final Future<void> Function() dispose;
}

JSFloat32Array _makeDistortionCurve(double amount) {
  const int n = 1024;
  final curve = Float32List(n);
  final k = amount;
  for (int i = 0; i < n; i++) {
    final x = (i * 2) / n - 1;
    curve[i] = ((3 + k) * x * 20 * (math.pi / 180)) / (math.pi + k * x.abs());
  }
  return curve.toJS;
}

Future<LiveVoiceFilterHandle?> createLiveVoiceFilterTrack(
  MediaStream rawStream,
  VoiceFilterPreset preset,
) async {
  if (preset == VoiceFilterPreset.none) return null;
  if (rawStream is! dwebrtc.MediaStreamWeb) return null;

  final jsStream = rawStream.jsStream;
  if (jsStream.getAudioTracks().toDart.isEmpty) return null;

  final ctx = web.AudioContext();
  if (ctx.state == 'suspended') {
    try {
      await ctx.resume().toDart;
    } catch (_) {}
  }

  final source = ctx.createMediaStreamSource(jsStream);
  final dest = ctx.createMediaStreamDestination();
  final oscillators = <web.OscillatorNode>[];

  switch (preset) {
    case VoiceFilterPreset.none:
      source.connect(dest);
    case VoiceFilterPreset.robot:
      final bandpass = ctx.createBiquadFilter()
        ..type = 'bandpass'
        ..frequency.value = 1150
        ..Q.value = 1.4;
      final ringGain = ctx.createGain()..gain.value = 0.0;
      final osc = ctx.createOscillator()
        ..type = 'sine'
        ..frequency.value = 55;
      final oscGain = ctx.createGain()..gain.value = 0.85;
      osc.connect(oscGain);
      oscGain.connect(ringGain.gain);
      source.connect(bandpass);
      bandpass.connect(ringGain);
      ringGain.connect(dest);
      osc.start();
      oscillators.add(osc);
    case VoiceFilterPreset.radio:
      final hp = ctx.createBiquadFilter()
        ..type = 'highpass'
        ..frequency.value = 480;
      final bp = ctx.createBiquadFilter()
        ..type = 'bandpass'
        ..frequency.value = 1350
        ..Q.value = 3.0;
      final shaper = ctx.createWaveShaper()
        ..curve = _makeDistortionCurve(65)
        ..oversample = '2x';
      source.connect(hp);
      hp.connect(bp);
      bp.connect(shaper);
      shaper.connect(dest);
    case VoiceFilterPreset.deep:
      final lowShelf = ctx.createBiquadFilter()
        ..type = 'lowshelf'
        ..frequency.value = 240
        ..gain.value = 14;
      final lp = ctx.createBiquadFilter()
        ..type = 'lowpass'
        ..frequency.value = 1300;
      final ringGain = ctx.createGain()..gain.value = 0.55;
      final osc = ctx.createOscillator()
        ..type = 'sine'
        ..frequency.value = 34;
      final oscGain = ctx.createGain()..gain.value = 0.35;
      osc.connect(oscGain);
      oscGain.connect(ringGain.gain);
      source.connect(lowShelf);
      lowShelf.connect(lp);
      lp.connect(ringGain);
      ringGain.connect(dest);
      osc.start();
      oscillators.add(osc);
    case VoiceFilterPreset.helium:
      final hp = ctx.createBiquadFilter()
        ..type = 'highpass'
        ..frequency.value = 440;
      final peak = ctx.createBiquadFilter()
        ..type = 'peaking'
        ..frequency.value = 2800
        ..Q.value = 2.0
        ..gain.value = 14;
      final hs = ctx.createBiquadFilter()
        ..type = 'highshelf'
        ..frequency.value = 4200
        ..gain.value = 8;
      source.connect(hp);
      hp.connect(peak);
      peak.connect(hs);
      hs.connect(dest);
    case VoiceFilterPreset.echo:
      final delay = ctx.createDelay(1.0)..delayTime.value = 0.22;
      final feedback = ctx.createGain()..gain.value = 0.45;
      final wet = ctx.createGain()..gain.value = 0.65;
      source.connect(dest);
      source.connect(delay);
      delay.connect(feedback);
      feedback.connect(delay);
      delay.connect(wet);
      wet.connect(dest);
    case VoiceFilterPreset.anonymous:
      final bp = ctx.createBiquadFilter()
        ..type = 'bandpass'
        ..frequency.value = 860
        ..Q.value = 2.2;
      final ringGain = ctx.createGain()..gain.value = 0.2;
      final osc = ctx.createOscillator()
        ..type = 'sawtooth'
        ..frequency.value = 82;
      final oscGain = ctx.createGain()..gain.value = 0.7;
      final shaper = ctx.createWaveShaper()
        ..curve = _makeDistortionCurve(90)
        ..oversample = '2x';
      osc.connect(oscGain);
      oscGain.connect(ringGain.gain);
      source.connect(bp);
      bp.connect(ringGain);
      ringGain.connect(shaper);
      shaper.connect(dest);
      osc.start();
      oscillators.add(osc);
  }

  final outTracks = dest.stream.getAudioTracks().toDart;
  if (outTracks.isEmpty) {
    try {
      await ctx.close().toDart;
    } catch (_) {}
    return null;
  }

  final jsOutTrack = outTracks.first;
  final wrapped = dwebrtc.MediaStreamTrackWeb(jsOutTrack);

  return LiveVoiceFilterHandle(
    track: wrapped,
    dispose: () async {
      for (final osc in oscillators) {
        try {
          osc.stop();
        } catch (_) {}
      }
      try {
        jsOutTrack.stop();
      } catch (_) {}
      try {
        await ctx.close().toDart;
      } catch (_) {}
    },
  );
}
