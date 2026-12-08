/// Properties of the built `CometChatNotificationFeed` screen (ENG-57743):
/// no overflow for any generated feed at any width and text scale, RTL
/// mirror of each card, and the empty, loading and error states.
///
/// The screen runs its real bloc over a fake repository
/// ([FakeNotificationFeedBloc]); receipts go to the fake, nothing reaches the
/// SDK. The bloc polls the unread count, so each case closes it.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_screens.dart';
import 'support/screen_fakes.dart';

/// 2026-11-03 09:41 UTC in seconds.
const int _epoch = 1762162860;

const List<String> _categories = ['billing', 'security', 'product'];

/// Feed item [i]: a card whose body is generated text, read or unread, in
/// one of three categories.
NotificationFeedItem _item(Random r, int i) {
  final text = genMessageText(r);
  final category = r.pick(_categories);
  final sentAt = _epoch - i * r.between(60, 86400);
  return NotificationFeedItem(
    id: 'property-feed-$i',
    category: category,
    categoryId: category,
    // A valid card: every element needs an `id`, or the card renderer shows
    // its "Unable to display this message" placeholder instead.
    content: {
      'version': '1.0',
      'body': [
        {'id': 'property-feed-$i-text', 'type': 'text', 'text': text},
      ],
      'fallbackText': text,
    },
    sentAt: sentAt,
    readAt: r.nextBool() ? sentAt + 60 : null,
    sender: 'system',
    receiver: kMe.uid,
    receiverType: ReceiverTypeConstants.user,
  );
}

Widget _screen(RepoPage<NotificationFeedItem> page) =>
    CometChatNotificationFeed(
      notificationFeedBloc: ownBloc(
        FakeNotificationFeedBloc(
          page,
          // Chip labels differ from the card's category text, so the mirror
          // property measures cards only, not the chips.
          categories: [
            for (final c in _categories)
              NotificationCategory(id: c, label: c.toUpperCase()),
          ],
        ),
      ),
    );

/// Product bugs found by these properties, by the Kit line that raises
/// them (see `ListScreenSubject.knownBugs`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/chat_ui/src/notification_feed/widgets/feed_item_card.dart',
    near: '// Category + timestamp row',
    ticket: 'ENG-57771',
  ),
];

void main() {
  listScreenProperties<NotificationFeedItem>(
    ListScreenSubject(
      knownBugs: _known,
      name: 'CometChatNotificationFeed',
      item: _item,
      scaleText: true,
      loaded: (items) => _screen(RepoPage(items)),
      empty: () => _screen(const RepoPage([])),
      loading: () => _screen(const RepoPage.pending()),
      error: (_) => _screen(const RepoPage.failing()),
      // Each card's category label, at the start of its top line.
      leading: () => find.descendant(
        of: find.byType(Scrollable),
        matching: find.byWidgetPredicate(
          (w) => w is Text && _categories.contains(w.data),
        ),
      ),
      leadingName: 'category label',
      edgeOnly: true,
    ),
  );
}
