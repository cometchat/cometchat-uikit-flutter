// FL1.2 (ENG-41273): CometChatMarquee measured and scrolled its text as
// left to right in every direction. ENG-57563: it now reads the text in its
// own direction, from its first letter, so the first word is what shows
// first: an Arabic line starts at the right and scrolls right, an English line
// starts at the left and scrolls left, in either layout direction.
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _long =
    'A group name long enough to overflow its row and start scrolling';
const _longArabic = 'اسم مجموعة طويل بما يكفي ليتجاوز السطر ويبدأ بالتمرير';
const _width = 120.0;

Future<void> _pump(
  WidgetTester tester,
  TextDirection direction, {
  String text = _long,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: CometChatLocalize.localizationsDelegates,
      supportedLocales: const [Locale('en')],
      home: Directionality(
        textDirection: direction,
        child: Center(
          child: SizedBox(
            width: _width,
            child: CometChatMarquee(
              text: text,
              style: TextStyle(fontSize: 14),
              pauseDuration: Duration(milliseconds: 500),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(); // post-frame measurement starts the animation
}

Rect _box(WidgetTester tester) => tester.getRect(find.byType(CometChatMarquee));

Rect _firstText(WidgetTester tester, [String text = _long]) =>
    tester.getRect(find.text(text).first);

void main() {
  testWidgets('LTR: the text starts at the left edge and scrolls left', (
    tester,
  ) async {
    await _pump(tester, TextDirection.ltr);
    await tester.pump(const Duration(milliseconds: 100)); // still paused

    expect(_firstText(tester).left, moreOrLessEquals(_box(tester).left));

    final before = _firstText(tester).left;
    await tester.pump(const Duration(milliseconds: 900)); // scrolling
    expect(_firstText(tester).left, lessThan(before));
  });

  testWidgets(
    'RTL: an Arabic line starts at the right edge and scrolls right',
    (tester) async {
      await _pump(tester, TextDirection.rtl, text: _longArabic);
      await tester.pump(const Duration(milliseconds: 100)); // still paused

      expect(
        _firstText(tester, _longArabic).right,
        moreOrLessEquals(_box(tester).right),
      );

      final before = _firstText(tester, _longArabic).right;
      await tester.pump(const Duration(milliseconds: 900)); // scrolling
      expect(_firstText(tester, _longArabic).right, greaterThan(before));
    },
  );

  testWidgets('RTL: an English line starts at the left edge, from its first '
      'word, and scrolls left (ENG-57563)', (tester) async {
    await _pump(tester, TextDirection.rtl);
    await tester.pump(const Duration(milliseconds: 100)); // still paused

    expect(_firstText(tester).left, moreOrLessEquals(_box(tester).left));

    final before = _firstText(tester).left;
    await tester.pump(const Duration(milliseconds: 900)); // scrolling
    expect(_firstText(tester).left, lessThan(before));
  });
}
