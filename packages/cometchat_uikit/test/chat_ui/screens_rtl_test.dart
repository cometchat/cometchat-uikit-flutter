// FL5.1 (ENG-41279), Phase 4 batch 4: screen components rendered whole, in
// Arabic, checked for their RTL positions. The pieces inside them already
// have mirror tests from Phases 2 and 3; these cover the screens that only
// had a "the direction is RTL" check: the message list (sent bubbles on the
// end side), the notification feed, pinned messages and the thread header.
//
// Each screen is rendered in Arabic left to right, then right to left, and
// what RTL draws must be what LTR draws reflected. The language stays the
// same in both, so text widths match and only the direction differs.
//
//   flutter test test/chat_ui/screens_rtl_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden_fake_sdk.dart';
import '../helpers/rtl_mirror.dart';

const _frame = Key('frame');

/// [screen] in Arabic, laid out in [direction], in a phone-sized frame.
/// [screen] in Arabic, laid out in [direction], in a phone-sized frame.
Widget _arabic(TextDirection direction, Widget screen, {double height = 560}) =>
    MaterialApp(
      localizationsDelegates: Translations.localizationsDelegates,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      builder: (context, page) =>
          Directionality(textDirection: direction, child: page!),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            key: _frame,
            width: 375,
            height: height,
            child: screen,
          ),
        ),
      ),
    );

Future<void> _frames(WidgetTester tester, [int count = 12]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Every bubble, line of text and icon the screen [of] draws: the bubbles'
/// sides and what sits inside them (time, ticks, header, pin glyph).
Iterable<Rect> _drawn(WidgetTester tester, Type of) => [
  for (final type in [CometChatMessageBubble, RichText, Icon, Image])
    ...rectsOf(
      tester,
      find.descendant(of: find.byType(of), matching: find.byType(type)),
    ),
];

// ─── Message list ────────────────────────────────────────────────────────────

class _MessageListBloc extends MockBloc<MessageListEvent, MessageListState>
    implements MessageListBloc {}

final _me = User(uid: 'u-me', name: 'Sam');
// Short names: the test font draws every letter 1em wide, so a pinned row's
// "Name • date" header would not fit 375 px with a full name (a real font
// is about half as wide).
final _peer = User(uid: 'u-priya', name: 'Priya');

TextMessage _text(int id, User sender, String body) => TextMessage(
  id: id,
  text: body,
  sender: sender,
  receiver: sender.uid == _me.uid ? _peer : _me,
  receiverUid: sender.uid == _me.uid ? _peer.uid : _me.uid,
  type: MessageTypeConstants.text,
  receiverType: ReceiverTypeConstants.user,
  category: MessageCategoryConstants.message,
  sentAt: DateTime(2024, 3, 14, 9, 30),
);

final _sent = _text(1, _me, 'See you at five');
final _received = _text(2, _peer, 'Sounds good');

_MessageListBloc _listBloc() {
  final messages = <BaseMessage>[_received, _sent];
  final state = MessageListState(
    status: MessageListStatus.loaded,
    messages: messages,
    loggedInUser: _me,
  );
  final bloc = _MessageListBloc();
  whenListen(bloc, Stream<MessageListState>.value(state), initialState: state);
  when(() => bloc.operationsStream).thenAnswer(
    (_) => Stream<MessageOperation>.fromIterable([
      MessageOperation.set(messages, animated: false),
    ]),
  );
  when(() => bloc.findMessageIndex(any())).thenReturn(null);
  when(
    () => bloc.getReceiptNotifierForMessage(any()),
  ).thenReturn(ValueNotifier(MessageReceiptStatus.read));
  when(
    () => bloc.getThreadReplyCountNotifier(any()),
  ).thenReturn(ValueNotifier<int>(0));
  when(() => bloc.initializeThreadReplyCount(any(), any())).thenAnswer((_) {});
  when(() => bloc.notifyMessageChanged(any())).thenAnswer((_) {});
  return bloc;
}

/// The bubble showing [message]'s text.
Rect _bubbleOf(WidgetTester tester, TextMessage message) => tester.getRect(
  find
      .ancestor(
        of: find.textContaining(message.text, findRichText: true),
        matching: find.byType(CometChatMessageBubble),
      )
      .first,
);

// ─── Notification feed ───────────────────────────────────────────────────────

class _FeedBloc extends MockBloc<NotificationFeedEvent, NotificationFeedState>
    implements NotificationFeedBloc {}

final int _feedAt = DateTime(2024, 3, 14, 12).millisecondsSinceEpoch ~/ 1000;

NotificationFeedItem _item(String id, String category, String text) =>
    NotificationFeedItem(
      id: id,
      category: category,
      content: {
        'version': '1.0',
        'body': [
          {'type': 'text', 'text': text},
        ],
      },
      sentAt: _feedAt,
      sender: 'system',
      receiver: 'u-me',
      receiverType: 'user',
    );

_FeedBloc _feedBloc() {
  final state = NotificationFeedState(
    items: [
      _item('n1', 'billing', 'فاتورتك لشهر مارس جاهزة'),
      _item('n2', 'security', 'تسجيل دخول جديد من جهاز Mac'),
    ],
    categories: const [
      NotificationCategory(id: 'billing', label: 'الفواتير'),
      NotificationCategory(id: 'security', label: 'الأمان'),
    ],
    totalUnreadCount: 2,
    categoryUnreadCounts: const {'billing': 1, 'security': 1},
    screenState: NotificationFeedScreenState.loaded,
    hasMorePages: false,
  );
  final bloc = _FeedBloc();
  whenListen(
    bloc,
    Stream<NotificationFeedState>.value(state),
    initialState: state,
  );
  when(() => bloc.isClosed).thenReturn(false);
  return bloc;
}

// ─── Thread header ───────────────────────────────────────────────────────────

class _ThreadBloc extends MockBloc<ThreadedHeaderEvent, ThreadedHeaderState>
    implements ThreadedHeaderBloc {}

_ThreadBloc _threadBloc(TextMessage parent) {
  final state = ThreadedHeaderState(
    status: ThreadedHeaderStatus.loaded,
    parentMessage: parent,
    replyCount: 3,
    loggedInUser: _me,
    user: _peer,
    threadSubscribed: true,
  );
  final bloc = _ThreadBloc();
  whenListen(
    bloc,
    Stream<ThreadedHeaderState>.value(state),
    initialState: state,
  );
  when(() => bloc.isClosed).thenReturn(false);
  return bloc;
}

void main() {
  setUpAll(() {
    registerFallbackValue(_sent);
    registerFallbackValue(
      const LoadMessages(conversationWith: 'u-priya', conversationType: 'user'),
    );
  });
  setUp(() => CometChatUIKit.loggedInUser = _me);
  // Kit widgets size themselves off the screen (a bubble's maximum width is
  // a share of MediaQuery's width), so the test window is a phone.
  setUp(() {
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view
      ..physicalSize = const Size(375, 812)
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
  });
  tearDown(() => CometChatUIKit.loggedInUser = null);

  group('message list', () {
    testWidgets('the whole chat mirrors: RTL is LTR reflected', (tester) async {
      await expectMirrored(
        tester,
        build: (d) => _arabic(
          d,
          CometChatMessageList(user: _peer, messageListBloc: _listBloc()),
        ),
        frame: find.byKey(_frame),
        settle: () => _frames(tester),
        measure: () => _drawn(tester, CometChatMessageList),
      );
    });

    testWidgets('in RTL a sent message sits on the left (end), a received '
        'one on the right (start)', (tester) async {
      await tester.pumpWidget(
        _arabic(
          TextDirection.rtl,
          CometChatMessageList(user: _peer, messageListBloc: _listBloc()),
        ),
      );
      await _frames(tester);
      final frame = tester.getRect(find.byKey(_frame));
      final sent = _bubbleOf(tester, _sent);
      final received = _bubbleOf(tester, _received);
      expect(sent.center.dx, lessThan(frame.center.dx));
      expect(received.center.dx, greaterThan(frame.center.dx));
      expect(sent.left - frame.left, lessThan(frame.right - sent.right));
      expect(
        frame.right - received.right,
        lessThan(received.left - frame.left),
      );
    });

    testWidgets('leftAligned in RTL puts every bubble on the start (right) '
        'side', (tester) async {
      await tester.pumpWidget(
        _arabic(
          TextDirection.rtl,
          CometChatMessageList(
            user: _peer,
            messageListBloc: _listBloc(),
            alignment: ChatAlignment.leftAligned,
          ),
        ),
      );
      await _frames(tester);
      final frame = tester.getRect(find.byKey(_frame));
      for (final message in [_sent, _received]) {
        expect(
          _bubbleOf(tester, message).center.dx,
          greaterThan(frame.center.dx),
          reason: message.text,
        );
      }
    });
  });

  testWidgets('notification feed: chips and cards mirror', (tester) async {
    await expectMirrored(
      tester,
      build: (d) => _arabic(
        d,
        CometChatNotificationFeed(notificationFeedBloc: _feedBloc()),
      ),
      frame: find.byKey(_frame),
      settle: () => _frames(tester, 4),
      measure: () => rectsOf(
        tester,
        find.descendant(
          of: find.byType(CometChatNotificationFeed),
          matching: find.byType(Text),
        ),
      ),
    );
  });

  group('pinned messages', () {
    setUp(() async => registerFakeMessageStore());
    tearDown(() async => clearFakeMessageStore());

    testWidgets('rows mirror: bubbles and their headers', (tester) async {
      fakeMessagePage = () => [
        _text(201, _peer, 'Door code is 4417')
          ..pinnedAt = DateTime(2024, 3, 15, 18, 45)
          ..pinnedBy = _peer.uid,
        _text(202, _me, 'Standup moves to 9:30')
          ..pinnedAt = DateTime(2024, 3, 15, 18, 45)
          ..pinnedBy = _peer.uid,
      ];
      await expectMirrored(
        tester,
        build: (d) => _arabic(d, CometChatPinnedMessages(user: _peer)),
        frame: find.byKey(_frame),
        settle: () => _frames(tester),
        measure: () => _drawn(tester, CometChatPinnedMessages),
      );
    });
  });

  group('thread header', () {
    for (final (who, sender) in [('incoming', _peer), ('outgoing', _me)]) {
      testWidgets('an $who parent mirrors', (tester) async {
        final parent = _text(7401, sender, 'Shall we move the launch?');
        await expectMirrored(
          tester,
          build: (d) => _arabic(
            d,
            CometChatThreadedHeader(
              parentMessage: parent,
              loggedInUser: _me,
              threadedHeaderBloc: _threadBloc(parent),
            ),
            height: 240,
          ),
          frame: find.byKey(_frame),
          settle: () => _frames(tester),
          measure: () => _drawn(tester, CometChatThreadedHeader),
        );
      });
    }
  });
}
