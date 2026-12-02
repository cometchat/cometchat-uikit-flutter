// PR 661 review round 2, F9: pins that an app which doesn't use RTL gets the
// same strings as 6.4.0. The RTL suites check what changes in RTL; these
// check what must not change outside it.
//
// * LTR text in an LTR screen carries no bidi isolates (U+2066 to U+2069):
//   sender prefixes, "You:" and kit dates.
// * A kit language other than Arabic keeps Western digits, also when the
//   layout is RTL (an English app set to RTL).
//
//   flutter test test/shared_ui/ltr_parity_test.dart
import 'package:cometchat_chat_uikit/chat_ui/src/conversations/utils/conversation_subtitle_utils.dart';
import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/presentation/views/misc/message_preview_subtitle.dart';
import 'package:cometchat_chat_uikit/src/locale_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _isolates = RegExp('[\u2066-\u2069]');
final _arabicDigit = RegExp('[\u0660-\u0669]');
final _westernDigit = RegExp('[0-9]');

final _me = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob Stone');
final _team = Group(guid: 'g1', name: 'Team', type: 'public');

Widget _app(Locale locale, TextDirection d, Widget child) => MaterialApp(
  locale: locale,
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: Translations.supportedLocales,
  builder: (context, page) => Directionality(textDirection: d, child: page!),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: 320, child: child),
    ),
  ),
);

List<String> _strings(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    if (t.data != null) t.data!,
  for (final r in tester.widgetList<RichText>(find.byType(RichText)))
    r.text.toPlainText(),
];

TextMessage _text(String body, {User? sender}) => TextMessage(
  id: 1,
  text: body,
  sender: sender ?? _bob,
  receiver: _team,
  receiverUid: _team.guid,
  type: MessageTypeConstants.text,
  receiverType: ReceiverTypeConstants.group,
  sentAt: DateTime(2026, 11, 11, 16, 56),
);

MediaMessage _image({User? sender}) =>
    MediaMessage(
        id: 2,
        sender: sender ?? _bob,
        receiver: _team,
        receiverUid: _team.guid,
        type: MessageTypeConstants.image,
        receiverType: ReceiverTypeConstants.group,
        sentAt: DateTime(2026, 11, 11, 16, 56),
      )
      ..attachment = Attachment(
        'https://x/p.png',
        'photo.png',
        'png',
        'image/png',
        1,
      );

Conversation _conversation(BaseMessage last) => Conversation(
  conversationId: 'group_g1',
  conversationType: 'group',
  conversationWith: _team,
  lastMessage: last,
);

void main() {
  setUp(() {
    CometChatUIKit.loggedInUser = _me;
    CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto);
  });
  tearDown(() => CometChatUIKit.loggedInUser = null);

  group('LTR text in an LTR screen has no isolates', () {
    const en = Locale('en');
    const ltr = TextDirection.ltr;

    testWidgets('a group text preview: "Bob Stone: hello"', (tester) async {
      await tester.pumpWidget(
        _app(
          en,
          ltr,
          Builder(
            builder: (c) => ConversationSubtitleUtils.getConversationSubtitle(
              _conversation(_text('hello there')),
              c,
              null,
              null,
              additionalConfigurations: AdditionalConfigurations(
                textFormatters: [MarkdownTextFormatter()],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final line = _strings(tester).firstWhere((s) => s.contains('hello'));
      expect(line, contains('Bob Stone: hello there'));
      expect(line, isNot(matches(_isolates)), reason: line);
    });

    testWidgets('my own group text preview: "You: hello"', (tester) async {
      await tester.pumpWidget(
        _app(
          en,
          ltr,
          Builder(
            builder: (c) => ConversationSubtitleUtils.getConversationSubtitle(
              _conversation(_text('hello there', sender: _me)),
              c,
              null,
              null,
              additionalConfigurations: AdditionalConfigurations(
                textFormatters: [MarkdownTextFormatter()],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final line = _strings(tester).firstWhere((s) => s.contains('hello'));
      expect(line, contains('You: hello there'));
      expect(line, isNot(matches(_isolates)), reason: line);
    });

    testWidgets('a media preview\'s sender prefix', (tester) async {
      await tester.pumpWidget(
        _app(
          en,
          ltr,
          MessagePreviewSubtitle(
            message: _image(),
            textStyle: const TextStyle(),
          ),
        ),
      );
      await tester.pump();
      final all = _strings(tester);
      expect(all, contains('Bob:'));
      for (final s in all) {
        expect(s, isNot(matches(_isolates)), reason: s);
      }
    });

    testWidgets('a kit date in a call log row', (tester) async {
      for (final locale in [const Locale('en'), const Locale('de')]) {
        await tester.pumpWidget(
          _app(
            locale,
            ltr,
            Builder(
              builder: (context) => CallLogsUtils.getTime(
                context,
                1756700000,
                CometChatThemeHelper.getColorPalette(context),
                CometChatThemeHelper.getTypography(context),
                CometChatThemeHelper.getSpacing(context),
                const CometChatCallLogsStyle(),
                const CometChatDateStyle(),
              ),
            ),
          ),
        );
        await tester.pump();
        final s = tester
            .widget<Text>(
              find.descendant(
                of: find.byType(CometChatDate),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(s, isNot(matches(_isolates)), reason: '$locale: $s');
        expect(s, matches(_westernDigit), reason: '$locale: $s');
      }
    });
  });

  group('a kit language other than Arabic keeps Western digits', () {
    for (final (locale, d) in [
      (const Locale('en'), TextDirection.rtl),
      (const Locale('de'), TextDirection.rtl),
      (const Locale('de'), TextDirection.ltr),
    ]) {
      testWidgets('$locale laid out ${d.name}: dates and counts', (
        tester,
      ) async {
        late String date;
        await tester.pumpWidget(
          _app(
            locale,
            d,
            Builder(
              builder: (context) {
                date = formatKitDate(
                  context,
                  'd MMM, h:mm a',
                  DateTime(2026, 3, 14, 16, 56),
                );
                return const CometChatBadge(count: 37);
              },
            ),
          ),
        );
        await tester.pump();
        expect(date, matches(_westernDigit), reason: date);
        expect(date, isNot(matches(_arabicDigit)), reason: date);
        expect(find.text('37'), findsOneWidget);
        for (final s in _strings(tester)) {
          expect(s, isNot(matches(_arabicDigit)), reason: s);
        }
      });
    }
  });
}
