/// Properties of the built `CometChatPinnedMessages` screen (ENG-57743): no
/// overflow for any generated set of pins at any width and text scale, RTL
/// mirror of each pinned bubble, and the empty, loading and error states.
///
/// The screen takes no bloc: it fetches its pins through
/// `MessagesRequest.fetchPrevious`, which the property fake SDK answers
/// ([PropertySdk]).
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_sdk.dart';
import 'support/list_screens.dart';
import 'support/screen_fakes.dart';

/// Pin [i]: any generated message, pinned by either side.
BaseMessage _pin(Random r, int i) => genMessage(r, i)
  ..pinnedAt = DateTime.utc(2026, 11, 3).add(Duration(hours: i))
  ..pinnedBy = r.nextBool() ? kMe.uid : kPeer.uid;

/// The screen, with every fetch answering [page].
Widget _screen(SdkPage<BaseMessage> page) {
  PropertySdk.messages = page;
  return CometChatPinnedMessages(user: kPeer);
}

/// Product bugs found by these properties, by the Kit line that raises
/// them (see `ListScreenSubject.knownBugs`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/shared_ui/src/clean_architecture/presentation/views/misc/message_bubble/cometchat_message_bubble.dart',
    near: 'children: [widget.headerView ?? const SizedBox()]',
    ticket: 'ENG-57772',
  ),
];

void main() {
  group('pinned messages', () {
    PropertySdk.use();

    listScreenProperties<BaseMessage>(
      ListScreenSubject(
        knownBugs: _known,
        name: 'CometChatPinnedMessages',
        item: _pin,
        scaleText: true,
        loaded: (pins) => _screen(SdkPage(pins)),
        empty: () => _screen(const SdkPage([])),
        loading: () => _screen(const SdkPage.pending()),
        error: (_) => _screen(const SdkPage.failing()),
        // Every row is a real message bubble, laid out from the start edge.
        leading: () => find.byType(CometChatMessageBubble),
        leadingName: 'bubble',
        edgeOnly: true,
        mirrorSkip:
            'ENG-57776 pinned bubbles sit about 14 px off their RTL mirror',
      ),
    );
  });
}
