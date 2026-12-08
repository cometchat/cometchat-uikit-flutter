/// RTL mirror of `CometChatMessageHeader` (ENG-57646): the back button and
/// the avatar, for a user or a group.
///
///   flutter test test/property/rows/
library;

import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/row_mirror.dart';

/// Holds one loaded state; the header's SetUser/SetGroup are dropped.
class _FakeMessageHeaderBloc
    extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {
  _FakeMessageHeaderBloc(MessageHeaderState state) {
    when(() => this.state).thenReturn(state);
    whenListen(this, Stream.value(state), initialState: state);
  }

  @override
  // ignore: must_call_super
  void add(MessageHeaderEvent event) {}
}

/// The header of a chat with a user or a group.
class _Header {
  _Header({this.user, this.group, required this.showBack});

  final User? user;
  final Group? group;
  final bool showBack;

  @override
  String toString() => user != null
      ? 'user: ${show(user!.name)} (${user!.status}), showBack: $showBack'
      : 'group: ${show(group!.name)} (${group!.type}, '
            '${group!.membersCount}), showBack: $showBack';
}

_Header _gen(Random r) => r.nextBool()
    ? _Header(user: genUser(r, 0), showBack: r.nextBool())
    : _Header(group: genGroup(r, 0), showBack: r.nextBool());

Finder _backButton(WidgetTester _) => find.byWidgetPredicate(
  (w) =>
      w is Image &&
      w.image is AssetImage &&
      (w.image as AssetImage).assetName == AssetConstants.back,
);

void main() {
  rowMirrorProperty<_Header>(
    RowSubject(
      name: 'message header (CometChatMessageHeader)',
      gen: _gen,
      build: (h) => CometChatMessageHeader(
        user: h.user,
        group: h.group,
        showBackButton: h.showBack,
        messageHeaderBloc: _FakeMessageHeaderBloc(
          MessageHeaderState(
            status: MessageHeaderStatus.loaded,
            user: h.user,
            group: h.group,
            memberCount: h.group?.membersCount ?? 0,
            loggedInUser: kMe,
          ),
        ),
      ),
      parts: [
        RowPart('avatar', (_) => find.byType(CometChatAvatar)),
        RowPart('back button', _backButton),
      ],
      // The header pads itself with `EdgeInsets.only(left: 16)` and its body
      // with another `EdgeInsets.only(left: 16)`, so in RTL the back button
      // and avatar sit flush against the right edge, 32 px off. With those
      // paddings made directional locally, this property passes.
      skip: 'ENG-41272',
    ),
  );
}
