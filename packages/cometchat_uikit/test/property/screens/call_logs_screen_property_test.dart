/// Properties of the built `CometChatCallLogs` screen, the whole list and
/// not only the row (ENG-57743): no overflow for any generated list at any
/// width and text scale, RTL mirror of each row's avatar, and the empty,
/// loading and error states.
///
///   flutter test test/property/screens/
library;

import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:mocktail/mocktail.dart';

import 'support/call_logs.dart';
import 'support/list_screens.dart';

/// A [CallLogsBloc] pinned to one state: fetches nothing, so the screen
/// never waits on the Calls SDK.
class _FakeCallLogsBloc extends MockBloc<CallLogsEvent, CallLogsState>
    implements CallLogsBloc {
  _FakeCallLogsBloc(CallLogsState state) {
    when(() => this.state).thenReturn(state);
    whenListen(this, Stream.value(state), initialState: state);
  }

  @override
  // ignore: must_call_super
  void add(CallLogsEvent event) {}
}

CometChatCallLogs _screen(CallLogsState state) =>
    CometChatCallLogs(callLogsBloc: _FakeCallLogsBloc(state));

/// Product bugs found by these properties, by the Kit line that raises
/// them (see `ListScreenSubject.knownBugs`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/call_ui/src/call_logs/cometchat_call_logs/cometchat_call_logs.dart',
    near: 'Widget _emptyView(BuildContext context)',
    ticket: 'ENG-57769',
  ),
];

void main() {
  listScreenProperties<CallLog>(
    ListScreenSubject(
      knownBugs: _known,
      name: 'CometChatCallLogs',
      item: genCallLog,
      scaleText: true,
      loaded: (logs) => _screen(
        CallLogsState(
          status: CallLogsStatus.loaded,
          callLogs: logs,
          loggedInUser: kMe,
        ),
      ),
      empty: () => _screen(
        CallLogsState(status: CallLogsStatus.empty, loggedInUser: kMe),
      ),
      loading: () => _screen(
        CallLogsState(status: CallLogsStatus.loading, loggedInUser: kMe),
      ),
      error: (previous) => _screen(
        CallLogsState(
          status: CallLogsStatus.error,
          callLogs: previous ?? const [],
          errorMessage: 'Could not load call logs',
          loggedInUser: kMe,
        ),
      ),
    ),
  );
}
