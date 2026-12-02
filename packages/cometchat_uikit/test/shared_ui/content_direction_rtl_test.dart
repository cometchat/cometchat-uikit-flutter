// FL3.1 (ENG-41276), batch 4c: a message, caption, translation or AI answer
// reads in its own language's direction, whatever the screen's (design: Text
// Bubble › Mixed Languages); code blocks stay left to right; the composer
// takes the direction of the first letter typed and, empty, follows the
// screen.
//
//   flutter test test/shared_ui/content_direction_rtl_test.dart
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;

Widget _app(TextDirection d, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) => Directionality(textDirection: d, child: page!),
  home: Scaffold(
    body: Align(alignment: Alignment.topCenter, child: child),
  ),
);

/// The paragraph that draws [text] (found by its plain text).
RenderParagraph _paragraph(WidgetTester tester, String text) => tester
    .renderObjectList<RenderParagraph>(find.byType(RichText))
    .firstWhere((p) => p.text.toPlainText().contains(text));

/// The direction the field lays its text out in: its own, or the screen's
/// when it has none.
TextDirection _fieldDirection(WidgetTester tester) {
  final field = find.byType(EditableText).first;
  return tester.widget<EditableText>(field).textDirection ??
      Directionality.of(tester.element(field));
}

void main() {
  group('message bodies', () {
    for (final (screen, text, expected) in [
      (_rtl, 'Hello there, see you at 5pm?', _ltr),
      (_ltr, 'مرحبا، هل الساعة ما زالت معروضة؟', _rtl),
      (_rtl, '<@uid:u2> مرحبا', _rtl),
    ]) {
      testWidgets('a text bubble with "$text" on a $screen screen reads '
          '$expected', (tester) async {
        await tester.pumpWidget(
          _app(
            screen,
            SizedBox(
              width: 320,
              child: CometChatTextBubble(
                text: text,
                alignment: BubbleAlignment.left,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          _paragraph(tester, text.substring(text.length - 4)).textDirection,
          expected,
        );
      });
    }

    testWidgets('a text bubble with only an emoji or digits follows the '
        'screen', (tester) async {
      await tester.pumpWidget(
        _app(
          _rtl,
          const SizedBox(
            width: 320,
            child: CometChatTextBubble(
              text: '12:30',
              alignment: BubbleAlignment.left,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(_paragraph(tester, '12:30').textDirection, _rtl);
    });

    testWidgets('a code block stays left to right inside an Arabic message', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _ltr,
          SizedBox(
            width: 320,
            child: CometChatTextBubble(
              text: 'مرحبا\n```\nprint(1)\n```',
              alignment: BubbleAlignment.left,
              formatters: [MarkdownTextFormatter()],
            ),
          ),
        ),
      );
      await tester.pump();
      final code = find.textContaining('print(1)', findRichText: true);
      expect(code, findsWidgets);
      expect(Directionality.of(tester.element(code.last)), _ltr);
      // The message around it reads right to left.
      expect(_paragraph(tester, 'مرحبا').textDirection, _rtl);
    });

    testWidgets('a media caption', (tester) async {
      await tester.pumpWidget(
        _app(
          _rtl,
          const SizedBox(
            width: 320,
            child: CometChatMediaCaption(
              caption: 'a photo of the team',
              alignment: BubbleAlignment.left,
              formatters: [],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(_paragraph(tester, 'the team').textDirection, _ltr);
    });

    testWidgets('a translated message', (tester) async {
      await tester.pumpWidget(
        _app(
          _rtl,
          const MessageTranslationBubble(
            translatedText: 'hello world',
            alignment: BubbleAlignment.left,
            child: Text('مرحبا بالعالم'),
          ),
        ),
      );
      await tester.pump();
      expect(tester.widget<Text>(find.text('hello world')).textDirection, _ltr);
    });

    testWidgets('an AI assistant\'s Arabic answer on an LTR screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _ltr,
          const SizedBox(
            width: 320,
            child: CometChatAIAssistantBubble(text: 'إليك الإجابة'),
          ),
        ),
      );
      await tester.pump();
      expect(_paragraph(tester, 'الإجابة').textDirection, _rtl);
    });
  });

  group('composer', () {
    testWidgets('the message field follows the first letter typed; empty, '
        'the screen', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(_rtl, CometChatMessageInput(textEditingController: controller)),
      );
      await tester.pump();
      expect(_fieldDirection(tester), _rtl);

      controller.text = 'Hello! See you at 5pm?';
      await tester.pump();
      expect(_fieldDirection(tester), _ltr);

      controller.text = 'مرحبا';
      await tester.pump();
      expect(_fieldDirection(tester), _rtl);

      controller.text = '';
      await tester.pump();
      expect(_fieldDirection(tester), _rtl);
    });

    testWidgets('the code block field stays left to right', (tester) async {
      await tester.pumpWidget(
        _app(_rtl, const CometChatMessageInput(showCodeBlockIndicator: true)),
      );
      await tester.pump();
      expect(_fieldDirection(tester), _ltr);
    });

    testWidgets('the rich-text composer: prose follows the first letter, '
        'code stays left to right', (tester) async {
      final controller = SegmentComposerController();
      addTearDown(controller.dispose);
      Widget composer() => _app(
        _rtl,
        ListenableBuilder(
          listenable: controller,
          builder: (_, _) => SegmentComposerWidget(
            controller: controller,
            placeholder: 'Message',
          ),
        ),
      );
      await tester.pumpWidget(composer());
      await tester.pump();
      expect(_fieldDirection(tester), _rtl);

      controller.segments.first.controller.text = 'Hello!';
      await tester.pump();
      expect(_fieldDirection(tester), _ltr);

      controller.toggleCodeBlock();
      await tester.pump();
      final code = controller.segments.firstWhere(
        (s) => s.type == SegmentType.code,
      );
      final codeField = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .firstWhere((e) => e.controller == code.controller);
      expect(codeField.textDirection, _ltr);
    });
  });
}
