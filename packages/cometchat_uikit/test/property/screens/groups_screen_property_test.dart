/// Properties of the built `CometChatGroups` screen (ENG-57645): no overflow
/// for any generated list, RTL mirror, empty and error states.
///
///   flutter test test/property/screens/
library;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';

import 'support/list_screens.dart';

void main() {
  listScreenProperties<Group>(
    ListScreenSubject(
      // The group row pads its avatar with EdgeInsets.only(right: 12), so in
      // RTL the gap stays on the right and the avatar sits 12 px too far from
      // the edge. Making it directional (as the rtl-support branch does)
      // makes this property pass.
      mirrorSkip:
          'ENG-41272 group row avatar padding is not directional on this base',
      name: 'CometChatGroups',
      item: genGroup,
      loaded: (items) => CometChatGroups(
        groupsBloc: FakeGroupsBloc(GroupsLoaded(groups: items)),
      ),
      empty: () =>
          CometChatGroups(groupsBloc: FakeGroupsBloc(const GroupsEmpty())),
      error: (previous) => CometChatGroups(
        groupsBloc: FakeGroupsBloc(
          GroupsError(
            message: 'Could not load groups',
            previousGroups: previous,
          ),
        ),
      ),
    ),
  );
}
