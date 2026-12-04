import 'dart:async';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/models/api/message_model.dart';
import 'package:pulse_flutter/models/api/chat_member_model.dart';
import 'package:pulse_flutter/models/interactive_message.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/backend_chat_provider.dart';
import 'package:pulse_flutter/providers/interactive_provider.dart';
import 'package:pulse_flutter/widgets/chat/interactive_composer.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';

class InteractiveMessageCard extends ConsumerStatefulWidget {
  const InteractiveMessageCard({
    required this.message,
    required this.definition,
    required this.foreground,
    super.key,
  });
  final ApiMessage message;
  final InteractiveMessage definition;
  final Color foreground;
  @override
  ConsumerState<InteractiveMessageCard> createState() =>
      _InteractiveMessageCardState();
}

class _InteractiveMessageCardState
    extends ConsumerState<InteractiveMessageCard> {
  bool _busy = false;
  Set<int>? _selection;
  Map<String, dynamic>? _pendingAction;
  List<ApiMessage>? _projectedEvents;
  String? _projectedFingerprint;
  int? _projectedOwner, _projectedRoot;
  bool? _projectedEncryption;
  InteractiveState? _projection;
  Timer? _deadlineTimer;

  @override
  void initState() {
    super.initState();
    _scheduleDeadline();
  }

  void _scheduleDeadline() {
    _deadlineTimer?.cancel();
    final now = DateTime.now().toUtc();
    final deadlines = <DateTime>[];
    final deadline = widget.definition.closesAt;
    if (deadline != null && deadline.isAfter(now)) deadlines.add(deadline);
    if (widget.definition.kind == 'list') {
      final anchor = widget.message.sentAt.toUtc().millisecondsSinceEpoch;
      for (var i = 0; i < widget.definition.items.length; i++) {
        final interval = widget.definition.repeatSeconds(i) * 1000;
        if (interval <= 0) continue;
        final elapsed = (now.millisecondsSinceEpoch - anchor).clamp(
          0,
          8640000000000000,
        );
        deadlines.add(
          DateTime.fromMillisecondsSinceEpoch(
            anchor + (elapsed ~/ interval + 1) * interval,
            isUtc: true,
          ),
        );
      }
    }
    if (deadlines.isEmpty) return;
    deadlines.sort();
    final remaining = deadlines.first.difference(now);
    final delay = remaining > const Duration(days: 30)
        ? const Duration(days: 30)
        : remaining;
    _deadlineTimer = Timer(delay, () {
      if (!mounted) return;
      setState(() => _projectedEvents = null);
      _scheduleDeadline();
    });
  }

  @override
  void dispose() {
    _deadlineTimer?.cancel();
    super.dispose();
  }

  InteractiveState _stateFor(List<ApiMessage> events) {
    final root = widget.message;
    final fingerprint = widget.definition.fingerprint;
    if (identical(_projectedEvents, events) &&
        _projectedFingerprint == fingerprint &&
        _projectedOwner == root.senderId &&
        _projectedRoot == root.id &&
        _projectedEncryption == root.isE2ee) {
      return _projection!;
    }
    _projectedEvents = events;
    _projectedFingerprint = fingerprint;
    _projectedOwner = root.senderId;
    _projectedRoot = root.id;
    _projectedEncryption = root.isE2ee;
    return _projection = InteractiveState(
      widget.definition,
      root.senderId,
      events,
      rootId: root.id,
      requireE2ee: root.isE2ee,
      rootSentAt: root.sentAt,
    );
  }

  @override
  void didUpdateWidget(covariant InteractiveMessageCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.definition.fingerprint != widget.definition.fingerprint ||
        oldWidget.message.sentAt != widget.message.sentAt) {
      _selection = null;
      _projectedEvents = null;
      _scheduleDeadline();
    }
  }

  Future<void> _assign(int item) async {
    try {
      final members = await ref.read(
        chatMembersProvider(widget.message.chatId).future,
      );
      if (!mounted) return;
      final selected = await AppModal.showSheet<int>(
        context: context,
        maxWidth: 520,
        title: 'Ответственный за пункт',
        builder: (context) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Не назначен'),
                onTap: () => Navigator.pop(context, 0),
              ),
              for (final member in members.where((m) => !m.isBanned))
                ListTile(
                  leading: PulseAvatar(
                    name: member.displayName,
                    avatarUrl: member.avatarUrl,
                    radius: 18,
                  ),
                  title: Text(
                    member.displayName.isEmpty
                        ? member.username
                        : member.displayName,
                  ),
                  onTap: () => Navigator.pop(context, member.userId),
                ),
            ],
          ),
        ),
      );
      if (selected != null && mounted) {
        await _update({
          'action': 'assign',
          'item': item,
          'assignee': selected == 0 ? null : selected,
        }, 'Ответственный изменён');
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Не удалось загрузить участников');
      }
    }
  }

  ApiChatMember? _member(List<ApiChatMember> members, int? id) {
    for (final member in members) {
      if (member.userId == id) return member;
    }
    return null;
  }

  Future<void> _update(Map<String, dynamic> action, String description) async {
    if (_busy || widget.message.id <= 0) return;
    setState(() {
      _busy = true;
      _pendingAction = action;
    });
    final accountId = ref.read(authProvider).session?.userId ?? -1;
    try {
      final document = widget.definition;
      final content = InteractiveMessage.encode({
        'kind': 'update',
        'document': document.document,
        'definition': document.fingerprint,
        'root': widget.message.id,
        ...action,
      }, '$description: ${document.title}');
      await ref
          .read(chatMessagesProvider(widget.message.chatId).notifier)
          .sendInteractiveUpdate(
            content,
            rootId: widget.message.id,
            encryptedRoot: widget.message.isE2ee,
          );
      if (mounted) {
        _selection = null;
        final provider = interactiveEventsProvider((
          accountId,
          widget.message.chatId,
          widget.message.id,
        ));
        // A committed push may already have started the same refresh.
        if (!ref.read(provider).isLoading) ref.invalidate(provider);
        await ref.read(provider.future);
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, context.l10n.interactiveSaveFailed);
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pendingAction = null;
        });
      }
    }
  }

  void _showVoters(InteractiveState state) {
    AppModal.showSheet<void>(
      context: context,
      maxWidth: 520,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.l10n.interactiveVoters,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView(
                children: [
                  for (final entry in state.votes.entries.where(
                    (e) => e.value.isNotEmpty,
                  ))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: PulseAvatar(
                        name:
                            state.names[entry.key] ??
                            context.l10n.interactiveParticipant,
                        avatarUrl: state.avatars[entry.key],
                        radius: 20,
                      ),
                      title: CustomEmojiText(
                        state.names[entry.key]?.trim().isNotEmpty == true
                            ? state.names[entry.key]!
                            : context.l10n.interactiveParticipantNumber(
                                entry.key,
                              ),
                      ),
                      subtitle: CustomEmojiText(
                        entry.value
                            .map((i) => widget.definition.items[i])
                            .join(', '),
                      ),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  MaterialLocalizations.of(context).closeButtonTooltip,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final definition = widget.definition;
    final message = widget.message;
    final me = ref.watch(authProvider.select((a) => a.session?.userId ?? -1));
    final key = (me, message.chatId, message.id);
    final events = ref.watch(interactiveEventsProvider(key));
    final state = _stateFor(events.value ?? const <ApiMessage>[]);
    final ready =
        !events.isLoading &&
        !events.hasError &&
        message.id > 0 &&
        !message.isSending;
    final canAct = ready && !state.closed && !_busy;
    final mine = state.votes[me] ?? <int>{};
    final selected =
        _selection ??
        (_busy && _pendingAction?['action'] == 'vote'
            ? (_pendingAction!['choices'] as List).cast<int>().toSet()
            : mine);
    final quiz = definition.kind == 'quiz';
    final list = definition.kind == 'list';
    final members = list && state.assigned.values.any((id) => id != null)
        ? ref.watch(chatMembersProvider(message.chatId)).value ??
              <ApiChatMember>[]
        : <ApiChatMember>[];
    final showResults = mine.isNotEmpty || state.closed;
    final foreground = widget.foreground;
    final theme = Theme.of(context);
    final label = list
        ? context.l10n.interactiveList
        : quiz
        ? context.l10n.interactiveQuiz
        : context.l10n.interactiveOpenPoll;
    final localTheme = theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        onSurface: foreground,
        primary: foreground,
        onSurfaceVariant: foreground,
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: foreground),
        checkColor: WidgetStatePropertyAll(
          foreground.computeLuminance() > .5
              ? theme.colorScheme.surface
              : theme.colorScheme.onSurface,
        ),
        fillColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? foreground
              : Colors.transparent,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: foreground),
      ),
    );
    return Theme(
      data: localTheme,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: SizedBox(
          width: 310,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (list) ...[
                Row(
                  children: [
                    InteractiveIcon(
                      definition.kind,
                      color: foreground,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                    ),
                    if (state.closed)
                      Text(
                        context.l10n.interactiveClosed,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                CustomEmojiText(
                  definition.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 8),
              ] else ...[
                CustomEmojiText(
                  definition.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  state.closed
                      ? quiz
                            ? context.l10n.interactiveQuizClosed
                            : context.l10n.interactivePollClosed
                      : quiz
                      ? context.l10n.interactiveQuizSingle
                      : definition.multiple
                      ? context.l10n.interactivePollMultiple
                      : context.l10n.interactivePollSingle,
                  style: theme.textTheme.bodySmall?.copyWith(color: foreground),
                ),
                const SizedBox(height: 12),
              ],
              for (var i = 0; i < definition.items.length; i++)
                if (list)
                  _choice(
                    label: definition.items[i],
                    selected:
                        _busy &&
                            _pendingAction?['action'] == 'check' &&
                            _pendingAction?['item'] == i
                        ? _pendingAction!['checked'] == true
                        : state.checked[i] == true,
                    enabled: canAct && (!quiz || mine.isEmpty),
                    percentage: !list && showResults && state.voters > 0
                        ? state.count(i) / state.voters
                        : null,
                    helper: state.assigned[i] != null
                        ? 'Ответственный: ${_member(members, state.assigned[i])?.displayName ?? 'Участник'}'
                        : list && state.checked[i] == true
                        ? state.checkedBy[i]
                        : quiz && showResults && i == definition.correct
                        ? context.l10n.interactiveCorrectAnswerLabel
                        : null,
                    helperAvatar: state.assigned[i] != null
                        ? _member(members, state.assigned[i])?.avatarUrl
                        : list
                        ? state.checkedByAvatar[i]
                        : null,
                    helperIsPerson:
                        list &&
                        (state.assigned[i] != null || state.checked[i] == true),
                    onAssign: canAct ? () => _assign(i) : null,
                    onTap: () {
                      if (list) {
                        _update(
                          {
                            'action': 'check',
                            'item': i,
                            'checked': state.checked[i] != true,
                          },
                          state.checked[i] == true
                              ? context.l10n.interactiveItemReopened
                              : context.l10n.interactiveItemCompleted,
                        );
                      } else if (quiz) {
                        _update({
                          'action': 'vote',
                          'choices': [i],
                        }, context.l10n.interactiveQuizAnswer);
                      } else {
                        setState(() {
                          _selection = Set<int>.from(selected);
                          if (definition.multiple) {
                            if (!_selection!.add(i)) _selection!.remove(i);
                          } else {
                            _selection = {i};
                          }
                        });
                      }
                    },
                    foreground: foreground,
                  )
                else
                  _ballotChoice(
                    label: definition.items[i],
                    selected: selected.contains(i),
                    multiple: definition.multiple && !quiz,
                    enabled: canAct && (!quiz || mine.isEmpty),
                    percentage: showResults && state.voters > 0
                        ? state.count(i) / state.voters
                        : null,
                    correct: quiz && showResults && i == definition.correct,
                    wrong:
                        quiz &&
                        showResults &&
                        mine.contains(i) &&
                        i != definition.correct,
                    foreground: foreground,
                    onTap: () {
                      if (quiz) {
                        _update({
                          'action': 'vote',
                          'choices': [i],
                        }, context.l10n.interactiveQuizAnswer);
                      } else {
                        setState(() {
                          _selection = Set<int>.from(selected);
                          if (definition.multiple) {
                            if (!_selection!.add(i)) _selection!.remove(i);
                          } else {
                            _selection = {i};
                          }
                        });
                      }
                    },
                  ),
              if (quiz && showResults && mine.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  mine.contains(definition.correct)
                      ? context.l10n.interactiveCorrect
                      : context.l10n.interactiveIncorrect,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: foreground,
                  ),
                ),
                if (definition.explanation.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: CustomEmojiText(definition.explanation),
                  ),
              ],
              if (!list && !quiz && !state.closed)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    children: [
                      TextButton(
                        onPressed:
                            canAct && _selection != null && selected.isNotEmpty
                            ? () => _update({
                                'action': 'vote',
                                'choices': selected.toList()..sort(),
                              }, context.l10n.interactiveVoteEvent)
                            : null,
                        child: Text(
                          mine.isEmpty
                              ? context.l10n.interactiveVote
                              : context.l10n.interactiveChangeVote,
                        ),
                      ),
                      if (mine.isNotEmpty)
                        TextButton(
                          onPressed: canAct
                              ? () => _update({
                                  'action': 'vote',
                                  'choices': <int>[],
                                }, context.l10n.interactiveVoteRevoked)
                              : null,
                          child: Text(context.l10n.interactiveRevoke),
                        ),
                    ],
                  ),
                ),
              if (_busy)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      const AppLoadingIndicator(size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(context.l10n.interactiveSaving)),
                    ],
                  ),
                ),
              if (events.hasError)
                TextButton(
                  onPressed: () =>
                      ref.invalidate(interactiveEventsProvider(key)),
                  child: Text(context.l10n.interactiveLoadRetry),
                )
              else if (events.isLoading)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(context.l10n.interactiveLoading),
                )
              else if (message.id <= 0)
                Text(context.l10n.interactiveAfterSend)
              else if (list)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    context.l10n.interactiveCompletedCount(
                      state.checked.values.where((v) => v).length,
                      definition.items.length,
                    ),
                  ),
                )
              else
                TextButton(
                  onPressed: ready && state.voters > 0
                      ? () => _showVoters(state)
                      : null,
                  child: Text(context.l10n.interactiveVoterCount(state.voters)),
                ),
              if (me == message.senderId && !state.closed && ready)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: canAct
                        ? () async {
                            final ok = await showAppConfirmDialog(
                              context: context,
                              title: list
                                  ? context.l10n.interactiveFinishList
                                  : context.l10n.interactiveFinishPoll,
                              subtitle: context.l10n.interactiveFinishBody,
                              confirmLabel: context.l10n.interactiveFinish,
                              cancelLabel: context.l10n.commonCancel,
                            );
                            if (ok == true && context.mounted) {
                              await _update({
                                'action': 'close',
                              }, context.l10n.interactiveFinishedEvent);
                            }
                          }
                        : null,
                    child: Text(context.l10n.interactiveFinish),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ballotChoice({
    required String label,
    required bool selected,
    required bool multiple,
    required bool enabled,
    required bool correct,
    required bool wrong,
    required VoidCallback onTap,
    required Color foreground,
    double? percentage,
  }) {
    final results = percentage != null;
    final duration = context.reduceMotion
        ? Duration.zero
        : M3Durations.effectsFast;
    final icon = correct
        ? 'check'
        : wrong
        ? 'incorrect'
        : multiple
        ? selected
              ? 'checked'
              : 'unchecked'
        : selected
        ? 'selected'
        : 'answer';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(6),
          child: Semantics(
            selected: selected,
            enabled: enabled,
            button: true,
            label: [
              label,
              if (correct) context.l10n.interactiveCorrectAnswerLabel,
              if (wrong) context.l10n.interactiveYourWrongAnswer,
            ].join(', '),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: InteractiveIcon(
                          icon,
                          size: 20,
                          color: foreground,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CustomEmojiText(
                              label,
                              style: TextStyle(
                                color: foreground,
                                fontWeight: selected || correct
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                            if (correct || wrong) ...[
                              const SizedBox(height: 2),
                              Text(
                                correct
                                    ? context.l10n.interactiveCorrectAnswerLabel
                                    : context.l10n.interactiveYourAnswer,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: foreground),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (results) ...[
                        const SizedBox(width: 12),
                        Text(
                          '${(percentage * 100).round()}%',
                          style: TextStyle(
                            color: foreground,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (results)
                    Padding(
                      padding: const EdgeInsets.only(left: 32, top: 8),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: percentage, end: percentage),
                        duration: duration,
                        builder: (_, value, _) => SizedBox(
                          height: 4,
                          width: double.infinity,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: foreground.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: value.clamp(0, 1),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: foreground,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  child: const SizedBox.expand(),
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
          ),
        ),
      ),
    );
  }

  Widget _choice({
    required String label,
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
    required Color foreground,
    double? percentage,
    String? helper,
    String? helperAvatar,
    bool helperIsPerson = false,
    VoidCallback? onAssign,
  }) {
    final duration = context.reduceMotion
        ? Duration.zero
        : M3Durations.effectsDefault;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(8),
          child: Semantics(
            selected: selected,
            enabled: enabled,
            button: true,
            label: label,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IgnorePointer(
                        child: Checkbox(value: selected, onChanged: (_) {}),
                      ),
                      Expanded(child: CustomEmojiText(label)),
                      if (onAssign != null)
                        IconButton(
                          tooltip: 'Назначить ответственного',
                          onPressed: onAssign,
                          icon: InteractiveIcon(
                            'assign',
                            color: foreground,
                            size: 18,
                          ),
                        ),
                      if (percentage != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text('${(percentage * 100).round()}%'),
                        ),
                    ],
                  ),
                  if (helper != null && helper.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 48),
                      child: helperIsPerson
                          ? Row(
                              children: [
                                PulseAvatar(
                                  name: helper,
                                  avatarUrl: helperAvatar,
                                  radius: 10,
                                ),
                                const SizedBox(width: 6),
                                Expanded(child: CustomEmojiText(helper)),
                              ],
                            )
                          : CustomEmojiText(helper),
                    ),
                  if (percentage != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 48),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: percentage),
                        duration: duration,
                        builder: (_, value, _) => AppLoadingIndicator(
                          value: value,
                          minHeight: 3,
                          color: foreground,
                          backgroundColor: foreground.withValues(alpha: .15),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
