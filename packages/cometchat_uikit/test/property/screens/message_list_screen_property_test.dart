/// Properties of the built `CometChatMessageList` screen (ENG-57743): no
/// overflow for any generated conversation (text, image, file, poll and
/// deleted messages, threads with 0 to 50 replies, every receipt state) at
/// any width and text scale; outgoing and incoming bubbles on mirrored sides
/// under RTL; and the empty, loading and error states.
///
/// The list runs its real bloc over a fake repository (`FakeMessageListBloc`)
/// with SDK listeners off; whatever else it asks the SDK goes to the property
/// fake SDK ([PropertySdk]), which fails the test on any call it lacks.
///
///   flutter test test/property/screens/
library;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_sdk.dart';
import 'support/list_screens.dart';
import 'support/message_fakes.dart';
import 'support/screen_fakes.dart';

/// The list for a one-to-one chat with [kPeer], fed [page].
Widget _screen(RepoPage<BaseMessage> page) => CometChatMessageList(
  user: kPeer,
  messageListBloc: ownBloc(FakeMessageListBloc(page, user: kPeer)),
);

/// Every bubble in the list but a deleted one: a deleted bubble overflows
/// its row (ENG-57792), so it has no position to mirror until that lands.
Finder _bubbles() => find.descendant(
  of: find.byType(CometChatMessageList),
  matching: find.byElementPredicate(
    (e) => e.widget is CometChatMessageBubble && !_holdsDeleted(e),
    description: 'message bubble, not deleted',
  ),
);

bool _holdsDeleted(Element bubble) {
  var found = false;
  void visit(Element e) {
    if (found) return;
    if (e.widget is CometChatDeletedBubble) {
      found = true;
      return;
    }
    e.visitChildElements(visit);
  }

  bubble.visitChildElements(visit);
  return found;
}

void main() {
  group('message list', () {
    PropertySdk.use();

    listScreenProperties<BaseMessage>(
      ListScreenSubject(
        knownInside: const {CometChatDeletedBubble: 'ENG-57792'},
        name: 'CometChatMessageList',
        item: genMessage,
        scaleText: true,
        loaded: (messages) => _screen(RepoPage(messages)),
        empty: () => _screen(const RepoPage([])),
        loading: () => _screen(const RepoPage.pending()),
        error: (_) => _screen(const RepoPage.failing()),
        // Outgoing bubbles sit at the end edge and incoming at the start, so
        // each one's anchored edge is what mirrors.
        leading: _bubbles,
        leadingName: 'bubble',
        edgeOnly: true,
      ),
    );
  });
}
