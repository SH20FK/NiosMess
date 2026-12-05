import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/models/api/chat_summary_model.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/repositories/chat_repository.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/pulse_button.dart';

class AutoDeleteBottomSheet extends ConsumerStatefulWidget {
  const AutoDeleteBottomSheet({
    super.key,
    required this.chatId,
    this.currentAutoDeleteSeconds,
    this.isSecret = false,
  });

  final int chatId;
  final int? currentAutoDeleteSeconds;
  final bool isSecret;

  static Future<int?> show(
    BuildContext context, {
    required int chatId,
    int? currentAutoDeleteSeconds,
    bool isSecret = false,
  }) {
    return AppModal.showSheet<int?>(
      context: context,
      builder: (BuildContext ctx) => AutoDeleteBottomSheet(
        chatId: chatId,
        currentAutoDeleteSeconds: currentAutoDeleteSeconds,
        isSecret: isSecret,
      ),
    );
  }

  @override
  ConsumerState<AutoDeleteBottomSheet> createState() =>
      _AutoDeleteBottomSheetState();
}

class _AutoDeleteBottomSheetState extends ConsumerState<AutoDeleteBottomSheet> {
  late int _selectedSeconds;
  bool _isCustom = false;
  double _customDays = 1.0;
  bool _isSaving = false;

  static const List<int> _presetSeconds = <int>[
    0, // Off
    60, // 1 minute
    300, // 5 minutes
    3600, // 1 hour
    86400, // 24 hours
    604800, // 7 days
    2592000, // 30 days
  ];

  static const List<int> _secretPresetSeconds = <int>[
    0, // Off
    1, // 1 second
    5, // 5 seconds
    15, // 15 seconds
    30, // 30 seconds
    60, // 1 minute
    3600, // 1 hour
    86400, // 24 hours
  ];

  List<int> get _activePresets =>
      widget.isSecret ? _secretPresetSeconds : _presetSeconds;

  String _getPresetLabel(BuildContext context, int seconds) {
    switch (seconds) {
      case 0:
        return context.l10n.autoDeleteOff;
      case 1:
        return '1 секунда';
      case 5:
        return '5 секунд';
      case 15:
        return '15 секунд';
      case 30:
        return '30 секунд';
      case 60:
        return context.l10n.autoDelete1Minute;
      case 300:
        return context.l10n.autoDelete5Minutes;
      case 3600:
        return context.l10n.autoDelete1Hour;
      case 86400:
        return context.l10n.autoDelete24Hours;
      case 604800:
        return context.l10n.autoDelete7Days;
      case 2592000:
        return context.l10n.autoDelete30Days;
      default:
        return '$seconds s';
    }
  }

  @override
  void initState() {
    super.initState();
    final int initial = widget.currentAutoDeleteSeconds ?? 0;
    _selectedSeconds = initial;
    if (initial > 0 && !_activePresets.contains(initial)) {
      _isCustom = true;
      _customDays = (initial / 86400).clamp(1.0, 365.0);
    }
  }

  Future<void> _save() async {
    final int secondsToSave = _isCustom
        ? (_customDays * 86400).round()
        : _selectedSeconds;

    setState(() => _isSaving = true);
    try {
      final ApiChatSummary? updated = await ref
          .read(chatRepositoryProvider)
          .updateChat(
            widget.chatId,
            autoDeleteSeconds: secondsToSave > 0 ? secondsToSave : null,
            clearAutoDelete: secondsToSave <= 0,
          );

      if (updated != null) {
        ref.invalidate(chatsProvider);
        ref.invalidate(chatByIdProvider(widget.chatId));
      }

      if (!mounted) return;
      HapticService.confirm();
      AppToast.showSuccess(context, context.l10n.autoDeleteUpdated);
      Navigator.of(context).pop(secondsToSave > 0 ? secondsToSave : null);
    } catch (e) {
      if (!mounted) return;
      HapticService.destructive();
      AppToast.showError(context, e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: widget.isSecret
                        ? scheme.secondaryContainer
                        : scheme.primaryContainer,
                    shape: AppRadii.superellipse(14),
                  ),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      widget.isSecret
                          ? Icons.timer_outlined
                          : Icons.auto_delete_rounded,
                      color: widget.isSecret
                          ? scheme.onSecondaryContainer
                          : scheme.onPrimaryContainer,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.isSecret
                            ? 'Таймер самоуничтожения'
                            : context.l10n.autoDeleteTitle,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.isSecret
                            ? 'Сообщения в этом чате автоматически сгорают через выбранное время.'
                            : context.l10n.autoDeleteSubtitle,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Contained Asymmetric Presets
            for (int i = 0; i < _activePresets.length; i++) ...<Widget>[
              Builder(
                builder: (BuildContext context) {
                  final int seconds = _activePresets[i];
                  final bool isSelected =
                      !_isCustom && _selectedSeconds == seconds;
                  final bool isFirst = i == 0;
                  final bool isLast =
                      widget.isSecret && i == _activePresets.length - 1;
                  final Color activeBg = widget.isSecret
                      ? scheme.secondaryContainer
                      : scheme.primaryContainer;
                  final Color activeFg = widget.isSecret
                      ? scheme.onSecondaryContainer
                      : scheme.onPrimaryContainer;
                  final BorderRadius radius = BorderRadius.vertical(
                    top: Radius.circular(isFirst ? 20 : 6),
                    bottom: Radius.circular(isLast ? 20 : 6),
                  );

                  return Material(
                    color: isSelected ? activeBg : scheme.surfaceContainerHigh,
                    shape: RoundedSuperellipseBorder(borderRadius: radius),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        HapticService.tap();
                        setState(() {
                          _isCustom = false;
                          _selectedSeconds = seconds;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                _getPresetLabel(context, seconds),
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? activeFg
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                            Icon(
                              isSelected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: isSelected
                                  ? activeFg
                                  : scheme.onSurfaceVariant.withValues(
                                      alpha: 0.45,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              if (!widget.isSecret || i < _activePresets.length - 1)
                const SizedBox(height: 2),
            ],

            // Custom duration option
            if (!widget.isSecret) ...<Widget>[
              Material(
                color: _isCustom
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHigh,
                shape: const RoundedSuperellipseBorder(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(6),
                    bottom: Radius.circular(20),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    InkWell(
                      onTap: () {
                        HapticService.tap();
                        setState(() => _isCustom = true);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '${context.l10n.autoDeleteCustom}: ${_customDays.round()} дн.',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: _isCustom
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: _isCustom
                                      ? scheme.onPrimaryContainer
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                            Icon(
                              _isCustom
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: _isCustom
                                  ? scheme.onPrimaryContainer
                                  : scheme.onSurfaceVariant.withValues(
                                      alpha: 0.45,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_isCustom)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Column(
                          children: <Widget>[
                            Slider(
                              value: _customDays,
                              min: 1.0,
                              max: 365.0,
                              divisions: 364,
                              label: '${_customDays.round()} дн.',
                              onChanged: (double val) {
                                setState(() => _customDays = val);
                              },
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(
                                  '1 день',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                                Text(
                                  '365 дней',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            PulseButton(
              label: 'Сохранить',
              icon: Icons.check_rounded,
              isLoading: _isSaving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
