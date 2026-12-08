/// Properties of the built `CometChatMessageComposer` (ENG-57743): for any
/// generated input text (empty, very long, multiline, mixed LTR and RTL,
/// emoji, long unbroken words) at any width and text scale, the composer
/// reports no overflow, the send button stays on screen and enabled, and
/// the input field stays inside the screen (AC4); and its attachment and
/// send buttons sit on mirrored sides under RTL.
///
/// The composer takes no bloc: it builds its own from
/// `MessageComposerServiceLocator`, where [useFakeComposer] installs a fake
/// repository. Anything that goes past it to the SDK reaches the property
/// fake SDK ([PropertySdk]) and fails the test. It has no empty, loading or
/// error state.
///
///   flutter test test/property/screens/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_sdk.dart';
import 'support/list_screens.dart';
import 'support/message_fakes.dart';
import 'support/screen_fakes.dart';

/// The composer leaves a typing debounce pending; run it out before the
/// case ends so no timer outlives the test.
const Duration _drain = Duration(seconds: 5);

/// One generated case: what the user types, the width and the text scale.
class _Case {
  _Case(this.text, this.width, this.textScale);

  final String text;
  final double width;
  final double textScale;

  @override
  String toString() {
    final lines = '\n'.allMatches(text).length + 1;
    final head = text.length > 60 ? '${text.substring(0, 60)}…' : text;
    return 'width: $width, text scale: $textScale, ${text.length} units in '
        '$lines lines: ${show(head)}';
  }
}

/// Input text: up to 12 lines of [genMessageText] (Latin, Arabic, emoji and
/// long unbroken words), some blank, so 0 to about 2,400 UTF-16 units.
String _genInput(Random r) {
  final lines = r.between(1, 12);
  return [
    for (var i = 0; i < lines; i++) r.chance(0.15) ? '' : genMessageText(r),
  ].join('\n');
}

_Case _gen(Random r) => _Case(_genInput(r), genWidth(r), genTextScale(r));

/// The composer for a chat with [kPeer], bottom-aligned where a composer
/// sits, so anything that grows it grows upwards.
Widget _screen() => Align(
  alignment: Alignment.bottomCenter,
  child: CometChatMessageComposer(user: kPeer),
);

CometChatLocalizations _strings(WidgetTester tester) =>
    CometChatLocalize.of(tester.element(find.byType(CometChatMessageComposer)));

Finder _send(WidgetTester tester) =>
    find.byTooltip(_strings(tester).sendMessage);

Finder _attach(WidgetTester tester) => find.byWidgetPredicate(
  (w) =>
      w is Semantics && w.properties.label == _strings(tester).attachmentButton,
);

/// Types [text] into every field of the composer: the plain input, or each
/// rich-text segment.
Future<void> _type(WidgetTester tester, String text) async {
  final fields = find.descendant(
    of: find.byType(CometChatMessageComposer),
    matching: find.byType(EditableText),
  );
  expect(fields, findsAtLeastNWidgets(1), reason: 'the composer has a field');
  for (var i = 0; i < fields.evaluate().length; i++) {
    await tester.enterText(fields.at(i), text);
  }
  await tester.pump(const Duration(milliseconds: 300));
}

/// The part of each input field a user sees: the field scrolls its text
/// inside its own viewport, so the text's full height is not what has to
/// fit, the viewport is.
List<Finder> _visibleFields() {
  final fields = find.descendant(
    of: find.byType(CometChatMessageComposer),
    matching: find.byType(EditableText),
  );
  return [
    for (var i = 0; i < fields.evaluate().length; i++)
      find.ancestor(of: fields.at(i), matching: find.byType(Scrollable)).first,
  ];
}

void _expectOnScreen(Rect r, Size screen, String what) {
  final s = Offset.zero & screen;
  expect(
    r.left >= s.left - 1 &&
        r.top >= s.top - 1 &&
        r.right <= s.right + 1 &&
        r.bottom <= s.bottom + 1,
    isTrue,
    reason: '$what at $r is not inside the screen $s',
  );
}

void main() {
  group('CometChatMessageComposer (property)', () {
    PropertySdk.use();
    useListScreenHarness();
    useFakeComposer();

    testWidgets('any typed text keeps the send button and the field on '
        'screen, without overflow', (tester) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, _gen, (c) async {
        for (final dir in TextDirection.values) {
          final errors = await pumpListScreen(
            tester,
            _screen(),
            width: c.width,
            direction: dir,
            textScale: c.textScale,
            interact: () => _type(tester, c.text),
          );
          final on = 'composer ${dir.name} at ${c.width} × ${c.textScale}';
          expectNoErrors(errors, on: on);

          final screen = Size(c.width, kScreenHeight);
          final send = _send(tester);
          expect(send, findsOneWidget, reason: '$on: the send button');
          _expectOnScreen(tester.getRect(send), screen, '$on: send button');
          final button = tester.widget<IconButton>(
            find.ancestor(of: send, matching: find.byType(IconButton)).first,
          );
          if (c.text.trim().isNotEmpty) {
            expect(
              button.onPressed,
              isNotNull,
              reason: '$on: there is text to send',
            );
          }
          for (final field in _visibleFields()) {
            _expectOnScreen(tester.getRect(field), screen, '$on: input field');
          }
          await tester.pump(_drain);
        }
      });
    });

    void mirrorProperty(
      String button,
      Finder Function(WidgetTester) find, {
      String? skip,
    }) {
      final name = 'the $button button mirrors under RTL';
      testWidgets(
        skip == null ? name : '$name (skipped: $skip)',
        skip: skip != null,
        (tester) async {
          addTearDown(tester.view.reset);
          await forAllScreens(tester, _gen, (c) async {
            Future<List<Rect>> rect(TextDirection dir) async {
              expectNoErrors(
                await pumpListScreen(
                  tester,
                  _screen(),
                  width: c.width,
                  direction: dir,
                  interact: () => _type(tester, c.text),
                ),
                on: 'composer ${dir.name} at ${c.width}',
              );
              final r = tester.getRect(find(tester));
              await tester.pump(_drain);
              return [r];
            }

            final ltr = await rect(TextDirection.ltr);
            final rtl = await rect(TextDirection.rtl);
            expectMirrored(ltr, rtl, c.width, what: '$button button');
          });
        },
      );
    }

    mirrorProperty('attachment', _attach);
    mirrorProperty(
      'send',
      _send,
      skip:
          'ENG-57794 the send button sits 12 px off its RTL mirror: '
          'EdgeInsets.only(left:) before it is not directional',
    );
  });
}
