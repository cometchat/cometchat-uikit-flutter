/// Properties of the built `CometChatMessageInformation` sheet (ENG-57743):
/// no overflow for any generated message of the logged-in user (text, image,
/// file, poll or deleted, one-to-one or in a group, with 0 to 50 member
/// receipts) at any width and text scale; each member receipt's avatar on
/// its mirrored side under RTL; and the loading, error and no-receipt
/// states.
///
/// The sheet runs its real bloc over a fake repository
/// (`FakeMessageInformationBloc`). A one-to-one sheet builds its receipt
/// from the message; a group sheet fetches its receipts.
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

/// One generated case: a message of the logged-in user, its member receipts
/// (group messages only), the width and the text scale.
class _Case {
  _Case(this.message, this.receipts, this.width, this.textScale);

  final BaseMessage message;
  final List<MessageReceipt> receipts;
  final double width;
  final double textScale;

  bool get group => message.receiverType == ReceiverTypeConstants.group;

  @override
  String toString() =>
      'width: $width, text scale: $textScale, '
      '${group ? 'group' : 'one-to-one'} ${describeMessage(message)}, '
      '${receipts.length} receipts';
}

/// The sheet is opened only on the logged-in user's own messages.
BaseMessage _ownMessage(Random r, {required bool group}) {
  var i = 0;
  while (true) {
    final m = genMessage(r, i++, group: group);
    if (isOutgoing(m)) return m;
  }
}

_Case Function(Random) _gen({int minReceipts = 0, bool? group}) => (r) {
  final inGroup = group ?? r.nextBool();
  final message = _ownMessage(r, group: inGroup);
  final n = inGroup ? r.between(minReceipts, 50) : 0;
  return _Case(
    message,
    [for (var i = 0; i < n; i++) genReceipt(r, message.id, i)],
    genWidth(r),
    genTextScale(r),
  );
};

Widget _sheet(BaseMessage message, RepoPage<MessageReceipt> receipts) =>
    CometChatMessageInformation(
      message: message,
      messageInformationBloc: ownBloc(
        FakeMessageInformationBloc(message, receipts),
      ),
    );

/// Each member receipt's avatar, top to bottom. The message bubble above
/// them is drawn right-aligned in both directions, so it is not a mirror
/// subject.
Finder _receiptAvatars() => find.descendant(
  of: find.byType(ListView),
  matching: find.byType(CometChatAvatar),
);

/// Product bugs found by these properties, by the Kit line that raises them
/// (see [expectNoErrors]): a member receipt's Read and Delivered rows put
/// the label, a spacer and the date side by side with nothing to give way.
const List<KnownBug> _known = [
  KnownBug(
    'lib/chat_ui/src/message_information/widgets/cometchat_message_information.dart',
    near: '// Read timestamp row',
    ticket: 'ENG-57793',
  ),
  KnownBug(
    'lib/chat_ui/src/message_information/widgets/cometchat_message_information.dart',
    near: '// Delivered timestamp row',
    ticket: 'ENG-57793',
  ),
];

void main() {
  group('CometChatMessageInformation (property)', () {
    PropertySdk.use();
    useListScreenHarness();

    testWidgets('any generated message and receipts render without overflow', (
      tester,
    ) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, _gen(), (c) async {
        for (final dir in TextDirection.values) {
          final errors = await pumpListScreen(
            tester,
            _sheet(c.message, RepoPage(c.receipts)),
            width: c.width,
            direction: dir,
            textScale: c.textScale,
          );
          expectNoErrors(
            errors,
            on:
                'message information ${dir.name} at ${c.width} × '
                '${c.textScale}',
            known: _known,
          );
        }
      });
    });

    testWidgets('each member receipt avatar mirrors under RTL', (tester) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, _gen(minReceipts: 1, group: true), (c) async {
        expectNoErrors(
          await pumpListScreen(
            tester,
            _sheet(c.message, RepoPage(c.receipts)),
            width: c.width,
          ),
          on: 'message information ltr at ${c.width}',
          known: _known,
        );
        final ltr = rectsOf(_receiptAvatars());
        expectNoErrors(
          await pumpListScreen(
            tester,
            _sheet(c.message, RepoPage(c.receipts)),
            width: c.width,
            direction: TextDirection.rtl,
          ),
          on: 'message information rtl at ${c.width}',
          known: _known,
        );
        final rtl = rectsOf(_receiptAvatars());
        // A row's height follows its translated Read / Delivered labels, so
        // rows lower down sit at other heights in Arabic: only the side is
        // compared.
        expectMirrored(ltr, rtl, c.width, sameTop: false);
      });
    });

    testWidgets(
      'the loading, error and no-receipt states render without throwing',
      (tester) async {
        addTearDown(tester.view.reset);
        await forAllScreens(tester, _gen(group: true), (c) async {
          final states = <String, RepoPage<MessageReceipt>>{
            'loading': const RepoPage.pending(),
            'error': const RepoPage.failing(),
            'no receipts': const RepoPage([]),
          };
          for (final state in states.entries) {
            for (final dir in TextDirection.values) {
              final errors = await pumpListScreen(
                tester,
                _sheet(c.message, state.value),
                width: c.width,
                direction: dir,
                textScale: c.textScale,
              );
              expectNoErrors(
                errors,
                on:
                    'message information ${state.key} ${dir.name} at '
                    '${c.width} × ${c.textScale}',
                known: _known,
              );
            }
          }
        });
      },
    );
  });
}
