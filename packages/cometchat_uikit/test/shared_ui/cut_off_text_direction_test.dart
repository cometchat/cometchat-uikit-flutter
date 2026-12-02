// RTL QA round 1 (ENG-57561). A line cut off with "…" in a screen of the
// other direction showed the dots at its start: Flutter puts the ellipsis at
// the paragraph's end, and the paragraph took the screen's direction. Each
// line now takes its own direction from its first letter, and still lines up
// with the screen's start side.
//
// * ENG-57564: the mention list's "@all" description.
// * ENG-57563: the chat header's "Last seen" line (marquee; see
//   layout_direction/marquee_direction_test.dart for the scrolling).
// * List rows and the chat header title: names, through CometChatListItem.
//
// ENG-57565: the notification feed's empty state had English text in every
// language; it now comes from the translations.
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/message_composer_suggestion_list.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockNotificationFeedBloc
    extends MockBloc<NotificationFeedEvent, NotificationFeedState>
    implements NotificationFeedBloc {}

Widget _app(TextDirection direction, Widget child, {Locale? locale}) =>
    MaterialApp(
      localizationsDelegates: CometChatLocalize.localizationsDelegates,
      supportedLocales: [locale ?? const Locale('en')],
      locale: locale,
      builder: (context, page) =>
          Directionality(textDirection: direction, child: page!),
      home: Scaffold(body: Center(child: child)),
    );

// The first match: a scrolling marquee draws its text twice.
Text _text(WidgetTester tester, String data) =>
    tester.widget<Text>(find.text(data).first);

void main() {
  group('a cut-off line keeps its "…" at its own end', () {
    testWidgets('list item title: an English name in RTL reads left to right '
        'and lines up on the right', (tester) async {
      const name = 'Alexandra Constantinou-Papadopoulou';
      await tester.pumpWidget(
        _app(
          TextDirection.rtl,
          SizedBox(
            width: 160,
            child: CometChatListItem(title: name, avatarName: name),
          ),
        ),
      );
      final title = _text(tester, name);
      expect(title.textDirection, TextDirection.ltr);
      expect(title.textAlign, TextAlign.right); // rtl-guard: ignore
    });

    testWidgets('list item title: an Arabic name in LTR reads right to left '
        'and lines up on the left', (tester) async {
      const name = 'عبد الرحمن الشمري';
      await tester.pumpWidget(
        _app(
          TextDirection.ltr,
          SizedBox(
            width: 160,
            child: CometChatListItem(title: name, avatarName: name),
          ),
        ),
      );
      final title = _text(tester, name);
      expect(title.textDirection, TextDirection.rtl);
      expect(title.textAlign, TextAlign.left); // rtl-guard: ignore
    });

    testWidgets('mention list: the English "@all" description in RTL reads '
        'left to right (ENG-57564)', (tester) async {
      const description = 'Notify everyone in this group';
      await tester.pumpWidget(
        _app(
          TextDirection.rtl,
          SizedBox(
            height: 300,
            width: 220,
            child: MessageComposerSuggestionList(
              suggestions: [
                SuggestionListItem(
                  id: 'all',
                  title: '@all',
                  subtitle: description,
                ),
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
      final subtitle = _text(tester, description);
      expect(subtitle.textDirection, TextDirection.ltr);
      expect(subtitle.textAlign, TextAlign.right); // rtl-guard: ignore
    });

    testWidgets('chat header subtitle: an English "Last seen" line in RTL '
        'reads left to right (ENG-57563)', (tester) async {
      const line = 'Last seen 1 minute ago';
      await tester.pumpWidget(
        _app(
          TextDirection.rtl,
          const SizedBox(
            width: 300,
            child: CometChatMarquee(text: line, style: TextStyle(fontSize: 14)),
          ),
        ),
      );
      await tester.pump();
      final text = _text(tester, line);
      expect(text.textDirection, TextDirection.ltr);
      expect(text.textAlign, TextAlign.right); // rtl-guard: ignore
    });
  });

  group('notification feed empty state (ENG-57565)', () {
    _MockNotificationFeedBloc emptyBloc() {
      final bloc = _MockNotificationFeedBloc();
      final state = NotificationFeedState(
        screenState: NotificationFeedScreenState.empty,
        hasMorePages: false,
      );
      whenListen(
        bloc,
        Stream<NotificationFeedState>.value(state),
        initialState: state,
      );
      when(() => bloc.isClosed).thenReturn(false);
      return bloc;
    }

    testWidgets('is in Arabic when the app is Arabic', (tester) async {
      await tester.pumpWidget(
        _app(
          TextDirection.rtl,
          CometChatNotificationFeed(notificationFeedBloc: emptyBloc()),
          locale: const Locale('ar'),
        ),
      );
      await tester.pump();
      expect(find.text('لا يوجد شيء هنا بعد'), findsOneWidget);
      expect(find.text('سيظهر النشاط الجديد هنا عند توفّره.'), findsOneWidget);
      expect(find.text('Nothing here yet'), findsNothing);
    });

    testWidgets('is unchanged in English', (tester) async {
      await tester.pumpWidget(
        _app(
          TextDirection.ltr,
          CometChatNotificationFeed(notificationFeedBloc: emptyBloc()),
        ),
      );
      await tester.pump();
      expect(find.text('Nothing here yet'), findsOneWidget);
      expect(
        find.text('New activity will appear here when available.'),
        findsOneWidget,
      );
    });
  });
}
