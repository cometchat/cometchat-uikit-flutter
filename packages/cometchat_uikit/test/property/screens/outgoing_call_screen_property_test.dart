/// Properties of the built `CometChatOutgoingCall` (ENG-57743): no overflow
/// for any generated callee (name of 0 to 200 units, with or without an
/// avatar) on an audio or video call, in every bloc state (ringing,
/// cancelling, accepted, rejected, error), at any width and text scale; and
/// the callee's avatar and the decline button at their mirrored positions
/// under RTL.
///
/// The screen takes a stub bloc (`StubOutgoingCallBloc`): no ringback, no
/// call placed.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/call_fakes.dart';
import 'support/list_screens.dart';

CallCase _gen(Random r) {
  final callee = genCallUser(r, 'property-callee');
  final call = genCall(r, callee, outgoing: true);
  final status = r.pick(OutgoingCallStatus.values);
  final state = OutgoingCallState(
    status: status,
    isCalleeRinging: r.nextBool(),
    errorMessage: status == OutgoingCallStatus.error ? genDisplayName(r) : null,
  );
  return CallCase(
    '${call.type} to ${show(callee.name)}, ${status.name}',
    () => CometChatOutgoingCall(
      call: call,
      user: callee,
      disableSoundForCalls: true,
      bloc: ownBloc(StubOutgoingCallBloc(state, call: call, user: callee)),
    ),
    genWidth(r),
    genTextScale(r),
  );
}

void main() {
  callScreenProperties(
    name: 'CometChatOutgoingCall',
    gen: _gen,
    leading: () => find.descendant(
      of: find.byType(CometChatOutgoingCall),
      matching: find.byType(CometChatAvatar),
    ),
    leadingName: 'callee avatar',
  );
}
