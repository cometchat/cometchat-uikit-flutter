/// RTL mirror of the call-log row, `CallLogsListItem` (ENG-57646): the avatar
/// and the call button at the end of the row.
///
///   flutter test test/property/rows/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/row_mirror.dart';

/// Fixed so every run of a seed renders the same date.
const int _initiatedAt = 1762162860; // 2026-11-03 09:41 UTC

const _statuses = [
  CallStatusConstants.initiated,
  CallStatusConstants.ongoing,
  CallStatusConstants.rejected,
  CallStatusConstants.cancelled,
  CallStatusConstants.busy,
  CallStatusConstants.unanswered,
  CallStatusConstants.ended,
];

/// A 1:1 call either way, or a group call, of either type, in any status.
CallLog _gen(Random r) {
  final other = CallUser(uid: 'other', name: genDisplayName(r));
  final me = CallUser(uid: kMe.uid, name: kMe.name);
  final group = r.chance(0.25);
  final outgoing = r.nextBool();
  return CallLog(
    sessionId: 'property-session',
    receiverType: group ? 'group' : 'user',
    type: r.pick(const [
      CallTypeConstants.audioCall,
      CallTypeConstants.videoCall,
    ]),
    status: r.pick(_statuses),
    initiatedAt: _initiatedAt,
    initiator: outgoing ? me : other,
    receiver: group
        ? CallGroup(guid: 'property-group', name: genDisplayName(r))
        : (outgoing ? other : me),
  );
}

String _describe(CallLog log) {
  final receiver = log.receiver;
  final outgoing = (log.initiator as CallUser).uid == kMe.uid;
  final other = outgoing ? receiver : log.initiator;
  final peer = receiver is CallGroup
      ? 'group ${show(receiver.name)}'
      : 'with ${show((other as CallUser).name)}';
  return '${log.type} ${log.status} call, $peer, '
      '${outgoing ? 'outgoing' : 'incoming'}';
}

void main() {
  rowMirrorProperty<CallLog>(
    RowSubject(
      name: 'call-log row (CallLogsListItem)',
      gen: _gen,
      describe: _describe,
      build: (log) => CallLogsListItem(callLog: log, loggedInUser: kMe),
      parts: [
        RowPart('avatar', (_) => find.byType(CometChatAvatar)),
        RowPart(
          'call button',
          (_) => find.byType(IconButton),
          anchor: Anchor.end,
        ),
      ],
    ),
  );
}
