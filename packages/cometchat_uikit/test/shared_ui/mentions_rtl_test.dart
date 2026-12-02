// RTL decision D-a (16 Nov), as native Android draws it: a mention reads
// "@name" in any line. An English name shows "@Demo User 84" with the "@" on
// the left; an Arabic name shows its "@" on the right, before the name in
// Arabic reading order. Before, the "@" took the line's direction, so an
// English name in an RTL line showed "Demo User 84@".
//
// The mention is sealed in its own direction (a first-strong isolate) only
// where it is drawn: the formatter's text, the text sent and the text handed
// to taps stay as they were.
//
//   flutter test test/shared_ui/mentions_rtl_test.dart
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/message_composer_suggestion_list.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_sdk/cometchat_sdk.dart' as cc;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _fsi = '\u2068';
const _pdi = '\u2069';

final _me = cc.User(uid: 'me', name: 'Me');
final _english = cc.User(uid: 'u2', name: 'Demo User 84');
final _arabic = cc.User(uid: 'u3', name: 'أحمد');

cc.TextMessage _msg(String body) => cc.TextMessage(
  text: body,
  receiverUid: 'u2',
  receiverType: CometChatReceiverType.user,
  type: MessageTypeConstants.text,
  sender: _me,
)..mentionedUsers = [_english, _arabic];

Widget _app(TextDirection direction, Widget child, {Locale? locale}) =>
    MaterialApp(
      localizationsDelegates: Translations.localizationsDelegates,
      supportedLocales: [locale ?? const Locale('en')],
      locale: locale,
      builder: (context, page) =>
          Directionality(textDirection: direction, child: page!),
      home: Scaffold(body: Center(child: child)),
    );

/// The x of the first glyph of [needle] inside the paragraph that draws it.
double _xOf(WidgetTester tester, String needle) {
  final p = tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .firstWhere((p) => p.text.toPlainText().contains(needle));
  final t = p.text.toPlainText();
  final i = t.indexOf(needle);
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: i, extentOffset: i + needle.length),
  );
  return p.localToGlobal(Offset(boxes.first.left, 0)).dx;
}

void main() {
  setUp(() => CometChatUIKit.loggedInUser = _me);
  tearDown(() => CometChatUIKit.loggedInUser = null);

  testWidgets('the formatter marks a mention to be drawn isolated; its text '
      'stays plain', (tester) async {
    late List<AttributedText> spans;
    const body = 'hi <@uid:u2>';
    await tester.pumpWidget(
      _app(
        TextDirection.ltr,
        Builder(
          builder: (context) {
            spans = CometChatMentionsFormatter(
              message: _msg(body),
            ).getAttributedText(body, context, BubbleAlignment.left);
            return const SizedBox();
          },
        ),
      ),
    );
    final mention = spans.single;
    expect(mention.isolated, isTrue);
    expect(mention.underlyingText, '@Demo User 84');
  });

  for (final (label, name, body, atOnLeft) in [
    (
      'an English name in an Arabic message',
      'Demo User 84',
      'مرحبا <@uid:u2> كيف حالك',
      true,
    ),
    (
      'an Arabic name in an English message',
      'أحمد',
      'Hello <@uid:u3> how are you',
      false,
    ),
  ]) {
    testWidgets('bubble, RTL screen: $label reads "@name" (the "@" on the '
        '${atOnLeft ? 'left' : 'right'} of the name)', (tester) async {
      final message = _msg(body);
      await tester.pumpWidget(
        _app(
          TextDirection.rtl,
          CometChatTextBubble(
            text: body,
            alignment: BubbleAlignment.left,
            formatters: [CometChatMentionsFormatter(message: message)],
          ),
          locale: const Locale('ar'),
        ),
      );
      await tester.pump();
      final chip = tester
          .widgetList<Text>(find.byType(Text))
          .firstWhere((t) => (t.data ?? '').contains(name));
      expect(chip.data, '$_fsi@$name$_pdi');
      final at = _xOf(tester, '@');
      final first = _xOf(tester, name.substring(0, 1));
      if (atOnLeft) {
        expect(at, lessThan(first));
      } else {
        expect(at, greaterThan(first));
      }
    });
  }

  testWidgets('chat-list preview: the mention is drawn isolated', (
    tester,
  ) async {
    const body = 'مرحبا <@uid:u2>';
    late List<InlineSpan> spans;
    await tester.pumpWidget(
      _app(
        TextDirection.rtl,
        Builder(
          builder: (context) {
            spans = FormatterUtils.buildConversationTextSpan(
              body,
              [CometChatMentionsFormatter(message: _msg(body))],
              context,
              null,
            );
            return const SizedBox();
          },
        ),
      ),
    );
    final texts = spans.whereType<TextSpan>().map((s) => s.text).toList();
    expect(texts, contains('$_fsi@Demo User 84$_pdi'));
  });

  testWidgets('suggestion list: "@all" and names are drawn isolated, so the '
      '"@" stays in front in RTL', (tester) async {
    await tester.pumpWidget(
      _app(
        TextDirection.rtl,
        SizedBox(
          height: 300,
          child: MessageComposerSuggestionList(
            suggestions: [
              SuggestionListItem(id: 'all', title: '@all'),
              SuggestionListItem(id: 'u2', title: 'Demo User 84'),
            ],
            onItemTap: (_) {},
            onScrollToBottom: () {},
            scrollController: ScrollController(),
            hasMore: false,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('$_fsi@all$_pdi'), findsOneWidget);
    expect(find.text('${_fsi}Demo User 84$_pdi'), findsOneWidget);
    expect(_xOf(tester, '@'), lessThan(_xOf(tester, 'all')));
  });
}
