/// RTL mirror of the group-member row, as `CometChatGroupMembers` builds it
/// (ENG-57646): the avatar and the scope badge.
///
///   flutter test test/property/rows/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/row_mirror.dart';

/// One member of a group they may own.
class _MemberRow {
  _MemberRow(this.member, this.group);

  final GroupMember member;
  final Group group;

  @override
  String toString() =>
      'member: ${show(member.name)} (${member.scope}), '
      'owner: ${group.owner == member.uid}';
}

_MemberRow _gen(Random r) {
  final member = genMember(r, 0);
  return _MemberRow(
    member,
    Group(
      guid: 'property-group',
      name: 'Property group',
      type: GroupTypeConstants.public,
      // The owner gets their own badge whatever their scope says.
      owner: r.chance(0.25) ? member.uid : 'someone-else',
      hasJoined: true,
    ),
  );
}

/// The member row's trailing view: the scope badge (nothing for a plain
/// participant, which [measureParts] then treats as not shown).
Finder _scopeBadge(WidgetTester tester) {
  final item = find.byType(CometChatListItem);
  if (item.evaluate().isEmpty) return find.byType(CometChatListItem);
  final tail = tester.widget<CometChatListItem>(item.first).tailView;
  return tail == null ? find.byType(CometChatListItem) : find.byWidget(tail);
}

void main() {
  rowMirrorProperty<_MemberRow>(
    RowSubject(
      name: 'group-member row (CometChatGroupMembers)',
      gen: _gen,
      build: (row) => CometChatGroupMembers(
        group: row.group,
        groupMembersBloc: FakeGroupMembersBloc(
          GroupMembersLoaded(
            members: [row.member],
            hasMore: false,
            selectedMembers: const {},
            isLoadingMore: false,
          ),
        ),
      ),
      parts: [
        RowPart(
          'avatar',
          (_) => find.descendant(
            of: find.byType(CometChatListItem),
            matching: find.byType(CometChatAvatar),
          ),
        ),
        RowPart(
          'scope badge',
          _scopeBadge,
          anchor: Anchor.end,
          localizedWidth: true,
        ),
      ],
    ),
  );
}
