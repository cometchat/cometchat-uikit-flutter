/// Properties of the built `CometChatIncomingCall` (ENG-57743): no overflow
/// for any generated caller (name of 0 to 200 units, with or without an
/// avatar) on an audio or video call, in every bloc state (ringing,
/// accepting, rejecting, accepted, rejected, cancelled, error, and disabled),
/// at any width and text scale; and the caller's avatar at its mirrored
/// position under RTL.
///
/// The screen takes a stub bloc (`StubIncomingCallBloc`): no ringtone,
/// nothing answered.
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
  final caller = genCallUser(r, 'property-caller');
  final call = genCall(r, caller, outgoing: false);
  final status = r.pick(IncomingCallStatus.values);
  final state = IncomingCallState(
    status: status,
    isDisabled: r.chance(0.2),
    errorMessage: status == IncomingCallStatus.error ? genDisplayName(r) : null,
  );
  return CallCase(
    '${call.type} from ${show(caller.name)}, ${status.name}'
    '${state.isDisabled ? ', disabled' : ''}',
    () => CometChatIncomingCall(
      call: call,
      user: caller,
      disableSoundForCalls: true,
      incomingCallBloc: ownBloc(
        StubIncomingCallBloc(state, call: call, user: caller),
      ),
    ),
    genWidth(r),
    genTextScale(r),
  );
}

/// Product bugs found by these properties, by the Kit line that raises them
/// (see `expectNoErrors`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/call_ui/src/incoming_call/cometchat_incoming_call.dart',
    near: 'Widget _getSubTitleView(',
    ticket: 'ENG-57799',
  ),
];

void main() {
  callScreenProperties(
    name: 'CometChatIncomingCall',
    gen: _gen,
    leading: () => find.descendant(
      of: find.byType(CometChatIncomingCall),
      matching: find.byType(CometChatAvatar),
    ),
    leadingName: 'caller avatar',
    known: _known,
  );
}
