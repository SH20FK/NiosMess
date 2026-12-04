part of 'chat_tile.dart';

extension _ChatTileSections on _ChatTileState {
  /// scale instead of the screen width so a 200% scale can still render
  /// "12.11.2025".
  Widget _buildTitleRow(
    BuildContext context, {
    required TextTheme textTheme,
    required ColorScheme scheme,
    required bool hasUnread,
    required ApiBadge? statusBadge,
    required Duration duration,
  }) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double slotCap = math.min(
          MediaQuery.textScalerOf(context).scale(_kTimeBaseMaxWidth),
          constraints.maxWidth * 0.42,
        );
        return Row(
          children: <Widget>[
            Expanded(
              child: _buildTitleMarkers(
                context,
                textTheme: textTheme,
                scheme: scheme,
                hasUnread: hasUnread,
                statusBadge: statusBadge,
                duration: duration,
              ),
            ),
            const SizedBox(width: 8),
            // `flex: 0` keeps this slot out of the flex distribution (it is a
            // bounded, non-growing slot): a flex child would permanently steal
            // half of the row from the title even when the time is short.
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: slotCap),
                child: Text(
                  widget.formattedTime,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    // Time is never an accent: the pill and the title carry
                    // the state.
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0.2,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTitleMarkers(
    BuildContext context, {
    required TextTheme textTheme,
    required ColorScheme scheme,
    required bool hasUnread,
    required ApiBadge? statusBadge,
    required Duration duration,
  }) {
    final TextStyle titleStyle = (textTheme.titleMedium ?? const TextStyle())
        .copyWith(
          color: scheme.onSurface,
          fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w600,
          // Variable-weight fonts lerp through fontVariations, so the unread
          // weight change animates instead of snapping at the TextStyle lerp
          // midpoint.
          fontVariations: <FontVariation>[
            FontVariation('wght', hasUnread ? 700 : 600),
          ],
        );

    // No more than three markers follow the title. Lock, mute and the status
    // badge are state; the status emoji is decoration and yields first.
    final int stateMarkers =
        (statusBadge != null ? 1 : 0) +
        (widget.isSecret || widget.keyMismatch ? 1 : 0) +
        (widget.isMuted ? 1 : 0);
    final bool showEmoji = widget.statusEmoji != null && stateMarkers < 3;

    return Row(
      children: <Widget>[
        Flexible(
          // AnimatedDefaultTextStyle keeps the 600 -> 700 unread weight change
          // from popping while the row background is still animating.
          child: AnimatedDefaultTextStyle(
            duration: duration,
            curve: M3SpringCurves.effectsFast,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: titleStyle,
            child: CustomEmojiText(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        if (showEmoji) ...<Widget>[
          const SizedBox(width: _kTitleIconGap),
          StatusEmojiBadge(emoji: widget.statusEmoji!, size: _kTitleIconSize),
        ],
        if (statusBadge != null) ...<Widget>[
          const SizedBox(width: _kTitleIconGap),
          _BadgeIcon(badge: statusBadge),
        ],
        if (widget.isSecret || widget.keyMismatch) ...<Widget>[
          const SizedBox(width: _kTitleIconGap),
          _TitleIcon(
            icon: widget.keyMismatch
                ? Icons.gpp_maybe_rounded
                : Icons.lock_rounded,
            color: widget.keyMismatch ? scheme.error : scheme.primary,
          ),
        ],
        if (widget.isMuted) ...<Widget>[
          const SizedBox(width: _kTitleIconGap),
          _TitleIcon(
            icon: Icons.notifications_off_outlined,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ],
    );
  }

  Widget _buildPreviewRow(
    BuildContext context, {
    required TextTheme textTheme,
    required ColorScheme scheme,
    required bool hasUnread,
    required String? failureLabel,
  }) {
    final TextStyle previewStyle = (textTheme.bodyMedium ?? const TextStyle())
        .copyWith(
          letterSpacing: 0.2,
          color: hasUnread ? scheme.onSurface : scheme.onSurfaceVariant,
          fontWeight: hasUnread ? FontWeight.w500 : FontWeight.w400,
        );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // Cap the draft marker against the real row width: a 10k-character
        // label must fail with an ellipsis, not with an overflow.
        final double draftMaxWidth = math.min(
          MediaQuery.textScalerOf(context).scale(_kDraftLabelMaxWidth),
          constraints.maxWidth * 0.5,
        );

        if (widget.isTyping) {
          return Row(
            children: <Widget>[
              Flexible(
                child: Text(
                  _typingText(context),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: previewStyle.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _TypingDots(color: scheme.primary),
            ],
          );
        }

        // A warning or a failed send owns the slot: no author, no media icon.
        final bool plain = !widget.keyMismatch && failureLabel == null;
        final String? author = widget.subtitlePrefix;

        return Row(
          children: <Widget>[
            if (widget.draftLabel != null) ...<Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: draftMaxWidth),
                child: Text(
                  widget.draftLabel!,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: previewStyle.copyWith(
                    color: scheme.tertiary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            if (plain && author != null) ...<Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.4,
                ),
                child: Text(
                  '$author:',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: previewStyle.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
            ],
            if (plain && widget.subtitleIcon != null) ...<Widget>[
              Icon(
                widget.subtitleIcon,
                size: 16,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: widget.keyMismatch
                  // A broken E2EE handshake must not look like a healthy chat:
                  // a filled pill replaces the preview.
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: DecoratedBox(
                        key: const ValueKey<String>('chat-tile-key-mismatch'),
                        decoration: ShapeDecoration(
                          color: scheme.errorContainer,
                          shape: const StadiumBorder(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 1,
                          ),
                          child: Text(
                            context.l10n.inboxKeyMismatch,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                (textTheme.labelMedium ?? const TextStyle())
                                    .copyWith(
                                      color: scheme.onErrorContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ),
                      ),
                    )
                  : failureLabel != null
                  ? Text(
                      failureLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: previewStyle.copyWith(
                        color: scheme.error,
                        fontWeight: FontWeight.w500,
                      ),
                    )
                  : CustomEmojiText(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: previewStyle,
                    ),
            ),
            if (hasUnread) ...<Widget>[
              const SizedBox(width: 8),
              _AnimatedBadge(
                count: widget.unreadCount,
                isMuted: widget.isMuted,
              ),
            ] else if (widget.deliveryIcon != null) ...<Widget>[
              const SizedBox(width: 8),
              Icon(
                widget.deliveryIcon,
                size: 16,
                color: _deliveryColor(scheme),
              ),
            ],
            // The switcher shows its first child as is, so a row that scrolls
            // into view does not replay the pin; pinning a visible row springs
            // the glyph in while the row slides to the top.
            AnimatedSwitcher(
              duration: context.reduceMotion
                  ? Duration.zero
                  : M3Durations.spatialFast,
              switchInCurve: M3SpringCurves.spatialFast,
              switchOutCurve: M3SpringCurves.expressiveAccel,
              transitionBuilder: (Widget child, Animation<double> animation) =>
                  ScaleTransition(scale: animation, child: child),
              child: widget.isPinned && !hasUnread
                  ? Padding(
                      key: const ValueKey<String>('chat-tile-pin'),
                      padding: const EdgeInsetsDirectional.only(start: 6),
                      child: Icon(
                        Icons.push_pin_rounded,
                        size: 16,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }

  /// Delivered and read used to share one accent, so both states looked alike.
  /// Only "read" earns the primary accent; "sent/delivered" stays neutral.
  Color _deliveryColor(ColorScheme scheme) {
    if (widget.deliveryIcon == Icons.error_outline_rounded) {
      return scheme.error;
    }
    if (widget.deliveryIcon == Icons.done_all_rounded) {
      return scheme.primary;
    }
    return scheme.onSurfaceVariant;
  }
}
