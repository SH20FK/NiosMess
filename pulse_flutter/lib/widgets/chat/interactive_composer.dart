import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:uuid/uuid.dart';

class InteractiveIcon extends StatelessWidget {
  const InteractiveIcon(this.kind, {super.key, this.color, this.size = 20});
  final String kind;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) => kind == 'assign'
      ? SvgPicture.string(
          '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><circle cx="12" cy="8" r="3"/><path d="M5 20a7 7 0 0 1 14 0"/></svg>',
          width: size,
          height: size,
          colorFilter: ColorFilter.mode(
            color ??
                IconTheme.of(context).color ??
                Theme.of(context).colorScheme.onSurface,
            BlendMode.srcIn,
          ),
        )
      : Icon(
          switch (kind) {
            'poll' => Icons.poll_rounded,
            'quiz' => Icons.quiz_rounded,
            'list' => Icons.checklist_rounded,
            'answer' => Icons.radio_button_unchecked_rounded,
            'selected' => Icons.check_circle_rounded,
            'check' => Icons.check_rounded,
            'incorrect' || 'close' => Icons.close_rounded,
            'unchecked' => Icons.check_box_outline_blank_rounded,
            'checked' => Icons.check_box_rounded,
            'remove' => Icons.close_rounded,
            _ => Icons.add_rounded,
          },
          size: size,
          color: color,
        );
}

Future<String?> showInteractiveComposer(BuildContext context, String kind) =>
    AppModal.showSheet<String>(
      context: context,
      maxWidth: 580,
      builder: (_) => InteractiveComposerView(kind: kind),
    );

class InteractiveComposerView extends StatefulWidget {
  const InteractiveComposerView({
    required this.kind,
    this.onBack,
    this.onSubmit,
    this.onClose,
    this.embedded = false,
    super.key,
  });

  final String kind;
  final VoidCallback? onBack;
  final ValueChanged<String>? onSubmit;
  final VoidCallback? onClose;
  final bool embedded;

  @override
  State<InteractiveComposerView> createState() =>
      _InteractiveComposerViewState();
}

class _InteractiveComposerViewState extends State<InteractiveComposerView> {
  final _form = GlobalKey<FormState>();
  final _titleFocus = FocusNode();
  Animation<double>? _entrance;
  bool _focusScheduled = false;
  late String _kind = widget.kind;
  final _title = CustomEmojiTextController();
  final _explanation = CustomEmojiTextController();
  final _items = [CustomEmojiTextController(), CustomEmojiTextController()];
  final _repeats = <int>[0, 0];
  final _removed = <TextEditingController>[];
  bool _multiple = false;
  int _correct = 0;
  int _duration = 0;
  DateTime? _customClose;
  String? _error;

  bool get _list => _kind == 'list';
  bool get _quiz => _kind == 'quiz';
  String get _label => _list
      ? context.l10n.interactiveList
      : _quiz
      ? context.l10n.interactiveQuiz
      : context.l10n.interactivePoll;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_focusScheduled) return;
    _focusScheduled = true;
    _entrance = ModalRoute.of(context)?.animation;
    if (_entrance == null || _entrance!.status == AnimationStatus.completed) {
      _requestTitleFocus();
    } else {
      _entrance!.addStatusListener(_onEntranceStatus);
    }
  }

  void _onEntranceStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _entrance?.removeStatusListener(_onEntranceStatus);
    _requestTitleFocus();
  }

  void _requestTitleFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _titleFocus.canRequestFocus) _titleFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _entrance?.removeStatusListener(_onEntranceStatus);
    _titleFocus.dispose();
    for (final c in [_title, _explanation, ..._items, ..._removed]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onReorder(int oldIndex, int newIndex) {
    HapticService.selection();
    setState(() {
      if (oldIndex < newIndex) newIndex -= 1;
      final item = _items.removeAt(oldIndex);
      _items.insert(newIndex, item);
      final repeat = _repeats.removeAt(oldIndex);
      _repeats.insert(newIndex, repeat);
      if (_correct == oldIndex) {
        _correct = newIndex;
      } else if (oldIndex < _correct && newIndex >= _correct) {
        _correct -= 1;
      } else if (oldIndex > _correct && newIndex <= _correct) {
        _correct += 1;
      }
    });
  }

  void _submit() {
    HapticService.tap();
    if (!_form.currentState!.validate()) return;
    final items = _items.map((c) => c.text.trim()).toList();
    if (items.toSet().length != items.length) {
      setState(() => _error = context.l10n.interactiveDuplicateOptions);
      return;
    }
    final title = _title.text.trim();
    final closesAt = _duration == -1
        ? _customClose
        : _duration > 0
        ? DateTime.now().add(Duration(seconds: _duration))
        : null;
    if (closesAt != null && !closesAt.isAfter(DateTime.now())) {
      setState(() => _error = context.l10n.interactiveFutureTimeRequired);
      return;
    }
    final preview = '$_label: $title\n${items.map((s) => '— $s').join('\n')}';
    final result = InteractiveMessage.encode({
      'kind': _kind,
      'document': const Uuid().v4(),
      'title': title,
      'items': items,
      'multiple': !_quiz && !_list && _multiple,
      if (_list && _repeats.any((seconds) => seconds > 0))
        'repeat_seconds': List<int>.of(_repeats),
      if (closesAt != null)
        'closes_at': closesAt.toUtc().millisecondsSinceEpoch,
      if (_quiz) 'correct': _correct,
      if (_quiz) 'explanation': _explanation.text.trim(),
    }, preview);
    if (widget.onSubmit != null) {
      widget.onSubmit!(result);
    } else {
      Navigator.pop(context, result);
    }
  }

  Future<void> _selectDuration(int value) async {
    HapticService.selection();
    if (value != -1) {
      setState(() {
        _duration = value;
        _customClose = null;
        _error = null;
      });
      return;
    }
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(hours: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now.add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) return;
    final chosen = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    if (!chosen.isAfter(DateTime.now())) {
      setState(() => _error = context.l10n.interactiveFutureTimeRequired);
      return;
    }
    setState(() {
      _duration = -1;
      _customClose = chosen;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Widget body = Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Top Header ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
            child: Row(
              children: [
                if (widget.onBack != null) ...[
                  IconButton.filledTonal(
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: () {
                      HapticService.tap();
                      widget.onBack!();
                    },
                    icon: const Icon(Icons.arrow_back_rounded, size: 20),
                    style: IconButton.styleFrom(
                      fixedSize: const Size(36, 36),
                      backgroundColor: scheme.surfaceContainerHigh,
                      foregroundColor: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: InteractiveIcon(
                    _kind,
                    size: 20,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _label,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.semanticsClose,
                  onPressed: widget.onClose ?? () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),

              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.surfaceContainerHigh,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            children: [
                              for (final tab in <
                                ({String kind, String label, IconData icon})
                              >[
                                (
                                  kind: 'poll',
                                  label: context.l10n.interactivePoll,
                                  icon: Icons.poll_rounded,
                                ),
                                (
                                  kind: 'quiz',
                                  label: context.l10n.interactiveQuiz,
                                  icon: Icons.quiz_rounded,
                                ),
                                (
                                  kind: 'list',
                                  label: context.l10n.localeName == 'ru'
                                      ? 'Список'
                                      : context.l10n.interactiveList,
                                  icon: Icons.checklist_rounded,
                                ),
                              ])
                                Expanded(
                                  child: Material(
                                    color: _kind == tab.kind
                                        ? scheme.primaryContainer
                                        : Colors.transparent,
                                    shape: const StadiumBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: () {
                                        if (_kind == tab.kind) return;
                                        HapticService.selection();
                                        setState(() {
                                          _kind = tab.kind;
                                          _error = null;
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 9,
                                        ),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                tab.icon,
                                                size: 16,
                                                color: _kind == tab.kind
                                                    ? scheme.onPrimaryContainer
                                                    : scheme.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                tab.label,
                                                maxLines: 1,
                                                style: theme
                                                    .textTheme
                                                    .labelLarge
                                                    ?.copyWith(
                                                      fontWeight:
                                                          _kind == tab.kind
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                      color: _kind == tab.kind
                                                          ? scheme
                                                                .onPrimaryContainer
                                                          : scheme
                                                                .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // ── Question Card ─────────────────────────────────────
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          color: scheme.surfaceContainerHigh,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: TextFormField(
                            controller: _title,
                            focusNode: _titleFocus,
                            inputFormatters: [CustomEmojiLengthFormatter(180)],
                            style: theme.textTheme.titleMedium,
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              suffixIcon: CustomEmojiComposerButton(
                                controller: _title,
                              ),
                              hintText: _list
                                  ? context.l10n.interactiveTitleField
                                  : context.l10n.interactiveQuestion,
                              counterText: '',
                            ),
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? (_list
                                      ? context.l10n.interactiveTitleRequired
                                      : context
                                            .l10n
                                            .interactiveQuestionRequired)
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // ── Options Section Header ────────────────────────────
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _quiz
                                ? context.l10n.interactiveQuizOptions
                                : context.l10n.interactiveOptions,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${_items.length}/${_list ? 20 : 10}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // ── Reorderable Options List ──────────────────────────
                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        itemCount: _items.length,
                        // ignore: deprecated_member_use
                        onReorder: _onReorder,
                        itemBuilder: (context, i) {
                          final isCorrectAnswer = _quiz && _correct == i;
                          return Container(
                            key: ObjectKey(_items[i]),
                            margin: const EdgeInsets.only(bottom: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: ShapeDecoration(
                              color: isCorrectAnswer
                                  ? scheme.primaryContainer
                                  : scheme.surfaceContainerHigh,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Row(
                              children: [
                                if (_quiz)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                                    tooltip:
                                        '${context.l10n.interactiveCorrectAnswer} ${i + 1}',
                                    onPressed: () {
                                      HapticService.selection();
                                      setState(() => _correct = i);
                                    },
                                    icon: Icon(
                                      isCorrectAnswer
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      color: isCorrectAnswer
                                          ? scheme.primary
                                          : scheme.outline,
                                      size: 20,
                                    ),
                                  ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      TextFormField(
                                        controller: _items[i],
                                        inputFormatters: [CustomEmojiLengthFormatter(100)],
                                        decoration: InputDecoration(
                                          filled: false,
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          contentPadding: const EdgeInsets.symmetric(vertical: 6),
                                          suffixIcon: CustomEmojiComposerButton(controller: _items[i]),
                                          hintText: _list
                                              ? context.l10n.interactiveItemNumber(i + 1)
                                              : context.l10n.interactiveOptionNumber(i + 1),
                                          counterText: '',
                                        ),
                                        validator: (v) => (v ?? '').trim().isEmpty
                                            ? context.l10n.interactiveFieldRequired
                                            : null,
                                      ),
                                      if (_list)
                                        _RepeatSelectorPill(
                                          value: _repeats[i],
                                          onChanged: (int value) =>
                                              setState(() => _repeats[i] = value),
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(width: 32, height: 32),
                                  tooltip: _list
                                      ? context.l10n.interactiveRemoveItem
                                      : context.l10n.interactiveRemoveOption,
                                  onPressed: _items.length <= (_list ? 1 : 2)
                                      ? null
                                      : () => setState(() {
                                          HapticService.destructive();
                                          _removed.add(_items.removeAt(i));
                                          _repeats.removeAt(i);
                                          if (_correct == i) {
                                            _correct = 0;
                                          } else if (_correct > i) {
                                            _correct--;
                                          }
                                        }),
                                  icon: Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: scheme.onSurfaceVariant.withValues(alpha: 0.7),
                                  ),
                                ),
                                ReorderableDragStartListener(
                                  index: i,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                    child: Icon(
                                      Icons.drag_indicator_rounded,
                                      color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),

                      if (_items.length < (_list ? 20 : 10))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: scheme.secondaryContainer,
                              foregroundColor: scheme.onSecondaryContainer,
                              elevation: 0,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 11,
                              ),
                            ),
                            onPressed: () {
                              HapticService.tap();
                              setState(() {
                                _items.add(CustomEmojiTextController());
                                _repeats.add(0);
                              });
                            },
                            icon: const Icon(Icons.add_rounded, size: 19),
                            label: Text(
                              _list
                                  ? context.l10n.interactiveAddItem
                                  : context.l10n.interactiveAddOption,
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),

                      // ── Settings Card ─────────────────────────────────────
                      if (!_list) ...[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: ShapeDecoration(
                            color: scheme.surfaceContainerHigh,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.interactiveVoteSettings,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),

                                if (!_quiz) ...[
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(context.l10n.interactiveMultiple),
                                    value: _multiple,
                                    onChanged: (v) {
                                      HapticService.selection();
                                      setState(() => _multiple = v);
                                    },
                                  ),
                                  const SizedBox(height: 6),
                                ],

                                Text(
                                  context.l10n.interactiveVoteDuration,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 10),

                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final (int val, String text) in [
                                      (0, context.l10n.interactiveDurationAlways),
                                      (3600, context.l10n.interactiveDuration1h),
                                      (86400, context.l10n.interactiveDuration24h),
                                      (-1, context.l10n.interactiveDurationCustom),
                                    ])
                                      Material(
                                        color: _duration == val
                                            ? scheme.primaryContainer
                                            : scheme.surfaceContainerHighest,
                                        shape: const StadiumBorder(),
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                          onTap: () => _selectDuration(val),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 7,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_duration == val) ...[
                                                  Icon(
                                                    Icons.check_rounded,
                                                    size: 15,
                                                    color: scheme
                                                        .onPrimaryContainer,
                                                  ),
                                                  const SizedBox(width: 5),
                                                ],
                                                Flexible(
                                                  child: Text(
                                                    text,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: theme
                                                        .textTheme
                                                        .labelMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              _duration == val
                                                              ? FontWeight.w700
                                                              : FontWeight.w600,
                                                          color:
                                                              _duration == val
                                                              ? scheme
                                                                    .onPrimaryContainer
                                                              : scheme
                                                                    .onSurface,
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),

                                if (_duration == -1 && _customClose != null) ...[
                                  const SizedBox(height: 10),
                                  Material(
                                    color: scheme.secondaryContainer,
                                    shape: const StadiumBorder(),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        6,
                                        6,
                                        6,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.event_rounded,
                                            size: 15,
                                            color: scheme.onSecondaryContainer,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              context.l10n.interactiveUntil(
                                                '${_customClose!.day.toString().padLeft(2, '0')}.${_customClose!.month.toString().padLeft(2, '0')}.${_customClose!.year} ${_customClose!.hour.toString().padLeft(2, '0')}:${_customClose!.minute.toString().padLeft(2, '0')}',
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.labelMedium
                                                  ?.copyWith(
                                                    color: scheme
                                                        .onSecondaryContainer,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          GestureDetector(
                                            onTap: () {
                                              setState(() {
                                                _duration = 0;
                                                _customClose = null;
                                              });
                                            },
                                            child: Icon(
                                              Icons.close_rounded,
                                              size: 16,
                                              color:
                                                  scheme.onSecondaryContainer,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // ── Quiz Explanation ──────────────────────────────────
                      if (_quiz) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: ShapeDecoration(
                            color: scheme.surfaceContainerHigh,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Icon(Icons.lightbulb_outline_rounded, size: 18, color: scheme.primary),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.l10n.interactiveExplanation,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _explanation,
                                inputFormatters: [CustomEmojiLengthFormatter(500)],
                                maxLines: 2,
                                decoration: InputDecoration(
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                  suffixIcon: CustomEmojiComposerButton(controller: _explanation),
                                  hintText: context.l10n.interactiveExplanationHint,
                                  counterText: '',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],

                      // ── Error Banner ──────────────────────────────────────
                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: scheme.onErrorContainer,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // ── Bottom Action Button ──────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: _submit,
                    icon: const Icon(Icons.check_rounded),
                    label: Text(
                      context.l10n.interactiveSend,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );

    if (widget.embedded) {
      return body;
    }

    return Padding(
      padding: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: body,
      ),
    );
  }
}

class _RepeatSelectorPill extends StatefulWidget {
  const _RepeatSelectorPill({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<_RepeatSelectorPill> createState() => _RepeatSelectorPillState();
}

class _RepeatSelectorPillState extends State<_RepeatSelectorPill> {
  bool _expanded = false;

  String _labelFor(BuildContext context, int value) => switch (value) {
    86400 => context.l10n.interactiveRepeatDaily,
    604800 => context.l10n.interactiveRepeatWeekly,
    _ => context.l10n.interactiveRepeatNever,
  };

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isActive = widget.value > 0;

    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: isActive
                ? scheme.secondaryContainer
                : scheme.surfaceContainerHighest,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                HapticService.selection();
                setState(() => _expanded = !_expanded);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(9, 4, 8, 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.repeat_rounded,
                      size: 14,
                      color: isActive
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        _labelFor(context, widget.value),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isActive
                              ? scheme.onSecondaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      _expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 15,
                      color: isActive
                          ? scheme.onSecondaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: !_expanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final int option in const <int>[0, 86400, 604800])
                          Material(
                            color: widget.value == option
                                ? scheme.primaryContainer
                                : scheme.surfaceContainerHighest,
                            shape: const StadiumBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticService.selection();
                                widget.onChanged(option);
                                setState(() => _expanded = false);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: Text(
                                  _labelFor(context, option),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    fontWeight: widget.value == option
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: widget.value == option
                                        ? scheme.onPrimaryContainer
                                        : scheme.onSurface,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
