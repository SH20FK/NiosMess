import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'call_capture_profile.dart';

class CallDevices {
  const CallDevices({
    this.microphone = '',
    this.camera = '',
    this.output = '',
    this.sendVideoHeight = 480,
    this.receiveVideoHeight = 0,
    this.noiseSuppression = true,
    this.echoCancellation = true,
    this.audioOnlyReceive = false,
    this.serverPreset = 'niosmess',
    this.customServerUrl = '',
    this.customIceUsername = '',
    this.customIceCredential = '',
  });

  final String microphone, camera, output;
  /// Desired outgoing video height (default 480p; up to 720p for regular, 1440p for NiosPlus).
  final int sendVideoHeight;
  /// Preferred incoming video height (0 = auto, or 144/240/360/480/720/1080).
  final int receiveVideoHeight;
  final bool noiseSuppression;
  final bool echoCancellation;
  /// When true, mutes incoming video tracks locally and requests 144p to save data.
  final bool audioOnlyReceive;
  /// 'niosmess' | 'open_relay' | 'custom' (non-default presets require NiosPlus).
  final String serverPreset;
  final String customServerUrl;
  final String customIceUsername;
  final String customIceCredential;

  int effectiveSendHeight({required bool isPlus, required int gatewayMaxHeight}) {
    final int tierMax = isPlus ? gatewayMaxHeight.clamp(480, 1440) : 720;
    return sendVideoHeight.clamp(144, tierMax);
  }

  CallDevices copyWith({
    String? microphone,
    String? camera,
    String? output,
    int? sendVideoHeight,
    int? receiveVideoHeight,
    bool? noiseSuppression,
    bool? echoCancellation,
    bool? audioOnlyReceive,
    String? serverPreset,
    String? customServerUrl,
    String? customIceUsername,
    String? customIceCredential,
  }) {
    return CallDevices(
      microphone: microphone ?? this.microphone,
      camera: camera ?? this.camera,
      output: output ?? this.output,
      sendVideoHeight: sendVideoHeight ?? this.sendVideoHeight,
      receiveVideoHeight: receiveVideoHeight ?? this.receiveVideoHeight,
      noiseSuppression: noiseSuppression ?? this.noiseSuppression,
      echoCancellation: echoCancellation ?? this.echoCancellation,
      audioOnlyReceive: audioOnlyReceive ?? this.audioOnlyReceive,
      serverPreset: serverPreset ?? this.serverPreset,
      customServerUrl: customServerUrl ?? this.customServerUrl,
      customIceUsername: customIceUsername ?? this.customIceUsername,
      customIceCredential: customIceCredential ?? this.customIceCredential,
    );
  }

  Map<String, dynamic> constraints({
    required bool video,
    int maxHeight = 480,
    int maxFps = 30,
  }) {
    final result = CallCaptureProfile(
      maxHeight,
      maxFps: maxFps,
    ).constraints(
      isWeb: kIsWeb,
      video: video,
      echoCancellation: echoCancellation,
      noiseSuppression: noiseSuppression,
    );
    if (microphone.isNotEmpty) {
      if (kIsWeb) {
        (result['audio'] as Map)['deviceId'] = {'exact': microphone};
      } else {
        final audio = result['audio'] as Map;
        audio['optional'] = <dynamic>[
          ...(audio['optional'] as List),
          {'sourceId': microphone},
        ];
      }
    }
    if (video && camera.isNotEmpty) {
      final settings = result['video'] as Map;
      settings.remove('facingMode');
      settings['deviceId'] = kIsWeb ? {'exact': camera} : camera;
      if (!kIsWeb) {
        settings['optional'] = [
          {'sourceId': camera},
        ];
      }
    }
    return result;
  }

  Future<void> applyOutput(RTCVideoRenderer renderer) async {
    if (kIsWeb) {
      if (!await renderer.audioOutput(output)) {
        throw StateError('audio_output_unavailable');
      }
    } else {
      await selectNativeCallOutput(output);
    }
  }
}

class CallDevicesNotifier extends Notifier<CallDevices> {
  @override
  CallDevices build() => const CallDevices();
  void select(CallDevices devices) => state = devices;
}

// Device IDs stay on this client and are never sent to the server.
final callDevicesProvider = NotifierProvider<CallDevicesNotifier, CallDevices>(
  CallDevicesNotifier.new,
);

Future<void> selectNativeCallOutput(String device) async {
  if (device.isNotEmpty) {
    await Helper.selectAudioOutput(device);
    return;
  }
  if (defaultTargetPlatform == TargetPlatform.android) {
    await Helper.clearAndroidCommunicationDevice();
  } else if (defaultTargetPlatform == TargetPlatform.iOS) {
    await Helper.setSpeakerphoneOn(false);
  } else {
    final outputs = (await navigator.mediaDevices.enumerateDevices())
        .where((d) => d.kind == 'audiooutput')
        .toList();
    if (outputs.isNotEmpty) {
      await Helper.selectAudioOutput(
        outputs.where((d) => d.deviceId == 'default').firstOrNull?.deviceId ??
            outputs.first.deviceId,
      );
    }
  }
}
