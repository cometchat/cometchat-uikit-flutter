// The helpers behind the composer's and the bubbles' per-line direction
// (RTL, 16 Nov): the line the cursor is on, its first letter, the start
// side of a direction, the iOS keyboard language and a bubble's lines.
//
//   flutter test test/src/line_direction_test.dart
import 'package:cometchat_chat_uikit/src/bubble_lines.dart';
import 'package:cometchat_chat_uikit/src/content_direction.dart';
import 'package:cometchat_chat_uikit/src/keyboard_direction.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;

TextEditingValue _at(String text, int offset) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: offset),
);

void main() {
  test('lineAt: the line that holds the offset', () {
    const text = 'one\nاثنان\nthree';
    expect(lineAt(text, 0), 'one');
    expect(lineAt(text, 3), 'one');
    expect(lineAt(text, 4), 'اثنان');
    expect(lineAt(text, text.length), 'three');
    expect(lineAt('one\n', 4), '');
    expect(lineAt('', 0), '');
  });

  test('cursorLineDirection: the first letter of the cursor\'s line', () {
    const text = 'Hello\nمرحبا\n';
    expect(cursorLineDirection(_at(text, 2)), _ltr);
    expect(cursorLineDirection(_at(text, 8)), _rtl);
    expect(cursorLineDirection(_at(text, text.length)), isNull);
    // A line opening with digits or a mention takes the next letter.
    expect(cursorLineDirection(_at('12 مرحبا', 3)), _rtl);
    expect(cursorLineDirection(_at('<@uid:u1> hi', 3)), _ltr);
    // No cursor: the last line.
    expect(
      cursorLineDirection(const TextEditingValue(text: 'Hi\nمرحبا')),
      _rtl,
    );
  });

  test('startAlignFor: left for LTR, right for RTL', () {
    expect(startAlignFor(_ltr), TextAlign.left);
    expect(startAlignFor(_rtl), TextAlign.right);
  });

  test('KeyboardDirection.directionOf: written languages only', () {
    expect(KeyboardDirection.directionOf('ar'), _rtl);
    expect(KeyboardDirection.directionOf('ar-SA'), _rtl);
    expect(KeyboardDirection.directionOf('he'), _rtl);
    expect(KeyboardDirection.directionOf('en-US'), _ltr);
    expect(KeyboardDirection.directionOf('de_DE'), _ltr);
    expect(KeyboardDirection.directionOf('emoji'), isNull);
    expect(KeyboardDirection.directionOf('dictation'), isNull);
    expect(KeyboardDirection.directionOf(null), isNull);
    expect(KeyboardDirection.directionOf(''), isNull);
  });

  test('splitIntoLines: lines keep their spans, styles and widgets', () {
    const bold = TextStyle(fontWeight: FontWeight.bold);
    final chip = WidgetSpan(child: const SizedBox(width: 10));
    final lines = splitIntoLines([
      const TextSpan(text: 'Hello '),
      const TextSpan(text: 'there\nمرحبا ', style: bold),
      chip,
      const TextSpan(
        children: [TextSpan(text: '\n\nlast')],
        style: bold,
      ),
    ]);
    expect(lines, hasLength(4));
    expect(lines[0].text, 'Hello there');
    expect(lines[0].direction, _ltr);
    expect(lines[1].text, 'مرحبا ');
    expect(lines[1].direction, _rtl);
    expect(lines[1].spans.last, same(chip));
    expect((lines[1].spans.first as TextSpan).style, bold);
    expect(lines[2].spans, isEmpty);
    expect(lines[2].direction, isNull);
    expect(lines[3].text, 'last');
    expect((lines[3].spans.single as TextSpan).style, bold);
  });
}
