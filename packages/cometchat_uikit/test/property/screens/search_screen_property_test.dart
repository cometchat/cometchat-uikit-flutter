/// Properties of the built `CometChatSearch` screen (ENG-57743): no
/// overflow for any generated set of results at any width and text scale,
/// RTL mirror of each result row's avatar, and the empty (no results),
/// loading and error states.
///
/// The screen builds its own requests, so it runs on the property fake SDK
/// ([PropertySdk]): conversation and message fetches answer with the
/// generated results, whatever was typed. Each case types a keyword, as a
/// user does, and waits out the debounce.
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

/// One search hit: a conversation or a message.
class _Hit {
  _Hit.conversation(Conversation this.conversation) : message = null;
  _Hit.message(BaseMessage this.message) : conversation = null;

  final Conversation? conversation;
  final BaseMessage? message;

  @override
  String toString() => conversation != null
      ? 'conversation ${conversation!.conversationId}'
      : describeMessage(message!);
}

/// A conversation or a message hit. Search never returns a deleted message,
/// so a generated deleted message is drawn again.
///
/// The first hit is always a conversation: only conversation rows have an
/// avatar, which the mirror property measures; a message row shows none.
_Hit _hit(Random r, int i) {
  if (i == 0 || r.nextBool()) return _Hit.conversation(genConversation(r, i));
  while (true) {
    final m = genMessage(r, i, group: r.nextBool());
    if (m.deletedAt == null) return _Hit.message(m);
  }
}

Widget _screen({
  required SdkPage<Conversation> conversations,
  required SdkPage<BaseMessage> messages,
}) {
  PropertySdk.conversations = conversations;
  PropertySdk.messages = messages;
  return const CometChatSearch();
}

/// Longer than the bloc's 500 ms debounce.
const Duration _debounce = Duration(milliseconds: 800);

Future<void> _typeKeyword(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField).first, 'a');
  await tester.pump(_debounce);
  await tester.pump(const Duration(milliseconds: 300));
}

/// Product bugs found by these properties, by the Kit line that raises
/// them (see `ListScreenSubject.knownBugs`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/chat_ui/src/search/cometchat_search.dart',
    near: 'Widget _buildEmptyView(SearchState state)',
    ticket: 'ENG-57775',
  ),
  KnownBug(
    'lib/shared_ui/src/clean_architecture/presentation/views/misc/list_item/cometchat_list_item.dart',
    near: 'padding: contentPadding ?? const EdgeInsets.symmetric(horizontal: 0)',
    ticket: 'ENG-57775',
  ),
  KnownBug(
    'lib/chat_ui/src/search/widgets/search_filter_chip.dart',
    near: 'Icon(icon, size: 16, color: icnColor)',
    ticket: 'ENG-57775',
  ),
  KnownBug(
    'lib/shared_ui/src/clean_architecture/presentation/views/misc/message_preview_subtitle.dart',
    near: 'final effectiveIcon = icon ?? _iconFor(context, message);',
    ticket: 'ENG-57773',
  ),
  KnownBug(
    'lib/chat_ui/src/search/cometchat_search.dart',
    near: 'final receipt = _buildConversationReceipt(conversation);',
    ticket: 'ENG-57775',
  ),
  KnownBug(
    'lib/chat_ui/src/search/cometchat_search.dart',
    near: 'Widget _buildErrorView()',
    ticket: 'ENG-57775',
  ),
  KnownBug(
    'lib/chat_ui/src/search/cometchat_search.dart',
    near: 'width: MediaQuery.sizeOf(context).width * 0.4',
    ticket: 'ENG-57775',
  ),
];

void main() {
  group('search', () {
    PropertySdk.use();

    listScreenProperties<_Hit>(
      ListScreenSubject(
        knownBugs: _known,
        name: 'CometChatSearch',
        item: _hit,
        scaleText: true,
        interact: _typeKeyword,
        loaded: (hits) => _screen(
          conversations: SdkPage([
            for (final h in hits)
              if (h.conversation != null) h.conversation!,
          ]),
          messages: SdkPage([
            for (final h in hits)
              if (h.message != null) h.message!,
          ]),
        ),
        empty: () => _screen(
          conversations: const SdkPage([]),
          messages: const SdkPage([]),
        ),
        loading: () => _screen(
          conversations: const SdkPage.pending(),
          messages: const SdkPage.pending(),
        ),
        error: (_) => _screen(
          conversations: const SdkPage.failing(),
          messages: const SdkPage.failing(),
        ),
      ),
    );
  });
}
