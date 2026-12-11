import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/core/utils/expression_editing.dart';
import 'package:pulse_flutter/widgets/chat/expression_panel_frame.dart';
import 'package:pulse_flutter/widgets/chat/expression_picker_panel.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/core/platform/client_capabilities.dart';
import 'package:pulse_flutter/core/platform/platform_support.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:universal_io/io.dart';
import 'package:pulse_flutter/services/miniapps/miniapp_e2ee_client.dart';
import 'package:pulse_flutter/core/sound/app_sound.dart';
import 'package:pulse_flutter/core/services/desktop_pasteboard_service.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/core/utils/voice_recorder_service.dart';
import 'package:pulse_flutter/services/audio/voice_filter_preset.dart';
import 'package:pulse_flutter/models/api/sticker_model.dart';
import 'package:pulse_flutter/screens/circle_video_recorder_screen.dart';
import 'package:pulse_flutter/widgets/chat/voice_recording_panel.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/widgets/motion/m3_press_scale.dart';
import 'package:pulse_flutter/widgets/motion/m3_spring_switcher.dart';


part 'chat_input_actions.dart';
part 'chat_input_buttons.dart';

class ChatInputBar extends ConsumerStatefulWidget {
  const ChatInputBar({
    required this.inputController,
    required this.inputFocusNode,
    required this.isAiProcessing,
    required this.uploadingMedia,
    required this.editingMessageId,
    required this.editingOriginalText,
    required this.replyToMessageId,
    required this.replyPreviewText,
    required this.onSend,
    required this.onCommitEdit,
    required this.onCancelEdit,
    required this.onClearReply,
    required this.onAttachMedia,
    required this.onAiPressed,
    required this.onVoiceSend,
    this.onCircleSend,
    this.chatId,
    this.onSendSticker,
    this.onCancelAi,
    this.onEditLastMessage,
    this.onAttachFiles,
    this.onDesktopPaste,
    this.hapticsEnabled = true,
    this.sendOnEnter = true,
    super.key,
  });

  final TextEditingController inputController;
  final FocusNode inputFocusNode;
  final bool isAiProcessing;
  final VoidCallback? onCancelAi;
  final bool uploadingMedia;
  final int? editingMessageId;
  final String? editingOriginalText;
  final int? replyToMessageId;
  final String? replyPreviewText;
  final VoidCallback onSend;
  final VoidCallback onCommitEdit;
  final VoidCallback onCancelEdit;
  final VoidCallback onClearReply;
  final VoidCallback onAttachMedia;
  final VoidCallback onAiPressed;
  final void Function(String filePath) onVoiceSend;
  final void Function(String filePath)? onCircleSend;
  final int? chatId;
  final void Function(ApiSticker sticker)? onSendSticker;
  final VoidCallback? onEditLastMessage;
  final void Function(List<String> filePaths, {bool sendAsDocument})?
  onAttachFiles;
  final Future<void> Function()? onDesktopPaste;
  final bool hapticsEnabled;
  final bool sendOnEnter;

  @override
  ConsumerState<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends ConsumerState<ChatInputBar>
    with WidgetsBindingObserver {
  bool _showEmojiPicker = false;
  bool _pickerHasOpened = false;
  bool _pickerExpanded = false;
  final GlobalKey<ExpressionPanelFrameState> _panelKey =
      GlobalKey<ExpressionPanelFrameState>();

  /// True while the keyboard rises over the still open panel. The panel gives
  /// up exactly the height the keyboard takes, so the composer stays put.
  bool _keyboardHandoff = false;
  double _handoffHeight = 0.0;
  double _handoffLayoutHeight = 0.0;
  Timer? _handoffTimer;
  double _keyboardPeak = 0.0;
  double _cachedKeyboardHeight = 310.0;
  double _windowKeyboardInset = 0;
  bool _isFocused = false;

  bool _isInputEmpty = true;
  bool _isRecording = false;
  bool _isVideoMode = false;
  VoiceFilterPreset _voiceFilterPreset = VoiceFilterPreset.none;
  final ValueNotifier<Offset> _dragOffsetNotifier = ValueNotifier<Offset>(
    Offset.zero,
  );
  bool _isRecordingLocked = false;
  final ValueNotifier<Duration> _elapsedNotifier = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<List<double>> _amplitudeNotifier =
      ValueNotifier<List<double>>(<double>[]);
  static const int _kWaveformSampleCount = 48;
  final List<double> _waveformBuffer = <double>[];
  bool _isStartingRecording = false;
  bool _sendOnStart = false;
  bool _cancelOnStart = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.inputController.addListener(_onTextChanged);
    _isInputEmpty = widget.inputController.text.trim().isEmpty;
    widget.inputFocusNode.addListener(_onFocusChanged);
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final double bottom =
        WidgetsBinding
            .instance
            .platformDispatcher
            .views
            .firstOrNull
            ?.viewInsets
            .bottom ??
        0.0;
    final double pixelRatio =
        WidgetsBinding
            .instance
            .platformDispatcher
            .views
            .firstOrNull
            ?.devicePixelRatio ??
        1.0;
    final double logicalBottom = bottom / (pixelRatio > 0 ? pixelRatio : 1.0);
    final bool keyboardWasHidden = _windowKeyboardInset <= 1.0;
    if (mounted && (_windowKeyboardInset - logicalBottom).abs() > 1) {
      setState(() => _windowKeyboardInset = logicalBottom);
    }
    if (logicalBottom > 0) {
      // The inset arrives on every frame of the keyboard animation, so the
      // height to remember is the peak of the current keyboard session.
      if (keyboardWasHidden) _keyboardPeak = 0.0;
      _keyboardPeak = math.max(_keyboardPeak, logicalBottom);
      _cachedKeyboardHeight = _keyboardPeak.clamp(260.0, 440.0);
    }
    if (_keyboardHandoff) {
      if (logicalBottom >= _handoffHeight - 0.5) {
        _hidePicker();
      } else {
        _armHandoffTimer();
      }
    }
  }

  @override
  void dispose() {
    if (_isRecording || _isStartingRecording) {
      unawaited(VoiceRecorderService.cancelRecording());
    }
    WidgetsBinding.instance.removeObserver(this);
    _handoffTimer?.cancel();
    widget.inputController.removeListener(_onTextChanged);
    widget.inputFocusNode.removeListener(_onFocusChanged);
    _dragOffsetNotifier.dispose();
    _amplitudeNotifier.dispose();
    _elapsedNotifier.dispose();
    super.dispose();
  }

  void _updateState(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  /// Wraps the current non-empty selection in [controller] with [prefix]/[suffix]
  /// (e.g. `||` for spoiler, `**` for bold, `*` for italic, `` ` `` for code).
  static bool wrapSelectedText(
    TextEditingController controller,
    String prefix,
    String suffix,
  ) {
    final TextSelection sel = controller.selection;
    if (!sel.isValid || sel.isCollapsed) return false;
    final String text = controller.text;
    final int start = sel.start.clamp(0, text.length);
    final int end = sel.end.clamp(0, text.length);
    if (start >= end) return false;
    final String selected = text.substring(start, end);
    final String next =
        '${text.substring(0, start)}$prefix$selected$suffix${text.substring(end)}';
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection(
        baseOffset: start + prefix.length,
        extentOffset: end + prefix.length,
      ),
    );
    return true;
  }

  /// Handles rich content pasted from Android Gboard / Samsung Keyboard /
  /// system clipboard (GIFs, stickers, images) via `ContentInsertionConfiguration`.
  Future<void> _handleInsertedContent(KeyboardInsertedContent content) async {
    final bytes = content.data;
    if (kIsWeb || bytes == null || bytes.isEmpty) return;
    try {
      final mime = content.mimeType.toLowerCase();
      final ext = mime.contains('gif')
          ? 'gif'
          : mime.contains('webp')
          ? 'webp'
          : mime.contains('jpeg') || mime.contains('jpg')
          ? 'jpg'
          : mime.contains('heic')
          ? 'heic'
          : 'png';
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/nios_kb_${DateTime.now().microsecondsSinceEpoch}.$ext',
      );
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      if (widget.hapticsEnabled) HapticService.tap();
      widget.onAttachFiles?.call(<String>[file.path]);
    } catch (e) {
      debugPrint('[ChatInputBar] Rich content insertion failed: $e');
    }
  }


  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme textTheme = theme.textTheme;
    final bool isCompact = MediaQuery.sizeOf(context).width < 360;

    // Read physical keyboard height dynamically for 1:1 zero-jolt panel parity
    final double bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      _windowKeyboardInset,
    );
    // The remembered height wins while the keyboard is on its way down, so
    // the panel takes over exactly the space the keyboard leaves.
    final double effectiveKeyboardHeight = math.max(
      _cachedKeyboardHeight,
      bottomInset.clamp(0.0, 440.0),
    );

    // Narrow lookups: this panel rebuilds on every keyboard/IME frame, so it
    // must not depend on the whole MediaQuery.
    final Size screenSize = MediaQuery.sizeOf(context);
    final EdgeInsets screenPadding = MediaQuery.paddingOf(context);
    final double safeHeight = screenSize.height - screenPadding.vertical;
    // Keep the picker above the IME, within the remaining chat viewport.
    final available = math.max(0.0, safeHeight - bottomInset - 160);
    final compactHeight = math.min(
      effectiveKeyboardHeight,
      math.max(0.0, safeHeight - 160),
    );
    final expandedHeight = math.min(screenSize.height * .72, available);
    final panelLayoutHeight = _pickerExpanded ? expandedHeight : compactHeight;
    final double effectivePanelHeight;
    if (!_showEmojiPicker) {
      effectivePanelHeight = 0.0;
    } else if (_keyboardHandoff) {
      effectivePanelHeight = math.max(0.0, _handoffHeight - bottomInset);
    } else if (_pickerExpanded) {
      effectivePanelHeight = panelLayoutHeight;
    } else {
      effectivePanelHeight = math.max(0.0, compactHeight - bottomInset);
    }
    final bool pickerActive = _showEmojiPicker && !_keyboardHandoff;

    return RepaintBoundary(
      child: PopScope(
        canPop: !_showEmojiPicker,
        onPopInvokedWithResult: (bool didPop, dynamic result) {
          if (!didPop && _showEmojiPicker) {
            _hidePicker();
            FocusManager.instance.primaryFocus?.unfocus();
          }
        },
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Floating Input Bar Row
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                // ── Voice Recording Panel ──
                if (_isRecording)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: ValueListenableBuilder<Duration>(
                      valueListenable: _elapsedNotifier,
                      builder: (BuildContext context, Duration elapsed, _) {
                        return ValueListenableBuilder<List<double>>(
                          valueListenable: _amplitudeNotifier,
                          builder:
                              (
                                BuildContext context,
                                List<double> amplitudes,
                                _,
                              ) {
                                return ValueListenableBuilder<Offset>(
                                  valueListenable: _dragOffsetNotifier,
                                  builder:
                                      (
                                        BuildContext context,
                                        Offset dragOffset,
                                        _,
                                      ) {
                                        return VoiceRecordingPanel(
                                          elapsed: elapsed,
                                          dragOffset: dragOffset,
                                          isLocked: _isRecordingLocked,
                                          amplitudeHistory: amplitudes,
                                          filterPreset: _voiceFilterPreset,
                                          onFilterChanged: (preset) {
                                            if (mounted) {
                                              setState(() {
                                                _voiceFilterPreset = preset;
                                              });
                                            }
                                          },
                                          onSend: _sendVoiceRecording,
                                          onCancel: _cancelVoiceRecording,
                                        );
                                      },
                                );
                              },
                        );
                      },
                    ),
                  ),

                // ── Input Row (Unified Floating Composer Pill + Action Button) ──
                if (!_isRecording) ...<Widget>[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      // Unified Composer Pill (Reply/Edit + Text Field)
                      Expanded(
                        child: AnimatedContainer(
                          duration: context.reduceMotion
                              ? Duration.zero
                              : M3Durations.short4,
                          curve: M3SpringCurves.expressiveStandard,
                          decoration: ShapeDecoration(
                            color: _isFocused
                                ? Color.alphaBlend(
                                    scheme.primary.withValues(alpha: 0.045),
                                    scheme.surfaceContainerHighest,
                                  )
                                : scheme.surfaceContainerHigh,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(
                                (widget.editingMessageId != null ||
                                        widget.replyToMessageId != null)
                                    ? 22
                                    : 28,
                              ),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              // ── Integrated Edit Context ──
                              AnimatedSize(
                                key: const ValueKey('edit-context-transition'),
                                duration: context.reduceMotion
                                    ? Duration.zero
                                    : M3Durations.short4,
                                curve: M3SpringCurves.expressiveDecel,
                                child: widget.editingMessageId != null
                                    ? Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          6,
                                          6,
                                          6,
                                          0,
                                        ),
                                        child: DecoratedBox(
                                          decoration: ShapeDecoration(
                                            color: scheme.primaryContainer
                                                .withValues(alpha: 0.55),
                                            shape: RoundedSuperellipseBorder(
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                            ),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              10,
                                              7,
                                              4,
                                              7,
                                            ),
                                            child: Row(
                                              children: <Widget>[
                                                Container(
                                                  width: 3.5,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                    color: scheme.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          99,
                                                        ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Icon(
                                                  Icons.edit_rounded,
                                                  size: 16,
                                                  color: scheme.primary,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: <Widget>[
                                                      Text(
                                                        context
                                                            .l10n
                                                            .chatEditingMessage,
                                                        style: textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              color: scheme
                                                                  .primary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                      Text(
                                                        (widget.editingOriginalText ??
                                                                    '')
                                                                .length >
                                                            80
                                                            ? '${(widget.editingOriginalText ?? '').substring(0, 80)}...'
                                                            : (widget.editingOriginalText ??
                                                                  ''),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: textTheme
                                                            .bodySmall
                                                            ?.copyWith(
                                                              color: scheme
                                                                  .onSurfaceVariant,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                IconButton(
                                                  onPressed:
                                                      widget.onCancelEdit,
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                  ),
                                                  tooltip: context
                                                      .l10n
                                                      .chatEditCancel,
                                                  iconSize: 18,
                                                  constraints:
                                                      const BoxConstraints.tightFor(
                                                        width: 32,
                                                        height: 32,
                                                      ),
                                                  padding: EdgeInsets.zero,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),

                              // ── Integrated Reply Context ──
                              AnimatedSize(
                                key: const ValueKey('reply-context-transition'),
                                duration: context.reduceMotion
                                    ? Duration.zero
                                    : M3Durations.short4,
                                curve: M3SpringCurves.expressiveDecel,
                                child: widget.replyToMessageId != null
                                    ? Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          6,
                                          6,
                                          6,
                                          0,
                                        ),
                                        child: DecoratedBox(
                                          decoration: ShapeDecoration(
                                            color: scheme.surfaceContainer,
                                            shape: RoundedSuperellipseBorder(
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                            ),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              10,
                                              7,
                                              4,
                                              7,
                                            ),
                                            child: Row(
                                              children: <Widget>[
                                                Container(
                                                  width: 3.5,
                                                  height: 24,
                                                  decoration: BoxDecoration(
                                                    color: scheme.primary,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          99,
                                                        ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Icon(
                                                  Icons.reply_rounded,
                                                  size: 16,
                                                  color: scheme.primary,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    widget.replyPreviewText ??
                                                        context.l10n.chatReply,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.bodySmall,
                                                  ),
                                                ),
                                                IconButton(
                                                  onPressed:
                                                      widget.onClearReply,
                                                  icon: const Icon(
                                                    Icons.close_rounded,
                                                  ),
                                                  tooltip: context
                                                      .l10n
                                                      .chatCancelReply,
                                                  iconSize: 18,
                                                  constraints:
                                                      const BoxConstraints.tightFor(
                                                        width: 32,
                                                        height: 32,
                                                      ),
                                                  padding: EdgeInsets.zero,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),

                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 50,
                                  maxHeight: 140,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: <Widget>[
                                    // Animated Emoji <-> Keyboard Toggle Button
                                    Tooltip(
                                      message: context.l10n.chatEmojiToggle,
                                      child: TouchContainer(
                                        borderRadius: BorderRadius.circular(20),
                                        onTap: _toggleEmojiPicker,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 12,
                                          ),
                                          child: AnimatedSwitcher(
                                            duration: context.reduceMotion
                                                ? Duration.zero
                                                : M3Durations.medium1,
                                            switchInCurve:
                                                M3SpringCurves.expressiveDecel,
                                            switchOutCurve:
                                                M3SpringCurves.expressiveAccel,
                                            transitionBuilder:
                                                (
                                                  Widget child,
                                                  Animation<double> anim,
                                                ) {
                                                  return FadeTransition(
                                                    opacity: anim,
                                                    child: ScaleTransition(
                                                      scale: Tween<double>(
                                                        begin: 0.85,
                                                        end: 1,
                                                      ).animate(anim),
                                                      child: child,
                                                    ),
                                                  );
                                                },
                                            child: Icon(
                                              pickerActive
                                                  ? Icons.keyboard_rounded
                                                  : Icons
                                                        .emoji_emotions_outlined,
                                              key: ValueKey<bool>(pickerActive),
                                              size: 22,
                                              color: pickerActive
                                                  ? scheme.primary
                                                  : scheme.onSurfaceVariant
                                                        .withValues(
                                                          alpha: 0.78,
                                                        ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    // Text Field
                                    Expanded(
                                      child: Focus(
                                        onKeyEvent:
                                            (FocusNode node, KeyEvent event) {
                                              if (event is KeyDownEvent) {
                                                // 1. Enter: send message or commit edit
                                                if (event.logicalKey ==
                                                    LogicalKeyboardKey.enter) {
                                                  if (!widget.sendOnEnter ||
                                                      HardwareKeyboard
                                                          .instance
                                                          .isShiftPressed) {
                                                    return KeyEventResult
                                                        .ignored;
                                                  } else {
                                                    if (widget
                                                            .editingMessageId !=
                                                        null) {
                                                      widget.onCommitEdit();
                                                    } else if (!_isInputEmpty) {
                                                      widget.onSend();
                                                    }
                                                    return KeyEventResult
                                                        .handled;
                                                  }
                                                }

                                                // 2. Escape: cancel edit / clear reply / close emoji picker
                                                if (event.logicalKey ==
                                                    LogicalKeyboardKey.escape) {
                                                  if (_showEmojiPicker) {
                                                    _hidePicker();
                                                    return KeyEventResult
                                                        .handled;
                                                  }
                                                  if (widget.editingMessageId !=
                                                      null) {
                                                    widget.onCancelEdit();
                                                    return KeyEventResult
                                                        .handled;
                                                  }
                                                  if (widget.replyToMessageId !=
                                                      null) {
                                                    widget.onClearReply();
                                                    return KeyEventResult
                                                        .handled;
                                                  }
                                                }

                                                // 3. Arrow Up: edit last sent message if input is empty
                                                if (event.logicalKey ==
                                                        LogicalKeyboardKey
                                                            .arrowUp &&
                                                    widget.inputController.text
                                                        .trim()
                                                        .isEmpty &&
                                                    widget.editingMessageId ==
                                                        null) {
                                                  if (widget
                                                          .onEditLastMessage !=
                                                      null) {
                                                    widget
                                                        .onEditLastMessage!();
                                                    return KeyEventResult
                                                        .handled;
                                                  }
                                                }

                                                // 4. Ctrl+V / Cmd+V: delegate clipboard files/image check on desktop
                                                // (kept ignored for KeyEventResult so text paste stays intact).
                                                if ((HardwareKeyboard
                                                            .instance
                                                            .isControlPressed ||
                                                        HardwareKeyboard
                                                            .instance
                                                            .isMetaPressed) &&
                                                    event.logicalKey ==
                                                        LogicalKeyboardKey
                                                            .keyV &&
                                                    DesktopPasteboardService
                                                        .isDesktop) {
                                                  if (widget.onDesktopPaste !=
                                                      null) {
                                                    unawaited(
                                                      widget.onDesktopPaste!
                                                          .call(),
                                                    );
                                                  } else {
                                                    unawaited(() async {
                                                      final List<String> files =
                                                          await DesktopPasteboardService.getClipboardFilesOrImage();
                                                      if (files.isNotEmpty &&
                                                          mounted) {
                                                        widget.onAttachFiles
                                                            ?.call(files);
                                                      }
                                                    }());
                                                  }
                                                }
                                              }
                                              return KeyEventResult.ignored;
                                            },
                                        child: TextField(
                                          controller: widget.inputController,
                                          focusNode: widget.inputFocusNode,
                                          readOnly: widget.isAiProcessing,
                                          contentInsertionConfiguration:
                                              ContentInsertionConfiguration(
                                                allowedMimeTypes:
                                                    const <String>[
                                                      'image/png',
                                                      'image/jpeg',
                                                      'image/gif',
                                                      'image/webp',
                                                      'image/heic',
                                                      'image/*',
                                                    ],
                                                onContentInserted:
                                                    _handleInsertedContent,
                                              ),
                                          contextMenuBuilder:
                                              (
                                                BuildContext ctx,
                                                EditableTextState editableState,
                                              ) {
                                                final List<
                                                  ContextMenuButtonItem
                                                >
                                                items = List.of(
                                                  editableState
                                                      .contextMenuButtonItems,
                                                );
                                                final TextSelection sel =
                                                    widget
                                                        .inputController
                                                        .selection;
                                                if (sel.isValid &&
                                                    !sel.isCollapsed) {
                                                  final bool isRu = ctx
                                                      .l10n
                                                      .localeName
                                                      .startsWith('ru');
                                                  void addFmt(
                                                    String label,
                                                    String marker,
                                                  ) {
                                                    items.add(
                                                      ContextMenuButtonItem(
                                                        label: label,
                                                        onPressed: () {
                                                          if (_ChatInputBarState
                                                              .wrapSelectedText(
                                                                widget
                                                                    .inputController,
                                                                marker,
                                                                marker,
                                                              )) {
                                                            if (widget
                                                                .hapticsEnabled) {
                                                              HapticService
                                                                  .selection();
                                                            }
                                                          }
                                                          editableState
                                                              .hideToolbar();
                                                        },
                                                      ),
                                                    );
                                                  }

                                                  addFmt(
                                                    isRu
                                                        ? 'Спойлер'
                                                        : 'Spoiler',
                                                    '||',
                                                  );
                                                  addFmt(
                                                    isRu ? 'Жирный' : 'Bold',
                                                    '**',
                                                  );
                                                  addFmt(
                                                    isRu ? 'Курсив' : 'Italic',
                                                    '*',
                                                  );
                                                  addFmt(
                                                    isRu ? 'Код' : 'Code',
                                                    '`',
                                                  );
                                                }
                                                return AdaptiveTextSelectionToolbar.buttonItems(
                                                  anchors: editableState
                                                      .contextMenuAnchors,
                                                  buttonItems: items,
                                                );
                                              },
                                          textInputAction: widget.sendOnEnter
                                              ? TextInputAction.send
                                              : TextInputAction.newline,
                                          onSubmitted: widget.sendOnEnter
                                              ? (_) {
                                                  if (widget.editingMessageId !=
                                                      null) {
                                                    widget.onCommitEdit();
                                                  } else if (!_isInputEmpty) {
                                                    widget.onSend();
                                                  }
                                                }
                                              : null,
                                          maxLines: 5,
                                          minLines: 1,
                                          keyboardType: TextInputType.multiline,
                                          textCapitalization:
                                              TextCapitalization.sentences,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontSize: 15,
                                          ),
                                          decoration: InputDecoration(
                                            hintText:
                                                context.l10n.chatMessageHint,
                                            hintMaxLines: 1,
                                            hintStyle: textTheme.bodyMedium
                                                ?.copyWith(
                                                  fontSize: 15,
                                                  color: scheme.onSurfaceVariant
                                                      .withValues(alpha: 0.55),
                                                ),
                                            filled: false,
                                            fillColor: Colors.transparent,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                  vertical: 12,
                                                ),
                                            isDense: true,
                                            alignLabelWithHint: false,
                                          ),
                                          textAlignVertical:
                                              TextAlignVertical.center,
                                        ),
                                      ),
                                    ),

                                    // AI Assistant Button
                                    if (widget.isAiProcessing)
                                      Tooltip(
                                        message: context.l10n.commonCancel,
                                        child: TouchContainer(
                                          borderRadius: AppRadii.fullRadius,
                                          onTap: widget.onCancelAi,
                                          child: SizedBox(
                                            width: 44,
                                            height: 44,
                                            child: Center(
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: <Widget>[
                                                  AppLoadingIndicator(
                                                    size: 22,
                                                    color: scheme.primary,
                                                  ),
                                                  Icon(
                                                    Icons.stop_rounded,
                                                    size: 13,
                                                    color: scheme.primary,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                    else if (!isCompact)
                                      Tooltip(
                                        message: context.l10n.chatAiAssistant,
                                        child: TouchContainer(
                                          borderRadius: AppRadii.fullRadius,
                                          onTap: widget.onAiPressed,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 12,
                                            ),
                                            child: Icon(
                                              Icons.auto_awesome_rounded,
                                              size: 20,
                                              color: _isInputEmpty
                                                  ? scheme.onSurfaceVariant
                                                        .withValues(alpha: 0.45)
                                                  : scheme.primary,
                                            ),
                                          ),
                                        ),
                                      ),

                                    // Attach Media Button
                                    _buildAttachButton(context, scheme),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // ── MiniApp button (next to send/record when input is empty) ──
                      if (_isInputEmpty &&
                          widget.editingMessageId == null &&
                          widget.chatId != null)
                        Builder(
                          builder: (BuildContext context) {
                            final chat = ref.watch(
                              chatByIdProvider(widget.chatId!),
                            );
                            final botUname = chat?.username?.trim() ?? '';
                            if (chat == null ||
                                !chat.isBotChat ||
                                botUname.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            final info = ref
                                .watch(miniAppInfoProvider(botUname))
                                .asData
                                ?.value;
                            if (info == null || info['online'] != true) {
                              return const SizedBox.shrink();
                            }
                            final appTitle =
                                (info['title'] as String?) ?? 'Мини-апп';
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Tooltip(
                                message: appTitle,
                                child: TouchContainer(
                                  borderRadius: AppRadii.fullRadius,
                                  onTap: () {
                                    if (widget.hapticsEnabled) {
                                      HapticService.tap();
                                    }
                                    context.push('/miniapps/$botUname');
                                  },
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: scheme.secondaryContainer,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.apps_rounded,
                                      size: 22,
                                      color: scheme.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      // ── Mic/Video or Send button (Animated Morph) ──
                      AnimatedSwitcher(
                        duration: context.reduceMotion
                            ? Duration.zero
                            : M3Durations.short4,
                        switchInCurve: M3SpringCurves.expressiveDecel,
                        switchOutCurve: M3SpringCurves.expressiveAccel,
                        transitionBuilder:
                            (Widget child, Animation<double> anim) {
                              return FadeTransition(
                                opacity: anim,
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.8,
                                    end: 1,
                                  ).animate(anim),
                                  child: child,
                                ),
                              );
                            },
                        child:
                            (_isInputEmpty && widget.editingMessageId == null)
                            ? KeyedSubtree(
                                key: const ValueKey<String>('record_action'),
                                child: _buildRecordButton(scheme),
                              )
                            : KeyedSubtree(
                                key: const ValueKey<String>('send_action'),
                                child: _buildSendButton(scheme),
                              ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // ── Edge-to-Edge Material 3 Expressive Emoji & Sticker Hub ──
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: available),
            child: ExpressionPanelFrame(
              key: _panelKey,
              height: effectivePanelHeight,
              keyboardInset: bottomInset,
              layoutHeight: _keyboardHandoff
                  ? _handoffLayoutHeight
                  : panelLayoutHeight,
              maxHeight: expandedHeight,
              child: !_pickerHasOpened
                  ? const SizedBox.shrink()
                  : IgnorePointer(
                      ignoring: !_showEmojiPicker,
                      child: ExcludeSemantics(
                        excluding: !_showEmojiPicker,
                        child: ExcludeFocus(
                          excluding: !_showEmojiPicker,
                          child: TickerMode(
                            enabled: _showEmojiPicker,
                            child: ExpressionPickerPanel(
                              inputController: widget.inputController,
                              onBackspace: _onEmojiBackspace,
                              onClose: () {
                                FocusManager.instance.primaryFocus?.unfocus();
                                _hidePicker();
                              },
                              onExpandedChanged: (expanded) =>
                                  setState(() => _pickerExpanded = expanded),
                              onHandleDragUpdate: (double delta) =>
                                  _panelKey.currentState?.dragBy(delta),
                              onHandleDragEnd: (double velocity) =>
                                  _panelKey.currentState?.release(velocity),
                              onStickerSelected: (sticker) {
                                if (widget.onSendSticker != null) {
                                  widget.onSendSticker!(sticker);
                                } else if (widget.chatId != null) {
                                  unawaited(
                                    ref
                                        .read(
                                          chatMessagesProvider(
                                            widget.chatId!,
                                          ).notifier,
                                        )
                                        .sendSticker(sticker.id),
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
