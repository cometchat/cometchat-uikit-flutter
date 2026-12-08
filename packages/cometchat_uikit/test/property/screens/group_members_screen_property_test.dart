/// Properties of the built `CometChatGroupMembers` screen (ENG-57645): no
/// overflow for any generated list, RTL mirror, empty and error states.
///
///   flutter test test/property/screens/
library;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';

import 'support/list_screens.dart';

final Group _group = Group(
  guid: 'property-group',
  name: 'Property group',
  type: GroupTypeConstants.public,
  owner: 'someone-else',
  hasJoined: true,
);

void main() {
  listScreenProperties<GroupMember>(
    ListScreenSubject(
      name: 'CometChatGroupMembers',
      item: genMember,
      loaded: (items) => CometChatGroupMembers(
        group: _group,
        groupMembersBloc: FakeGroupMembersBloc(
          GroupMembersLoaded(
            members: items,
            hasMore: false,
            selectedMembers: const {},
            isLoadingMore: false,
          ),
        ),
      ),
      empty: () => CometChatGroupMembers(
        group: _group,
        groupMembersBloc: FakeGroupMembersBloc(const GroupMembersEmpty()),
      ),
      error: (previous) => CometChatGroupMembers(
        group: _group,
        groupMembersBloc: FakeGroupMembersBloc(
          GroupMembersError(
            message: 'Could not load members',
            previousMembers: previous,
          ),
        ),
      ),
    ),
  );
}
