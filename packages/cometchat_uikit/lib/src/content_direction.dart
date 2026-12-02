import 'package:flutter/widgets.dart';

import '../shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';

/// The direction of text someone typed (FL3.1, ENG-41276).
///
/// A message, a caption or the composer's draft reads in the direction of its
/// own language, whatever the screen's direction: an English message in an
/// Arabic chat is left to right, an Arabic one in an English chat right to
/// left (design: Text Bubble › Mixed Languages). The first letter with a
/// strong direction decides, which is how the composer and most chat apps
/// behave, so a message looks the same while typed and once sent.

/// Mention tokens (`<@uid:…>`, `<@all:…>`), links and email addresses are
/// skipped: they are left to right in any language and would otherwise decide
/// an Arabic message that happens to start with one.
///
/// Every alternative runs in linear time, because this runs in `build` and on
/// each keystroke over text anyone can send. A mention stops at the next `<`,
/// and an email starts only at the start of a word and can't run past an `@`.
/// The earlier `\S+@\S+\.\S+` backtracked on a long word with no spaces:
/// 4,000 characters of `a@` held the UI thread for about 50 seconds.
final RegExp _skipped = RegExp(
  r'<@(?:uid|all|guid):[^<>]*>'
  r'|(?:https?://|www\.)\S+'
  r'|(?<!\S)[^\s@]+@[^\s@]+\.[^\s@]+',
  caseSensitive: false,
);

final RegExp _letter = RegExp(r'\p{L}', unicode: true);

/// Whether the letter [c] belongs to a right-to-left script: Hebrew, Arabic,
/// Syriac, Thaana, N'Ko and their presentation forms and supplements.
bool _isRtlLetter(int c) =>
    (c >= 0x0590 && c <= 0x08FF) ||
    (c >= 0xFB1D && c <= 0xFDFF) ||
    (c >= 0xFE70 && c <= 0xFEFF) ||
    (c >= 0x10800 && c <= 0x10FFF) ||
    (c >= 0x1E800 && c <= 0x1EFFF);

/// The direction of [text]'s first letter, or null when it has none (only
/// digits, punctuation, emoji, links or mentions).
///
/// Only letters decide: digits (Western or Arabic-Indic), punctuation and
/// emoji don't, which is how the Unicode bidi algorithm's "first strong
/// character" reads them.
TextDirection? contentDirection(String? text) {
  if (text == null || text.isEmpty) return null;
  final letters = text.replaceAll(_skipped, ' ');
  for (final c in letters.runes) {
    if (_letter.hasMatch(String.fromCharCode(c))) {
      return _isRtlLetter(c) ? TextDirection.rtl : TextDirection.ltr;
    }
  }
  return null;
}

/// [contentDirection] of [text], or the direction at [context] when [text]
/// has no letter that decides.
TextDirection contentDirectionOr(BuildContext context, String? text) =>
    contentDirection(text) ?? Directionality.of(context);

/// [text] sealed in its own direction (FSI U+2068 … PDI U+2069), for a name
/// or a message placed inside a line the kit builds, such as "Name: hello".
/// The line keeps the screen's direction; the sealed part reads in its own.
/// Only for text that is drawn, never for text that is sent, stored or
/// copied (O10).
///
/// Bidi isolate controls already in [text] (U+2066 to U+2069) are removed
/// first: a stray one in a user's name would otherwise close the kit's
/// isolate early or swallow its closing mark (PR 661 round 2, F7).
String isolated(String text) {
  final clean = text.replaceAll(_isolateControls, '');
  return clean.isEmpty ? clean : '\u2068$clean\u2069';
}

final RegExp _isolateControls = RegExp('[\u2066-\u2069]');

/// [isolated] where it changes how the line reads: in a right-to-left
/// screen, or when [text] has a right-to-left letter. Left-to-right text in a
/// left-to-right screen is returned as it is, so an app that doesn't use RTL
/// gets the same strings as before 6.5.0 (`find.text('Bob:')` still matches).
String isolatedAt(BuildContext context, String text) =>
    needsIsolates(context, text) ? isolated(text) : text;

/// Whether [text] has a letter from a right-to-left script. Digits and
/// punctuation from those scripts, such as Arabic-Indic digits or the Arabic
/// comma, are not letters and don't count (PR 661 round 2, F6).
bool hasRtlLetter(String text) => text.runes.any(
  (c) => _isRtlLetter(c) && _letter.hasMatch(String.fromCharCode(c)),
);

/// Whether text placed in [line] needs sealing in its own direction: the
/// screen at [context] is right to left, or [line] has a right-to-left
/// letter. A left-to-right line in a left-to-right screen reads the same
/// with or without isolates, so it is left as it is.
bool needsIsolates(BuildContext context, String line) =>
    CometChatLayoutDirectionScope.resolve(context) == TextDirection.rtl ||
    hasRtlLetter(line);

/// The screen's start side at [context] as a fixed alignment: for a line that
/// reads in its own direction but should still line up with the screen.
TextAlign screenStartAlign(BuildContext context) =>
    // resolve, not Directionality.of: a component's own context sits above
    // its scope, and resolve reads its setting from there (PR 661 round 2).
    CometChatLayoutDirectionScope.resolve(context) == TextDirection.rtl
    // rtl-guard: ignore the screen's start side, picked for its direction
    ? TextAlign.right
    // rtl-guard: ignore the screen's start side, picked for its direction
    : TextAlign.left;

/// The line (paragraph, between line breaks) of [text] that holds [offset].
String lineAt(String text, int offset) {
  final at = offset.clamp(0, text.length);
  final start = at == 0 ? 0 : text.lastIndexOf('\n', at - 1) + 1;
  final end = text.indexOf('\n', at);
  return text.substring(start, end < 0 ? text.length : end);
}

/// The composer's direction: the first letter of the line the cursor is on,
/// or null when that line has none yet (Phase 4, 16 Nov, as Android's text
/// field). A Flutter text field has one direction for all its lines, so the
/// cursor's line decides it for the whole field: start a new line in Arabic
/// and the field turns right to left; move back into an English line and it
/// turns left to right.
TextDirection? cursorLineDirection(TextEditingValue value) {
  final offset = value.selection.isValid
      ? value.selection.extentOffset
      : value.text.length;
  return contentDirection(lineAt(value.text, offset));
}

/// The start side of [direction] as a fixed alignment: left for left to
/// right, right for right to left. For a field whose placeholder reads in
/// its own language, so the placeholder sits where the cursor does.
TextAlign startAlignFor(TextDirection direction) =>
    direction == TextDirection.rtl
    // rtl-guard: ignore the start side of the given direction, by design
    ? TextAlign.right
    // rtl-guard: ignore the start side of the given direction, by design
    : TextAlign.left;
