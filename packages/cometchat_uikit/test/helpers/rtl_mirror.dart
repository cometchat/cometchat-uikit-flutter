// Mirror checks for the RTL layout pass (FL1.1, ENG-41272): render a widget
// in LTR and in RTL at the same size and check that what RTL draws is what
// LTR draws reflected across the widget's centre line. A gap or position
// still written as left/right breaks the reflection.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// [rect] reflected across the vertical centre line of [frame].
Rect mirrorRect(Rect rect, Rect frame) => Rect.fromLTRB(
  frame.left + frame.right - rect.right,
  rect.top,
  frame.left + frame.right - rect.left,
  rect.bottom,
);

/// Rects rounded to a tenth of a pixel and sorted, so two sets compare.
List<String> sortedRects(Iterable<Rect> rects) {
  final list =
      rects
          .map(
            (r) =>
                '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)},'
                '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}',
          )
          .toList()
        ..sort();
  return list;
}

/// The global rect of every widget [finder] matches.
Iterable<Rect> rectsOf(WidgetTester tester, Finder finder) => finder
    .evaluate()
    .map((e) => tester.getRect(find.byElementPredicate((x) => x == e)));

/// Pumps [build] in LTR, then in RTL, and checks that what [measure] finds in
/// RTL is what it finds in LTR reflected across the [frame] widget.
Future<void> expectMirrored(
  WidgetTester tester, {
  required Widget Function(TextDirection direction) build,
  required Finder frame,
  required Iterable<Rect> Function() measure,
  Future<void> Function()? settle,
}) async {
  Future<(Rect, List<Rect>)> pumpIn(TextDirection direction) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(build(direction));
    if (settle != null) {
      await settle();
    } else {
      await tester.pump();
    }
    return (tester.getRect(frame), measure().toList());
  }

  final (ltrFrame, ltrRects) = await pumpIn(TextDirection.ltr);
  final (rtlFrame, rtlRects) = await pumpIn(TextDirection.rtl);
  expect(ltrRects, isNotEmpty, reason: 'nothing measured');
  expect(rtlFrame, ltrFrame, reason: 'the frame itself moved');
  // A check where nothing changes side proves nothing: a centred or
  // symmetric layout passes it whether or not RTL mirrors (F8, PR 661).
  expect(
    [
      for (var i = 0; i < ltrRects.length && i < rtlRects.length; i++)
        (rtlRects[i].left - ltrRects[i].left).abs() > 0.5,
    ].any((moved) => moved),
    isTrue,
    reason:
        'nothing measured moved between LTR and RTL, so the check cannot '
        'tell a mirrored layout from an unmirrored one: '
        '${sortedRects(ltrRects)}',
  );
  expectSameRects(rtlRects, ltrRects.map((r) => mirrorRect(r, ltrFrame)));
}

/// Pumps [build] in LTR, then in RTL, and checks that what [measure] finds
/// is in the same place both times: for parts that stay left to right in
/// every language, such as media players (FL4.2).
Future<void> expectUnmirrored(
  WidgetTester tester, {
  required Widget Function(TextDirection direction) build,
  required Finder frame,
  required Iterable<Rect> Function() measure,
  Future<void> Function()? settle,
}) async {
  Future<(Rect, List<Rect>)> pumpIn(TextDirection direction) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(build(direction));
    if (settle != null) {
      await settle();
    } else {
      await tester.pump();
    }
    return (tester.getRect(frame), measure().toList());
  }

  final (ltrFrame, ltrRects) = await pumpIn(TextDirection.ltr);
  final (rtlFrame, rtlRects) = await pumpIn(TextDirection.rtl);
  expect(ltrRects, isNotEmpty, reason: 'nothing measured');
  expect(rtlFrame, ltrFrame, reason: 'the frame itself moved');
  expectSameRects(rtlRects, ltrRects);
}

/// Checks [actual] and [expected] hold the same rects, item by item in the
/// order measured, to within half a pixel (sub-pixel layout rounds
/// differently on each side).
///
/// The order matters: item i of [actual] is the same widget as item i of
/// [expected]. Comparing them as sets let a layout pass when two same-size
/// pieces swapped sides or didn't move at all (F8, PR 661 review).
void expectSameRects(Iterable<Rect> actual, Iterable<Rect> expected) {
  final a = actual.toList();
  final e = expected.toList();
  expect(
    a.length,
    e.length,
    reason: 'measured ${a.length} rects, expected ${e.length}',
  );
  for (var i = 0; i < a.length; i++) {
    final ok =
        (a[i].left - e[i].left).abs() <= 0.5 &&
        (a[i].top - e[i].top).abs() <= 0.5 &&
        (a[i].width - e[i].width).abs() <= 0.5 &&
        (a[i].height - e[i].height).abs() <= 0.5;
    expect(
      ok,
      isTrue,
      reason:
          'rect $i: got ${sortedRects([a[i]]).single}, '
          'expected ${sortedRects([e[i]]).single}\n'
          'all got:      ${sortedRects(a)}\n'
          'all expected: ${sortedRects(e)}',
    );
  }
}

/// Finds icons drawn with [icon]'s glyph, whether or not they are set to flip
/// with the text direction. `find.byIcon` compares the whole `IconData`, so
/// it misses the direction-following copies the kit draws on Android and web
/// for video camera and copy (FL2.1).
Finder findIconGlyph(IconData icon) => find.byWidgetPredicate(
  (w) =>
      w is Icon &&
      w.icon?.codePoint == icon.codePoint &&
      w.icon?.fontFamily == icon.fontFamily,
);
