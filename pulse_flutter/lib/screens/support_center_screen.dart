import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/support_ticket_model.dart';
import 'package:pulse_flutter/providers/auth_provider.dart';
import 'package:pulse_flutter/providers/support_provider.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/widgets/settings/settings_group_scope.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

class SupportCenterScreen extends ConsumerStatefulWidget {
  const SupportCenterScreen({super.key});

  @override
  ConsumerState<SupportCenterScreen> createState() =>
      _SupportCenterScreenState();
}

class _SupportCenterScreenState extends ConsumerState<SupportCenterScreen> {
  String _statusFilter = 'all'; // 'all' | 'open' | 'closed'
  StreamSubscription<Map<String, dynamic>>? _pushSub;

  @override
  void initState() {
    super.initState();
    _pushSub = ref.read(webSocketClientProvider).pushStream.listen((event) {
      final act = event['action'] ?? event['event'];
      if (act == 'support_ticket_updated' || act == 'spam_block_changed') {
        unawaited(_reloadData(silent: true));
      }
    });
  }

  @override
  void dispose() {
    unawaited(_pushSub?.cancel());
    super.dispose();
  }

  Future<void> _reloadData({bool silent = false}) {
    return ref.read(supportCenterProvider.notifier).refresh(silent: silent);
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d.$m.${local.year} $h:$min';
  }

  InputDecoration _dialogFieldDecoration(
    BuildContext context, {
    String? labelText,
    String? hintText,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final BorderRadius radius = BorderRadius.circular(AppShape.field);
    final OutlineInputBorder enabled = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.outlineVariant, width: 1.2),
    );
    final OutlineInputBorder focused = OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.primary, width: 1.8),
    );
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      alignLabelWithHint: true,
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: enabled,
      enabledBorder: enabled,
      focusedBorder: focused,
    );
  }

  Future<void> _openAppealDialog() async {
    HapticService.tap();
    final explanationCtrl = TextEditingController();
    bool submitting = false;

    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AppDialog(
          title: context.l10n.supportAppealTitle,
          icon: Icons.gavel_rounded,
          actions: [
            AppDialogAction(
              label: context.l10n.commonCancel,
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
            ),
            AppDialogAction(
              label: context.l10n.supportSend,
              isPrimary: true,
              isLoading: submitting,
              onPressed: submitting
                  ? null
                  : () async {
                      final text = explanationCtrl.text.trim();
                      if (text.length < 10) {
                        AppToast.showError(
                          ctx,
                          ctx.l10n.supportAppealTooShort,
                        );
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        final ticket = await ref
                            .read(supportCenterProvider.notifier)
                            .submitAppeal(text);
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        await _reloadData(silent: true);
                        if (ticket != null && ticket.id > 0 && mounted) {
                          AppToast.showSuccess(
                            context,
                            context.l10n.supportAppealSent(ticket.id),
                          );
                          await context.push('/support/${ticket.id}');
                          await _reloadData(silent: true);
                        }
                      } catch (e) {
                        if (!ctx.mounted) return;
                        setDialogState(() => submitting = false);
                        AppToast.showError(ctx, e);
                      }
                    },
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ctx.l10n.supportAppealBody,
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: explanationCtrl,
                enabled: !submitting,
                minLines: 4,
                maxLines: 7,
                maxLength: 3000,
                decoration: _dialogFieldDecoration(
                  ctx,
                  labelText: ctx.l10n.supportAppealFieldLabel,
                  hintText: ctx.l10n.supportAppealFieldHint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    explanationCtrl.dispose();
  }

  Future<void> _openNewTicketDialog() async {
    HapticService.tap();
    final subjectCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String category = 'general';
    bool submitting = false;

    final categories = <(String, String)>[
      ('general', context.l10n.supportCategoryGeneral),
      ('bug', context.l10n.supportCategoryBug),
      ('privacy', context.l10n.supportCategoryPrivacy),
      ('copyright', context.l10n.supportCategoryCopyright),
      ('abuse', context.l10n.supportCategoryAbuse),
    ];

    await showAppDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AppDialog(
          title: context.l10n.supportNewTicketTitle,
          icon: Icons.support_agent_rounded,
          actions: [
            AppDialogAction(
              label: context.l10n.commonCancel,
              onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
            ),
            AppDialogAction(
              label: context.l10n.commonCreate,
              isPrimary: true,
              isLoading: submitting,
              onPressed: submitting
                  ? null
                  : () async {
                      final subj = subjectCtrl.text.trim();
                      final body = bodyCtrl.text.trim();
                      if (subj.isEmpty || body.isEmpty) {
                        AppToast.showError(
                          ctx,
                          ctx.l10n.supportFillFields,
                        );
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        final ticket = await ref
                            .read(supportCenterProvider.notifier)
                            .createTicket(
                              ticketType: category == 'copyright'
                                  ? 'copyright'
                                  : 'support',
                              category: category,
                              subject: subj,
                              body: body,
                            );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        await _reloadData(silent: true);
                        if (ticket != null && ticket.id > 0 && mounted) {
                          AppToast.showSuccess(
                            context,
                            context.l10n.supportTicketCreated(ticket.id),
                          );
                          await context.push('/support/${ticket.id}');
                          await _reloadData(silent: true);
                        }
                      } catch (e) {
                        if (!ctx.mounted) return;
                        setDialogState(() => submitting = false);
                        AppToast.showError(ctx, e);
                      }
                    },
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: categories.map((entry) {
                  return ChoiceChip(
                    label: Text(entry.$2),
                    selected: category == entry.$1,
                    onSelected: submitting
                        ? null
                        : (_) => setDialogState(() => category = entry.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: subjectCtrl,
                enabled: !submitting,
                maxLength: 160,
                decoration: _dialogFieldDecoration(
                  ctx,
                  labelText: ctx.l10n.supportSubjectLabel,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: bodyCtrl,
                enabled: !submitting,
                minLines: 3,
                maxLines: 6,
                maxLength: 4000,
                decoration: _dialogFieldDecoration(
                  ctx,
                  labelText: ctx.l10n.supportBodyLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    subjectCtrl.dispose();
    bodyCtrl.dispose();
  }

  List<SupportTicket> _filteredTickets(List<SupportTicket> tickets) {
    if (_statusFilter == 'open') {
      return tickets.where((t) => !t.isClosed).toList(growable: false);
    }
    if (_statusFilter == 'closed') {
      return tickets.where((t) => t.isClosed).toList(growable: false);
    }
    return tickets;
  }

  String _categoryLabel(SupportTicket t) {
    if (t.isSpamAppeal) return context.l10n.supportCategoryAppeal;
    return switch (t.category) {
      'bug' => context.l10n.supportCategoryBugShort,
      'privacy' => context.l10n.supportCategoryPrivacyShort,
      'copyright' => context.l10n.supportCategoryCopyrightShort,
      'abuse' => context.l10n.supportCategoryAbuseShort,
      'account' => context.l10n.supportCategoryAccount,
      _ => context.l10n.supportCategorySupport,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final profile = ref.watch(authProvider).profile;
    final AsyncValue<SupportCenterData> supportAsync = ref.watch(
      supportCenterProvider,
    );
    final SupportCenterData? data = supportAsync.value;
    final List<SupportTicket> tickets =
        data?.tickets ?? const <SupportTicket>[];
    final List<SupportTicket> filteredTickets = _filteredTickets(tickets);
    final SpamBlockStatus? spamBlock = data?.spamBlock;
    final String? error = supportAsync.hasError
        ? '${supportAsync.error}'
        : data?.error;
    final bool loading = supportAsync.isLoading || (data?.loading ?? false);
    final bool effectiveBlocked =
        spamBlock?.isBlocked ?? (profile?.isRestrictedBySpamBlock ?? false);
    final DateTime? effectiveUntil =
        spamBlock?.blockedUntil ?? profile?.spamBlockUntil;
    final String? effectiveReason =
        spamBlock?.reason ?? profile?.spamBlockReason;
    final int? appealTicketId = spamBlock?.appealTicketId;

    return SettingsShell(
      title: l.supportCenterTitle,
      onRefresh: () => _reloadData(silent: true),
      actions: [
        IconButton.filledTonal(
          tooltip: l.supportChatWithBot,
          icon: const Icon(Icons.chat_outlined),
          onPressed: () {
            HapticService.tap();
            context.push('/chat/direct/support');
          },
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton.filledTonal(
          tooltip: l.supportRefresh,
          icon: const Icon(Icons.refresh_rounded),
          onPressed: () {
            HapticService.tap();
            unawaited(_reloadData());
          },
        ),
        const SizedBox(width: AppSpacing.xs),
        IconButton.filledTonal(
          tooltip: l.supportNewTicket,
          icon: const Icon(Icons.add_rounded),
          onPressed: _openNewTicketDialog,
        ),
        const SizedBox(width: AppSpacing.xs),
      ],
      hero: loading
          ? null
          : _buildSpamBlockHero(
              context,
              scheme,
              textTheme,
              isBlocked: effectiveBlocked,
              until: effectiveUntil,
              reason: effectiveReason,
              appealTicketId: appealTicketId,
            ),
      children: [
        if (loading)
          const SettingsSection(children: [SettingsSkeleton(rows: 4)])
        else if (error != null)
          SettingsErrorSection(
            title: l.commonError,
            message: l.supportLoadError(error),
            onRetry: () => unawaited(_reloadData()),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.supportMyTickets(tickets.length),
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _openNewTicketDialog,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l.supportNewTicket),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              FilterChip(
                label: Text(l.supportFilterAll),
                selected: _statusFilter == 'all',
                onSelected: (_) {
                  HapticService.selection();
                  setState(() => _statusFilter = 'all');
                },
              ),
              FilterChip(
                label: Text(l.supportFilterOpen),
                selected: _statusFilter == 'open',
                onSelected: (_) {
                  HapticService.selection();
                  setState(() => _statusFilter = 'open');
                },
              ),
              FilterChip(
                label: Text(l.supportFilterClosed),
                selected: _statusFilter == 'closed',
                onSelected: (_) {
                  HapticService.selection();
                  setState(() => _statusFilter = 'closed');
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (filteredTickets.isEmpty)
            EmptyStateWidget(
              icon: Icons.mark_chat_read_outlined,
              title: l.supportEmptyTitle,
              subtitle: l.supportEmptyBody,
              actionLabel: l.supportNewTicket,
              onAction: _openNewTicketDialog,
            )
          else
            SettingsSection(
              animateEntrance: false,
              children: [
                for (final ticket in filteredTickets)
                  _buildTicketRow(context, scheme, textTheme, ticket),
              ],
            ),
        ],
      ],
    );
  }

  Widget _buildSpamBlockHero(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme, {
    required bool isBlocked,
    required DateTime? until,
    required String? reason,
    required int? appealTicketId,
  }) {
    final l = context.l10n;
    final Color iconBg =
        isBlocked ? scheme.errorContainer : scheme.primaryContainer;
    final Color iconFg =
        isBlocked ? scheme.onErrorContainer : scheme.onPrimaryContainer;
    final IconData icon =
        isBlocked ? Icons.gpp_maybe_rounded : Icons.verified_user_rounded;

    return SettingsHeroCard(
      color: isBlocked ? scheme.errorContainer.withValues(alpha: 0.35) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: iconBg,
                  shape: AppRadii.superellipse(AppRadii.of(context).md),
                ),
                child: SizedBox.square(
                  dimension: AppHeights.sm,
                  child: Icon(icon, color: iconFg, size: 22),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  isBlocked ? l.supportBlockedTitle : l.supportNotBlockedTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (!isBlocked)
            Text(
              l.supportNotBlockedBody,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            )
          else ...[
            Text(
              l.supportBlockReason(reason ?? l.supportDefaultBlockReason),
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
            ),
            if (until != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                l.supportBlockUntil(_formatDate(until)),
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Text(
              l.supportBlockedSupportNote,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (appealTicketId != null)
              FilledButton.tonalIcon(
                onPressed: () async {
                  await context.push('/support/$appealTicketId');
                  await _reloadData(silent: true);
                },
                icon: const Icon(Icons.forum_outlined, size: 18),
                label: Text(l.supportOpenAppeal(appealTicketId)),
              )
            else
              FilledButton.icon(
                onPressed: _openAppealDialog,
                icon: const Icon(Icons.gavel_rounded, size: 18),
                label: Text(l.supportSubmitAppeal),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildTicketRow(
    BuildContext context,
    ColorScheme scheme,
    TextTheme textTheme,
    SupportTicket ticket,
  ) {
    final l = context.l10n;
    final SettingsGroupScope? group = SettingsGroupScope.maybeOf(context);
    final preview = (ticket.lastPreview?.trim().isNotEmpty == true)
        ? ticket.lastPreview!.trim()
        : ticket.body.trim();
    final timeStr = _formatDate(
      ticket.lastMessageAt ?? ticket.updatedAt ?? ticket.createdAt,
    );

    return InkWell(
      customBorder: group != null
          ? RoundedSuperellipseBorder(borderRadius: group.borderRadius)
          : null,
      onTap: () async {
        HapticService.tap();
        await context.push('/support/${ticket.id}');
        await _reloadData(silent: true);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppHeights.xl),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: ticket.isSpamAppeal
                          ? scheme.errorContainer
                          : scheme.secondaryContainer,
                      shape: AppRadii.smSuperellipse(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 3,
                      ),
                      child: Text(
                        '#${ticket.id} · ${_categoryLabel(ticket)}',
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: ticket.isSpamAppeal
                              ? scheme.onErrorContainer
                              : scheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: ticket.isClosed
                          ? scheme.surfaceContainerHighest
                          : scheme.primaryContainer,
                      shape: const StadiumBorder(),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 3,
                      ),
                      child: Text(
                        ticket.isClosed
                            ? l.supportStatusClosed
                            : l.supportStatusOpen,
                        style: textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: ticket.isClosed
                              ? scheme.onSurfaceVariant
                              : scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (ticket.unreadByUser > 0)
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: scheme.primary,
                        shape: const StadiumBorder(),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 2,
                        ),
                        child: Text(
                          '+${ticket.unreadByUser}',
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                ticket.subject,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              if (preview.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  preview,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Icon(
                    Icons.message_outlined,
                    size: 14,
                    color: scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    '${ticket.messageCount}',
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  if (timeStr.isNotEmpty)
                    Text(
                      timeStr,
                      style: textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
