// FL1.1 (ENG-41272) batch 2: the start/end spots inside CometChatMessageList
// itself, rendered through the full list with a mocked bloc: a received
// group message's avatar, the quote bar of a sent reply, the loading
// skeleton, and an AI assistant's suggested-message chips.
//
//   flutter test test/chat_ui/message_list/message_list_internal_rtl_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/rtl_mirror.dart';

class _MockBloc extends MockBloc<MessageListEvent, MessageListState>
    implements MessageListBloc {}

final _alice = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob');
final _team = Group(guid: 'g1', name: 'Team', type: 'public');

TextMessage _text(
  String body, {
  int id = 1,
  User? sender,
  AppEntity? receiver,
  String receiverType = ReceiverTypeConstants.user,
}) => TextMessage(
  id: id,
  text: body,
  sender: sender ?? _alice,
  receiver: receiver ?? _bob,
  receiverUid: receiver is Group ? receiver.guid : 'u2',
  type: MessageTypeConstants.text,
  receiverType: receiverType,
  sentAt: DateTime.fromMillisecondsSinceEpoch(1700000000000),
);

_MockBloc _bloc({
  MessageListStatus status = MessageListStatus.loaded,
  List<BaseMessage> messages = const [],
}) {
  final state = MessageListState(
    status: status,
    messages: messages,
    loggedInUser: _alice,
  );
  final bloc = _MockBloc();
  whenListen(bloc, Stream<MessageListState>.value(state), initialState: state);
  when(() => bloc.operationsStream).thenAnswer(
    (_) => Stream<MessageOperation>.fromIterable([
      MessageOperation.set(messages, animated: false),
    ]),
  );
  when(() => bloc.findMessageIndex(any())).thenReturn(null);
  when(
    () => bloc.getReceiptNotifierForMessage(any()),
  ).thenReturn(ValueNotifier(MessageReceiptStatus.sent));
  when(
    () => bloc.getThreadReplyCountNotifier(any()),
  ).thenReturn(ValueNotifier<int>(0));
  when(() => bloc.initializeThreadReplyCount(any(), any())).thenAnswer((_) {});
  when(() => bloc.notifyMessageChanged(any())).thenAnswer((_) {});
  return bloc;
}

Widget _app(TextDirection d, Widget list) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Directionality(
    textDirection: d,
    child: Scaffold(body: list),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

final _list = find.byType(CometChatMessageList);

void main() {
  setUpAll(() {
    registerFallbackValue(_text('fallback'));
    registerFallbackValue(
      const LoadMessages(conversationWith: 'u2', conversationType: 'user'),
    );
  });

  testWidgets('a received group message\'s avatar gap mirrors', (tester) async {
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        CometChatMessageList(
          group: _team,
          messageListBloc: _bloc(
            messages: [
              _text(
                'hi team',
                sender: _bob,
                receiver: _team,
                receiverType: ReceiverTypeConstants.group,
              ),
            ],
          ),
        ),
      ),
      settle: () => _settle(tester),
      frame: _list,
      measure: () => [
        tester.getRect(
          find.descendant(of: _list, matching: find.byType(CometChatAvatar)),
        ),
        tester.getRect(find.text('hi team', findRichText: true)),
      ],
    );
  });

  testWidgets('a sent reply\'s quote bar is on the start side', (tester) async {
    final reply = _text('sounds good', id: 2)
      ..quotedMessage = _text('lunch at 1?', sender: _bob);
    final preview = find.byType(CometChatMessagePreview);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        CometChatMessageList(
          user: _bob,
          messageListBloc: _bloc(messages: [reply]),
        ),
      ),
      settle: () => _settle(tester),
      frame: _list,
      measure: () => [
        tester.getRect(preview),
        tester.getRect(find.text('lunch at 1?', findRichText: true).first),
      ],
    );
    final border = tester
        .widgetList<Container>(
          find.descendant(of: preview, matching: find.byType(Container)),
        )
        .map((c) => (c.decoration as BoxDecoration?)?.border)
        .whereType<BorderDirectional>()
        .first;
    expect(border.start.width, 2);
  });

  testWidgets('the loading skeleton puts sent rows at the end, received at '
      'the start', (tester) async {
    Finder rows() => find.byWidgetPredicate(
      (w) =>
          w is Container &&
          (w.constraints?.maxWidth == 200 || w.constraints?.maxWidth == 240),
    );
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        CometChatMessageList(
          user: _bob,
          messageListBloc: _bloc(status: MessageListStatus.loading),
        ),
      ),
      frame: _list,
      measure: () => rectsOf(tester, rows()),
    );
    // Let the shimmer's timers run out.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('an AI assistant\'s suggested-message chips mirror', (
    tester,
  ) async {
    final bot = User(uid: 'bot', name: 'Ask Me Anything', role: '@agentic');
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        CometChatMessageList(
          user: bot,
          suggestedMessages: const ['Get me docs'],
          messageListBloc: _bloc(status: MessageListStatus.empty),
        ),
      ),
      settle: () => _settle(tester),
      frame: _list,
      measure: () => [
        tester.getRect(find.text('Get me docs')),
        ...rectsOf(
          tester,
          find.descendant(
            of: find.ancestor(
              of: find.text('Get me docs'),
              matching: find.byType(Row),
            ),
            matching: find.byType(Icon),
          ),
        ),
      ],
    );
  });
}
