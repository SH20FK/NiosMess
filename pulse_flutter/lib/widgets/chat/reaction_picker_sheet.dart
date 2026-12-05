import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/localization/l10n.dart';
import 'package:pulse_flutter/core/modal/app_modal.dart';
import 'package:pulse_flutter/core/theme/expressive_tokens.dart';
import 'package:pulse_flutter/core/utils/haptic_service.dart';
import 'package:pulse_flutter/models/api/message_model.dart';

const List<String> allReactionEmojis = <String>[
  '👍',
  '👎',
  '❤️',
  '🔥',
  '😂',
  '🎉',
  '😮',
  '😢',
  '😍',
  '🤔',
  '😎',
  '🫡',
  '🙏',
  '👏',
  '💪',
  '🤝',
  '💯',
  '✨',
  '⭐',
  '⚡',
  '☕',
  '🍕',
  '🎮',
  '❌',
  '✅',
];

/// Opens the full reaction picker and resolves with the chosen emoji, or
/// `null` when the sheet is dismissed.
Future<String?> showReactionPickerSheet(
  BuildContext context, {
  required ApiMessage message,
}) => AppModal.showSheet<String>(
  context: context,
  builder: (BuildContext ctx) => ReactionPickerSheet(message: message),
);

class ReactionPickerSheet extends StatelessWidget {
  const ReactionPickerSheet({required this.message, super.key});

  final ApiMessage message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme tt = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 14),
              child: Text(
                context.l10n.chatReactionsPickerTitle,
                style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: allReactionEmojis.map((String emoji) {
                final bool active = (message.reactions[emoji] ?? 0) > 0;
                return Material(
                  color: scheme.surfaceContainerHigh,
                  shape: AppRadii.superellipse(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticService.reaction();
                      Navigator.of(context).pop(emoji);
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? scheme.primaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
