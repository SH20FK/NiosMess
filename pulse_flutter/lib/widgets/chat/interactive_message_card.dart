import 'dart:async';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_typography.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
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
        title: context.l10n.interactiveAssignMemberTooltip,
        builder: (context) => SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.person_off_outlined, size: 18),
                ),
                title: Text(context.l10n.interactiveNoAssignee),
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
        }, context.l10n.interactiveAssigneeUpdated);
      }
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, context.l10n.interactiveAssignFailed);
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
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: () => Navigator.pop(context),
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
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
    final scheme = theme.colorScheme;
    final typeLabel = list
        ? context.l10n.interactiveList
        : state.closed
        ? (quiz
              ? context.l10n.interactiveQuizClosed
              : context.l10n.interactivePollClosed)
        : quiz
        ? context.l10n.interactiveQuizSingle
        : definition.multiple
        ? context.l10n.interactivePollMultiple
        : context.l10n.interactivePollSingle;
    final bool canVote = canAct && _selection != null && selected.isNotEmpty;

    return DefaultTextStyle.merge(
      style: TextStyle(color: foreground),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: foreground.withValues(alpha: 0.11),
                    shape: const StadiumBorder(),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InteractiveIcon(
                          definition.kind,
                          color: foreground,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            typeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (state.closed && list)
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: foreground.withValues(alpha: 0.08),
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        context.l10n.interactiveClosed,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: foreground.withValues(alpha: 0.78),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            CustomEmojiText(
              definition.title,
              style: theme.textTheme.titleMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < definition.items.length; i++) ...[
              if (i > 0) const SizedBox(height: 6),
              _InteractiveOptionTile(
                label: definition.items[i],
                selected: list
                    ? (_busy &&
                              _pendingAction?['action'] == 'check' &&
                              _pendingAction?['item'] == i
                          ? _pendingAction!['checked'] == true
                          : state.checked[i] == true)
                    : selected.contains(i),
                isCheckStyle: list || (definition.multiple && !quiz),
                strikethroughWhenSelected: list,
                enabled: canAct && (!quiz || mine.isEmpty),
                percentage: !list && showResults && state.voters > 0
                    ? state.count(i) / state.voters
                    : null,
                correct: quiz && showResults && i == definition.correct,
                wrong:
                    quiz &&
                    showResults &&
                    mine.contains(i) &&
                    i != definition.correct,
                foreground: foreground,
                assigneeName: list && state.assigned[i] != null
                    ? (_member(members, state.assigned[i])?.displayName ??
                          context.l10n.interactiveParticipant)
                    : (list && state.checked[i] == true
                          ? state.checkedBy[i]
                          : null),
                assigneeAvatar: list && state.assigned[i] != null
                    ? _member(members, state.assigned[i])?.avatarUrl
                    : (list ? state.checkedByAvatar[i] : null),
                onAssign: list && canAct ? () => _assign(i) : null,
                onTap: () {
                  HapticService.tap();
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
              ),
            ],
            if (quiz && showResults && mine.isNotEmpty) ...[
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: mine.contains(definition.correct)
                      ? scheme.primaryContainer
                      : scheme.errorContainer,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            mine.contains(definition.correct)
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            size: 16,
                            color: mine.contains(definition.correct)
                                ? scheme.onPrimaryContainer
                                : scheme.onErrorContainer,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              mine.contains(definition.correct)
                                  ? context.l10n.interactiveCorrect
                                  : context.l10n.interactiveIncorrect,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: mine.contains(definition.correct)
                                    ? scheme.onPrimaryContainer
                                    : scheme.onErrorContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (definition.explanation.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        CustomEmojiText(
                          definition.explanation,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: mine.contains(definition.correct)
                                ? scheme.onPrimaryContainer
                                : scheme.onErrorContainer,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            if (!list && !quiz && !state.closed) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FilledButton.tonal(
                    onPressed: canVote
                        ? () {
                            HapticService.confirm();
                            _update({
                              'action': 'vote',
                              'choices': selected.toList()..sort(),
                            }, context.l10n.interactiveVoteEvent);
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: const StadiumBorder(),
                      backgroundColor: foreground.withValues(alpha: 0.16),
                      foregroundColor: foreground,
                      disabledBackgroundColor: foreground.withValues(
                        alpha: 0.06,
                      ),
                      disabledForegroundColor: foreground.withValues(
                        alpha: 0.44,
                      ),
                    ),
                    child: Text(
                      mine.isEmpty
                          ? context.l10n.interactiveVote
                          : context.l10n.interactiveChangeVote,
                    ),
                  ),
                  if (mine.isNotEmpty)
                    FilledButton.tonal(
                      onPressed: canAct
                          ? () {
                              HapticService.tap();
                              _update({
                                'action': 'vote',
                                'choices': <int>[],
                              }, context.l10n.interactiveVoteRevoked);
                            }
                          : null,
                      style: FilledButton.styleFrom(
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: const StadiumBorder(),
                        backgroundColor: foreground.withValues(alpha: 0.08),
                        foregroundColor: foreground.withValues(alpha: 0.86),
                      ),
                      child: Text(context.l10n.interactiveRevoke),
                    ),
                ],
              ),
            ],
            if (_busy)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    AppLoadingIndicator(size: 16, color: foreground),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.l10n.interactiveSaving,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: foreground.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: events.hasError
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.tonal(
                            onPressed: () =>
                                ref.invalidate(interactiveEventsProvider(key)),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              shape: const StadiumBorder(),
                              backgroundColor: foreground.withValues(
                                alpha: 0.12,
                              ),
                              foregroundColor: foreground,
                            ),
                            child: Text(context.l10n.interactiveLoadRetry),
                          ),
                        )
                      : events.isLoading
                      ? Text(
                          context.l10n.interactiveLoading,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foreground.withValues(alpha: 0.72),
                          ),
                        )
                      : message.id <= 0
                      ? Text(
                          context.l10n.interactiveAfterSend,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: foreground.withValues(alpha: 0.72),
                          ),
                        )
                      : list
                      ? Text(
                          context.l10n.interactiveCompletedCount(
                            state.checked.values.where((v) => v).length,
                            definition.items.length,
                          ),
                          style: AppTypography.tabular(
                            theme.textTheme.labelSmall ??
                                const TextStyle(fontSize: 11),
                          ).copyWith(
                            color: foreground.withValues(alpha: 0.84),
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: Material(
                            color: foreground.withValues(
                              alpha: ready && state.voters > 0 ? 0.11 : 0.06,
                            ),
                            shape: const StadiumBorder(),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: ready && state.voters > 0
                                  ? () => _showVoters(state)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.people_outline_rounded,
                                      size: 14,
                                      color: foreground.withValues(alpha: 0.82),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        context.l10n.interactiveVoterCount(
                                          state.voters,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.tabular(
                                          theme.textTheme.labelSmall ??
                                              const TextStyle(fontSize: 11),
                                        ).copyWith(
                                          color: foreground.withValues(
                                            alpha: 0.86,
                                          ),
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
                if (me == message.senderId && !state.closed && ready) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonal(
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
                    style: FilledButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: const StadiumBorder(),
                      backgroundColor: foreground.withValues(alpha: 0.14),
                      foregroundColor: foreground,
                    ),
                    child: Text(context.l10n.interactiveFinish),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveOptionTile extends StatelessWidget {
  const _InteractiveOptionTile({
    required this.label,
    required this.selected,
    required this.isCheckStyle,
    required this.strikethroughWhenSelected,
    required this.enabled,
    required this.correct,
    required this.wrong,
    required this.foreground,
    required this.onTap,
    this.percentage,
    this.assigneeName,
    this.assigneeAvatar,
    this.onAssign,
  });

  final String label;
  final bool selected;
  final bool isCheckStyle;
  final bool strikethroughWhenSelected;
  final bool enabled;
  final bool correct;
  final bool wrong;
  final Color foreground;
  final VoidCallback onTap;
  final double? percentage;
  final String? assigneeName;
  final String? assigneeAvatar;
  final VoidCallback? onAssign;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool results = percentage != null;
    final Duration duration = context.reduceMotion
        ? Duration.zero
        : M3Durations.effectsDefault;

    final Color contentFg = correct
        ? scheme.onPrimaryContainer
        : wrong
        ? scheme.onErrorContainer
        : foreground;
    final Color indicatorAccent = correct
        ? scheme.primary
        : wrong
        ? scheme.error
        : foreground;
    final Color tileBg = correct
        ? scheme.primaryContainer
        : wrong
        ? scheme.errorContainer
        : selected
        ? foreground.withValues(alpha: 0.14)
        : foreground.withValues(alpha: 0.07);

    final bool highlighted = selected || correct || wrong;
    final ShapeBorder tileShape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(14),
      side: highlighted
          ? BorderSide(
              color: indicatorAccent.withValues(
                alpha: (correct || wrong) ? 0.72 : 0.45,
              ),
              width: 1.3,
            )
          : BorderSide.none,
    );

    final Color indicatorBg = (selected || correct || wrong)
        ? indicatorAccent
        : Colors.transparent;
    final Color indicatorIconColor = correct
        ? scheme.onPrimary
        : wrong
        ? scheme.onError
        : (foreground.computeLuminance() > 0.5
              ? scheme.surface
              : scheme.onSurface);
    final ShapeBorder indicatorShape = isCheckStyle
        ? RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(7),
            side: (selected || correct || wrong)
                ? BorderSide.none
                : BorderSide(
                    color: foreground.withValues(alpha: 0.45),
                    width: 1.6,
                  ),
          )
        : CircleBorder(
            side: (selected || correct || wrong)
                ? BorderSide.none
                : BorderSide(
                    color: foreground.withValues(alpha: 0.45),
                    width: 1.6,
                  ),
          );

    return Material(
      color: tileBg,
      shape: tileShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Semantics(
          selected: selected,
          enabled: enabled,
          button: true,
          label: [
            label,
            if (correct) context.l10n.interactiveCorrectAnswerLabel,
            if (wrong) context.l10n.interactiveYourWrongAnswer,
          ].join(', '),
          child: Stack(
            children: [
              if (results)
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: percentage!.clamp(0, 1)),
                      duration: duration,
                      curve: M3SpringCurves.spatialFast,
                      builder: (context, value, _) => FractionallySizedBox(
                        widthFactor: value,
                        heightFactor: 1,
                        child: ColoredBox(
                          color: indicatorAccent.withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: duration,
                          width: 22,
                          height: 22,
                          decoration: ShapeDecoration(
                            color: indicatorBg,
                            shape: indicatorShape,
                          ),
                          child: (selected || correct || wrong)
                              ? Icon(
                                  wrong
                                      ? Icons.close_rounded
                                      : Icons.check_rounded,
                                  size: 15,
                                  color: indicatorIconColor,
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CustomEmojiText(
                                label,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: strikethroughWhenSelected && selected
                                      ? contentFg.withValues(alpha: 0.72)
                                      : contentFg,
                                  fontWeight: (selected || correct)
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  decoration: strikethroughWhenSelected && selected
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: contentFg.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                              if (correct || wrong) ...[
                                const SizedBox(height: 2),
                                Text(
                                  correct
                                      ? context.l10n.interactiveCorrectAnswerLabel
                                      : context.l10n.interactiveYourAnswer,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: contentFg.withValues(alpha: 0.85),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (onAssign != null)
                          IconButton(
                            tooltip: context.l10n.interactiveAssignMemberTooltip,
                            onPressed: onAssign,
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            icon: InteractiveIcon(
                              'assign',
                              color: contentFg.withValues(alpha: 0.82),
                              size: 18,
                            ),
                          ),
                        if (results) ...[
                          const SizedBox(width: 8),
                          Text(
                            '${(percentage! * 100).round()}%',
                            style: AppTypography.tabular(
                              theme.textTheme.labelMedium ??
                                  const TextStyle(fontSize: 12),
                            ).copyWith(
                              color: contentFg,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (assigneeName != null &&
                        assigneeName!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.only(left: 32),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PulseAvatar(
                              name: assigneeName!,
                              avatarUrl: assigneeAvatar,
                              radius: 10,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: CustomEmojiText(
                                assigneeName!,
                                maxLines: 1,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: contentFg.withValues(alpha: 0.84),
                                  fontWeight: FontWeight.w600,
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
            ],
          ),
        ),
      ),
    );
  }
}
