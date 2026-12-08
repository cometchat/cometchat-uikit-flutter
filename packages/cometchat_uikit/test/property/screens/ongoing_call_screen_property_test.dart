/// Properties of the built `CometChatOngoingCall` (ENG-57743), kit chrome
/// only: the screen hosts the Calls SDK's native call view, which cannot
/// render without the backend, so a stub bloc (`StubOngoingCallBloc`) holds
/// the screen in its own states around that view, as ENG-57650 did on
/// device. No overflow and no exception in the Connecting state (loading,
/// active or ending before the view arrives) and the error state with any
/// generated message, at any width and text scale; and the screen's text
/// centred on the same line in both directions.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/call_fakes.dart';
import 'support/list_screens.dart';

CallCase _gen(Random r) {
  // Every status but one with the native view: the stub never has one, so
  // all but error show the Kit's "Connecting" screen.
  final status = r.pick(OngoingCallStatus.values);
  final error = status == OngoingCallStatus.error;
  final message = error && r.chance(0.8) ? genDisplayName(r) : null;
  final state = OngoingCallState(status: status, errorMessage: message);
  return CallCase(
    '${status.name}${error ? ', message ${show(message)}' : ''}',
    () => CometChatOngoingCall(
      sessionSettingsBuilder: SessionSettingsBuilder(),
      sessionId: 'property-session',
      bloc: ownBloc(StubOngoingCallBloc(state)),
    ),
    genWidth(r),
    genTextScale(r),
  );
}

void main() {
  callScreenProperties(
    name: 'CometChatOngoingCall',
    gen: _gen,
    leading: () => find.descendant(
      of: find.byType(CometChatOngoingCall),
      matching: find.byType(Text),
    ),
    leadingName: 'status text',
    // "Connecting" is translated, so its width differs by locale; a
    // centred text has its centre, not its edges, to keep.
    centre: true,
  );
}
