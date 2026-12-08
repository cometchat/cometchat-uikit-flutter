/// RTL mirror of the user row, as `CometChatUsers` builds it (ENG-57646).
///
///   flutter test test/property/rows/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/row_mirror.dart';

/// One user, and whether the screen shows presence.
class _UserRow {
  _UserRow(this.user, this.showStatus);

  final User user;
  final bool showStatus;

  @override
  String toString() =>
      'user: ${show(user.name)} (${user.status}), showStatus: $showStatus';
}

_UserRow _gen(Random r) {
  final user = genUser(r, 0);
  // ENG-57708: the section header takes `name.substring(0, 1)`, which throws
  // on an empty name and splits an emoji. U5 pins that bug; this property is
  // about geometry, so it starts every name with a letter.
  if (user.name.isEmpty || user.name.runes.first > 0xFFFF) {
    user.name = 'A${user.name}';
  }
  return _UserRow(user, r.nextBool());
}

void main() {
  rowMirrorProperty<_UserRow>(
    RowSubject(
      name: 'user row (CometChatUsers)',
      gen: _gen,
      build: (row) => CometChatUsers(
        usersStatusVisibility: row.showStatus,
        usersBloc: FakeUsersBloc(UsersLoaded(users: [row.user])),
      ),
      parts: [
        RowPart(
          'avatar',
          (_) => find.descendant(
            of: find.byType(CometChatListItem),
            matching: find.byType(CometChatAvatar),
          ),
        ),
      ],
    ),
  );
}
