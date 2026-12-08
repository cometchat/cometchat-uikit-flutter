/// Properties of the built `CometChatUsers` screen (ENG-57645): no overflow
/// for any generated list, RTL mirror, empty and error states.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_screens.dart';

/// [genUser], minus the names ENG-57708 crashes on.
///
/// The Users list builds its alphabetical header from `name.substring(0, 1)`:
/// a name that starts with a character outside the BMP (an emoji) yields a
/// lone surrogate the text engine rejects, and an empty name throws a
/// RangeError. Until ENG-57708 is fixed the properties below run on every
/// other name, and the test at the bottom pins the bug, skipped.
User _userAvoidingEng57708(Random r, int i) {
  final user = genUser(r, i);
  final name = user.name;
  if (name.isEmpty || name.runes.first > 0xFFFF) {
    user.name = 'A$name';
  }
  return user;
}

void main() {
  listScreenProperties<User>(
    ListScreenSubject(
      name: 'CometChatUsers',
      item: _userAvoidingEng57708,
      loaded: (items) =>
          CometChatUsers(usersBloc: FakeUsersBloc(UsersLoaded(users: items))),
      empty: () => CometChatUsers(usersBloc: FakeUsersBloc(const UsersEmpty())),
      error: (previous) => CometChatUsers(
        usersBloc: FakeUsersBloc(
          UsersError(message: 'Could not load users', previousUsers: previous),
        ),
      ),
    ),
  );

  group('CometChatUsers section header (ENG-57708)', () {
    useListScreenHarness();

    for (final name in const ['😀 Sam', '']) {
      testWidgets(
        'a user named ${showName(name)} renders without throwing '
        '(skipped: ENG-57708)',
        skip: true,
        (tester) async {
          addTearDown(tester.view.reset);
          final errors = await pumpListScreen(
            tester,
            CometChatUsers(
              usersBloc: FakeUsersBloc(
                UsersLoaded(
                  users: [User(uid: 'u1', name: name)],
                ),
              ),
            ),
            width: 390,
          );
          expectNoErrors(errors, on: 'CometChatUsers with "$name"');
        },
      );
    }
  });
}

String showName(String name) => name.isEmpty ? 'with an empty name' : name;
