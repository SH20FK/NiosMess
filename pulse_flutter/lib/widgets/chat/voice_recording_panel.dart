import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/utils/voice_recorder_service.dart';
import 'package:pulse_flutter/services/audio/voice_filter_preset.dart';
import 'package:pulse_flutter/widgets/calls/voice_effect_picker_sheet.dart';

class VoiceRecordingPanel extends StatefulWidget {
  const VoiceRecordingPanel({
    required this.elapsed,
    required this.dragOffset,
    required this.isLocked,
    required this.amplitudeHistory,
    required this.onSend,
    required this.onCancel,
    this.filterPreset = VoiceFilterPreset.none,
    this.onFilterChanged,
    super.key,
  });

  final Duration elapsed;
  final Offset dragOffset;
  final bool isLocked;
  final List<double> amplitudeHistory;
  final VoidCallback onSend;
  final VoidCallback onCancel;
  final VoiceFilterPreset filterPreset;
  final ValueChanged<VoiceFilterPreset>? onFilterChanged;

  @override
  State<VoiceRecordingPanel> createState() => _VoiceRecordingPanelState();
}

class _VoiceRecordingPanelState extends State<VoiceRecordingPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _pulseAnim = Tween<double>(begin: 1, end: 1.1).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: M3SpringCurves.expressiveStandard,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate =
        !context.reduceMotion &&
        TickerMode.valuesOf(context).enabled;
    if (animate && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!animate) {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final cancelProgress = (-widget.dragOffset.dx / 120).clamp(0.0, 1.0);
    final showCancel = !widget.isLocked && cancelProgress > 0.2;
    final duration = context.reduceMotion
        ? Duration.zero
        : M3Durations.short3;

    return RepaintBoundary(
      key: const ValueKey('voice-recording-repaint-boundary'),
      child: AnimatedContainer(
        duration: duration,
        curve: M3SpringCurves.expressiveDecel,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: showCancel ? scheme.errorContainer : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
          AnimatedBuilder(
            animation: _pulseAnim,
            builder: (context, child) => Transform.scale(
              key: const ValueKey('voice-recording-pulse'),
              scale: _pulseAnim.value,
              child: child,
            ),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: scheme.error,
                      shape: BoxShape.circle,
                    ),
                  ),
                  if (widget.isLocked || widget.dragOffset.dy < -20)
                    Positioned(
                      right: 1,
                      bottom: 1,
                      child: Icon(
                        Icons.lock_rounded,
                        color: scheme.primary,
                        size: 11,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            VoiceRecorderService.formatDuration(widget.elapsed),
            style: textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: showCancel
                ? Text(
                    context.l10n.chatSlideToCancel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  )
                : _waveform(scheme),
          ),
          if (!kIsWeb && widget.onFilterChanged != null) ...[
            IconButton.filledTonal(
              tooltip: widget.filterPreset == VoiceFilterPreset.none
                  ? 'Фильтр голоса'
                  : 'Фильтр: ${widget.filterPreset.title}',
              onPressed: () async {
                final picked = await showVoiceEffectPickerSheet(
                  context,
                  selected: widget.filterPreset,
                  title: 'Фильтр для голосового',
                );
                if (picked != null) {
                  widget.onFilterChanged?.call(picked);
                }
              },
              icon: const Icon(Icons.graphic_eq_rounded),
              style: IconButton.styleFrom(
                foregroundColor: widget.filterPreset != VoiceFilterPreset.none
                    ? scheme.onPrimary
                    : scheme.onSecondaryContainer,
                backgroundColor: widget.filterPreset != VoiceFilterPreset.none
                    ? scheme.primary
                    : scheme.secondaryContainer,
                minimumSize: const Size(44, 44),
              ),
            ),
            const SizedBox(width: 4),
          ],
          IconButton.filledTonal(
            tooltip: context.l10n.commonCancel,
            onPressed: widget.onCancel,
            icon: const Icon(Icons.delete_outline_rounded),
            style: IconButton.styleFrom(
              foregroundColor: showCancel
                  ? scheme.onErrorContainer
                  : scheme.onSurfaceVariant,
              backgroundColor: showCancel
                  ? scheme.errorContainer
                  : scheme.surfaceContainerHighest,
              minimumSize: const Size(44, 44),
            ),
          ),
          const SizedBox(width: 6),
          IconButton.filled(
            tooltip: context.l10n.mediaSendRecording,
            onPressed: widget.onSend,
            icon: const Icon(Icons.send_rounded),
            style: IconButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              minimumSize: const Size(48, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

  Widget _waveform(ColorScheme scheme) {
    return RepaintBoundary(
      child: SizedBox(
        height: 28,
        child: CustomPaint(
          painter: _RecordingWaveformPainter(
            history: widget.amplitudeHistory,
            color: scheme.primary,
          ),
        ),
      ),
    );
  }
}

class _RecordingWaveformPainter extends CustomPainter {
  _RecordingWaveformPainter({
    required this.history,
    required this.color,
  }) : _barPaint = Paint()..color = color;

  final List<double> history;
  final Color color;
  final Paint _barPaint;

  @override
  void paint(Canvas canvas, Size size) {
    const int barCount = 24;
    if (size.width <= 0 || size.height <= 0) return;
    final double slotW = size.width / barCount;
    final double barW = (slotW - 2.0).clamp(1.5, 4.0);
    final double midY = size.height / 2;
    for (int i = 0; i < barCount; i++) {
      final int index = history.length - barCount + i;
      final double amplitude =
          index >= 0 && index < history.length ? history[index] : 0.0;
      final double h = (amplitude * 24.0).clamp(3.0, size.height);
      final double x = i * slotW + (slotW - barW) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, midY - h / 2, barW, h),
          const Radius.circular(2),
        ),
        _barPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RecordingWaveformPainter old) =>
      old.color != color || old.history != history;
}
