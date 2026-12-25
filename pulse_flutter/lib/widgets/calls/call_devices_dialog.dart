import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/services/calls/call_devices.dart';
import 'package:pulse_flutter/services/calls/microphone_meter_stub.dart'
    if (dart.library.js_interop) 'package:pulse_flutter/services/calls/microphone_meter_web.dart';
import 'package:pulse_flutter/services/calls/output_tone_stub.dart'
    if (dart.library.js_interop) 'package:pulse_flutter/services/calls/output_tone_web.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

Future<bool> showCallDevicesDialog(
  BuildContext context, {
  bool video = true,
  bool preflight = false,
  Future<void> Function(CallDevices)? onApply,
}) async =>
    await AppModal.showSheet<bool>(
      context: context,
      maxWidth: 640,
      isScrollable: true,
      showDragHandle: true,
      builder: (_) => CallDevicesDialog(
        video: video,
        preflight: preflight,
        onApply: onApply,
      ),
    ) ??
    false;

class CallDevicesDialog extends ConsumerStatefulWidget {
  const CallDevicesDialog({
    this.video = true,
    this.preflight = false,
    this.onApply,
    super.key,
  });
  final bool video, preflight;
  final Future<void> Function(CallDevices)? onApply;
  @override
  ConsumerState<CallDevicesDialog> createState() => _CallDevicesDialogState();
}

class _CallDevicesDialogState extends ConsumerState<CallDevicesDialog> {
  late CallDevices _selection;
  late TextEditingController _customServerCtrl;
  late TextEditingController _customUserCtrl;
  late TextEditingController _customPassCtrl;
  List<MediaDeviceInfo> _devices = [];
  final _renderer = RTCVideoRenderer();
  Future<void>? _rendererInit;
  MediaStream? _stream;
  MicrophoneMeter? _meter;
  Timer? _timer;
  bool _ready = false, _busy = false, _toneBusy = false, _reading = false;
  bool? _serverIsPlus;
  String? _error;
  final ValueNotifier<double?> _levelNotifier = ValueNotifier<double?>(null);
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    _selection = ref.read(callDevicesProvider);
    _customServerCtrl = TextEditingController(text: _selection.customServerUrl);
    _customUserCtrl = TextEditingController(text: _selection.customIceUsername);
    _customPassCtrl = TextEditingController(
      text: _selection.customIceCredential,
    );
    unawaited(_enumerate());
    unawaited(_refreshPlusStatus());
  }

  Future<void> _refreshPlusStatus() async {
    try {
      final ws = ref.read(webSocketClientProvider);
      if (!ws.isConnected) return;
      final res = await ws.request(
        'get_my_limits',
        payload: <String, dynamic>{},
      );
      if (mounted && res is Map && res['is_nios_plus'] is bool) {
        setState(() => _serverIsPlus = res['is_nios_plus'] as bool);
      }
    } catch (_) {}
  }

  Future<void> _enumerate() async {
    try {
      final devices = await navigator.mediaDevices.enumerateDevices();
      if (mounted) setState(() => _devices = devices);
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.callDevicesUnavailable);
    }
  }

  Future<void> _releasePreview() async {
    _timer?.cancel();
    _timer = null;
    final meter = _meter;
    _meter = null;
    final stream = _stream;
    _stream = null;
    if (_ready) _renderer.srcObject = null;
    try {
      await meter?.dispose();
    } catch (_) {}
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
  }

  Future<void> _test() async {
    if (_busy) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
      _levelNotifier.value = null;
    });
    try {
      await _releasePreview();
      await (_rendererInit ??= _renderer.initialize().then((_) {
        _ready = true;
      }));
      if (!mounted || generation != _generation) return;
      final stream = await navigator.mediaDevices.getUserMedia(
        _selection.constraints(video: widget.video),
      );
      if (!mounted || generation != _generation) {
        for (final track in stream.getTracks()) {
          await track.stop();
        }
        await stream.dispose();
        return;
      }
      _stream = stream;
      if (widget.video) _renderer.srcObject = stream;
      try {
        final meter = await openMicrophoneMeter(stream);
        if (!mounted || generation != _generation) {
          await meter.dispose();
          return;
        }
        _meter = meter;
      } catch (_) {}
      await _enumerate();
      if (!mounted || generation != _generation) return;
      _timer = Timer.periodic(const Duration(milliseconds: 120), (_) async {
        if (_reading || !mounted || _meter == null) return;
        _reading = true;
        try {
          final level = await _meter!.readLevel();
          if (mounted && generation == _generation) {
            _levelNotifier.value = level;
          }
        } catch (_) {
        } finally {
          _reading = false;
        }
      });
    } catch (_) {
      await _releasePreview();
      if (mounted) setState(() => _error = context.l10n.callDevicesPermission);
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  Future<void> _apply() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      ++_generation;
      await _releasePreview(); // Release test capture before starting real call capture.
      final nextSelection = _selection.copyWith(
        customServerUrl: _customServerCtrl.text.trim(),
        customIceUsername: _customUserCtrl.text.trim(),
        customIceCredential: _customPassCtrl.text.trim(),
      );
      _selection = nextSelection;
      await widget.onApply?.call(nextSelection);
      ref.read(callDevicesProvider.notifier).select(nextSelection);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) setState(() => _error = context.l10n.callDevicesApplyFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _selector(
    String kind,
    String title,
    String selected,
    ValueChanged<String> onChange,
  ) {
    final devices = _devices
        .where((d) => d.kind == kind && d.deviceId.isNotEmpty)
        .toList();
    final ids = <String>{};
    devices.removeWhere((d) => !ids.add(d.deviceId));
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DropdownMenu<String>(
        key: ValueKey('$kind:$selected:${devices.length}'),
        expandedInsets: EdgeInsets.zero,
        initialSelection: selected,
        enabled: !_busy,
        label: Text(title),
        dropdownMenuEntries: [
          DropdownMenuEntry(value: '', label: context.l10n.callDeviceDefault),
          if (selected.isNotEmpty && !ids.contains(selected))
            DropdownMenuEntry(
              value: selected,
              label: '$title (${context.l10n.callDeviceMissing})',
              enabled: false,
            ),
          for (var i = 0; i < devices.length; i++)
            DropdownMenuEntry(
              value: devices[i].deviceId,
              label: devices[i].label.isEmpty
                  ? '$title ${i + 1}'
                  : devices[i].label,
            ),
        ],
        onSelected: (id) {
          if (id == null) return;
          setState(() => onChange(id));
          if (_stream != null) unawaited(_test());
        },
      ),
    );
  }

  @override
  void dispose() {
    ++_generation;
    _timer?.cancel();
    _levelNotifier.dispose();
    _customServerCtrl.dispose();
    _customUserCtrl.dispose();
    _customPassCtrl.dispose();
    unawaited(
      _releasePreview().whenComplete(() async {
        try {
          await _rendererInit;
        } catch (_) {}
        if (_ready) await _renderer.dispose();
      }),
    );
    super.dispose();
  }

  Widget _switchRow({
    required String title,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.md),
        onTap: onChanged == null
            ? null
            : () {
                HapticService.selection();
                onChanged(!value);
              },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppHeights.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                ExcludeFocus(
                  child: Switch(
                    value: value,
                    onChanged: onChanged == null
                        ? null
                        : (v) {
                            HapticService.selection();
                            onChanged(v);
                          },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tonalCard({required Widget child}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double outer = SettingsSection.outerRadius(context);
    return Material(
      color: scheme.surfaceContainer,
      shape: AppRadii.superellipse(outer),
      child: Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isPlus =
        _serverIsPlus ?? (ref.watch(authProvider).profile?.isNiosPlus ?? false);
    final int selectedSendH = isPlus
        ? _selection.sendVideoHeight
        : _selection.sendVideoHeight.clamp(144, 720);
    final BorderRadius fieldRadius = BorderRadius.circular(AppShape.field);
    final OutlineInputBorder enabledFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: scheme.outlineVariant, width: 1.2),
    );
    final OutlineInputBorder focusedFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: scheme.primary, width: 1.8),
    );
    final OutlineInputBorder disabledFieldBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(
        color: scheme.outlineVariant.withValues(alpha: 0.45),
      ),
    );

    return PopScope(
      canPop: !_busy,
      child: Theme(
        data: Theme.of(context).copyWith(
          inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
            filled: true,
            fillColor: scheme.surfaceContainerHigh,
            border: enabledFieldBorder,
            enabledBorder: enabledFieldBorder,
            focusedBorder: focusedFieldBorder,
            disabledBorder: disabledFieldBorder,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg + 4,
                AppSpacing.xs,
                AppSpacing.lg + 4,
                AppSpacing.md,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: scheme.primaryContainer,
                      shape: AppRadii.superellipse(AppRadii.of(context).md),
                    ),
                    child: SizedBox.square(
                      dimension: AppHeights.sm,
                      child: Icon(
                        widget.video
                            ? Icons.videocam_outlined
                            : Icons.tune_rounded,
                        size: 20,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.callDevicesTitle,
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l.callDevicesLocalHint,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _tonalCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _selector(
                            'audioinput',
                            l.callDeviceMicrophone,
                            _selection.microphone,
                            (v) =>
                                _selection = _selection.copyWith(microphone: v),
                          ),
                          if (widget.video)
                            _selector(
                              'videoinput',
                              l.callDeviceCamera,
                              _selection.camera,
                              (v) =>
                                  _selection = _selection.copyWith(camera: v),
                            ),
                          _selector(
                            'audiooutput',
                            l.callDeviceOutput,
                            _selection.output,
                            (v) => _selection = _selection.copyWith(output: v),
                          ),
                          if (_stream != null) ...[
                            const SizedBox(height: AppSpacing.md),
                            if (widget.video)
                              SizedBox(
                                height: 180,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.lg,
                                  ),
                                  child: RTCVideoView(_renderer, mirror: true),
                                ),
                              ),
                            const SizedBox(height: AppSpacing.sm),
                            RepaintBoundary(
                              child: ValueListenableBuilder<double?>(
                                valueListenable: _levelNotifier,
                                builder: (BuildContext context, double? level, _) =>
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          level == null
                                              ? l.callDeviceLevelUnavailable
                                              : l.callDeviceSpeak,
                                          style: textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        if (level != null) ...[
                                          const SizedBox(height: AppSpacing.xs),
                                          Semantics(
                                            label: l.callDeviceMicrophone,
                                            value: '${(level * 100).round()}%',
                                            child: Row(
                                              children: [
                                                for (var i = 0; i < 16; i++)
                                                  Expanded(
                                                    child: Container(
                                                      height: 12,
                                                      margin:
                                                          const EdgeInsets.all(
                                                            2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: i / 16 < level
                                                            ? scheme.primary
                                                            : scheme
                                                                  .surfaceContainerHighest,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              4,
                                                            ),
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                              ),
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _error!,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              FilledButton.tonalIcon(
                                onPressed: _busy || widget.onApply != null
                                    ? null
                                    : _test,
                                icon: const Icon(Icons.mic_rounded, size: 18),
                                label: Text(l.callDeviceTest),
                              ),
                              FilledButton.tonalIcon(
                                onPressed:
                                    _busy ||
                                        _toneBusy ||
                                        widget.onApply != null
                                    ? null
                                    : () async {
                                        setState(() => _toneBusy = true);
                                        try {
                                          await playOutputTest(
                                            _selection.output,
                                          );
                                        } catch (_) {
                                          if (mounted) {
                                            setState(
                                              () => _error =
                                                  l.callDeviceOutputUnavailable,
                                            );
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(() => _toneBusy = false);
                                          }
                                        }
                                      },
                                icon: const Icon(
                                  Icons.volume_up_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  kIsWeb
                                      ? l.callDeviceTestSound
                                      : l.callDeviceTestSystemSound,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _tonalCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l.callVideoQualityTitle,
                            style: textTheme.labelLarge?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          DropdownMenu<int>(
                            expandedInsets: EdgeInsets.zero,
                            initialSelection: selectedSendH,
                            enabled: !_busy,
                            label: Text(l.callSendQualityLabel),
                            dropdownMenuEntries: [
                              DropdownMenuEntry(
                                value: 144,
                                label: l.callQualitySaving,
                              ),
                              const DropdownMenuEntry(
                                value: 240,
                                label: '240p',
                              ),
                              const DropdownMenuEntry(
                                value: 360,
                                label: '360p',
                              ),
                              DropdownMenuEntry(
                                value: 480,
                                label: l.callQualityDefault,
                              ),
                              const DropdownMenuEntry(
                                value: 720,
                                label: '720p HD',
                              ),
                              DropdownMenuEntry(
                                value: 1080,
                                label: isPlus
                                    ? '1080p Full HD'
                                    : '1080p Full HD · NiosPlus',
                                enabled: isPlus,
                              ),
                              DropdownMenuEntry(
                                value: 1440,
                                label: isPlus
                                    ? '1440p 2K'
                                    : '1440p 2K · NiosPlus',
                                enabled: isPlus,
                              ),
                            ],
                            onSelected: (v) {
                              if (v == null) return;
                              if (v > 720 && !isPlus) return;
                              setState(
                                () => _selection = _selection.copyWith(
                                  sendVideoHeight: v,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: AppSpacing.md),
                          DropdownMenu<int>(
                            expandedInsets: EdgeInsets.zero,
                            initialSelection: _selection.receiveVideoHeight,
                            enabled: !_busy,
                            label: Text(l.callReceiveQualityLabel),
                            dropdownMenuEntries: [
                              DropdownMenuEntry(
                                value: 0,
                                label: l.callQualityAuto,
                              ),
                              DropdownMenuEntry(
                                value: 144,
                                label: l.callQualityMinTraffic,
                              ),
                              const DropdownMenuEntry(
                                value: 240,
                                label: '240p',
                              ),
                              const DropdownMenuEntry(
                                value: 360,
                                label: '360p',
                              ),
                              const DropdownMenuEntry(
                                value: 480,
                                label: '480p',
                              ),
                              const DropdownMenuEntry(
                                value: 720,
                                label: '720p',
                              ),
                              const DropdownMenuEntry(
                                value: 1080,
                                label: '1080p',
                              ),
                            ],
                            onSelected: (v) {
                              if (v == null) return;
                              setState(
                                () => _selection = _selection.copyWith(
                                  receiveVideoHeight: v,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _tonalCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l.callComfortAndConnection,
                            style: textTheme.labelLarge?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _switchRow(
                            title: l.callNoiseSuppression,
                            value: _selection.noiseSuppression,
                            onChanged: _busy
                                ? null
                                : (v) => setState(
                                    () => _selection = _selection.copyWith(
                                      noiseSuppression: v,
                                    ),
                                  ),
                          ),
                          _switchRow(
                            title: l.callEchoCancellation,
                            value: _selection.echoCancellation,
                            onChanged: _busy
                                ? null
                                : (v) => setState(
                                    () => _selection = _selection.copyWith(
                                      echoCancellation: v,
                                    ),
                                  ),
                          ),
                          _switchRow(
                            title: l.callAudioOnlyReceive,
                            value: _selection.audioOnlyReceive,
                            onChanged: _busy
                                ? null
                                : (v) => setState(
                                    () => _selection = _selection.copyWith(
                                      audioOnlyReceive: v,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          DropdownMenu<String>(
                            expandedInsets: EdgeInsets.zero,
                            initialSelection: isPlus
                                ? _selection.serverPreset
                                : 'niosmess',
                            enabled: !_busy && isPlus,
                            label: Text(
                              isPlus
                                  ? l.callServerPresetLabel
                                  : l.callServerPresetPlusLabel,
                            ),
                            dropdownMenuEntries: [
                              DropdownMenuEntry(
                                value: 'niosmess',
                                label: l.callServerNiosMess,
                              ),
                              DropdownMenuEntry(
                                value: 'open_relay',
                                label: l.callServerOpenRelay,
                              ),
                              DropdownMenuEntry(
                                value: 'custom',
                                label: l.callServerCustom,
                              ),
                            ],
                            onSelected: (v) {
                              if (v == null || !isPlus) return;
                              setState(
                                () => _selection = _selection.copyWith(
                                  serverPreset: v,
                                ),
                              );
                            },
                          ),
                          if (isPlus &&
                              _selection.serverPreset == 'custom') ...[
                            const SizedBox(height: AppSpacing.md),
                            TextField(
                              controller: _customServerCtrl,
                              enabled: !_busy,
                              decoration: InputDecoration(
                                labelText: l.callCustomServerAddress,
                                isDense: true,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _customUserCtrl,
                                    enabled: !_busy,
                                    decoration: InputDecoration(
                                      labelText: l.callTurnUsername,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: TextField(
                                    controller: _customPassCtrl,
                                    enabled: !_busy,
                                    obscureText: true,
                                    decoration: InputDecoration(
                                      labelText: l.callTurnPassword,
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                border: Border(
                  top: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.25),
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: SafeArea(
                top: false,
                child: OverflowBar(
                  spacing: AppSpacing.sm,
                  overflowSpacing: AppSpacing.sm,
                  alignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(false),
                      child: Text(l.commonCancel),
                    ),
                    FilledButton.icon(
                      onPressed: _busy || _toneBusy ? null : _apply,
                      icon: _busy
                          ? const AppLoadingIndicator(size: 20)
                          : Icon(
                              widget.preflight
                                  ? Icons.call_rounded
                                  : Icons.check_rounded,
                            ),
                      label: Text(
                        widget.preflight ? l.callDeviceStart : l.commonSave,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
