import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:pulse_flutter/models/api/custom_emoji_model.dart';
import 'package:pulse_flutter/providers/custom_emoji_provider.dart';
import 'package:pulse_flutter/widgets/chat/bubble/bubble_sticker_player.dart';

class CustomEmojiImage extends StatelessWidget {
  const CustomEmojiImage({
    required this.emoji,
    this.size = 24,
    this.color,
    super.key,
  });
  final ApiCustomEmoji emoji;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tint = emoji.isAdaptive
        ? color ?? Theme.of(context).colorScheme.onSurface
        : null;
    final fallback = Text(
      emoji.token,
      style: TextStyle(fontSize: size * .45, color: color),
    );
    final Widget image = emoji.isSvg
        ? SvgPicture.network(
            emoji.url,
            width: size,
            height: size,
            colorFilter: tint == null
                ? null
                : ColorFilter.mode(tint, BlendMode.srcIn),
            placeholderBuilder: (_) => SizedBox.square(dimension: size),
          )
        : emoji.isVideo
        ? StickerVideoPlayer(url: emoji.url)
        : CachedNetworkImage(
            imageUrl: emoji.url,
            memCacheWidth: size <= 20 ? 64 : (size <= 32 ? 96 : 128),
            memCacheHeight: size <= 20 ? 64 : (size <= 32 ? 96 : 128),
            width: size,
            height: size,
            fit: BoxFit.contain,
            color: tint,
            colorBlendMode: tint == null ? null : BlendMode.srcIn,
            placeholder: (_, _) => SizedBox.square(dimension: size),
            errorWidget: (_, _, _) => fallback,
          );
    return Semantics(
      label: emoji.token,
      image: true,
      child: SizedBox.square(dimension: size, child: image),
    );
  }
}

class CustomEmojiInline extends ConsumerStatefulWidget {
  const CustomEmojiInline({
    required this.shortcode,
    this.size = 24,
    this.color,
    super.key,
  });
  final String shortcode;
  final double size;
  final Color? color;

  @override
  ConsumerState<CustomEmojiInline> createState() => _CustomEmojiInlineState();
}

class _CustomEmojiInlineState extends ConsumerState<CustomEmojiInline> {
  void _ensureIfMissing() {
    final String code = widget.shortcode;
    if (ref.read(customEmojiCatalogProvider)[code] != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(customEmojiCatalogProvider.notifier).ensure([code]);
    });
  }

  @override
  void initState() {
    super.initState();
    _ensureIfMissing();
  }

  @override
  void didUpdateWidget(covariant CustomEmojiInline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shortcode != widget.shortcode) {
      _ensureIfMissing();
    }
  }

  @override
  Widget build(BuildContext context) {
    final emoji = ref.watch(
      customEmojiCatalogProvider.select((m) => m[widget.shortcode]),
    );
    if (emoji == null) {
      return Text(
        ':${widget.shortcode}:',
        style: TextStyle(color: widget.color, fontSize: widget.size / 1.2),
      );
    }
    return CustomEmojiImage(
      emoji: emoji,
      size: widget.size,
      color: widget.color,
    );
  }
}

List<InlineSpan> customEmojiSpans(
  String text,
  TextStyle style, {
  TextScaler? textScaler,
}) {
  if (text.isEmpty) return const <InlineSpan>[];
  if (!text.contains(':')) {
    return <InlineSpan>[TextSpan(text: text, style: style)];
  }
  final double baseSize = (style.fontSize ?? 14) * 1.2;
  final spans = <InlineSpan>[];
  var offset = 0;
  for (final match in customEmojiPattern.allMatches(text)) {
    if (match.start > offset) {
      spans.add(
        TextSpan(text: text.substring(offset, match.start), style: style),
      );
    }
    final String code = match[1]!;
    final Widget emojiWidget = textScaler != null
        ? CustomEmojiInline(
            shortcode: code,
            size: textScaler.scale(baseSize),
            color: style.color,
          )
        : Builder(
            builder: (context) => CustomEmojiInline(
              shortcode: code,
              size: MediaQuery.textScalerOf(context).scale(baseSize),
              color: style.color,
            ),
          );
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: emojiWidget,
      ),
    );
    offset = match.end;
  }
  if (offset < text.length) {
    spans.add(TextSpan(text: text.substring(offset), style: style));
  }
  return spans;
}

class CustomEmojiSyntax extends md.InlineSyntax {
  CustomEmojiSyntax() : super(r':([a-z0-9_]{2,64}):');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('nios-emoji', match[1]!));
    return true;
  }
}

class CustomEmojiMarkdownBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => CustomEmojiInline(
    shortcode: element.textContent,
    size: MediaQuery.textScalerOf(
      context,
    ).scale((preferredStyle?.fontSize ?? parentStyle?.fontSize ?? 15) * 1.2),
    color: preferredStyle?.color ?? parentStyle?.color,
  );
}

void insertCustomEmoji(TextEditingController controller, ApiCustomEmoji emoji) {
  final selection = controller.selection;
  final start = selection.isValid ? selection.start : controller.text.length;
  final end = selection.isValid ? selection.end : controller.text.length;
  final text = controller.text.replaceRange(start, end, emoji.token);
  controller.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: start + emoji.token.length),
  );
}
