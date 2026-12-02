// The "new messages" divider as the design draws it (Web Foundation
// Storybook, Chat Area › Action Bubble › Divider › New Message Divider):
// one line across the row with a short "New" label at its end, on the right
// in LTR and on the left in RTL ("جديد"), 12 px medium, in the error colour.
// It used to be centred between two lines and read "new messages".
//
//   flutter test test/shared_ui/new_message_indicator_test.dart
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Locale locale, TextDirection direction, {String? text}) =>
    MaterialApp(
      localizationsDelegates: Translations.localizationsDelegates,
      supportedLocales: [locale],
      locale: locale,
      builder: (context, page) =>
          Directionality(textDirection: direction, child: page!),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 360,
            child: CometChatNewMessageIndicator(text: text),
          ),
        ),
      ),
    );

void main() {
  for (final (locale, direction, label, labelOnRight) in [
    (const Locale('en'), TextDirection.ltr, 'New', true),
    (const Locale('ar'), TextDirection.rtl, 'جديد', false),
  ]) {
    testWidgets('$locale ${direction.name}: one line, then "$label" at the '
        'line\'s end (${labelOnRight ? 'right' : 'left'})', (tester) async {
      await tester.pumpWidget(_app(locale, direction));
      await tester.pump();

      expect(find.byType(Divider), findsOneWidget);
      final line = tester.getRect(find.byType(Divider));
      final text = tester.getRect(find.text(label));
      if (labelOnRight) {
        expect(text.left, greaterThanOrEqualTo(line.right));
      } else {
        expect(text.right, lessThanOrEqualTo(line.left));
      }
      // The line fills the rest of the row: far longer than the label.
      expect(line.width, greaterThan(text.width * 4));
    });
  }

  testWidgets('the label is 12 px medium in the error colour, like the '
      'line', (tester) async {
    await tester.pumpWidget(_app(const Locale('en'), TextDirection.ltr));
    await tester.pump();
    final context = tester.element(find.byType(CometChatNewMessageIndicator));
    final palette = CometChatThemeHelper.getColorPalette(context);
    final style = tester.widget<Text>(find.text('New')).style!;
    expect(style.fontSize, 12);
    expect(style.fontWeight, FontWeight.w500);
    expect(style.color, palette.error);
    expect(tester.widget<Divider>(find.byType(Divider)).color, palette.error);
  });

  testWidgets('screen readers hear "new messages", not just "New"; a given '
      'text is shown and read as given', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const Locale('en'), TextDirection.ltr));
    await tester.pump();
    expect(find.bySemanticsLabel('new messages'), findsOneWidget);
    expect(find.bySemanticsLabel('New'), findsNothing);

    await tester.pumpWidget(
      _app(const Locale('en'), TextDirection.ltr, text: 'Unread'),
    );
    await tester.pump();
    expect(find.text('Unread'), findsOneWidget);
    expect(find.bySemanticsLabel('Unread'), findsOneWidget);
    handle.dispose();
  });
}
