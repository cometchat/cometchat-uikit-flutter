// FL1.1 (ENG-41272) batch 6: the call bubble and call logs sit on start and
// end sides. Each test renders the piece in LTR and RTL and checks RTL is
// LTR reflected.
//
// The deprecated CometChatIncomingCall is left unchanged (DEPRECATION_POLICY),
// so it has no test here.
//
//   flutter test test/call_ui/calls_rtl_mirror_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../helpers/rtl_mirror.dart';

class _CallLogsBloc extends MockBloc<CallLogsEvent, CallLogsState>
    implements CallLogsBloc {}

class _CallUser extends Fake implements CallUser {
  _CallUser(this.name, this.uid);
  @override
  final String? name;
  @override
  final String? uid;
  @override
  String? get avatar => null;
}

class _CallLog extends Fake implements CallLog {
  @override
  CallEntity? get initiator => _CallUser('Alice', 'u1');
  @override
  CallEntity? get receiver => _CallUser('Bob', 'u2');
  @override
  String? get type => 'audio';
  @override
  String? get status => 'ended';
  @override
  int? get initiatedAt => 1756800000;
  @override
  double? get totalDurationInMinutes => 3;
  @override
  String? get sessionId => 's-1';
}

class _User extends Fake implements User {
  @override
  String get uid => 'u1';
  @override
  String get name => 'Alice';
}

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

/// Every avatar, text, icon and image inside [of], plus the painted box of
/// anything placed by a padding (a skeleton bar has no text of its own).
Iterable<Rect> _pieces(WidgetTester tester, Finder of) => [
  for (final type in [CometChatAvatar, Text, Icon, Image, CircleAvatar])
    ...rectsOf(tester, find.descendant(of: of, matching: find.byType(type))),
  ...rectsOf(
    tester,
    find.descendant(
      of: find.descendant(of: of, matching: find.byType(Padding)),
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
  setUpAll(() => registerFallbackValue(const LoadCallLogs()));

  testWidgets('a call bubble: the icon-to-text gap mirrors', (tester) async {
    final bubble = find.byType(CometChatCallBubble);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: CometChatCallBubble(
            title: 'Voice call',
            buttonText: 'Call back',
            onTap: (_) {},
            icon: const Icon(Icons.call),
          ),
        ),
      ),
      bubble,
    );
  });

  testWidgets('a call log row on its own: the call icon gap mirrors', (
    tester,
  ) async {
    final row = find.byType(CallLogsListItem);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 380,
            child: CallLogsListItem(callLog: _CallLog(), loggedInUser: _User()),
          ),
        ),
      ),
      row,
    );
  });

  testWidgets('the call log loading view mirrors', (tester) async {
    final view = find.byType(CallLogsLoadingView);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Builder(
          builder: (context) => CallLogsLoadingView(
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

  group('CometChatCallLogs', () {
    _CallLogsBloc bloc(CallLogsState state) {
      final b = _CallLogsBloc();
      when(() => b.state).thenReturn(state);
      whenListen(b, Stream.fromIterable([state]), initialState: state);
      return b;
    }

    final logs = find.byType(CometChatCallLogs);

    testWidgets('rows: the call icon gap mirrors', (tester) async {
      final list = [_CallLog()];
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatCallLogs(
            callLogsBloc: bloc(
              CallLogsState(
                status: CallLogsStatus.loaded,
                callLogs: list,
                hasMore: false,
                loggedInUser: _User(),
                groupedEntries: {'Today': list},
              ),
            ),
          ),
        ),
        logs,
      );
    });

    testWidgets('the loading skeleton mirrors', (tester) async {
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatCallLogs(
            callLogsBloc: bloc(
              CallLogsState(
                status: CallLogsStatus.loading,
                loggedInUser: _User(),
              ),
            ),
          ),
        ),
        logs,
        settle: () => tester.pump(),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
