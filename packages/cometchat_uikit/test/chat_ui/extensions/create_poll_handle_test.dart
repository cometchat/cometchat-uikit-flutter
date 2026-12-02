/// ENG-57574: the option drag handle sits at the start of its row, as in the
/// design's Create Poll story: left of the field in LTR, right of it in RTL.
/// It used to sit at the end on both platforms.
///
///   flutter test test/chat_ui/extensions/create_poll_handle_test.dart
library;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(TextDirection direction) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) =>
      Directionality(textDirection: direction, child: page!),
  home: const Scaffold(
    body: SizedBox(height: 900, child: CometChatCreatePoll(user: 'u2')),
  ),
);

/// Option 0 is the second text field; the question is the first.
Finder _option0() => find.byType(TextField).at(1);

Future<(Rect handle, Rect field)> _layout(
  WidgetTester tester,
  TextDirection direction,
) async {
  await tester.pumpWidget(_wrap(direction));
  await tester.pump();
  await tester.enterText(_option0(), 'Pizza'); // the handle shows once typed,
  // after the next rebuild (see create_poll_behaviour_test.dart, FINDING).
  await tester.tap(find.text('+ Add Option'));
  await tester.pumpAndSettle();
  final handle = tester.getRect(
    find.byType(ReorderableDragStartListener).first,
  );
  final field = tester.getRect(_option0());
  return (handle, field);
}

void main() {
  testWidgets('LTR: the handle is left of the option field', (tester) async {
    final (handle, field) = await _layout(tester, TextDirection.ltr);
    expect(handle.right, lessThanOrEqualTo(field.left));
  });

  testWidgets('RTL: the handle is right of the option field', (tester) async {
    final (handle, field) = await _layout(tester, TextDirection.rtl);
    expect(handle.left, greaterThanOrEqualTo(field.right));
  });

  // PR 661 round 2, F5: on desktop, ReorderableListView adds its own drag
  // handle (Icons.drag_handle) at the end of each row unless told not to, so
  // each option showed two handles once ours moved to the start.
  for (final platform in [
    TargetPlatform.macOS,
    TargetPlatform.windows,
    TargetPlatform.linux,
  ]) {
    testWidgets('${platform.name}: each option has only its own handle', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await _layout(tester, TextDirection.ltr);
      final defaults = find.byIcon(Icons.drag_handle).evaluate().length;
      final rowLongPress = find
          .byType(ReorderableDelayedDragStartListener)
          .evaluate()
          .length;
      debugDefaultTargetPlatformOverride = null;
      expect(defaults, 0);
      expect(rowLongPress, 0);
      expect(find.byType(ReorderableDragStartListener), findsWidgets);
    });
  }

  // PR 661 round 4, F40: on touch platforms Flutter's default adds no
  // handle, only long-press on the whole row to reorder, as before 6.5.0.
  // Turning the default off everywhere (for F5) lost it.
  for (final platform in [
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.fuchsia,
  ]) {
    testWidgets('${platform.name}: long-press on an option row still '
        'reorders, and there is no extra handle', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await _layout(tester, TextDirection.ltr);
      final rowLongPress = find
          .byType(ReorderableDelayedDragStartListener)
          .evaluate()
          .length;
      final defaults = find.byIcon(Icons.drag_handle).evaluate().length;
      debugDefaultTargetPlatformOverride = null;
      // One per option row: the two options in _layout.
      expect(rowLongPress, greaterThanOrEqualTo(2));
      expect(defaults, 0);
    });
  }
}
