// FL1.1 (ENG-41272) batch 3: the message header's gaps sit on start and end
// sides, so in RTL the name keeps its gap from the avatar and the trailing
// buttons keep theirs from the edge, mirroring LTR.
//
//   flutter test test/chat_ui/message_header/message_header_rtl_mirror_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../../helpers/rtl_mirror.dart';

class _MockBloc extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {}

final _bob = User(uid: 'u2', name: 'Bob', status: 'online');
final _ai = User(uid: 'ai1', name: 'Assistant', role: 'ai');
final _team = Group(guid: 'g1', name: 'Team', type: 'private', membersCount: 4);

_MockBloc _bloc({User? user, Group? group}) {
  final state = MessageHeaderState(
    status: MessageHeaderStatus.loaded,
    user: user ?? (group == null ? _bob : null),
    group: group,
    memberCount: group == null ? 0 : 4,
  );
  final bloc = _MockBloc();
  whenListen(
    bloc,
    Stream<MessageHeaderState>.value(state),
    initialState: state,
  );
  when(() => bloc.isClosed).thenReturn(false);
  return bloc;
}

Widget _app(TextDirection d, Widget header) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Directionality(
    textDirection: d,
    child: Scaffold(
      body: Align(alignment: Alignment.topCenter, child: header),
    ),
  ),
);

final _header = find.byType(CometChatMessageHeader);

/// Everything the header draws that has a position worth checking: the
/// avatar, the texts and every icon or image (back button, trailing
/// buttons, menu).
Iterable<Rect> _pieces(WidgetTester tester) => [
  ...rectsOf(
    tester,
    find.descendant(of: _header, matching: find.byType(CometChatAvatar)),
  ),
  ...rectsOf(tester, find.descendant(of: _header, matching: find.byType(Text))),
  ...rectsOf(tester, find.descendant(of: _header, matching: find.byType(Icon))),
  ...rectsOf(
    tester,
    find.descendant(of: _header, matching: find.byType(Image)),
  ),
];

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      BaseMessage(id: 1, receiverUid: 'u', type: 'text', receiverType: 'user'),
    );
  });

  tearDown(() => CometChatUIKit.authenticationSettings = null);

  testWidgets('a user header: back button, avatar, name gap, status and '
      'trailing buttons mirror', (tester) async {
    await mockNetworkImagesFor(() async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          CometChatMessageHeader(user: _bob, messageHeaderBloc: _bloc()),
        ),
        settle: () => _settle(tester),
        frame: _header,
        measure: () => _pieces(tester),
      );
    });
  });

  testWidgets('a group header mirrors', (tester) async {
    await mockNetworkImagesFor(() async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          CometChatMessageHeader(
            group: _team,
            messageHeaderBloc: _bloc(group: _team),
          ),
        ),
        settle: () => _settle(tester),
        frame: _header,
        measure: () => _pieces(tester),
      );
    });
  });

  testWidgets('an AI assistant header\'s new-chat and history buttons keep '
      'their end gaps', (tester) async {
    await mockNetworkImagesFor(() async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          CometChatMessageHeader(
            user: _ai,
            messageHeaderBloc: _bloc(user: _ai),
          ),
        ),
        settle: () => _settle(tester),
        frame: _header,
        measure: () => _pieces(tester),
      );
    });
    expect(find.byIcon(Icons.history), findsOneWidget);
  });

  testWidgets('a custom list item with the thread bell: the item\'s start '
      'gap and the bell\'s end gap mirror', (tester) async {
    CometChatUIKit.authenticationSettings =
        (UIKitSettingsBuilder()..enableThreadSubscription = true).build();
    final root = BaseMessage(
      id: 42,
      receiverUid: 'g1',
      type: 'text',
      receiverType: 'group',
    )..threadSubscribed = true;
    await mockNetworkImagesFor(() async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          CometChatMessageHeader(
            group: _team,
            messageHeaderBloc: _bloc(group: _team),
            parentMessage: root,
            hideVoiceCallButton: true,
            hideVideoCallButton: true,
            listItemView: (_, _, _) =>
                const SizedBox(key: Key('item'), width: 80, height: 20),
          ),
        ),
        settle: () => _settle(tester),
        frame: _header,
        measure: () => [
          tester.getRect(find.byKey(const Key('item'))),
          ..._pieces(tester),
        ],
      );
    });
  });

  testWidgets('the shared list item: status dot at the avatar\'s bottom end '
      'corner, default title gap at the start', (tester) async {
    final item = find.byType(CometChatListItem);
    await mockNetworkImagesFor(() async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          const SizedBox(
            width: 360,
            child: CometChatListItem(
              avatarName: 'Alexandra',
              title: 'Alexandra',
              statusIndicatorColor: Color(0xFF09C26F),
            ),
          ),
        ),
        settle: () => _settle(tester),
        frame: item,
        measure: () => [
          tester.getRect(find.text('Alexandra')),
          tester.getRect(
            find.descendant(
              of: item,
              matching: find.byType(CometChatStatusIndicator),
            ),
          ),
          tester.getRect(
            find.descendant(of: item, matching: find.byType(CometChatAvatar)),
          ),
        ],
      );
    });
  });
}
