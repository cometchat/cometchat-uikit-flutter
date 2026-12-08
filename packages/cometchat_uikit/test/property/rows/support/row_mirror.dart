/// The RTL-mirror property for single rows (ENG-57646): the user row, group
/// row, group-member row, message header and call-log row.
///
/// U5 (`../../screens/`) checks one part, the leading avatar, across a whole
/// list. A row property builds one generated row and checks each of the parts
/// the row is made of (avatar, checkbox, back button, trailing badge or call
/// icon): in RTL each part sits where its LTR twin would after a mirror about
/// the vertical centre line, within the same 1 px U5 uses.
///
/// Pumping, error collection and the fake blocs come from U5's
/// `list_screens.dart`, so both layers render the same way: RTL also switches
/// the Kit's strings to Arabic, as an RTL user sees them.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../screens/support/list_screens.dart';

export '../../screens/support/list_screens.dart';
export '../../support/generators.dart';

/// Which edge of the row a part is anchored to.
enum Anchor {
  /// The leading edge: left in LTR, right in RTL.
  start,

  /// The trailing edge: right in LTR, left in RTL.
  end,
}

/// One part of a row whose position the mirror property checks.
class RowPart {
  const RowPart(
    this.name,
    this.finder, {
    this.anchor = Anchor.start,
    this.localizedWidth = false,
  });

  /// Shown in a failure, e.g. `avatar`.
  final String name;

  /// Finds the part. Evaluated after each pump; the first match is measured.
  /// No match, or a match with no width, means the row does not show it.
  final Finder Function(WidgetTester tester) finder;

  /// The edge the part is laid out against.
  final Anchor anchor;

  /// The part holds translated text (a scope badge reads "Admin" in English
  /// and something else in Arabic), so its width may change with the locale.
  /// Only its [anchor] edge is checked then; otherwise both edges are.
  final bool localizedWidth;
}

/// Where each shown part of the row is, by [RowPart.name].
Map<String, Rect> measureParts(WidgetTester tester, List<RowPart> parts) {
  final rects = <String, Rect>{};
  for (final part in parts) {
    final found = part.finder(tester).evaluate();
    if (found.isEmpty) continue;
    final box = found.first.renderObject;
    if (box is! RenderBox || !box.hasSize || box.size.width == 0) continue;
    rects[part.name] = box.localToGlobal(Offset.zero) & box.size;
  }
  return rects;
}

/// Checks that each part shown in RTL sits where its LTR twin would after a
/// mirror: `rtl.left == width - ltr.right` and `rtl.right == width - ltr.left`
/// (only the anchored one for a [RowPart.localizedWidth] part), same top,
/// within 1 px. A part shown in one direction and not the other also fails.
void expectPartsMirrored(
  List<RowPart> parts,
  Map<String, Rect> ltr,
  Map<String, Rect> rtl,
  double width,
) {
  expect(ltr, isNotEmpty, reason: 'the row showed none of its parts in LTR');
  for (final part in parts) {
    final l = ltr[part.name];
    final r = rtl[part.name];
    expect(
      l == null,
      r == null,
      reason:
          '${part.name} is shown in ${l == null ? 'RTL' : 'LTR'} '
          'but not in ${l == null ? 'LTR' : 'RTL'}',
    );
    if (l == null || r == null) continue;
    final span = '${part.name}: LTR spans ${l.left}–${l.right}';
    if (!part.localizedWidth || part.anchor == Anchor.end) {
      expect(
        r.left,
        moreOrLessEquals(width - l.right, epsilon: 1.0),
        reason:
            '$span, so in RTL it should start at ${width - l.right}, '
            'not ${r.left}',
      );
    }
    if (!part.localizedWidth || part.anchor == Anchor.start) {
      expect(
        r.right,
        moreOrLessEquals(width - l.left, epsilon: 1.0),
        reason:
            '$span, so in RTL it should end at ${width - l.left}, '
            'not ${r.right}',
      );
    }
    expect(
      r.top,
      moreOrLessEquals(l.top, epsilon: 1.0),
      reason: '${part.name} moved vertically between LTR and RTL',
    );
  }
}

/// One generated row and the width it is shown at.
class RowCase<T> {
  RowCase(this.input, this.width);

  final T input;
  final double width;

  @override
  String toString() => 'width: $width, $input';
}

/// What a row needs to be put through [rowMirrorProperty].
class RowSubject<T> {
  const RowSubject({
    required this.name,
    required this.gen,
    required this.build,
    required this.parts,
    this.describe,
    this.skip,
  });

  /// Shown in the test name, e.g. `call-log row (CallLogsListItem)`.
  final String name;

  /// Generates the row's input.
  final T Function(Random r) gen;

  /// The row showing [input], as the Kit builds it.
  final Widget Function(T input) build;

  /// The parts whose positions must mirror. The first is the leading avatar,
  /// the part U5 checks on the list screens.
  final List<RowPart> parts;

  /// Renders an input for a failure message; defaults to `toString`.
  final String Function(T input)? describe;

  /// The ticket of the product bug that makes this row fail, so the property
  /// is skipped with it. Null runs it.
  final String? skip;
}

/// Pins the row to the top of the screen at the full screen width, so its
/// own layout, not the Scaffold's centring, decides where its parts go.
Widget _atTop(Widget row) => Align(
  alignment: Alignment.topCenter,
  child: SizedBox(width: double.infinity, child: row),
);

/// Declares the ENG-57605 AC9 property for [s]: for any generated input at
/// any width in [280, 1024], every part of the row mirrors under RTL within
/// 1 px, and neither direction reports an overflow or other framework error.
void rowMirrorProperty<T>(RowSubject<T> s) {
  group('${s.name} (property)', () {
    useListScreenHarness();

    final name = s.skip == null
        ? 'every part of the row mirrors under RTL'
        : 'every part of the row mirrors under RTL (skipped: ${s.skip})';
    testWidgets(name, skip: s.skip != null, (tester) async {
      addTearDown(tester.view.reset);
      await forAllAsync(
        (r) => RowCase<T>(s.gen(r), genWidth(r)),
        (c) async {
          expectNoErrors(
            await pumpListScreen(
              tester,
              _atTop(s.build(c.input)),
              width: c.width,
            ),
            on: '${s.name} ltr at ${c.width}',
          );
          final ltr = measureParts(tester, s.parts);
          expectNoErrors(
            await pumpListScreen(
              tester,
              _atTop(s.build(c.input)),
              width: c.width,
              direction: TextDirection.rtl,
            ),
            on: '${s.name} rtl at ${c.width}',
          );
          final rtl = measureParts(tester, s.parts);
          expectPartsMirrored(s.parts, ltr, rtl, c.width);
        },
        cases: kScreenCases,
        describe: s.describe == null
            ? null
            : (RowCase<T> c) => 'width: ${c.width}, ${s.describe!(c.input)}',
      );
    });
  });
}
