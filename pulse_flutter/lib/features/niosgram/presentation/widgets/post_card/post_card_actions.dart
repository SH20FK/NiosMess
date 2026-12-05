part of 'post_card.dart';

class _LikeSparkPainter extends CustomPainter {
  const _LikeSparkPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double opacity = (1 - progress).clamp(0.0, 1.0);
    final double distance =
        9 + 9 * M3SpringCurves.expressiveDecel.transform(progress);
    final Paint paint = Paint()
      ..color = color.withValues(alpha: opacity * 0.8)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final Offset center = size.center(Offset.zero);
    for (final Offset direction in const <Offset>[
      Offset(-0.7, -0.7),
      Offset(0, -1),
      Offset(0.7, -0.7),
      Offset(-1, 0),
      Offset(1, 0),
    ]) {
      canvas.drawLine(
        center + direction * distance,
        center + direction * (distance + 3 * opacity),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LikeSparkPainter old) =>
      old.progress != progress || old.color != color;
}

// ── Refined action chip (X / Threads style) ──────────────────────────
class _ActionChip extends StatefulWidget {
  const _ActionChip({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.count,
    required this.active,
    required this.activeColor,
    required this.onTap,
    required this.scheme,
    this.celebrateOnActivate = false,
  });

  final IconData icon;
  final String label;
  final IconData activeIcon;
  final int count;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;
  final ColorScheme scheme;
  final bool celebrateOnActivate;

  @override
  State<_ActionChip> createState() => _ActionChipState();
}

class _ActionChipState extends State<_ActionChip>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  bool _celebrate = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: M3Durations.medium1);
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed) _celebrate = false;
    });
    _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.12,
        ).chain(CurveTween(curve: M3SpringCurves.expressiveDecel)),
        weight: 35,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.12,
          end: 1.0,
        ).chain(CurveTween(curve: M3SpringCurves.spatialFast)),
        weight: 65,
      ),
    ]).animate(_ctrl);
  }

  @override
  void didUpdateWidget(covariant _ActionChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active && !context.reduceMotion) {
      if (!_ctrl.isAnimating) _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    _celebrate = widget.celebrateOnActivate && !widget.active;
    if (!context.reduceMotion) _ctrl.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final Color effectiveColor = widget.active
        ? widget.activeColor
        : widget.scheme.onSurfaceVariant;
    return Tooltip(
      message: widget.label,
      child: TouchContainer(
        borderRadius: AppRadii.fullRadius,
        onTap: _handleTap,
        child: AnimatedContainer(
          duration: context.reduceMotion ? Duration.zero : M3Durations.short3,
          curve: M3SpringCurves.effectsDefault,
          decoration: ShapeDecoration(
            color: widget.active
                ? widget.activeColor.withValues(alpha: 0.14)
                : Colors.transparent,
            shape: const StadiumBorder(),
          ),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              AnimatedBuilder(
                animation: _scale,
                builder: (_, Widget? child) {
                  return CustomPaint(
                    foregroundPainter:
                        _celebrate &&
                            _ctrl.isAnimating &&
                            !context.reduceMotion
                        ? _LikeSparkPainter(_ctrl.value, widget.activeColor)
                        : null,
                    child: Transform.scale(
                      scale: context.reduceMotion ? 1 : _scale.value,
                      child: child,
                    ),
                  );
                },
                child: widget.icon == widget.activeIcon &&
                        widget.icon.fontFamily == AppSymbols.fontFamily
                    ? AnimatedSymbolIcon(
                        icon: widget.icon,
                        filled: widget.active,
                        size: 18,
                        color: effectiveColor,
                      )
                    : Icon(
                        widget.active ? widget.activeIcon : widget.icon,
                        size: 18,
                        color: effectiveColor,
                      ),
              ),
              if (widget.count > 0) ...<Widget>[
                const SizedBox(width: 5),
                Text(
                  PostCardFormatCount.format(widget.count),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: effectiveColor,
                    fontWeight: widget.active
                        ? FontWeight.w700
                        : FontWeight.w600,
                    fontSize: 13,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Post menu ────────────────────────────────────────────────────────
class _PostMenu extends ConsumerWidget {
  final VoidCallback? onChanged, onDeleted;
  const _PostMenu({
    required this.post,
    required this.isOwn,
    this.onChanged,
    this.onDeleted,
    required this.isBookmarked,
    required this.onBookmark,
    required this.onNotInterested,
  });

  final bool isBookmarked;
  final VoidCallback onBookmark, onNotInterested;
  final NgPost post;

  final bool isOwn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return MenuAnchor(
      builder:
          (BuildContext context, MenuController controller, Widget? child) {
            return IconButton(
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              icon: Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: scheme.onSurfaceVariant,
              ),
              onPressed: () {
                if (controller.isOpen) {
                  controller.close();
                } else {
                  controller.open();
                }
              },
            );
          },
      menuChildren: <Widget>[
        MenuItemButton(
          leadingIcon: Icon(
            isBookmarked
                ? Icons.bookmark_rounded
                : Icons.bookmark_outline_rounded,
          ),
          onPressed: onBookmark,
          child: Text(
            isBookmarked
                ? context.l10n.niosgramRemoveSaved
                : context.l10n.niosgramSaveAction,
          ),
        ),
        if (!isOwn)
          MenuItemButton(
            leadingIcon: const Icon(Icons.visibility_off_outlined),
            onPressed: onNotInterested,
            child: Text(context.l10n.niosgramNotInterested),
          ),
        if (!isOwn)
          MenuItemButton(
            leadingIcon: Icon(
              post.isFollowing
                  ? Icons.person_remove_outlined
                  : Icons.person_add_outlined,
            ),
            onPressed: () => ref
                .read(niosgramProvider.notifier)
                .toggleFollow(post.author.username),
            child: Text(
              post.isFollowing
                  ? context.l10n.niosgramUnfollow
                  : context.l10n.niosgramFollow,
            ),
          ),
        if (isOwn) ...<Widget>[
          MenuItemButton(
            leadingIcon: const Icon(Icons.edit_rounded),
            onPressed: () => _showEditSheet(context),
            child: Text(context.l10n.niosgramEdit),
          ),
          MenuItemButton(
            leadingIcon: Icon(Icons.delete_rounded, color: scheme.error),
            onPressed: () async {
              final account = ref.read(authProvider).session;
              bool active() =>
                  context.mounted &&
                  !ref.read(authProvider.notifier).isLoggingOut &&
                  ref.read(authProvider).session?.userId == account?.userId &&
                  ref.read(authProvider).session?.accessToken ==
                      account?.accessToken;
              if (!active()) return;
              final bool? confirm = await showAppConfirmDialog(
                context: context,
                title: context.l10n.niosgramDeletePost,
                subtitle: context.l10n.niosgramDeletePostConfirm,
                confirmLabel: context.l10n.commonDelete,
                cancelLabel: context.l10n.commonCancel,
                icon: Icons.delete_rounded,
                destructive: true,
              );
              if (confirm == true && context.mounted && active()) {
                try {
                  await ref.read(niosgramProvider.notifier).deletePost(post.id);
                  if (active()) onDeleted?.call();
                } catch (error) {
                  if (context.mounted && active()) {
                    AppToast.showError(context, error);
                  }
                }
              }
            },
            child: Text(
              context.l10n.commonDelete,
              style: TextStyle(color: scheme.error),
            ),
          ),
        ],
        MenuItemButton(
          leadingIcon: const Icon(Icons.copy_rounded),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: post.content));
            if (context.mounted) {
              AppToast.showInfo(context, context.l10n.niosgramCopied);
            }
          },
          child: Text(context.l10n.niosgramCopyText),
        ),
      ],
    );
  }

  void _showEditSheet(BuildContext context) {
    AppModal.showSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditPostSheet(post: post, onChanged: onChanged),
    );
  }
}

class _EditPostSheet extends ConsumerStatefulWidget {
  const _EditPostSheet({required this.post, this.onChanged});

  final NgPost post;
  final VoidCallback? onChanged;

  @override
  ConsumerState<_EditPostSheet> createState() => _EditPostSheetState();
}

class _EditPostSheetState extends ConsumerState<_EditPostSheet> {
  late final CustomEmojiTextController _controller;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controller = CustomEmojiTextController(text: widget.post.content);
  }

  @override
  void dispose() {
    // A modal's result completes before its reverse animation unmounts the
    // TextField. Own its controller for that complete widget lifetime.
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || ref.read(authProvider.notifier).isLoggingOut) return;
    final submitted = _controller.text.trim();
    if (submitted.isEmpty) return;
    final account = ref.read(authProvider).session;
    bool active() =>
        mounted &&
        !ref.read(authProvider.notifier).isLoggingOut &&
        ref.read(authProvider).session?.userId == account?.userId &&
        ref.read(authProvider).session?.accessToken == account?.accessToken;
    setState(() => _saving = true);
    try {
      await ref
          .read(niosgramProvider.notifier)
          .editPost(widget.post.id, submitted);
      if (!mounted || !active()) return;
      if (_controller.text.trim() == submitted) Navigator.pop(context);
      widget.onChanged?.call();
    } catch (error) {
      if (mounted && active()) AppToast.showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: 16,
      right: 16,
      top: 16,
      bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TextField(
          controller: _controller,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: context.l10n.niosgramEditPost,
            border: const OutlineInputBorder(),
          ),
        ),
        CustomEmojiComposerButton(controller: _controller),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.commonCancel),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(context.l10n.commonSave),
            ),
          ],
        ),
      ],
    ),
  );
}

