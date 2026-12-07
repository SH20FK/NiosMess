import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/app_toast.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/support_ticket_model.dart';
import 'package:pulse_flutter/providers/web_socket_provider.dart';
import 'package:pulse_flutter/repositories/support_repository.dart';
import 'package:pulse_flutter/widgets/app_dialogs.dart';
import 'package:pulse_flutter/widgets/empty_state_widget.dart';
import 'package:pulse_flutter/widgets/pulse_loading_indicator.dart';
import 'package:pulse_flutter/widgets/settings_ui.dart';

class SupportTicketDetailScreen extends ConsumerStatefulWidget {
  const SupportTicketDetailScreen({required this.ticketId, super.key});

  final int ticketId;

  @override
  ConsumerState<SupportTicketDetailScreen> createState() =>
      _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState
    extends ConsumerState<SupportTicketDetailScreen> {
  final TextEditingController _composerCtrl = TextEditingController();

  bool _loading = true;
  bool _sending = false;
  bool _closing = false;
  String? _error;
  SupportTicket? _ticket;
  StreamSubscription<Map<String, dynamic>>? _pushSub;

  @override
  void initState() {
    super.initState();
    _pushSub = ref.read(webSocketClientProvider).pushStream.listen((event) {
      final act = event['action'] ?? event['event'];
      if (act == 'support_ticket_updated') {
        final payload = event['payload'];
        if (payload is Map &&
            ((payload['id'] as num?)?.toInt() == widget.ticketId)) {
          unawaited(_loadTicket(silent: true));
        }
      }
    });
    unawaited(_loadTicket());
  }

  @override
  void dispose() {
    unawaited(_pushSub?.cancel());
    _composerCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTicket({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final t =
          await ref.read(supportRepositoryProvider).getTicket(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _ticket = t;
        _loading = false;
        _error = t == null ? context.l10n.supportTicketNotFound : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _sendReply() async {
    final text = _composerCtrl.text.trim();
    if (text.isEmpty || _sending || (_ticket?.isClosed ?? false)) return;
    HapticService.confirm();
    setState(() => _sending = true);
    try {
      final updated = await ref
          .read(supportRepositoryProvider)
          .replyTicket(widget.ticketId, text);
      if (!mounted) return;
      _composerCtrl.clear();
      setState(() {
        _sending = false;
        if (updated != null) _ticket = updated;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      AppToast.showError(context, e);
    }
  }

  Future<void> _confirmClose() async {
    if (_closing || _ticket == null || _ticket!.isClosed) return;
    final l = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l.supportCloseTicketTitle(_ticket!.id),
      subtitle: l.supportCloseTicketDesc,
      confirmLabel: l.semanticsClose,
      cancelLabel: l.commonCancel,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() => _closing = true);
    try {
      final updated =
          await ref.read(supportRepositoryProvider).closeTicket(widget.ticketId);
      if (!mounted) return;
      setState(() {
        _closing = false;
        if (updated != null) _ticket = updated;
      });
      AppToast.showSuccess(
        context,
        context.l10n.supportTicketClosedToast(widget.ticketId),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _closing = false);
      AppToast.showError(context, e);
    }
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final l = dt.toLocal();
    final d = l.day.toString().padLeft(2, '0');
    final m = l.month.toString().padLeft(2, '0');
    final h = l.hour.toString().padLeft(2, '0');
    final min = l.minute.toString().padLeft(2, '0');
    return '$d.$m $h:$min';
  }

  String _categoryLabel(SupportTicket t) {
    final l = context.l10n;
    if (t.isSpamAppeal) return l.supportCategoryAppeal;
    return switch (t.category) {
      'bug' => l.supportCategoryBugShort,
      'privacy' => l.supportCategoryPrivacyShort,
      'copyright' => l.supportCategoryCopyrightShort,
      'abuse' => l.supportCategoryAbuseShort,
      'account' => l.supportCategoryAccount,
      _ => l.supportCategorySupport,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final SupportTicket? ticket = _ticket;
    final String ticketLabel = l.supportTicketTitle(
      ticket?.id ?? widget.ticketId,
    );

    return Column(
      children: [
        Expanded(
          child: SettingsShell(
            title: ticketLabel,
            onRefresh: () => _loadTicket(silent: true),
            actions: [
              IconButton.filledTonal(
                tooltip: l.supportRefresh,
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () {
                  HapticService.tap();
                  unawaited(_loadTicket());
                },
              ),
              if (ticket != null && !ticket.isClosed) ...[
                const SizedBox(width: AppSpacing.xs),
                IconButton.filledTonal(
                  tooltip: l.supportCloseTicketAction,
                  icon: const Icon(Icons.lock_outline_rounded),
                  onPressed: _closing ? null : _confirmClose,
                ),
              ],
              const SizedBox(width: AppSpacing.xs),
            ],
            hero: ticket != null
                ? SettingsHeroCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            DecoratedBox(
                              decoration: ShapeDecoration(
                                color: ticket.isClosed
                                    ? scheme.surfaceContainerHighest
                                    : scheme.primaryContainer,
                                shape: const StadiumBorder(),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm + 2,
                                  vertical: 3,
                                ),
                                child: Text(
                                  ticket.isClosed
                                      ? l.supportStatusClosed
                                      : l.supportStatusOpen,
                                  style: textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: ticket.isClosed
                                        ? scheme.onSurfaceVariant
                                        : scheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            DecoratedBox(
                              decoration: ShapeDecoration(
                                color: scheme.secondaryContainer,
                                shape: AppRadii.smSuperellipse(),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 3,
                                ),
                                child: Text(
                                  _categoryLabel(ticket),
                                  style: textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onSecondaryContainer,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          ticket.subject,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
            children: [
              if (_loading)
                const SettingsSection(children: [SettingsSkeleton(rows: 4)])
              else if (ticket == null)
                SettingsErrorSection(
                  title: l.commonError,
                  message: _error ?? l.supportTicketUnavailable,
                  onRetry: () => unawaited(_loadTicket()),
                )
              else if (ticket.messages.isEmpty)
                EmptyStateWidget(
                  compact: true,
                  icon: Icons.forum_outlined,
                  title: ticket.subject,
                )
              else
                for (final msg in ticket.messages)
                  _buildMessageBubble(msg, scheme, textTheme),
            ],
          ),
        ),
        if (ticket != null)
          _buildBottomComposer(ticket, scheme, textTheme),
      ],
    );
  }

  Widget _buildMessageBubble(
    SupportTicketMessage msg,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    final bool isSupport = msg.isSupport;
    final l = context.l10n;
    final String senderLabel = isSupport
        ? l.supportSenderTeam(l.appName)
        : l.supportSenderYou;

    return Align(
      alignment: isSupport
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Material(
            color: isSupport
                ? scheme.surfaceContainerHigh
                : scheme.primaryContainer,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(AppShape.bubble),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    senderLabel,
                    style: textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isSupport
                          ? scheme.primary
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    msg.body,
                    style: textTheme.bodyMedium?.copyWith(
                      color: isSupport
                          ? scheme.onSurface
                          : scheme.onPrimaryContainer,
                    ),
                  ),
                  if (msg.createdAt != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _formatTime(msg.createdAt),
                      style: textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        color: isSupport
                            ? scheme.onSurfaceVariant
                            : scheme.onPrimaryContainer.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomComposer(
    SupportTicket ticket,
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    final l = context.l10n;
    if (ticket.isClosed) {
      return Material(
        color: scheme.surfaceContainerLow,
        child: SafeArea(
          top: false,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.25),
                ),
              ),
            ),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Text(
              l.supportTicketClosedBanner,
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    final BorderRadius fieldRadius = BorderRadius.circular(AppShape.field);
    final OutlineInputBorder enabledBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: scheme.outlineVariant, width: 1.2),
    );
    final OutlineInputBorder focusedBorder = OutlineInputBorder(
      borderRadius: fieldRadius,
      borderSide: BorderSide(color: scheme.primary, width: 1.8),
    );

    return Material(
      color: scheme.surfaceContainerLow,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.25),
            ),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.center,
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _composerCtrl,
                      enabled: !_sending,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 4000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => unawaited(_sendReply()),
                      decoration: InputDecoration(
                        hintText: l.supportReplyHint,
                        counterText: '',
                        filled: true,
                        fillColor: scheme.surfaceContainerHigh,
                        border: enabledBorder,
                        enabledBorder: enabledBorder,
                        focusedBorder: focusedBorder,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox.square(
                    dimension: AppHeights.md,
                    child: FilledButton(
                      onPressed:
                          _sending ? null : () => unawaited(_sendReply()),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                      ),
                      child: _sending
                          ? AppLoadingIndicator(
                              size: 18,
                              color: scheme.onPrimary,
                            )
                          : const Icon(Icons.send_rounded, size: 20),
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
