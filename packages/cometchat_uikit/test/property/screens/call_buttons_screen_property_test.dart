/// Properties of the built `CometChatCallButtons` (ENG-57743), shown at the
/// end of a header row beside a generated name: no overflow for a 1:1 or
/// group chat, in every bloc state (ready, disabled, call in progress, error)
/// and with either button hidden, at any width and text scale; and the
/// buttons on their mirrored side under RTL.
///
/// The buttons take a stub bloc (`StubCallButtonsBloc`) that places no call.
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
  final group = r.chance(0.3);
  final user = group ? null : genCallUser(r, 'property-callee');
  final g = group ? genCallGroup(r) : null;
  final title = user?.name ?? g!.name;
  final state = r.pick([
    const CallButtonsState(),
    const CallButtonsState(isDisabled: true),
    const CallButtonsState(isDisabled: true, isCallInProgress: true),
    CallButtonsState(errorMessage: genDisplayName(r)),
  ]);
  // Never both: a header with no call button has nothing to check.
  final hide = r.pick(const ['none', 'none', 'voice', 'video']);
  return CallCase(
    '${group ? 'group' : '1:1'} ${show(title)}, $state, hide: $hide',
    () => Row(
      children: [
        Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
        CometChatCallButtons(
          user: user,
          group: g,
          hideVoiceCallButton: hide == 'voice',
          hideVideoCallButton: hide == 'video',
          callButtonsBloc: ownBloc(
            StubCallButtonsBloc(state, user: user, group: g),
          ),
        ),
      ],
    ),
    genWidth(r),
    genTextScale(r),
  );
}

void main() {
  callScreenProperties(
    name: 'CometChatCallButtons',
    gen: _gen,
    leading: () => find.descendant(
      of: find.byType(CometChatCallButtons),
      matching: find.byType(IconButton),
    ),
    leadingName: 'call buttons',
  );
}
