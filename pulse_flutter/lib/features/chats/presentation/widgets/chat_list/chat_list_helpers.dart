part of '../../chat_list_screen.dart';

enum _LastMessageKind { photo, video, audio, file }

/// Trailing room for the composer button.
///
/// Its own widget on purpose: the button hides and returns while the list
/// scrolls, and only this sliver has to follow, not the whole screen.
class _ComposerClearance extends ConsumerWidget {
  const _ComposerClearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool composerVisible = ref.watch(inboxComposerVisibleProvider);
    final bool twoPane = Breakpoints.twoPane(MediaQuery.sizeOf(context));
    final double baseClearance = twoPane
        ? (composerVisible ? kInboxComposerClearance : 24)
        : math.max(kInboxComposerClearance, 96);
    return SliverPadding(
      padding: EdgeInsets.only(
        // The strip the composer button / floating nav bar occupy + system inset.
        bottom: baseClearance + MediaQuery.viewPaddingOf(context).bottom,
      ),
    );
  }
}

/// Fade and a short slide of one row while a filter swap replaces the list.
///
/// The timeline belongs to the screen, so a row that scrolls away and comes
/// back reads the current value instead of replaying an entrance, and only the
/// rows that are actually laid out rebuild while it runs. The first
/// [staggeredRows] rows start [staggerStep] apart; every row after them gets
/// [kAlwaysCompleteAnimation] and is built at rest, with no listener at all —
/// the tree keeps the same shape either way, so no row is remounted when the
/// transition ends.
class _FilterRowTransition extends StatelessWidget {
  const _FilterRowTransition({
    required this.progress,
    required this.index,
    required this.direction,
    required this.child,
  });

  /// Rows that take part in the stagger.
  static const int staggeredRows = 8;

  /// Share of the timeline between two neighbouring rows (~32 ms of 400).
  static const double staggerStep = 0.08;

  /// Slide distance in logical pixels at the start of a row's fade.
  static const double slide = 10.0;

  /// Shared timeline of the swap; a row past the stagger holds it at 1.
  final Animation<double> progress;
  final int index;

  /// +1: the rows come from below (later filter), -1: from above.
  final int direction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool staggering = index < staggeredRows;
    final double start = staggering ? index * staggerStep : 0.0;
    final double span = 1.0 - start;
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (BuildContext context, Widget? child) {
        final double t = staggering
            ? ((progress.value - start) / span).clamp(0.0, 1.0)
            : 1.0;
        // At rest the row is opaque and in place: the two wrappers stay in the
        // tree (so nothing remounts) but cost no layer.
        // Opacity rides an effects curve and never overshoots; the slide rides
        // the fast spatial spring and may settle past its target by a hair.
        final double opacity = t >= 1.0
            ? 1.0
            : M3SpringCurves.effectsFast.transform(t);
        final double shift = t >= 1.0
            ? 0.0
            : (1.0 - M3SpringCurves.spatialFast.transform(t)) *
                  slide *
                  direction;
        return Opacity(
          opacity: opacity,
          child: Transform.translate(offset: Offset(0.0, shift), child: child),
        );
      },
    );
  }
}

/// The inbox snapshot the screen subscribes to. Two snapshots are equal when
/// they differ only in presence, so `select` skips the screen for those.
class _PresenceBlindChats {
  const _PresenceBlindChats(this.chats);

  final AsyncValue<List<ApiChatSummary>> chats;

  @override
  bool operator ==(Object other) {
    if (other is! _PresenceBlindChats) return false;
    final AsyncValue<List<ApiChatSummary>> a = chats;
    final AsyncValue<List<ApiChatSummary>> b = other.chats;
    if (identical(a, b)) return true;
    if (a.runtimeType != b.runtimeType ||
        a.isLoading != b.isLoading ||
        !identical(a.error, b.error)) {
      return false;
    }
    final List<ApiChatSummary>? x = a.value;
    final List<ApiChatSummary>? y = b.value;
    if (x == null || y == null) return x == null && y == null;
    if (x.length != y.length) return false;
    for (int i = 0; i < x.length; i++) {
      if (!x[i].sameExceptPresence(y[i])) return false;
    }
    return true;
  }

  // Only `==` is used by `select`; equal snapshots must share a hash.
  @override
  int get hashCode => 0;
}

/// Action painted behind a row that is being swiped.
///
/// No vertical margin: the 2 dp gap lives between the tiles, so the backdrop
/// must not shrink behind them. The radius is the tile radius, and the text
/// is `labelLarge` so the label fits the 35% reveal. Once the pull is far
/// enough to trigger, the backdrop takes the accent tone and the icon springs
/// up: letting go now does the action.
class _SwipeBackdrop extends StatelessWidget {
  const _SwipeBackdrop({
    required this.icon,
    required this.label,
    this.atEnd = false,
    this.borderRadius,
  });

  final IconData icon;
  final String label;

  /// Revealed at the end edge: content hugs that edge, icon outermost.
  final bool atEnd;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool armed = SwipeActionRow.armedOf(context);
    final bool animate = !context.reduceMotion;
    final Color foreground = armed
        ? scheme.onPrimaryContainer
        : scheme.onSecondaryContainer;

    final List<Widget> content = <Widget>[
      // Scale may overshoot on the spatial spring; colour rides an effects
      // curve and never does.
      AnimatedScale(
        scale: armed ? 1.25 : 1,
        duration: animate ? M3Durations.spatialFast : Duration.zero,
        curve: M3SpringCurves.spatialFast,
        child: Icon(icon, size: 20, color: foreground),
      ),
      const SizedBox(width: 8),
      Text(
        label,
        maxLines: 1,
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    ];

    return AnimatedContainer(
      duration: animate ? M3Durations.short3 : Duration.zero,
      curve: M3SpringCurves.effectsFast,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: armed ? scheme.primaryContainer : scheme.secondaryContainer,
        borderRadius: borderRadius ?? AppRadii.of(context).lgRadius,
      ),
      alignment: atEnd
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: atEnd ? content.reversed.toList(growable: false) : content,
      ),
    );
  }
}

/// End-edge backdrop of a chat row: offers the opposite of the chat's current
/// mute state. Built only while the row is pulled, so a resting list holds no
/// extra subscriptions.
class _MuteSwipeBackdrop extends ConsumerWidget {
  const _MuteSwipeBackdrop({required this.chatId, this.borderRadius});

  final int chatId;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool muted = ref.watch(chatMutedProvider(chatId)).value ?? false;
    return _SwipeBackdrop(
      icon: muted
          ? Icons.notifications_active_rounded
          : Icons.notifications_off_rounded,
      label: muted
          ? context.l10n.inboxSwipeUnmute
          : context.l10n.inboxSwipeMute,
      atEnd: true,
      borderRadius: borderRadius,
    );
  }
}

/// Entry to the archive at the top of the inbox, and the way back at the top
/// of the archive. The glyph morphs between the two roles.
class _ArchiveRow extends StatefulWidget {
  const _ArchiveRow({
    required this.count,
    required this.unread,
    required this.open,
    required this.compact,
    required this.onTap,
    super.key,
  });

  final int count;

  /// Archived chats that ask for attention.
  final int unread;
  final bool open;
  final bool compact;
  final VoidCallback onTap;

  @override
  State<_ArchiveRow> createState() => _ArchiveRowState();
}

class _ArchiveRowState extends State<_ArchiveRow> {
  // Shown only while the keyboard drives the focus.
  bool _focusRing = false;

  static const Map<ShortcutActivator, Intent> _shortcuts =
      <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
      };

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final BorderRadius radius = AppRadii.of(context).lgRadius;
    final double avatar = widget.compact ? 44 : 48;
    final double rowHeight = widget.compact
        ? ChatTile.compactRowHeight
        : ChatTile.rowHeight;
    final String title = context.l10n.inboxArchiveTitle;
    final String subtitle = context.l10n.inboxArchiveCount(widget.count);

    return Semantics(
      button: true,
      label: <String>[
        if (widget.open) MaterialLocalizations.of(context).backButtonTooltip,
        title,
        subtitle,
        if (widget.unread > 0) context.l10n.chatListUnreadCount(widget.unread),
      ].join(', '),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        includeFocusSemantics: false,
        mouseCursor: SystemMouseCursors.click,
        shortcuts: _shortcuts,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent _) {
              widget.onTap();
              return null;
            },
          ),
        },
        onShowFocusHighlight: (bool value) {
          if (mounted && value != _focusRing) {
            setState(() => _focusRing = value);
          }
        },
        child: TouchContainer(
          onTap: widget.onTap,
          borderRadius: radius,
          scaleDown: 0.98,
          releaseCurve: M3SpringCurves.spatialFast,
          // The toggle itself answers with a haptic.
          enableHaptics: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: radius,
            ),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: _focusRing
                    ? Border.all(color: scheme.primary, width: 2)
                    : null,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: (rowHeight - 48) / 2,
                ),
                child: Row(
                  children: <Widget>[
                    SizedBox.square(
                      dimension: avatar,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: M3MorphingIcon(
                            icon: widget.open
                                ? Icons.arrow_back_rounded
                                : Icons.archive_outlined,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Archived chats do not ask for attention from the inbox:
                    // the same neutral pill as a muted chat.
                    M3AnimatedBadge(
                      count: widget.unread,
                      backgroundColor: scheme.surfaceContainerHighest,
                      textColor: scheme.onSurfaceVariant,
                      minSize: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

