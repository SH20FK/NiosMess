part of 'message_bubble.dart';

extension _MessageBubbleContent on MessageBubble {
  ForwardedPayload? _parseForwarded(String rawText) {
    final String trimmed = rawText.trim();
    final Match? result = MessageFormatter.fwdRegExp.firstMatch(trimmed);
    if (result == null) return null;
    final String sender = (result.group(1) ?? '').trim();
    final String body = (result.group(2) ?? '').trim();
    if (sender.isEmpty) return null;
    return ForwardedPayload(sender: sender, body: body);
  }

  Widget _buildInlineKeyboard() {
    return InlineKeyboardView(
      replyMarkup: replyMarkup!,
      isMine: isMine,
      onCallbackQuery: onCallbackQuery,
    );
  }

  Widget _buildMessageTextAndFooter({
    required BuildContext context,
    required String text,
    required Color textColor,
    required bool isDeleted,
    required bool isMine,
    required ColorScheme scheme,
    required TextTheme textTheme,
    required bool hideFooter,
    required Widget footer,
    NotoEmoji? emoji,
    bool forceStackedFooter = false,
  }) {
    if (emoji != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          NotoMessageEmoji(emoji: emoji),
          if (!hideFooter)
            Padding(padding: const EdgeInsets.only(top: 3), child: footer),
        ],
      );
    }
    final interactive = messageData != null && !isDeleted
        ? InteractiveMessage.parse(messageData!.content)
        : null;
    final location = messageData != null && !isDeleted
        ? LiveLocation.parse(messageData!.content)
        : null;
    final Widget textWidget = location != null
        ? LiveLocationCard(
            location: location,
            chatId: chatId,
            foreground: textColor,
          )
        : interactive?.isDocument == true
        ? InteractiveMessageCard(
            message: messageData!,
            definition: interactive!,
            foreground: textColor,
          )
        : (!isDeleted && SpoilerParticleText.containsSpoiler(text))
        ? SpoilerParticleText(
            text: text,
            baseStyle:
                textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontSize: 15,
                  height: 1.35,
                ) ??
                const TextStyle(fontSize: 15, height: 1.35),
            particleColor: textColor,
          )
        : InteractiveMessageText(
            text: text,
            baseStyle:
                textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontSize: 15,
                  height: 1.35,
                  fontStyle: isDeleted ? FontStyle.italic : null,
                ) ??
                const TextStyle(fontSize: 15, height: 1.35),
            isMine: isMine,
            scheme: scheme,
          );

    if (hideFooter) {
      return textWidget;
    }

    final bool isSingleLineShort =
        !forceStackedFooter &&
        location == null &&
        interactive?.isDocument != true &&
        !text.contains('\n') &&
        text.trim().length <= 26;

    if (isSingleLineShort) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Flexible(child: textWidget),
          const SizedBox(width: 8),
          Padding(padding: const EdgeInsets.only(bottom: 1), child: footer),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(alignment: Alignment.topLeft, child: textWidget),
        const SizedBox(height: 3),
        footer,
      ],
    );
  }

}
