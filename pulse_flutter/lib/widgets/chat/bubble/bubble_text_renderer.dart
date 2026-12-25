import 'package:flutter/gestures.dart';
import 'package:nios_core_ffi/nios_core_ffi.dart';
import 'package:pulse_flutter/widgets/chat/custom_emoji.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pulse_flutter/core/services/app_url_launcher.dart';

final RegExp _interactiveTokenRegExp = RegExp(
  r"""((?:https?:\/\/|niosmess:\/\/|tg:\/\/)[^\s<>"'\)]+|\b(?:t\.me|telegram\.me|ni-os\.ru)\/[^\s<>"'\)]+|@([a-zA-Z0-9_]{3,32}))""",
  caseSensitive: false,
);

final RegExp _unescapeRegExp = RegExp(r'\\([\\*_`\[\]])');

class ParsedTextToken {
  const ParsedTextToken({
    required this.prefix,
    required this.bold,
    required this.token,
    required this.trailing,
    required this.isMention,
    required this.target,
  });

  final String prefix;
  final bool bold;
  final String token;
  final String trailing;
  final bool isMention;
  final String target;
}

class InteractiveMessageText extends StatefulWidget {
  const InteractiveMessageText({
    required this.text,
    required this.baseStyle,
    required this.isMine,
    required this.scheme,
    this.preParsedRuns,
    super.key,
  });

  final String text;
  final TextStyle baseStyle;
  final bool isMine;
  final ColorScheme scheme;

  /// Optional Rust-projected text runs from `ui_vm::text_parser`. When
  /// supplied, skips all Dart regex parsing inside `initState`.
  final List<NiosUiTextRun>? preParsedRuns;

  @override
  State<InteractiveMessageText> createState() => InteractiveMessageTextState();
}

class InteractiveMessageTextState extends State<InteractiveMessageText> {
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];
  final List<ParsedTextToken> _tokens = <ParsedTextToken>[];
  late TextSpan _cachedSpan;

  @override
  void initState() {
    super.initState();
    _rebuildFromWidget();
  }

  @override
  void didUpdateWidget(covariant InteractiveMessageText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.preParsedRuns, widget.preParsedRuns) ||
        oldWidget.text != widget.text) {
      _disposeRecognizers();
      _rebuildFromWidget();
    } else if (oldWidget.baseStyle != widget.baseStyle ||
        oldWidget.isMine != widget.isMine ||
        oldWidget.scheme != widget.scheme) {
      if (widget.preParsedRuns != null) {
        _disposeRecognizers();
        _updateSpansFromRuns(widget.preParsedRuns!);
      } else {
        _updateSpans();
      }
    }
  }

  void _rebuildFromWidget() {
    final List<NiosUiTextRun>? runs = widget.preParsedRuns;
    if (runs != null) {
      _tokens.clear();
      _updateSpansFromRuns(runs);
    } else {
      _parseTokens();
      _updateSpans();
    }
  }

  void _updateSpansFromRuns(List<NiosUiTextRun> runs) {
    final Color linkColor = widget.isMine
        ? widget.scheme.onPrimaryContainer
        : widget.scheme.primary;
    final List<InlineSpan> spans = <InlineSpan>[];

    for (final NiosUiTextRun run in runs) {
      final TextStyle runStyle = run.bold
          ? widget.baseStyle.copyWith(fontWeight: FontWeight.w700)
          : widget.baseStyle;
      switch (run.kind) {
        case NiosUiTextRunKind.plain:
        case NiosUiTextRunKind.spoiler:
          if (run.text.isNotEmpty) {
            spans.add(TextSpan(text: run.text, style: runStyle));
          }
        case NiosUiTextRunKind.customEmoji:
          spans.addAll(customEmojiSpans(':${run.text}:', runStyle));
        case NiosUiTextRunKind.mention:
          final String handle = run.href;
          final TapGestureRecognizer recognizer = TapGestureRecognizer()
            ..onTap = () {
              if (mounted) {
                AppUrlLauncher.openUrl(context, '/g/$handle');
              }
            };
          _recognizers.add(recognizer);
          spans.add(
            TextSpan(
              text: run.text,
              style: widget.baseStyle.copyWith(
                color: linkColor,
                fontWeight: run.bold ? FontWeight.w700 : FontWeight.w600,
              ),
              recognizer: recognizer,
            ),
          );
          if (run.trailing.isNotEmpty) {
            spans.add(
              TextSpan(
                text: run.trailing,
                style: run.bold
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null,
              ),
            );
          }
        case NiosUiTextRunKind.url:
          final String target = run.href.isNotEmpty ? run.href : run.text;
          final TapGestureRecognizer recognizer = TapGestureRecognizer()
            ..onTap = () {
              if (mounted) {
                AppUrlLauncher.openUrl(context, target);
              }
            };
          _recognizers.add(recognizer);
          spans.add(
            TextSpan(
              text: run.text,
              style: widget.baseStyle.copyWith(
                color: linkColor,
                fontWeight: run.bold ? FontWeight.w700 : FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: linkColor.withValues(alpha: 0.4),
              ),
              recognizer: recognizer,
            ),
          );
          if (run.trailing.isNotEmpty) {
            spans.add(
              TextSpan(
                text: run.trailing,
                style: run.bold
                    ? const TextStyle(fontWeight: FontWeight.w700)
                    : null,
              ),
            );
          }
      }
    }

    _cachedSpan = TextSpan(style: widget.baseStyle, children: spans);
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final TapGestureRecognizer recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  bool _escaped(String text, int index) {
    int slashes = 0;
    while (index > 0 && text[--index] == r'\') {
      slashes++;
    }
    return slashes.isOdd;
  }

  String _unescape(String text) {
    if (!text.contains(r'\')) return text;
    return text.replaceAllMapped(_unescapeRegExp, (match) => match[1]!);
  }

  void _parseTokens() {
    _tokens.clear();
    final text = widget.text;
    int start = 0;
    int search = 0;
    while (true) {
      final open = text.indexOf('**', search);
      if (open < 0) break;
      if (_escaped(text, open)) {
        search = open + 1;
        continue;
      }
      int close = text.indexOf('**', open + 2);
      while (close >= 0 && _escaped(text, close)) {
        close = text.indexOf('**', close + 1);
      }
      if (close < 0) break;
      _parseRun(_unescape(text.substring(start, open)), false);
      _parseRun(_unescape(text.substring(open + 2, close)), true);
      start = close + 2;
      search = start;
    }
    _parseRun(_unescape(text.substring(start)), false);
  }

  void _parseRun(String text, bool bold) {
    int lastEnd = 0;
    for (final match in _interactiveTokenRegExp.allMatches(text)) {
      final prefix = text.substring(lastEnd, match.start);
      String token = match.group(0)!;
      String trailing = '';
      while (token.isNotEmpty && '.,!?;:)]'.contains(token[token.length - 1])) {
        trailing = token[token.length - 1] + trailing;
        token = token.substring(0, token.length - 1);
      }
      final isMention = token.startsWith('@');
      final target = isMention ? token.substring(1) : token;
      final recognizer = TapGestureRecognizer()
        ..onTap = () {
          if (mounted) {
            AppUrlLauncher.openUrl(context, isMention ? '/g/$target' : target);
          }
        };
      _recognizers.add(recognizer);
      _tokens.add(
        ParsedTextToken(
          prefix: prefix,
          bold: bold,
          token: token,
          trailing: trailing,
          isMention: isMention,
          target: target,
        ),
      );
      lastEnd = match.end;
    }
    // A plain sentinel keeps run ordering, including runs without links.
    _tokens.add(
      ParsedTextToken(
        prefix: text.substring(lastEnd),
        bold: bold,
        token: '',
        trailing: '',
        isMention: false,
        target: '',
      ),
    );
  }

  void _updateSpans() {
    final Color linkColor = widget.isMine
        ? widget.scheme.onPrimaryContainer
        : widget.scheme.primary;

    final List<InlineSpan> spans = <InlineSpan>[];

    int recognizerIndex = 0;
    for (int i = 0; i < _tokens.length; i++) {
      final ParsedTextToken t = _tokens[i];
      if (t.prefix.isNotEmpty) {
        final TextStyle runStyle = t.bold
            ? widget.baseStyle.copyWith(fontWeight: FontWeight.w700)
            : widget.baseStyle;
        spans.addAll(customEmojiSpans(t.prefix, runStyle));
      }
      if (t.token.isEmpty) continue;
      final TapGestureRecognizer recognizer = _recognizers[recognizerIndex++];
      if (t.isMention) {
        spans.add(
          TextSpan(
            text: t.token,
            style: widget.baseStyle.copyWith(
              color: linkColor,
              fontWeight: t.bold ? FontWeight.w700 : FontWeight.w600,
            ),
            recognizer: recognizer,
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: t.token,
            style: widget.baseStyle.copyWith(
              color: linkColor,
              fontWeight: t.bold ? FontWeight.w700 : FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: linkColor.withValues(alpha: 0.4),
            ),
            recognizer: recognizer,
          ),
        );
      }
      if (t.trailing.isNotEmpty) {
        spans.add(
          TextSpan(
            text: t.trailing,
            style: t.bold ? const TextStyle(fontWeight: FontWeight.w700) : null,
          ),
        );
      }
    }

    _cachedSpan = TextSpan(style: widget.baseStyle, children: spans);
  }

  @override
  Widget build(BuildContext context) {
    return Text.rich(_cachedSpan);
  }
}
