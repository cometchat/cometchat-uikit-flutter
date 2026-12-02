// N6 (Phase 4 batch 7, ENG-41279): right to left end to end, against the
// live backend. An English app with the kit set to RTL through its global
// setting (FL1.4), the way an app that wants an RTL chat sets it up. Driven
// as User A only, so it needs no REST key:
//
//   * a sent message lands on the end side (the left), the composer's send
//     button sits on the left and the header's back arrow on the right;
//   * long-press opens the actions next to the sent bubble, on the left;
//   * swipe-to-reply fires when the bubble is dragged towards the end side
//     (left) and not the other way.
//
// Arabic text, digits and dates are covered by the goldens, the widget tests
// and the on-device suite; the helpers here find tabs by their English
// labels, so the app stays English.
//
//   flutter test integration_test/suites/rtl_test.dart -d <device>
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sample_app/utils/display_preferences.dart';

import '../helpers_v2/app_launcher.dart';
import '../helpers_v2/message_helper.dart';
import '../helpers_v2/navigation_helper.dart';
import '../helpers_v2/pump_helper.dart';

/// Every bubble showing [text], found by walking the element tree
/// (sliver-rendered bubbles are out of reach of `find`).
List<Rect> _bubblesOf(WidgetTester tester, String text) {
  final hits = <Element>{};
  void walk(Element e) {
    final w = e.widget;
    if (w is RichText && w.text.toPlainText().contains(text)) {
      e.visitAncestorElements((a) {
        if (a.widget is CometChatMessageBubble) {
          hits.add(a);
          return false;
        }
        return true;
      });
    }
    e.visitChildren(walk);
  }

  tester.binding.rootElement!.visitChildren(walk);
  return [
    for (final e in hits)
      if (e.renderObject case final RenderBox box when box.hasSize)
        box.localToGlobal(Offset.zero) & box.size,
  ];
}

/// The bubble showing [text] in the message list.
Rect? _bubbleOf(WidgetTester tester, String text) {
  final all = _bubblesOf(tester, text);
  return all.isEmpty ? null : all.first;
}

double _screenWidth(WidgetTester tester) =>
    tester.view.physicalSize.width / tester.view.devicePixelRatio;

/// The one-to-one chat the suite runs in: a sample user of the test app.
/// Found through the Users tab's search, so the run never lands in some
/// other chat that happens to be first in the list.
const _peer = 'Susan Marie';

/// Opens the chat with [_peer], with the kit laid out right to left: from
/// the Chats list when the chat is there (after the first test it is at the
/// top), otherwise through the Users tab's search.
Future<void> _openRtlChat(WidgetTester tester) async {
  await DisplayPreferences.setDirection(CometChatLayoutDirection.rtl);
  await AppLauncher.launchAndLogin(tester);
  await pumpFor(tester, const Duration(seconds: 3));

  var row = find.text(_peer).hitTestable();
  if (row.evaluate().isEmpty) {
    await NavigationHelper.goToTab(tester, 'Users');
    final search = find.descendant(
      of: find.byType(CometChatUsers),
      matching: find.byType(TextField),
    );
    expect(search, findsWidgets, reason: 'no search field on the Users tab');
    // Cleared first: the field can keep an earlier run's text, and entering
    // the same text again would not search.
    await tester.enterText(search.first, '');
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tester.enterText(search.first, _peer.split(' ').first);
    // The search reloads the list once more after typing; take the row that
    // is on screen once it has settled.
    row = find.text(_peer).hitTestable();
    await pumpUntilFound(tester, row, timeout: const Duration(seconds: 10));
    await pumpFor(tester, const Duration(seconds: 2));
  }
  expect(row, findsWidgets, reason: '$_peer is not on screen to tap');
  await tester.tap(row.first);
  await pumpFor(tester, const Duration(seconds: 4));
  expect(find.text(_peer), findsWidgets, reason: 'the chat did not open');
}

/// Deletes the message [text] this test sent, so runs leave no trace. Best
/// effort: a failure here is not what the test checks.
Future<void> _deleteSent(WidgetTester tester, String text) async {
  try {
    FocusManager.instance.primaryFocus?.unfocus();
    await pumpFor(tester, const Duration(milliseconds: 500));
    await MessageHelper.longPressMessage(tester, text);
    await MessageHelper.tapAction(tester, 'Delete');
    final confirm = find.widgetWithText(TextButton, 'Delete');
    await pumpUntilFound(tester, confirm, timeout: const Duration(seconds: 5));
    await tester.tap(confirm.first);
    await pumpFor(tester, const Duration(seconds: 2));
  } catch (e) {
    debugPrint('rtl e2e: could not delete "$text": $e');
  }
}

/// The receipt shown on the bubble holding [text], or null when there is
/// none yet.
ReceiptStatus? _receiptOf(WidgetTester tester, String text) {
  ReceiptStatus? status;
  void inBubble(Element e) {
    final w = e.widget;
    if (w is CometChatReceipt) status = w.status;
    e.visitChildren(inBubble);
  }

  void walk(Element e) {
    final w = e.widget;
    if (w is CometChatMessageBubble) {
      var holds = false;
      void find(Element x) {
        final xw = x.widget;
        if (xw is RichText && xw.text.toPlainText().contains(text)) {
          holds = true;
        }
        if (!holds) x.visitChildren(find);
      }

      e.visitChildren(find);
      if (holds) {
        e.visitChildren(inBubble);
        return;
      }
    }
    e.visitChildren(walk);
  }

  tester.binding.rootElement!.visitChildren(walk);
  return status;
}

/// Lets a just-sent message settle before it is pressed or dragged: the
/// keyboard is closed, so the list is not moving under the gesture, and the
/// server has confirmed the message. A message still sending is a pending
/// copy the kit won't reply to or act on, and on the third launch in one run
/// the confirmation can take several seconds.
Future<void> _settleSent(WidgetTester tester, String text) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final end = DateTime.now().add(const Duration(seconds: 20));
  const confirmed = {
    ReceiptStatus.sent,
    ReceiptStatus.delivered,
    ReceiptStatus.read,
  };
  while (DateTime.now().isBefore(end) &&
      !confirmed.contains(_receiptOf(tester, text))) {
    await pumpFor(tester, const Duration(milliseconds: 500));
  }
  expect(
    _receiptOf(tester, text),
    isIn(confirmed),
    reason: 'the server never confirmed "$text"',
  );
  await pumpFor(tester, const Duration(seconds: 1));
}

/// A message only this run sends (no underscores: markdown eats them).
String _unique(String what) =>
    'rtl e2e $what ${DateTime.now().millisecondsSinceEpoch}';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  tearDownAll(
    () => DisplayPreferences.setDirection(CometChatLayoutDirection.auto),
  );

  // One launch for all three checks. Relaunching the app inside one test run
  // left later sends unconfirmed (their tick ended in an error), so the
  // checks share a launch and a chat, the way a person uses it.
  testWidgets('RTL-E2E: in an RTL chat, a sent message sits on the left, '
      'long-press opens next to it, and swipe-to-reply goes left', (
    tester,
  ) async {
    await _openRtlChat(tester);
    final width = _screenWidth(tester);

    // --- RTL-E2E-001: header, composer and a sent message -----------------
    // The header's back arrow is at the start side: the right.
    final back = find.byWidgetPredicate(
      (w) =>
          (w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName.contains('back')) ||
          (w is Icon && w.icon == Icons.arrow_back),
    );
    expect(back, findsWidgets, reason: '001: no back arrow in the header');
    expect(
      tester.getCenter(back.first).dx,
      greaterThan(width / 2),
      reason: '001: back arrow',
    );

    // With text typed, the send button is at the end side: the left.
    final sent = _unique('sent');
    await MessageHelper.typeInComposer(tester, sent);
    await tester.pump(const Duration(milliseconds: 500));
    final send = find.bySemanticsLabel('Send message');
    expect(send, findsWidgets, reason: '001: no send button');
    expect(
      tester.getCenter(send.first).dx,
      lessThan(width / 2),
      reason: '001: send button',
    );
    await tester.tap(send.first);
    await pumpUntilFound(
      tester,
      MessageHelper.findRenderedMessage(sent),
      timeout: const Duration(seconds: 10),
    );
    await _settleSent(tester, sent);
    final bubble = _bubbleOf(tester, sent);
    expect(bubble, isNotNull, reason: '001: the sent message is not on screen');
    expect(bubble!.center.dx, lessThan(width / 2), reason: '001: sent bubble');
    expect(bubble.left, lessThan(width - bubble.right));

    // --- RTL-E2E-002: long-press ------------------------------------------
    final menu = _unique('menu');
    await MessageHelper.sendMessage(tester, menu);
    await pumpUntilFound(
      tester,
      MessageHelper.findRenderedMessage(menu),
      timeout: const Duration(seconds: 10),
    );
    await _settleSent(tester, menu);
    // Pages carry a barrier too; anything above this count is a menu or a
    // dialog the long-press opened.
    final pageBarriers = find.byType(ModalBarrier).evaluate().length;
    await MessageHelper.longPressMessage(tester, menu);
    await pumpFor(tester, const Duration(seconds: 1)); // the overlay opens
    // The overlay lifts a copy of the bubble where the list shows it: every
    // bubble showing this message, the list's and the copy, is on the left.
    final lifted = _bubblesOf(tester, menu);
    expect(lifted.length, greaterThan(1), reason: '002: no lifted copy');
    for (final b in lifted) {
      expect(b.center.dx, lessThan(width / 2), reason: '002: $b');
    }
    // So is the options menu.
    final delete = find.text('Delete');
    expect(delete, findsWidgets, reason: '002: no Delete option');
    expect(
      tester.getCenter(delete.last).dx,
      lessThan(width / 2),
      reason: '002: options menu',
    );
    // Delete this message from the menu, which also closes it.
    await tester.tap(delete.last);
    await pumpFor(tester, const Duration(milliseconds: 600));
    // The confirmation dialog has "Delete" as its title too: tap its button.
    final confirm = find.widgetWithText(TextButton, 'Delete');
    expect(
      await pumpUntilFound(
        tester,
        confirm,
        timeout: const Duration(seconds: 5),
      ),
      isTrue,
      reason: '002: no delete confirmation',
    );
    await tester.tap(confirm.first);
    final gone = DateTime.now().add(const Duration(seconds: 10));
    while (DateTime.now().isBefore(gone) &&
        _bubblesOf(tester, menu).isNotEmpty) {
      await pumpFor(tester, const Duration(milliseconds: 500));
    }
    expect(_bubblesOf(tester, menu), isEmpty, reason: '002: not deleted');
    // Whatever the long-press opened and is still up would sit over the chat
    // and take the next gesture: go back until only the pages are left.
    for (
      var i = 0;
      i < 3 && find.byType(ModalBarrier).evaluate().length > pageBarriers;
      i++
    ) {
      await tester.binding.handlePopRoute();
      await pumpFor(tester, const Duration(milliseconds: 800));
    }
    expect(
      find.byType(ModalBarrier).evaluate().length,
      pageBarriers,
      reason: '002: the long-press menu did not close',
    );

    // --- RTL-E2E-003: swipe-to-reply on the first message ------------------
    /// How many times [sent] is drawn: the bubble, plus the composer's reply
    /// preview once a reply is started.
    int shown() {
      var n = 0;
      void walk(Element e) {
        final w = e.widget;
        if (w is RichText && w.text.toPlainText().contains(sent)) n++;
        e.visitChildren(walk);
      }

      tester.binding.rootElement!.visitChildren(walk);
      return n;
    }

    Future<void> drag(double dx) async {
      final b = _bubbleOf(tester, sent);
      expect(b, isNotNull, reason: '003: the message is not on screen');
      // Start on the far side of the drag, so the whole swipe stays on the
      // screen: a sent bubble in RTL sits against the left edge.
      final from = Offset(dx < 0 ? b!.right - 16 : b!.left + 16, b.center.dy);
      final g = await tester.startGesture(from);
      for (var i = 1; i <= 12; i++) {
        await g.moveBy(Offset(dx / 12, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await pumpFor(tester, const Duration(seconds: 1));
    }

    final before = shown();
    await drag(140); // towards the start side: no reply
    expect(shown(), before, reason: '003: a drag to the right started a reply');
    await drag(-140); // towards the end side: reply
    expect(shown(), greaterThan(before), reason: '003: no reply preview');

    await _deleteSent(tester, sent);
  });
}
