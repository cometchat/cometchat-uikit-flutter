/// Properties of the built `CometChatSavedMessages` screen (ENG-57743): no
/// overflow for any generated set of saved messages at any width and text
/// scale, RTL mirror of each row's avatar, and the empty, loading and error
/// states.
///
/// The screen takes no bloc: it fetches through `MessagesRequest`, which the
/// property fake SDK answers ([PropertySdk]).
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

/// Saved message [i]: any generated message, one-to-one or in a group.
BaseMessage _saved(Random r, int i) =>
    genMessage(r, i, group: r.nextBool())
      ..savedAt = DateTime.utc(2026, 11, 3).add(Duration(hours: i));

Widget _screen(SdkPage<BaseMessage> page) {
  PropertySdk.messages = page;
  return const CometChatSavedMessages();
}

/// Product bugs found by these properties, by the Kit line that raises
/// them (see `ListScreenSubject.knownBugs`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/shared_ui/src/clean_architecture/presentation/views/misc/message_preview_subtitle.dart',
    near: 'final effectiveIcon = icon ?? _iconFor(context, message);',
    ticket: 'ENG-57773',
  ),
  KnownBug(
    'lib/chat_ui/src/saved_messages/cometchat_saved_messages.dart',
    near: 'onLongPress: widget.hideUnsaveOption != true',
    ticket: 'ENG-57774',
  ),
];

void main() {
  group('saved messages', () {
    PropertySdk.use();

    listScreenProperties<BaseMessage>(
      ListScreenSubject(
        knownBugs: _known,
        name: 'CometChatSavedMessages',
        item: _saved,
        scaleText: true,
        // The row pads its avatar with EdgeInsets.only(right: 12)
        // (cometchat_saved_messages.dart), so in RTL the gap stays on the
        // right and the avatar sits 12 px off its mirror.
        mirrorSkip:
            'ENG-41272 saved-messages row avatar padding is not directional',
        loaded: (saved) => _screen(SdkPage(saved)),
        empty: () => _screen(const SdkPage([])),
        loading: () => _screen(const SdkPage.pending()),
        error: (_) => _screen(const SdkPage.failing()),
      ),
    );
  });
}
