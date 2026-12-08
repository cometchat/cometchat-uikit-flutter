/// Properties of the built `CometChatThreadedHeader` (ENG-57743): no overflow
/// for any generated thread parent (text, image, file, poll or deleted, from
/// either side, with 0 to 50 replies) at any width and text scale, and the
/// parent bubble on its mirrored side under RTL.
///
/// The header has no empty, loading or error state: its bloc reads only the
/// parent message it is given. Anything more it asks the SDK goes to the
/// property fake SDK ([PropertySdk]), which fails the test.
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

/// One generated case: a thread parent, the width and the text scale.
class _Case {
  _Case(this.parent, this.width, this.textScale);

  final BaseMessage parent;
  final double width;
  final double textScale;

  @override
  String toString() =>
      'width: $width, text scale: $textScale, ${describeMessage(parent)}';
}

_Case _gen(Random r) {
  // Any message, with 0 to 50 replies (AC1).
  final parent = genMessage(r, 0)..replyCount = r.between(0, 50);
  return _Case(parent, genWidth(r), genTextScale(r));
}

Widget _screen(BaseMessage parent) =>
    CometChatThreadedHeader(parentMessage: parent, loggedInUser: kMe);

Finder _bubble() => find.descendant(
  of: find.byType(CometChatThreadedHeader),
  matching: find.byType(CometChatMessageBubble),
);

void main() {
  group('CometChatThreadedHeader (property)', () {
    PropertySdk.use();
    useListScreenHarness();

    testWidgets('any generated parent renders without overflow', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, _gen, (c) async {
        for (final dir in TextDirection.values) {
          final errors = await pumpListScreen(
            tester,
            _screen(c.parent),
            width: c.width,
            direction: dir,
            textScale: c.textScale,
          );
          expectNoErrors(
            errors,
            on: 'threaded header ${dir.name} at ${c.width} × ${c.textScale}',
          );
          expect(_bubble(), findsOneWidget, reason: 'the parent bubble');
        }
      });
    });

    testWidgets('the parent bubble mirrors under RTL', (tester) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, _gen, (c) async {
        expectNoErrors(
          await pumpListScreen(tester, _screen(c.parent), width: c.width),
          on: 'threaded header ltr at ${c.width}',
        );
        final ltr = rectsOf(_bubble());
        expectNoErrors(
          await pumpListScreen(
            tester,
            _screen(c.parent),
            width: c.width,
            direction: TextDirection.rtl,
          ),
          on: 'threaded header rtl at ${c.width}',
        );
        final rtl = rectsOf(_bubble());
        // The bubble's footer reads its time in Arabic digits in RTL, so
        // only the edge it is anchored to has a mirrored position.
        expectMirrored(ltr, rtl, c.width, what: 'bubble', edgeOnly: true);
      });
    });
  });
}
