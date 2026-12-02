import 'package:flutter/widgets.dart';

import 'content_direction.dart';

/// One line of a message, as spans, with the direction its own first letter
/// gives it (null when the line has no letter of its own).
class BubbleLine {
  BubbleLine(this.spans);

  /// The line's spans, in order, without the line break.
  final List<InlineSpan> spans;

  /// The line's plain text: its text spans joined. Inline widgets (mention
  /// chips, inline code) add nothing, so a line opening with a mention takes
  /// its direction from the words after it, as `contentDirection` does.
  String get text =>
      spans.whereType<TextSpan>().map((s) => s.text ?? '').join();

  /// The direction of the line's first letter, or null.
  TextDirection? get direction => contentDirection(text);
}

/// [spans] split at their line breaks, so each line can read and line up by
/// its own first letter, as Android's text view does for each paragraph
/// (RTL, 16 Nov). Styles, taps and inline widgets stay with their line.
/// Nested spans are flattened first, each child taking its parent's style.
List<BubbleLine> splitIntoLines(List<InlineSpan> spans) {
  final lines = <BubbleLine>[BubbleLine([])];
  for (final span in _flatten(spans, null)) {
    if (span is! TextSpan || !(span.text ?? '').contains('\n')) {
      lines.last.spans.add(span);
      continue;
    }
    final pieces = span.text!.split('\n');
    for (var i = 0; i < pieces.length; i++) {
      if (i > 0) lines.add(BubbleLine([]));
      if (pieces[i].isEmpty) continue;
      lines.last.spans.add(
        TextSpan(
          text: pieces[i],
          style: span.style,
          recognizer: span.recognizer,
          mouseCursor: span.mouseCursor,
          onEnter: span.onEnter,
          onExit: span.onExit,
          locale: span.locale,
          spellOut: span.spellOut,
        ),
      );
    }
  }
  return lines;
}

/// [spans] with every nested [TextSpan] flattened into a sibling, each
/// carrying its ancestors' style merged under its own.
List<InlineSpan> _flatten(List<InlineSpan> spans, TextStyle? inherited) {
  final out = <InlineSpan>[];
  for (final span in spans) {
    if (span is! TextSpan) {
      out.add(span);
      continue;
    }
    final style = inherited?.merge(span.style) ?? span.style;
    if (span.text != null && span.text!.isNotEmpty) {
      out.add(
        TextSpan(
          text: span.text,
          style: style,
          recognizer: span.recognizer,
          mouseCursor: span.mouseCursor,
          onEnter: span.onEnter,
          onExit: span.onExit,
          locale: span.locale,
          spellOut: span.spellOut,
        ),
      );
    }
    if (span.children != null) out.addAll(_flatten(span.children!, style));
  }
  return out;
}
