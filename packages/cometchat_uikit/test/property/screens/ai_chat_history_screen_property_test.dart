/// Properties of the built `CometChatAIAssistantChatHistory` screen
/// (ENG-57743): no overflow for any generated history at any width and text
/// scale, RTL mirror of each row's text, and the empty, loading and error
/// states.
///
/// The screen runs its real bloc over a fake repository
/// ([FakeAIAssistantChatHistoryBloc]); nothing reaches the SDK.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_screens.dart';
import 'support/screen_fakes.dart';

final User _assistant = User(
  uid: 'property-assistant',
  name: 'Assistant',
  role: '@agentic',
);

/// 2026-11-03 09:41 UTC, so every run of a seed renders the same dates.
final DateTime _base = DateTime.utc(2026, 11, 3, 9, 41);

/// Question [i] the user asked the assistant: generated text, sent up to two
/// days before the previous one so a history crosses date separators.
BaseMessage _question(Random r, int i) => TextMessage(
  id: 7000 + i,
  text: genMessageText(r),
  sender: kMe,
  receiverUid: _assistant.uid,
  receiverType: ReceiverTypeConstants.user,
  type: MessageTypeConstants.text,
  category: MessageCategoryConstants.message,
  conversationId: '${_assistant.uid}_user_${kMe.uid}',
  sentAt: _base.subtract(Duration(minutes: i * r.between(1, 2880))),
);

Widget _screen(RepoPage<BaseMessage> page) => CometChatAIAssistantChatHistory(
  user: _assistant,
  aiAssistantChatHistoryBloc: ownBloc(
    FakeAIAssistantChatHistoryBloc(page, user: _assistant),
  ),
);

/// Product bugs found by these properties, by the Kit line that raises
/// them (see `ListScreenSubject.knownBugs`).
const List<KnownBug> _known = [
  KnownBug(
    'lib/chat_ui/src/ai_assistant_chat_history/widgets/cometchat_ai_assistant_chat_history.dart',
    near: 'onTap: widget.onNewChatButtonClicked',
    ticket: 'ENG-57770',
  ),
];

void main() {
  listScreenProperties<BaseMessage>(
    ListScreenSubject(
      knownBugs: _known,
      name: 'CometChatAIAssistantChatHistory',
      item: _question,
      scaleText: true,
      loaded: (items) => _screen(RepoPage(items)),
      empty: () => _screen(const RepoPage([])),
      loading: () => _screen(const RepoPage.pending()),
      error: (_) => _screen(const RepoPage.failing()),
      // Each row is its question's text, laid out from the start edge.
      leading: () => find.descendant(
        of: find.byType(ListView),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Text &&
              w.data != null &&
              w.data!.isNotEmpty &&
              w.maxLines == 1,
        ),
      ),
      leadingName: 'question',
      edgeOnly: true,
    ),
  );
}
