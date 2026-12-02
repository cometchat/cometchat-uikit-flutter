// F8 (PR 661 review): the mirror helper must fail a layout that doesn't
// mirror. It used to compare the LTR and RTL rects as unordered sets, so two
// same-size pieces that stayed put (or swapped) passed.
//
//   flutter test test/helpers_rtl_mirror_test.dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/rtl_mirror.dart';

const _a = Key('A');
const _b = Key('B');
const _frame = Key('frame');

/// A 200×50 frame with box A at [aLeft] and box B at [bLeft], both 20×20,
/// placed by physical left offsets the caller picks per direction.
Widget _boxes(
  TextDirection d,
  double aLeft,
  double bLeft, {
  double bSize = 20,
}) => Directionality(
  textDirection: d,
  child: Center(
    child: SizedBox(
      key: _frame,
      width: 200,
      height: 50,
      child: Stack(
        children: [
          Positioned(
            left: aLeft,
            top: 0,
            child: const SizedBox(key: _a, width: 20, height: 20),
          ),
          Positioned(
            left: bLeft,
            top: 0,
            child: SizedBox(key: _b, width: bSize, height: bSize),
          ),
        ],
      ),
    ),
  ),
);

Future<bool> _passes(
  WidgetTester tester,
  Widget Function(TextDirection) build,
) async {
  try {
    await expectMirrored(
      tester,
      build: build,
      frame: find.byKey(_frame),
      measure: () => [
        tester.getRect(find.byKey(_a)),
        tester.getRect(find.byKey(_b)),
      ],
    );
    return true;
  } on TestFailure {
    return false;
  }
}

void main() {
  testWidgets('a layout that mirrors passes', (tester) async {
    // A sits 10 px from the start side, B 50 px from it.
    expect(
      await _passes(
        tester,
        (d) => d == TextDirection.ltr
            ? _boxes(d, 10, 50)
            : _boxes(d, 200 - 10 - 20, 200 - 50 - 20),
      ),
      isTrue,
    );
  });

  testWidgets('two same-size pieces that stay on their side fail', (
    tester,
  ) async {
    // A on the left and B on the right in both directions: as a set the
    // reflection equals the original, but nothing mirrored.
    expect(await _passes(tester, (d) => _boxes(d, 0, 180)), isFalse);
  });

  testWidgets('two same-size pieces that swap places fail', (tester) async {
    // In RTL, A takes where B's reflection should be and the other way
    // round: the right set of rects, on the wrong pieces.
    expect(
      await _passes(
        tester,
        (d) => d == TextDirection.ltr ? _boxes(d, 10, 50) : _boxes(d, 130, 170),
      ),
      isFalse,
    );
  });

  testWidgets('a check where nothing moves fails', (tester) async {
    // Both boxes centred: the reflection is the same rects, so the check
    // can't tell mirrored from unmirrored.
    expect(await _passes(tester, (d) => _boxes(d, 90, 90)), isFalse);
  });
}
