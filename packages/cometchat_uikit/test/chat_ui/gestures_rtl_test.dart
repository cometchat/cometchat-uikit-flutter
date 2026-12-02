// FL4.1 (ENG-41277): gestures and slides follow the layout direction.
// Swipe-to-reply goes towards the end side, a swipeable list row opens
// towards the start side with its actions at the end, the composer's extra
// buttons slide towards the send button, and the change-scope radio grows
// away from its label in either direction.
//
//   flutter test test/chat_ui/gestures_rtl_test.dart
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/message_composer_auxiliary_buttons.dart';
import 'package:cometchat_chat_uikit/chat_ui/src/message_list/widgets/cometchat_message_swipe.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../helpers/rtl_mirror.dart';

Widget _app(TextDirection d, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) => Directionality(textDirection: d, child: page!),
  home: Scaffold(body: child),
);

const _bubbleKey = Key('bubble');

Widget _swipe(TextDirection d, {required VoidCallback onSwipe}) => _app(
  d,
  Center(
    child: SizedBox(
      width: 300,
      child: CometChatMessageSwipe(
        onSwipe: onSwipe,
        child: Container(
          key: _bubbleKey,
          height: 40,
          color: const Color(0xFF6852D6),
        ),
      ),
    ),
  ),
);

/// Drags [finder] by [dx] without releasing, and returns the gesture.
Future<TestGesture> _dragHold(
  WidgetTester tester,
  Finder finder,
  double dx,
) async {
  final gesture = await tester.startGesture(tester.getCenter(finder));
  // Two steps: the first crosses the drag slop, the second moves the bubble.
  await gesture.moveBy(Offset(dx.sign * 20, 0));
  await gesture.moveBy(Offset(dx - dx.sign * 20, 0));
  await tester.pump();
  return gesture;
}

void main() {
  group('swipe-to-reply', () {
    testWidgets('fires when dragged towards the end side: right in LTR, left '
        'in RTL', (tester) async {
      for (final (d, dx, fires) in [
        (TextDirection.ltr, 90.0, true),
        (TextDirection.ltr, -90.0, false),
        (TextDirection.rtl, -90.0, true),
        (TextDirection.rtl, 90.0, false),
      ]) {
        var swiped = false;
        await tester.pumpWidget(_swipe(d, onSwipe: () => swiped = true));
        final g = await _dragHold(tester, find.byKey(_bubbleKey), dx);
        await g.up();
        await tester.pumpAndSettle();
        expect(swiped, fires, reason: '$d, drag $dx');
      }
    });

    testWidgets('mid-drag, the bubble and the reply icon mirror', (
      tester,
    ) async {
      final swipe = find.byType(CometChatMessageSwipe);
      Future<(Rect, List<Rect>)> measure(TextDirection d) async {
        await tester.pumpWidget(_swipe(d, onSwipe: () {}));
        final dx = d == TextDirection.rtl ? -40.0 : 40.0;
        final g = await _dragHold(tester, find.byKey(_bubbleKey), dx);
        final rects = [
          tester.getRect(find.byKey(_bubbleKey)),
          tester.getRect(find.byIcon(Icons.reply_rounded)),
        ];
        final frame = tester.getRect(swipe);
        await g.up();
        await tester.pumpAndSettle();
        return (frame, rects);
      }

      final (ltrFrame, ltr) = await measure(TextDirection.ltr);
      final (rtlFrame, rtl) = await measure(TextDirection.rtl);
      expect(rtlFrame, ltrFrame);
      // The bubble moved: towards the right in LTR, the left in RTL.
      expect(ltr.first.left, greaterThan(ltrFrame.left));
      expect(rtl.first.right, lessThan(rtlFrame.right));
      expectSameRects(rtl, ltr.map((r) => mirrorRect(r, ltrFrame)));
    });
  });

  testWidgets('a swipeable row opens towards the start side and shows its '
      'actions at the end side', (tester) async {
    const rowKey = Key('row');
    Future<(Rect, List<Rect>)> open(TextDirection d) async {
      await tester.pumpWidget(
        _app(
          d,
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 360,
              child: SwipeTile(
                id: 'row-1',
                menuItems: [
                  CometChatOption(
                    id: 'delete',
                    title: 'Delete',
                    icon: AssetConstants.delete,
                    packageName: UIConstants.packageName,
                    backgroundColor: Colors.red,
                  ),
                ],
                child: Container(key: rowKey, height: 70, color: Colors.white),
              ),
            ),
          ),
        ),
      );
      // Towards the start side: left in LTR, right in RTL.
      final dx = d == TextDirection.rtl ? 200.0 : -200.0;
      await tester.drag(find.byKey(rowKey), Offset(dx, 0));
      await tester.pumpAndSettle();
      return (
        tester.getRect(find.byType(SwipeTile)),
        [
          tester.getRect(find.byKey(rowKey)),
          tester.getRect(find.byType(SwipeTileOptions)),
          tester.getRect(find.text('Delete')),
        ],
      );
    }

    final (ltrFrame, ltr) = await open(TextDirection.ltr);
    final (rtlFrame, rtl) = await open(TextDirection.rtl);
    expect(rtlFrame, ltrFrame);
    final options = rtl[1];
    // Open, with the actions at the end side (left) in RTL.
    expect(options.width, greaterThan(0));
    expect(options.left, moreOrLessEquals(rtlFrame.left, epsilon: 1.5));
    expectSameRects(rtl, ltr.map((r) => mirrorRect(r, ltrFrame)));
  });

  testWidgets('the composer\'s mic slides towards the send button (the end '
      'side) as it hides', (tester) async {
    const mic = Icons.mic;
    Future<(Rect, Rect)> midHide(TextDirection d) async {
      Widget buttons(bool hide) => _app(
        d,
        Center(
          child: MessageComposerAuxiliaryButtons(
            onVoiceRecordingTap: () {},
            hideVoiceRecordingButton: hide,
            voiceRecordingIcon: const Icon(mic, size: 24),
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(buttons(false));
      await tester.pumpAndSettle();
      final frame = tester.getRect(
        find.byType(MessageComposerAuxiliaryButtons),
      );
      await tester.pumpWidget(buttons(true));
      await tester.pump(const Duration(milliseconds: 60));
      final icon = tester.getRect(find.byIcon(mic));
      await tester.pumpAndSettle();
      return (frame, icon);
    }

    final (ltrFrame, ltrIcon) = await midHide(TextDirection.ltr);
    final (rtlFrame, rtlIcon) = await midHide(TextDirection.rtl);
    expect(rtlFrame, ltrFrame);
    expectSameRects([rtlIcon], [mirrorRect(ltrIcon, ltrFrame)]);
  });

  testWidgets('the change-scope radio grows away from its label in both '
      'directions', (tester) async {
    for (final (d, dx) in [
      (TextDirection.ltr, -10.0),
      (TextDirection.rtl, 10.0),
    ]) {
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            d,
            CometChatChangeScope(
              group: Group(guid: 'g1', name: 'Team', type: 'public'),
              member: GroupMember(
                uid: 'u2',
                name: 'Bob',
                scope: GroupMemberScope.participant,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      });
      final scaled = tester
          .widgetList<Transform>(
            find.ancestor(
              of: find.byType(Radio<String>).first,
              matching: find.byType(Transform),
            ),
          )
          .where((t) => t.origin != null);
      expect(scaled, isNotEmpty);
      expect(scaled.first.origin!.dx, dx, reason: '$d');
    }
  });
}
