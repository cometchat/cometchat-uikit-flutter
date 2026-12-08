/// Properties of the built `CometChatConversations` screen (ENG-57645):
/// no overflow for any generated list, RTL mirror, empty and error states.
///
///   flutter test test/property/screens/
library;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';

import 'support/list_screens.dart';

/// Known overflow: the last-message row (receipt + thread arrow + text)
/// overflows by 8 px in RTL at 280 px. Tracked in ENG-59266.
const List<KnownBug> _known = [
  KnownBug(
    'lib/chat_ui/src/conversations/widgets/cometchat_conversation_list_item.dart',
    near: '// When hideThreadIndicator is false, show receipt + arrow',
    ticket: 'ENG-59266',
  ),
];

void main() {
  listScreenProperties<Conversation>(
    ListScreenSubject(
      // The conversation row pads its avatar with EdgeInsets.only(right: 12), so in
      // RTL the gap stays on the right and the avatar sits 12 px too far from
      // the edge. Making it directional (as the rtl-support branch does)
      // makes this property pass.
      mirrorSkip:
          'ENG-41272 conversation row avatar padding is not directional on this base',
      name: 'CometChatConversations',
      knownBugs: _known,
      item: genConversation,
      loaded: (items) => CometChatConversations(
        conversationsBloc: FakeConversationsBloc(
          ConversationsLoaded(conversations: items),
        ),
      ),
      empty: () => CometChatConversations(
        conversationsBloc: FakeConversationsBloc(const ConversationsEmpty()),
      ),
      error: (previous) => CometChatConversations(
        conversationsBloc: FakeConversationsBloc(
          ConversationsError(
            message: 'Could not load conversations',
            previousConversations: previous,
          ),
        ),
      ),
    ),
  );
}
