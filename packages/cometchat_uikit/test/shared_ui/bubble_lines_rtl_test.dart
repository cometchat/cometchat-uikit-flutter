// RTL, 16 Nov: a message with several lines reads and lines up each line by
// its own first letter, as Android's text view does for each paragraph. An
// Arabic line in an English message starts on the right; an English line in
// an Arabic message starts on the left; a numbered list mixing the two keeps
// each number at its own line's start ("4. يزبنيهي", not "Hhhh .4").
//
//   flutter test test/shared_ui/bubble_lines_rtl_test.dart
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;

Widget _app(TextDirection screen, String text) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) =>
      Directionality(textDirection: screen, child: page!),
  home: Scaffold(
    body: Center(
      child: CometChatTextBubble(text: text, alignment: BubbleAlignment.left),
    ),
  ),
);

RenderParagraph _line(WidgetTester tester, String needle) => tester
    .renderObjectList<RenderParagraph>(find.byType(RichText))
    .firstWhere((p) => p.text.toPlainText().contains(needle));

/// The on-screen rect of [needle]'s glyphs.
Rect _ink(WidgetTester tester, String needle) {
  final p = _line(tester, needle);
  final t = p.text.toPlainText();
  final i = t.indexOf(needle);
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: i, extentOffset: i + needle.length),
  );
  final r = boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b));
  return r.shift(p.localToGlobal(Offset.zero));
}

void main() {
  for (final screen in [_ltr, _rtl]) {
    testWidgets('each line in its own direction, lined up at its own start '
        '($screen screen)', (tester) async {
      await tester.pumpWidget(
        _app(screen, 'Hello there friend\nمرحبا بك\nBye'),
      );
      await tester.pump();
      expect(_line(tester, 'Hello').textDirection, _ltr);
      expect(_line(tester, 'مرحبا').textDirection, _rtl);
      expect(_line(tester, 'Bye').textDirection, _ltr);

      final english = _ink(tester, 'Hello there friend');
      final arabic = _ink(tester, 'مرحبا بك');
      final bye = _ink(tester, 'Bye');
      // English lines start on the left, the Arabic line ends on the right.
      expect((english.left - bye.left).abs(), lessThan(1));
      expect(arabic.right, closeTo(english.right, 1));
      expect(arabic.left, greaterThan(english.left + 4));
    });
  }

  testWidgets('a numbered list mixing languages keeps each number at its '
      'own line\'s start', (tester) async {
    await tester.pumpWidget(_app(_rtl, '1. Hid\n2. يزبنيهي'));
    await tester.pump();
    expect(_line(tester, 'Hid').textDirection, _ltr);
    expect(_line(tester, 'يزبنيهي').textDirection, _rtl);
    // "2." sits on the right of the Arabic word, at that line's start.
    expect(
      _ink(tester, '2').left,
      greaterThan(_ink(tester, 'يزبنيهي').right - 1),
    );
  });

  testWidgets('a single line is drawn as one paragraph, as before', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_rtl, 'Hello there'));
    await tester.pump();
    expect(find.byType(IntrinsicWidth), findsNothing);
    expect(_line(tester, 'Hello').textDirection, _ltr);
  });
}
