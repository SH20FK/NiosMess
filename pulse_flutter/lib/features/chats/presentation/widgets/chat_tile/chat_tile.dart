import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pulse_flutter/core/motion/m3_motion.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/motion/m3_spring_constants.dart';
import 'package:pulse_flutter/core/theme/app_colors.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/models/api/badge_model.dart';
import 'package:pulse_flutter/models/api/status_emoji_model.dart';
import 'package:pulse_flutter/widgets/badge_chip.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji_text.dart';
import 'package:pulse_flutter/widgets/chat_productivity.dart';
import 'package:pulse_flutter/widgets/common/touch_container.dart';
import 'package:pulse_flutter/widgets/pulse_avatar.dart';
import 'package:pulse_flutter/widgets/status_emoji_badge.dart';

part 'chat_tile_sections.dart';
part 'chat_tile_parts.dart';

/// Maximum width reserved for the inline draft marker before it is ellipsized.
/// The marker is a short localized label ("Draft:"), so it must never push the
/// message preview out of the row.
const double _kDraftLabelMaxWidth = 110;

/// Unscaled width of the time slot. The rendered cap is
/// `min(textScaler.scale(this), rowWidth * 0.42)` so a 200% text scale cannot
/// clip "12.11.2025" into a single ellipsis.
const double _kTimeBaseMaxWidth = 72;

/// Title-row glyph size and the gap between every trailing marker.
const double _kTitleIconSize = 16;
const double _kTitleIconGap = 4;

/// Height of the text block: title 24 + gap 4 + preview 20 (M3 titleMedium /
/// bodyMedium line boxes). Kept constant so the row never jumps between
/// resting / hover / selected / sending states.
const double _kTextBlockHeight = 48;

/// Selected-row leading indicator (M3 list: 3x20dp, radius 2, inset 8).
const double _kIndicatorInset = 8;
const double _kIndicatorWidth = 3;
const double _kIndicatorHeight = 20;

/// Google Messages / M3 Expressive Chat List Tile with unread pills,
/// dynamic online indicator cutout, and refined typography.

class ChatTile extends StatefulWidget {
  const ChatTile({
    required this.title,
    required this.subtitle,
    required this.formattedTime,
    required this.unreadCount,
    required this.avatarText,
    required this.avatarColor,
    this.avatarUrl,
    required this.onTap,
    this.onLongPress,
    this.onSecondaryTapDown,
    this.onDeleteRequested,
    this.subtitleIcon,
    this.subtitlePrefix,
    this.deliveryIcon,
    this.deliveryLabel,
    this.isMuted = false,
    this.isPinned = false,
    this.markedUnread = false,
    this.enableHaptics = true,
    this.compact = false,
    this.isOnline = false,
    this.isSecret = false,
    this.isSaved = false,
    this.isSelected = false,
    this.isPicked = false,
    this.keyMismatch = false,
    this.isTyping = false,
    this.typingNames,
    this.partnerBadges = const <ApiBadge>[],
    this.statusEmoji,
    this.draftLabel,
    this.chatId,
    this.borderRadius,
    super.key,
  });

  /// Row height at 1.0 text scale. A failed delivery takes the preview slot,
  /// never a third line, so every tile state keeps [rowHeight] (or
  /// [compactRowHeight]).
  static const double rowHeight = 76;
  static const double compactRowHeight = 64;

  final String title;
  final String subtitle;
  final String formattedTime;
  final int unreadCount;
  final String avatarText;
  final Color avatarColor;
  final String? avatarUrl;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Desktop context-menu request with the pointer position in global
  /// coordinates. Wired instead of the legacy "secondary tap == long press"
  /// fallback so a right click opens exactly one menu.
  final ValueChanged<Offset>? onSecondaryTapDown;

  /// Delete pressed while the row has keyboard focus. Without it the key is
  /// left to whoever handles it further up.
  final VoidCallback? onDeleteRequested;

  final IconData? subtitleIcon;

  /// Author of the last message in a group. Painted before the preview in a
  /// stronger tone, so the name and the text do not read as one sentence.
  final String? subtitlePrefix;
  final IconData? deliveryIcon;

  /// Delivery status copy ("Waiting to send", "Not sent"). The message time
  /// always stays visible: a pending send is shown by [deliveryIcon] alone and
  /// read out by the screen reader, a failed one replaces the preview.
  final String? deliveryLabel;
  final bool isMuted;

  /// Pinned by the account: a pin glyph closes the preview line whenever the
  /// unread pill does not take that place.
  final bool isPinned;

  /// Marked unread by hand. With no unread messages the row still reads as
  /// unread and shows a bare dot instead of a counter.
  final bool markedUnread;
  final bool enableHaptics;
  final bool compact;
  final bool isOnline;
  final bool isSecret;
  final bool isSaved;

  /// Two-pane / web list: the chat currently open in the detail pane.
  /// Resting rows stay transparent, hover is `surfaceContainerHigh`, selected
  /// is `secondaryContainer` plus a 3x20dp leading `primary` indicator.
  final bool isSelected;

  /// Picked in the inbox multi-select: the selected tone without the leading
  /// indicator, and a check mark over the avatar corner.
  final bool isPicked;

  /// E2EE key drift for this conversation: renders a `gpp_maybe_rounded` lock
  /// and an `errorContainer` warning pill in the preview slot.
  final bool keyMismatch;

  /// Partner is typing: accents the preview in `primary` and appends three
  /// animated dots.
  final bool isTyping;

  /// Typing participants. With more than one name the group copy
  /// (`chatTypingMultiple`) is used; when omitted [subtitle] is left untouched.
  final List<String>? typingNames;

  final List<ApiBadge> partnerBadges;
  final ApiStatusEmoji? statusEmoji;
  final String? draftLabel;
  final int? chatId;
  final BorderRadius? borderRadius;

  @override
  State<ChatTile> createState() => _ChatTileState();
}

class _ChatTileState extends State<ChatTile> {
  final ValueNotifier<bool> _isHoveredNotifier = ValueNotifier<bool>(false);

  bool _focused = false;

  // The ring is shown only while the keyboard drives the focus.
  bool _focusRing = false;

  static const Map<ShortcutActivator, Intent> _shortcuts =
      <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        // Bound here as well: the web has no arrow traversal by default.
        SingleActivator(LogicalKeyboardKey.arrowDown): DirectionalFocusIntent(
          TraversalDirection.down,
        ),
        SingleActivator(LogicalKeyboardKey.arrowUp): DirectionalFocusIntent(
          TraversalDirection.up,
        ),
        SingleActivator(LogicalKeyboardKey.f10, shift: true): _ChatMenuIntent(),
        SingleActivator(LogicalKeyboardKey.contextMenu): _ChatMenuIntent(),
        SingleActivator(LogicalKeyboardKey.delete): _ChatDeleteIntent(),
      };

  /// Keyboard request for the row's menu: the cursor menu at the middle of
  /// the row, or the long-press sheet when the row has no cursor menu.
  void _requestMenu() {
    final ValueChanged<Offset>? atPointer = widget.onSecondaryTapDown;
    final RenderObject? box = context.findRenderObject();
    if (atPointer != null && box is RenderBox && box.hasSize) {
      atPointer(box.localToGlobal(box.size.center(Offset.zero)));
    } else {
      widget.onLongPress?.call();
    }
  }

  @override
  void dispose() {
    _isHoveredNotifier.dispose();
    super.dispose();
  }

  /// Preview copy for the typing state. A caller without a participant list
  /// keeps its own subtitle (already localized by the screen); a list switches
  /// to the shared one-person/group typing strings.
  static final RegExp _trailingDots = RegExp(r'[.…\s]+$');

  String _typingText(BuildContext context) {
    final List<String>? names = widget.typingNames;
    final String text = names == null || names.isEmpty
        ? widget.subtitle
        : names.length > 1
        ? context.l10n.chatTypingMultiple
        : context.l10n.chatTypingOne(names.first);
    // The animated dots follow the copy: a literal "..." would double them.
    return text.replaceFirst(_trailingDots, '');
  }

  /// The avatar flies into the chat header avatar when the chat opens.
  Widget _avatarHero(Widget avatar) {
    final int? chatId = widget.chatId;
    if (chatId == null) return avatar;
    return Hero(tag: 'chat_avatar_$chatId', child: avatar);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final ApiBadge? statusBadge = _resolveStatusBadge(widget.partnerBadges);
    // Same user-tunable radius as the swipe backdrop behind the row, unless
    // overridden by an asymmetric M3E Contained List group.
    final BorderRadius rowRadius =
        widget.borderRadius ?? AppRadii.of(context).lgRadius;

    final bool hasUnread = widget.unreadCount > 0 || widget.markedUnread;
    final bool reduceMotion = context.reduceMotion;
    final Duration surfaceDuration = reduceMotion
        ? Duration.zero
        : M3Durations.short3;
    final double vertical = widget.compact
        ? (ChatTile.compactRowHeight - _kTextBlockHeight) / 2
        : (ChatTile.rowHeight - _kTextBlockHeight) / 2;

    final bool statusIsError =
        widget.deliveryIcon == Icons.error_outline_rounded;
    final String? statusLabel = widget.deliveryLabel;

    // What the screen reader hears instead of the row's children: who, what
    // was said and when, then the states. The preview is left out whenever
    // the row shows something else in its slot.
    final bool previewShown =
        !widget.isTyping &&
        !widget.keyMismatch &&
        !(statusIsError && statusLabel != null);
    final String preview = widget.subtitle.trim();
    final String? author = widget.subtitlePrefix;
    final String semanticsLabel = <String>[
      widget.title,
      if (widget.isOnline && !widget.isSaved) context.l10n.online,
      if (widget.isTyping) _typingText(context),
      if (widget.draftLabel != null) context.l10n.inboxDraftSemantics,
      if (previewShown && preview.isNotEmpty)
        author == null ? preview : '$author: $preview',
      if (widget.formattedTime.isNotEmpty) widget.formattedTime,
      if (widget.unreadCount > 0)
        context.l10n.chatListUnreadCount(widget.unreadCount)
      else if (widget.markedUnread)
        context.l10n.inboxMarkedUnreadSemantics,
      if (widget.isPinned) context.l10n.inboxPinnedSemantics,
      if (widget.isSelected || widget.isPicked)
        context.l10n.inboxSelectedSemantics,
      if (widget.isMuted) context.l10n.inboxMutedSemantics,
      if (widget.isSecret) context.l10n.secretTitle,
      if (widget.keyMismatch) context.l10n.inboxKeyMismatch,
      if (widget.deliveryIcon == Icons.done_all_rounded)
        context.l10n.deliveryRead
      else if (widget.deliveryIcon == Icons.done_rounded)
        context.l10n.deliverySent,
      ?statusLabel,
    ].join(', ');

    final VoidCallback? onDelete = widget.onDeleteRequested;

    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _isHoveredNotifier.value = true,
        onExit: (_) => _isHoveredNotifier.value = false,
      child: Semantics(
        button: true,
        selected: widget.isSelected || widget.isPicked,
        focusable: true,
        focused: _focused,
        label: semanticsLabel,
        // The tile paints its own title, preview, badge and icons: without
        // excludeSemantics TalkBack reads the label plus every child twice.
        excludeSemantics: true,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        // Keyboard: Tab or the arrows reach the row, Enter opens the chat,
        // Shift+F10 asks for its menu, Delete asks to remove it. A key whose
        // action is not offered here is not swallowed.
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
            if (widget.onSecondaryTapDown != null || widget.onLongPress != null)
              _ChatMenuIntent: CallbackAction<_ChatMenuIntent>(
                onInvoke: (_ChatMenuIntent _) {
                  _requestMenu();
                  return null;
                },
              ),
            if (onDelete != null)
              _ChatDeleteIntent: CallbackAction<_ChatDeleteIntent>(
                onInvoke: (_ChatDeleteIntent _) {
                  onDelete();
                  return null;
                },
              ),
          },
          onFocusChange: (bool value) {
            if (mounted && value != _focused) {
              setState(() => _focused = value);
            }
          },
          onShowFocusHighlight: (bool value) {
            if (mounted && value != _focusRing) {
              setState(() => _focusRing = value);
            }
          },
          child: TouchContainer(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onSecondaryTapDown: widget.onSecondaryTapDown,
          borderRadius: rowRadius,
          scaleDown: 0.98,
          releaseCurve: M3SpringCurves.spatialFast,
          enableHaptics: widget.enableHaptics,
          child: ValueListenableBuilder<bool>(
            valueListenable: _isHoveredNotifier,
            // The row rebuilds on hover/selected changes because the
            // presence-dot cutout has to follow the real row background.
            builder: (BuildContext context, bool isHovered, Widget? _) {
              // Explicit, measurable levels:
              // resting surfaceContainerLow -> hover surfaceContainerHigh -> selected secondaryContainer.
              // Unread is signalled by weight + pill only (never tints rows differently).
              // A picked row shares the selected tone.
              final bool toned = widget.isSelected || widget.isPicked;
              final Color tileBg = toned
                  ? (isHovered
                        ? Color.alphaBlend(
                            scheme.onSurface.withValues(alpha: 0.05),
                            scheme.secondaryContainer,
                          )
                        : scheme.secondaryContainer)
                  : isHovered
                  ? scheme.surfaceContainerHigh
                  : scheme.surfaceContainerLow;
              // The presence dot is cut out of the actual row background: a
              // fixed surface tone would leave a visible ring on hover/selected.
              final Color dotBorder = tileBg;

              return AnimatedContainer(
                key: const ValueKey<String>('chat-tile-surface'),
                duration: surfaceDuration,
                curve: M3SpringCurves.effectsFast,
                decoration: BoxDecoration(
                  color: tileBg,
                  borderRadius: rowRadius,
                ),
                // Painted over the row, so it changes neither the layout nor
                // the row's own fill.
                foregroundDecoration: _focusRing
                    ? BoxDecoration(
                        borderRadius: rowRadius,
                        border: Border.all(color: scheme.primary, width: 2),
                      )
                    : null,
                child: Stack(
                  // The indicator lives in the leading padding, never in the
                  // hit area: taps still target the whole row.
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: vertical,
                      ),
                      child: Row(
                        children: <Widget>[
                          Stack(
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              _avatarHero(
                                widget.isSaved
                                  ? SizedBox.square(
                                      key: const ValueKey<String>(
                                        'chat-tile-saved-avatar',
                                      ),
                                      dimension: widget.compact ? 44 : 48,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: scheme.primaryContainer,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Center(
                                          child: ProductivityIcon(
                                            'bookmark',
                                            size: 24,
                                            color: scheme.onPrimaryContainer,
                                          ),
                                        ),
                                      ),
                                    )
                                  : widget.isMuted
                                  ? Opacity(
                                      // Muted chats recede without losing the
                                      // counter/typography hierarchy.
                                      opacity: 0.9,
                                      child: PulseAvatar(
                                        key: ValueKey<String>(
                                          '${widget.avatarText}_${widget.avatarUrl ?? ''}',
                                        ),
                                        radius: widget.compact ? 22 : 24,
                                        name: widget.avatarText,
                                        avatarUrl: widget.avatarUrl,
                                        fallbackColor: widget.avatarColor,
                                        textColor: AppColors.avatarTextColorFor(
                                          widget.avatarColor,
                                          scheme,
                                        ),
                                      ),
                                    )
                                  : PulseAvatar(
                                      key: ValueKey<String>(
                                        '${widget.avatarText}_${widget.avatarUrl ?? ''}',
                                      ),
                                      radius: widget.compact ? 22 : 24,
                                      name: widget.avatarText,
                                      avatarUrl: widget.avatarUrl,
                                      fallbackColor: widget.avatarColor,
                                      textColor: AppColors.avatarTextColorFor(
                                        widget.avatarColor,
                                        scheme,
                                      ),
                                    ),
                              ),
                              // Pick mark of the multi-select. It springs in over the
                              // corner the presence dot gives up meanwhile, and
                              // is mounted only while the row is picked: a
                              // resting avatar carries no overlay at all.
                              if (widget.isPicked)
                              PositionedDirectional(
                                end: -3,
                                bottom: -3,
                                child: TweenAnimationBuilder<double>(
                                  key: const ValueKey<String>(
                                    'chat-tile-pick-mark',
                                  ),
                                  tween: Tween<double>(begin: 0, end: 1),
                                  duration: reduceMotion
                                      ? Duration.zero
                                      : M3Durations.spatialFast,
                                  curve: M3SpringCurves.spatialFast,
                                  builder:
                                      (
                                        BuildContext context,
                                        double scale,
                                        Widget? mark,
                                      ) => Transform.scale(
                                        scale: scale,
                                        child: mark,
                                      ),
                                  child: Container(
                                    width: 20,
                                    height: 20,
                                    decoration: BoxDecoration(
                                      color: scheme.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: dotBorder,
                                        width: 2,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: scheme.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              if (widget.isOnline &&
                                  !widget.isSaved &&
                                  !widget.isPicked)
                                PositionedDirectional(
                                  end: -1,
                                  bottom: -1,
                                  child: Container(
                                    key: const ValueKey<String>(
                                      'chat-tile-presence-dot',
                                    ),
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: AppColors.statusOnline,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: dotBorder,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _buildTitleRow(
                                  context,
                                  textTheme: textTheme,
                                  scheme: scheme,
                                  hasUnread: hasUnread,
                                  statusBadge: statusBadge,
                                  duration: surfaceDuration,
                                ),
                                const SizedBox(height: 4),
                                _buildPreviewRow(
                                  context,
                                  textTheme: textTheme,
                                  scheme: scheme,
                                  hasUnread: hasUnread,
                                  failureLabel: statusIsError
                                      ? statusLabel
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Leading edge: the right one in a right-to-left locale.
                    PositionedDirectional(
                      start: _kIndicatorInset,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: AnimatedOpacity(
                          key: const ValueKey<String>(
                            'chat-tile-selected-indicator',
                          ),
                          opacity: widget.isSelected ? 1 : 0,
                          duration: surfaceDuration,
                          child: Container(
                            width: _kIndicatorWidth,
                            height: _kIndicatorHeight,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        ),
      ),
      ),
    );
  }

  /// Title line plus the trailing time slot. The slot is bounded by the text
}
