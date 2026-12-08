/// The generated call logs the Call Logs screen property (ENG-57743) is
/// fed.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';

import 'list_screens.dart';

// ---------------------------------------------------------------------------
// Call logs
// ---------------------------------------------------------------------------

const List<String> _callStatuses = [
  CallStatusConstants.initiated,
  CallStatusConstants.ongoing,
  CallStatusConstants.rejected,
  CallStatusConstants.cancelled,
  CallStatusConstants.busy,
  CallStatusConstants.unanswered,
  CallStatusConstants.ended,
];

/// 2026-11-03 09:41 UTC: fixed so every run of a seed renders the same dates.
const int _callEpoch = 1762162860;

/// Call log [i]: a 1:1 call either way, or a group call, of either type, in
/// any status, up to three days before the one before it, so a list crosses
/// date separators.
CallLog genCallLog(Random r, int i) {
  final other = CallUser(uid: 'other$i', name: genDisplayName(r));
  final me = CallUser(uid: kMe.uid, name: kMe.name);
  final group = r.chance(0.25);
  final outgoing = r.nextBool();
  final initiatedAt = _callEpoch - i * r.between(60, 3 * 86400);
  return CallLog(
    sessionId: 'property-session-$i',
    receiverType: group ? 'group' : 'user',
    type: r.pick(const [
      CallTypeConstants.audioCall,
      CallTypeConstants.videoCall,
    ]),
    status: r.pick(_callStatuses),
    initiatedAt: initiatedAt,
    endedAt: initiatedAt + r.between(0, 7200),
    totalDurationInMinutes: r.between(0, 120).toDouble(),
    totalParticipants: r.between(2, 50),
    initiator: outgoing ? me : other,
    receiver: group
        ? CallGroup(guid: 'property-group-$i', name: genDisplayName(r))
        : (outgoing ? other : me),
  );
}
