// FL1.1 (ENG-41272) batch 5: Message Information, search, saved messages
// and the reaction list sit on start and end sides. Each test renders the
// screen in LTR and RTL and checks RTL is LTR reflected.
//
//   flutter test test/chat_ui/info_search_saved_rtl_mirror_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../helpers/golden_fake_sdk.dart';
import '../helpers/rtl_mirror.dart';

class _InfoBloc
    extends MockBloc<MessageInformationEvent, MessageInformationState>
    implements MessageInformationBloc {}

class _SearchBloc extends MockBloc<SearchEvent, SearchState>
    implements SearchBloc {}

class _ReactionBloc extends MockBloc<ReactionListEvent, ReactionListState>
    implements ReactionListBloc {}

final _me = User(uid: 'u-me', name: 'Sam Carter');
final _priya = User(uid: 'u-priya', name: 'Priya Raman', status: 'online');
final _marcus = User(uid: 'u-marcus', name: 'Marcus Webb');
final _group = Group(guid: 'g1', name: 'Design Review', type: 'private');
final _at = DateTime(2024, 3, 14, 12);

TextMessage _text({
  int id = 1,
  User? sender,
  AppEntity? receiver,
  String text = 'Minutes are in the drive',
}) {
  final to = receiver ?? _priya;
  return TextMessage(
    id: id,
    text: text,
    sender: sender ?? _me,
    receiver: to,
    receiverUid: to is Group ? to.guid : (to as User).uid,
    type: MessageTypeConstants.text,
    receiverType: to is Group
        ? ReceiverTypeConstants.group
        : ReceiverTypeConstants.user,
    category: MessageCategoryConstants.message,
    sentAt: _at,
    deliveredAt: _at,
    readAt: _at,
  );
}

MessageReceipt _receipt(User from, {required bool read}) => MessageReceipt(
  messageId: 1,
  sender: from,
  receiverType: ReceiverTypeConstants.group,
  receiverId: _group.guid,
  timestamp: _at,
  receiptType: read
      ? MessageReceipt.receiptTypeRead
      : MessageReceipt.receiptTypeDelivered,
  deliveredAt: _at,
  readAt: read ? _at : null,
);

Widget _app(TextDirection d, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Directionality(
    textDirection: d,
    child: Scaffold(body: child),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Every avatar, receipt, text, icon and shimmer circle inside [of].
Iterable<Rect> _pieces(WidgetTester tester, Finder of) => [
  for (final type in [
    CometChatAvatar,
    CometChatReceipt,
    Text,
    Icon,
    CircleAvatar,
    SvgPicture,
  ])
    ...rectsOf(tester, find.descendant(of: of, matching: find.byType(type))),
  // Skeleton bars and other boxes placed by a margin: the painted box inside,
  // since a Container's own rect includes its margin and hides which side
  // the margin is on.
  ...rectsOf(
    tester,
    find.descendant(
      of: find.descendant(
        of: of,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.margin != null,
        ),
      ),
      matching: find.byType(DecoratedBox),
    ),
  ),
];

Future<void> _mirrored(
  WidgetTester tester,
  Widget Function(TextDirection) build,
  Finder frame, {
  Future<void> Function()? settle,
}) => mockNetworkImagesFor(
  () => expectMirrored(
    tester,
    build: build,
    frame: frame,
    settle: settle ?? () => _settle(tester),
    measure: () => _pieces(tester, frame),
  ),
);

void main() {
  setUp(() => CometChatUIKit.loggedInUser = _me);
  tearDown(() => CometChatUIKit.loggedInUser = null);

  group('Message Information', () {
    final sheet = find.byType(CometChatMessageInformation);
    _InfoBloc bloc(MessageInformationState state) {
      final b = _InfoBloc();
      whenListen(
        b,
        Stream<MessageInformationState>.value(state),
        initialState: state,
      );
      return b;
    }

    testWidgets('the title (audit A5) and the read and delivered receipt '
        'gaps mirror', (tester) async {
      final message = _text(receiver: _group);
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatMessageInformation(
            message: message,
            messageInformationBloc: bloc(
              MessageInformationState(
                status: MessageInformationStatus.loaded,
                parentMessage: message,
                receipts: [
                  _receipt(_priya, read: true),
                  _receipt(_marcus, read: false),
                ],
                group: _group,
              ),
            ),
          ),
        ),
        sheet,
      );
    });

    testWidgets('a one-to-one message: the read and delivered rows\' receipt '
        'gaps mirror', (tester) async {
      final message = _text();
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatMessageInformation(
            message: message,
            messageInformationBloc: bloc(
              MessageInformationState(
                status: MessageInformationStatus.loaded,
                parentMessage: message,
                receipts: [
                  MessageReceipt(
                    messageId: 1,
                    sender: _priya,
                    receiverType: ReceiverTypeConstants.user,
                    receiverId: _me.uid,
                    timestamp: _at,
                    receiptType: MessageReceipt.receiptTypeRead,
                    deliveredAt: _at,
                    readAt: _at,
                  ),
                ],
                user: _priya,
              ),
            ),
          ),
        ),
        sheet,
      );
    });

    testWidgets('the loading skeleton mirrors', (tester) async {
      final message = _text(receiver: _group);
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatMessageInformation(
            message: message,
            messageInformationBloc: bloc(
              MessageInformationState(
                status: MessageInformationStatus.loading,
                parentMessage: message,
                group: _group,
              ),
            ),
          ),
        ),
        sheet,
        settle: () => tester.pump(),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('search results: conversation trailing gaps and message row '
      'leading and trailing gaps mirror', (tester) async {
    final conversation = Conversation(
      conversationId: 'user_u-priya',
      conversationType: 'user',
      conversationWith: _priya,
      lastMessage: _text(sender: _priya, receiver: _me),
      unreadMessageCount: 2,
    );
    final state = SearchState(
      searchText: 'drive',
      visibleFilters: const [],
      conversationsStatus: SearchStatus.loaded,
      conversations: [conversation],
      messagesStatus: SearchStatus.loaded,
      messages: [
        _text(id: 2, sender: _priya, receiver: _me),
        MediaMessage(
          id: 3,
          sender: _priya,
          receiver: _me,
          receiverUid: _me.uid,
          type: MessageTypeConstants.file,
          receiverType: ReceiverTypeConstants.user,
          sentAt: _at,
          attachment: Attachment(
            'https://files.invalid/roadmap.pdf',
            'roadmap.pdf',
            'pdf',
            'application/pdf',
            2048,
          ),
        ),
      ],
    );
    final bloc = _SearchBloc();
    whenListen(bloc, const Stream<SearchState>.empty(), initialState: state);
    await _mirrored(
      tester,
      (d) => _app(d, CometChatSearch(searchBloc: bloc, onBack: () {})),
      find.byType(CometChatSearch),
    );
  });

  testWidgets('saved message rows: avatar gap and saved-time gap mirror', (
    tester,
  ) async {
    await registerFakeMessageStore();
    addTearDown(clearFakeMessageStore);
    fakeMessagePage = () => [
      _text(id: 101, sender: _priya, receiver: _me)..savedAt = _at,
      _text(id: 102, sender: _marcus, receiver: _group)..savedAt = _at,
    ];
    await _mirrored(
      tester,
      (d) => _app(d, const CometChatSavedMessages()),
      find.byType(CometChatSavedMessages),
      settle: () async {
        for (var i = 0; i < 10; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
      },
    );
    expect(find.text('Priya Raman'), findsWidgets);
  });

  group('reaction list', () {
    Reaction reaction(String emoji, String uid, String name) => Reaction(
      id: '$uid-$emoji',
      messageId: 1,
      reaction: emoji,
      uid: uid,
      reactedAt: 1700000000,
      reactedBy: User(uid: uid, name: name),
    );
    _ReactionBloc bloc(ReactionListState state) {
      final b = _ReactionBloc();
      whenListen(
        b,
        Stream<ReactionListState>.value(state),
        initialState: state,
      );
      return b;
    }

    final sheet = find.byType(CometChatReactionList);

    testWidgets('the tabs start at the start side (audit A6) and rows '
        'mirror', (tester) async {
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatReactionList(
            message: _text(),
            reactionListBloc: bloc(
              ReactionListLoaded(
                messageReactions: {
                  'all': [
                    reaction('👍', 'u-me', 'Sam'),
                    reaction('🎉', 'u2', 'Bob'),
                  ],
                  '👍': [reaction('👍', 'u-me', 'Sam')],
                  '🎉': [reaction('🎉', 'u2', 'Bob')],
                },
                selectedReaction: 'all',
                totalReactions: 2,
                canFetchMore: false,
              ),
            ),
          ),
        ),
        sheet,
      );
    });

    testWidgets('the loading skeleton mirrors', (tester) async {
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatReactionList(
            message: _text(),
            reactionListBloc: bloc(
              const ReactionListLoading(
                messageReactions: {},
                selectedReaction: 'all',
              ),
            ),
          ),
        ),
        sheet,
        settle: () => tester.pump(),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
