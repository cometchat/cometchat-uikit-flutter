// FL1.1 (ENG-41272) batch 4: the conversation, user, group and member lists
// sit on start and end sides. Each test renders a piece in LTR and RTL and
// checks RTL is LTR reflected, so a gap or position still written as left
// or right fails.
//
//   flutter test test/chat_ui/lists_rtl_mirror_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../helpers/fake_sdk_ai.dart';
import '../helpers/rtl_mirror.dart';

// ─── Fakes and blocs ─────────────────────────────────────────────────────────

class _User extends Fake implements User {
  _User(this.name, this.uid);
  @override
  final String name;
  @override
  final String uid;
  @override
  String get status => 'online';
  @override
  String? get avatar => null;
  @override
  String? get role => 'default';
  @override
  String? get link => null;
  @override
  bool? get blockedByMe => false;
  @override
  bool? get hasBlockedMe => false;
  @override
  DateTime? get lastActiveAt => null;
}

class _Group extends Fake implements Group {
  _Group(this.name, this.guid, {this.type = GroupTypeConstants.public});
  @override
  final String name;
  @override
  final String guid;
  @override
  final String type;
  @override
  int get membersCount => 4;
  @override
  String? get icon => null;
  @override
  String get owner => 'u1';
}

class _Conversation extends Fake implements Conversation {
  _Conversation({
    required this.conversationWith,
    this.lastMessage,
    this.unreadMessageCount = 0,
    this.pinnedBy,
  });
  @override
  final AppEntity conversationWith;
  @override
  final BaseMessage? lastMessage;
  @override
  final int unreadMessageCount;
  @override
  final String? pinnedBy;
  @override
  DateTime? get pinnedAt => pinnedBy == null ? null : DateTime(2024, 5, 1);
  @override
  String get conversationId => conversationWith is Group
      ? 'group_${(conversationWith as Group).guid}'
      : 'user_${(conversationWith as User).uid}';
  @override
  String get conversationType => conversationWith is Group ? 'group' : 'user';
}

class _ConversationsBloc
    extends MockBloc<ConversationsEvent, ConversationsState>
    implements ConversationsBloc {
  final _typing = <String, ValueNotifier<List<TypingIndicator>>>{};
  @override
  ValueNotifier<List<TypingIndicator>> getTypingNotifier(String id) =>
      _typing.putIfAbsent(id, () => ValueNotifier(const []));
  @override
  List<TypingIndicator> getTypingIndicators(String conversationId) => const [];
}

class _UsersBloc extends MockBloc<UsersEvent, UsersState> implements UsersBloc {
  final _status = <String, ValueNotifier<String>>{};
  @override
  ValueNotifier<String> getStatusNotifier(String uid) =>
      _status.putIfAbsent(uid, () => ValueNotifier<String>('online'));
  @override
  // ignore: must_call_super
  void add(UsersEvent event) {}
}

class _GroupsBloc extends MockBloc<GroupsEvent, GroupsState>
    implements GroupsBloc {
  @override
  List<Group> getSelectedGroups() => const [];
  @override
  // ignore: must_call_super
  void add(GroupsEvent event) {}
}

class _MembersBloc extends MockBloc<GroupMembersEvent, GroupMembersState>
    implements GroupMembersBloc {}

class _FakeBuildContext extends Fake implements BuildContext {}

final _alice = _User('Alice', 'u1');
final _bob = _User('Bob', 'u2');
final _team = _Group('Team', 'g1', type: GroupTypeConstants.private);

TextMessage _textFrom(User sender, AppEntity receiver) => TextMessage(
  id: 1,
  text: 'Thursday works',
  sender: sender,
  receiver: receiver,
  receiverUid: receiver is Group ? receiver.guid : (receiver as User).uid,
  type: MessageTypeConstants.text,
  receiverType: receiver is Group
      ? ReceiverTypeConstants.group
      : ReceiverTypeConstants.user,
  sentAt: DateTime(2024, 5, 1, 9),
);

MediaMessage _photoFrom(User sender, AppEntity receiver) => MediaMessage(
  id: 2,
  sender: sender,
  receiver: receiver,
  receiverUid: receiver is Group ? receiver.guid : (receiver as User).uid,
  type: MessageTypeConstants.image,
  receiverType: receiver is Group
      ? ReceiverTypeConstants.group
      : ReceiverTypeConstants.user,
  sentAt: DateTime(2024, 5, 1, 9),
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

/// Every avatar, status dot, text, icon and checkbox inside [of].
Iterable<Rect> _pieces(WidgetTester tester, Finder of) => [
  for (final type in [
    CometChatAvatar,
    CometChatStatusIndicator,
    Text,
    RichText,
    Icon,
    Checkbox,
    CircleAvatar,
  ])
    ...rectsOf(tester, find.descendant(of: of, matching: find.byType(type))),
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
  setUpAll(() {
    registerFallbackValue(const ClearConversationSelection());
    registerFallbackValue(
      GroupMember(uid: 'x', name: 'x', scope: GroupMemberScope.participant),
    );
    registerFallbackValue(_team);
    registerFallbackValue(_FakeBuildContext());
    registerFallbackValue(CometChatColorPalette());
    registerFallbackValue(CometChatTypography());
    registerFallbackValue(CometChatSpacing());
  });

  // ─── Conversations ─────────────────────────────────────────────────────────

  group('a conversation row', () {
    final row = find.byType(CometChatConversationListItem);
    Widget item(
      TextDirection d,
      Conversation conversation, {
      SelectionMode selection = SelectionMode.none,
    }) => _app(
      d,
      Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 380,
          child: CometChatConversationListItem(
            conversation: conversation,
            onItemClick: (_) {},
            selectionMode: selection,
          ),
        ),
      ),
    );

    testWidgets('online user, unread and pinned: avatar gap, status dot, '
        'date, pin and badge mirror (audit A1)', (tester) async {
      await _mirrored(
        tester,
        (d) => item(
          d,
          _Conversation(
            conversationWith: _bob,
            lastMessage: _textFrom(_bob, _alice),
            unreadMessageCount: 3,
            pinnedBy: 'u1',
          ),
        ),
        row,
      );
    });

    testWidgets('selection mode: the checkbox and its gaps mirror', (
      tester,
    ) async {
      await _mirrored(
        tester,
        (d) => item(
          d,
          _Conversation(
            conversationWith: _bob,
            lastMessage: _textFrom(_bob, _alice),
          ),
          selection: SelectionMode.multiple,
        ),
        row,
      );
    });

    testWidgets('a deleted last message: icon gap mirrors', (tester) async {
      final deleted = _textFrom(_bob, _alice)
        ..deletedBy = 'u2'
        ..deletedAt = DateTime(2024, 5, 1, 10);
      await _mirrored(
        tester,
        (d) => item(
          d,
          _Conversation(conversationWith: _bob, lastMessage: deleted),
        ),
        row,
      );
    });

    testWidgets('a group photo from someone else: sender prefix, icon and '
        'text gaps mirror', (tester) async {
      await _mirrored(
        tester,
        (d) => item(
          d,
          _Conversation(
            conversationWith: _team,
            lastMessage: _photoFrom(_bob, _team),
          ),
        ),
        row,
      );
    });

    testWidgets('a one-to-one photo: icon and text gap mirrors', (
      tester,
    ) async {
      await _mirrored(
        tester,
        (d) => item(
          d,
          _Conversation(
            conversationWith: _bob,
            lastMessage: _photoFrom(_bob, _alice),
          ),
        ),
        row,
      );
    });
  });

  testWidgets('the conversations loading skeleton mirrors', (tester) async {
    final view = find.byType(ConversationsLoadingView);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Builder(
          builder: (context) => ConversationsLoadingView(
            colorPalette: CometChatThemeHelper.getColorPalette(context),
            spacing: CometChatThemeHelper.getSpacing(context),
            typography: CometChatThemeHelper.getTypography(context),
          ),
        ),
      ),
      view,
      settle: () => tester.pump(),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the trailing view: date and pinned glyph mirror', (
    tester,
  ) async {
    final view = find.byType(ConversationsTrailingView);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 200,
            child: Builder(
              builder: (context) => ConversationsTrailingView(
                conversation: _Conversation(
                  conversationWith: _bob,
                  lastMessage: _textFrom(_bob, _alice),
                  unreadMessageCount: 2,
                  pinnedBy: 'u1',
                ),
                style: const CometChatConversationsStyle(),
                datesStyle: const CometChatDateStyle(),
                colorPalette: CometChatThemeHelper.getColorPalette(context),
                spacing: CometChatThemeHelper.getSpacing(context),
                typography: CometChatThemeHelper.getTypography(context),
              ),
            ),
          ),
        ),
      ),
      view,
    );
  });

  testWidgets('the subtitle view: the receipt gap mirrors', (tester) async {
    CometChatUIKit.loggedInUser = _alice;
    addTearDown(() => CometChatUIKit.loggedInUser = null);
    final view = find.byType(ConversationsSubtitleView);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 300,
            child: Builder(
              builder: (context) => ConversationsSubtitleView(
                conversation: _Conversation(
                  conversationWith: _bob,
                  lastMessage: _textFrom(_alice, _bob),
                ),
                style: const CometChatConversationsStyle(),
                receiptStyle: CometChatMessageReceiptStyle(),
                typingStyle: const CometChatTypingIndicatorStyle(),
                colorPalette: CometChatThemeHelper.getColorPalette(context),
                spacing: CometChatThemeHelper.getSpacing(context),
                typography: CometChatThemeHelper.getTypography(context),
                textFormatters: const <CometChatTextFormatter>[],
              ),
            ),
          ),
        ),
      ),
      view,
    );
  });

  testWidgets('the long-press menu opens inside the row on the end side', (
    tester,
  ) async {
    final bloc = _ConversationsBloc();
    final state = ConversationsLoaded(
      conversations: [
        _Conversation(
          conversationWith: _bob,
          lastMessage: _textFrom(_bob, _alice),
        ),
      ],
      hasMore: false,
    );
    when(() => bloc.state).thenReturn(state);
    whenListen(bloc, Stream.fromIterable([state]), initialState: state);
    final menu = find.byType(MenuItemButton);
    await mockNetworkImagesFor(
      () => expectMirrored(
        tester,
        build: (d) => _app(d, CometChatConversations(conversationsBloc: bloc)),
        frame: find.byType(Scaffold).first,
        settle: () async {
          await _settle(tester);
          await tester.longPress(find.text('Bob'));
          await tester.pumpAndSettle();
        },
        measure: () => rectsOf(tester, menu),
      ),
    );
  });

  // ─── Groups ────────────────────────────────────────────────────────────────

  group('a group row', () {
    final row = find.byType(CometChatGroupListItem);
    Widget item(
      TextDirection d, {
      SelectionMode selection = SelectionMode.none,
      Widget? Function(Group)? leadingView,
      Widget? Function(Group)? trailingView,
    }) => _app(
      d,
      Align(
        alignment: Alignment.topCenter,
        child: SizedBox(
          width: 380,
          child: CometChatGroupListItem(
            group: _team,
            onItemClick: (_) {},
            selectionMode: selection,
            leadingView: leadingView,
            trailingView: trailingView,
          ),
        ),
      ),
    );

    testWidgets('a private group: avatar gap and type badge mirror (A1)', (
      tester,
    ) async {
      await _mirrored(tester, (d) => item(d), row);
    });

    testWidgets('selection mode: the checkbox gaps mirror', (tester) async {
      await _mirrored(
        tester,
        (d) => item(d, selection: SelectionMode.multiple),
        row,
      );
    });

    testWidgets('custom leading and trailing views keep their gaps', (
      tester,
    ) async {
      await _mirrored(
        tester,
        (d) => item(
          d,
          leadingView: (_) => const Icon(Icons.star),
          trailingView: (_) => const Icon(Icons.chevron_right),
        ),
        row,
      );
    });
  });

  testWidgets('the groups loading skeleton mirrors', (tester) async {
    final bloc = _GroupsBloc();
    const state = GroupsLoading();
    when(() => bloc.state).thenReturn(state);
    whenListen(bloc, Stream<GroupsState>.value(state), initialState: state);
    await _mirrored(
      tester,
      (d) => _app(d, CometChatGroups(groupsBloc: bloc)),
      find.byType(CometChatGroups),
      settle: () => tester.pump(),
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  // ─── Users ─────────────────────────────────────────────────────────────────

  group('the users list', () {
    _UsersBloc bloc(UsersState state) {
      final b = _UsersBloc();
      when(() => b.state).thenReturn(state);
      whenListen(b, Stream<UsersState>.value(state), initialState: state);
      return b;
    }

    testWidgets('rows mirror, with and without the selection checkbox', (
      tester,
    ) async {
      for (final mode in [SelectionMode.none, SelectionMode.multiple]) {
        await _mirrored(
          tester,
          (d) => _app(
            d,
            CometChatUsers(
              usersBloc: bloc(UsersLoaded(users: [_alice, _bob])),
              selectionMode: mode,
            ),
          ),
          find.byType(CometChatUsers),
        );
      }
    });

    testWidgets('the loading skeleton mirrors', (tester) async {
      await _mirrored(
        tester,
        (d) => _app(d, CometChatUsers(usersBloc: bloc(const UsersLoading()))),
        find.byType(CometChatUsers),
        settle: () => tester.pump(),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  // ─── Group members ─────────────────────────────────────────────────────────

  group('the group members list', () {
    final members = [
      GroupMember(uid: 'u1', name: 'Alice', scope: GroupMemberScope.owner),
      GroupMember(uid: 'u2', name: 'Bob', scope: GroupMemberScope.participant),
    ];
    _MembersBloc bloc(GroupMembersState state) {
      final b = _MembersBloc();
      whenListen(
        b,
        Stream<GroupMembersState>.value(state),
        initialState: state,
      );
      when(() => b.loggedInUser).thenReturn(User(uid: 'me', name: 'Me'));
      when(() => b.getSelectedList()).thenReturn(const []);
      when(
        () => b.getDefaultOptions(any(), any(), any(), any(), any()),
      ).thenReturn(<CometChatGroupMemberOption>[]);
      return b;
    }

    testWidgets('rows mirror, with and without a selection (the row\'s start '
        'gap drops when one is selected)', (tester) async {
      for (final selected in [
        <String>{},
        {'u2'},
      ]) {
        await _mirrored(
          tester,
          (d) => _app(
            d,
            CometChatGroupMembers(
              group: _team,
              selectionMode: selected.isEmpty
                  ? SelectionMode.none
                  : SelectionMode.multiple,
              groupMembersBloc: bloc(
                GroupMembersLoaded(
                  members: members,
                  hasMore: false,
                  selectedMembers: selected,
                ),
              ),
            ),
          ),
          find.byType(CometChatGroupMembers),
        );
      }
    });

    testWidgets('the loading skeleton mirrors', (tester) async {
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatGroupMembers(
            group: _team,
            groupMembersBloc: bloc(const GroupMembersLoading()),
          ),
        ),
        find.byType(CometChatGroupMembers),
        settle: () => tester.pump(),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('the change-scope sheet\'s buttons keep their gap', (
    tester,
  ) async {
    final sheet = find.byType(CometChatChangeScope);
    await mockNetworkImagesFor(
      () => expectMirrored(
        tester,
        build: (d) => _app(
          d,
          CometChatChangeScope(
            group: Group(guid: 'g1', name: 'Team', type: 'public'),
            member: GroupMember(
              uid: 'u2',
              name: 'Bob',
              scope: GroupMemberScope.participant,
            ),
          ),
        ),
        frame: find.byType(Scaffold),
        settle: () => _settle(tester),
        measure: () => rectsOf(
          tester,
          find.descendant(of: sheet, matching: find.byType(TextButton)),
        ),
      ),
    );
  });

  // ─── AI ────────────────────────────────────────────────────────────────────

  testWidgets('AI conversation starters sit at the start', (tester) async {
    await registerFakeAiBackend();
    addTearDown(clearFakeAiBackend);
    fakeConversationStarters = (_, _) => const ['How are you?'];
    final view = find.byType(CometChatAIConversationStarterView);
    await mockNetworkImagesFor(
      () => expectMirrored(
        tester,
        build: (d) => _app(
          d,
          CometChatAIConversationStarterView(
            user: User(uid: 'u1', name: 'A'),
          ),
        ),
        frame: view,
        settle: () => tester.pumpAndSettle(),
        measure: () => [tester.getRect(find.text('How are you?'))],
      ),
    );
  });
}
