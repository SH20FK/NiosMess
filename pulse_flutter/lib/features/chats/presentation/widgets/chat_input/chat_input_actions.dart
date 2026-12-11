part of 'chat_input_bar.dart';

extension _ChatInputActions on _ChatInputBarState {

  void _onTextChanged() {
    final bool empty = widget.inputController.text.trim().isEmpty;
    if (empty != _isInputEmpty) {
      _updateState(() {
        _isInputEmpty = empty;
      });
    }
  }

  void _onFocusChanged() {
    final bool hasFocus = widget.inputFocusNode.hasFocus;
    if (hasFocus != _isFocused) {
      _updateState(() => _isFocused = hasFocus);
    }
    if (hasFocus) _handOffToKeyboard();
  }

  /// Lets the keyboard rise over the open panel instead of closing the panel
  /// first: the panel gives up exactly the height the keyboard takes.
  void _handOffToKeyboard() {
    if (!_showEmojiPicker || _keyboardHandoff) return;
    final ExpressionPanelFrame? panel = _panelKey.currentState?.widget;
    final bool softKeyboard =
        defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!softKeyboard || panel == null || panel.height <= 0.0) {
      _hidePicker();
      return;
    }
    _updateState(() {
      _keyboardHandoff = true;
      _handoffHeight = panel.height + panel.keyboardInset;
      _handoffLayoutHeight = panel.layoutHeight;
    });
    _armHandoffTimer();
  }

  /// Closes the panel when the keyboard stops short of covering it or never
  /// shows up, e.g. with a hardware keyboard.
  void _armHandoffTimer() {
    _handoffTimer?.cancel();
    _handoffTimer = Timer(M3Durations.medium1, _hidePicker);
  }

  void _hidePicker() {
    _handoffTimer?.cancel();
    _handoffTimer = null;
    if (!mounted || !_showEmojiPicker) return;
    _updateState(() {
      _showEmojiPicker = false;
      _keyboardHandoff = false;
    });
  }

  void _toggleEmojiPicker() {
    if (widget.hapticsEnabled) HapticService.tap();
    if (_showEmojiPicker && !_keyboardHandoff) {
      // Switching from emoji panel back to keyboard
      widget.inputFocusNode.requestFocus();
      _handOffToKeyboard();
    } else {
      // Switching to emoji panel, also while the keyboard is still rising
      _handoffTimer?.cancel();
      final bool keyboardOpen =
          MediaQuery.viewInsetsOf(context).bottom > 0 ||
          widget.inputFocusNode.hasFocus;
      _updateState(() {
        _pickerHasOpened = true;
        _showEmojiPicker = true;
        _keyboardHandoff = false;
      });
      if (keyboardOpen) {
        widget.inputFocusNode.unfocus();
        SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      }
    }
  }

  void _onEmojiBackspace() {
    if (widget.hapticsEnabled) HapticService.tap();
    final String text = widget.inputController.text;
    final TextSelection selection = widget.inputController.selection;
    if (text.isEmpty) return;

    final result = deleteExpressionBeforeCursor(
      text,
      selection.isValid ? selection.start : text.length,
      selection.isValid ? selection.end : text.length,
    );
    widget.inputController.value = TextEditingValue(
      text: result.text,
      selection: TextSelection.collapsed(offset: result.cursor),
    );
  }

  Future<void> _pickDesktopFiles({
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    bool sendAsDocument = false,
  }) async {
    try {
      final List<PlatformFile> picked = await FilePicker.pickFiles(
        type: type,
        allowedExtensions: allowedExtensions,
      );
      if (picked.isNotEmpty && mounted) {
        final List<String> validPaths = picked
            .map((PlatformFile f) => f.path)
            .whereType<String>()
            .where((String p) => p.isNotEmpty)
            .toList();
        if (validPaths.isNotEmpty) {
          if (widget.onAttachFiles != null) {
            widget.onAttachFiles!(validPaths, sendAsDocument: sendAsDocument);
          } else {
            widget.onAttachMedia();
          }
        }
      }
    } catch (e) {
      debugPrint('[ChatInputBar] Error picking desktop files: $e');
    }
  }

  Widget _buildAttachButton(BuildContext context, ColorScheme scheme) {
    final bool isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);

    if (isDesktop) {
      return MenuAnchor(
        builder:
            (BuildContext context, MenuController controller, Widget? child) {
              return Tooltip(
                message: context.l10n.chatAttachMedia,
                child: TouchContainer(
                  borderRadius: AppRadii.fullRadius,
                  onTap: () {
                    if (controller.isOpen) {
                      controller.close();
                    } else {
                      controller.open();
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 24,
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              );
            },
        menuChildren: <Widget>[
          MenuItemButton(
            leadingIcon: const Icon(Icons.image_outlined, size: 20),
            onPressed: () => _pickDesktopFiles(
              type: FileType.custom,
              allowedExtensions: <String>[
                'jpg',
                'jpeg',
                'png',
                'webp',
                'gif',
                'mp4',
                'mov',
                'mkv',
              ],
            ),
            child: Text(context.l10n.attachmentPhotoVideo),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.description_outlined, size: 20),
            onPressed: () =>
                _pickDesktopFiles(type: FileType.any, sendAsDocument: true),
            child: Text(context.l10n.attachmentDocument),
          ),
          MenuItemButton(
            leadingIcon: const Icon(Icons.audiotrack_outlined, size: 20),
            onPressed: () => _pickDesktopFiles(type: FileType.audio),
            child: Text(context.l10n.attachmentAudio),
          ),
          // Only offered when the screen can hand a recorded circle back.
          if (widget.onCircleSend != null)
            MenuItemButton(
              leadingIcon: const Icon(Icons.videocam_outlined, size: 20),
              onPressed: () => _openCircleVideo(autoStart: true),
              child: Text(context.l10n.attachmentRecordCircle),
            ),
        ],
      );
    }

    return Tooltip(
      message: context.l10n.chatAttachMedia,
      child: TouchContainer(
        borderRadius: AppRadii.fullRadius,
        onTap: widget.onAttachMedia,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Icon(
            Icons.add_rounded,
            size: 24,
            color: scheme.onSurfaceVariant.withValues(alpha: 0.75),
          ),
        ),
      ),
    );
  }

  Future<void> _openCircleVideo({bool autoStart = false}) async {
    // No camera plugin on desktop: hide the entry point instead of opening a
    // screen that can only fail.
    if (!isCameraCaptureSupported) return;
    final void Function(String filePath)? onCircleSend = widget.onCircleSend;
    // Without a circle handler the recorded file has no destination. Sending
    // it through the voice path would post a video as a voice message.
    if (onCircleSend == null) return;

    final String? result = await Navigator.of(context).push<String>(
      PageRouteBuilder<String>(
        opaque: false,
        barrierDismissible: true,
        transitionDuration: M3Durations.effectsSlow,
        reverseTransitionDuration: M3Durations.effectsDefault,
        pageBuilder: (_, _, _) =>
            CircleVideoRecorderScreen(autoStart: autoStart),
        transitionsBuilder: (_, Animation<double> a, _, Widget child) =>
            FadeTransition(
              opacity: a.drive(
                CurveTween(curve: M3SpringCurves.effectsDefault),
              ),
              child: child,
            ),
      ),
    );
    if (result == null || !mounted) return;
    onCircleSend(result);
  }

  /// Starts microphone recording.
  ///
  /// Returns `true` only when the recorder actually started and the widget is
  /// still mounted afterwards (i.e. [_isRecording] is now `true`). Callers that
  /// change recording state after the `await` must check this flag instead of
  /// assuming success: the microphone may be denied.
  Future<bool> _startVoiceRecording() async {
    if (widget.hapticsEnabled) HapticService.tap();
    _waveformBuffer.clear();
    _amplitudeNotifier.value = const <double>[];
    _dragOffsetNotifier.value = Offset.zero;
    _isStartingRecording = true;
    _sendOnStart = false;
    _cancelOnStart = false;

    final bool started = await VoiceRecorderService.startRecording(
      onTick: (Duration d) {
        if (mounted) {
          _elapsedNotifier.value = d;
        }
      },
      onAmplitude: (double amp) {
        if (!mounted) return;
        _waveformBuffer.add(amp);
        if (_waveformBuffer.length > _ChatInputBarState._kWaveformSampleCount) {
          _waveformBuffer.removeAt(0);
        }
        _amplitudeNotifier.value = List<double>.unmodifiable(_waveformBuffer);
      },
    );

    _isStartingRecording = false;

    if (started && mounted) {
      if (_cancelOnStart) {
        _cancelOnStart = false;
        await _cancelVoiceRecording();
        return false;
      }
      if (_sendOnStart) {
        _sendOnStart = false;
        await _sendVoiceRecording();
        return false;
      }
      _elapsedNotifier.value = Duration.zero;
      _dragOffsetNotifier.value = Offset.zero;
      ref.read(appSoundProvider).playEvent(SoundEvent.recordStart);
      _updateState(() {
        _isRecording = true;
        _isRecordingLocked = false;
      });
      return true;
    }
    if (mounted) {
      AppToast.showError(
        context,
        'Не удалось начать запись. Проверьте разрешение на микрофон.',
      );
    }
    return false;
  }

  Future<void> _sendVoiceRecording() async {
    if (widget.hapticsEnabled) HapticService.confirm();
    ref.read(appSoundProvider).playEvent(SoundEvent.recordSend);
    final String? path = await VoiceRecorderService.stopRecording(
      filterPreset: _voiceFilterPreset,
    );
    if (mounted) {
      _waveformBuffer.clear();
      _amplitudeNotifier.value = const <double>[];
      _dragOffsetNotifier.value = Offset.zero;
      _updateState(() {
        _isRecording = false;
      });
      if (path != null) {
        widget.onVoiceSend(path);
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    if (widget.hapticsEnabled) HapticService.destructive();
    ref.read(appSoundProvider).playEvent(SoundEvent.recordCancel);
    await VoiceRecorderService.cancelRecording();
    if (mounted) {
      _waveformBuffer.clear();
      _amplitudeNotifier.value = const <double>[];
      _dragOffsetNotifier.value = Offset.zero;
      _updateState(() {
        _isRecording = false;
      });
    }
  }

}
