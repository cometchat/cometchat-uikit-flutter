// ENG-41363: which side of the conversation a message sits on. The value a
// message carries never changes with the direction (a custom template that
// tests for BubbleAlignment.right still means "sent"); the side it lands on
// does. These properties place a bubble of random width in a row of random
// width, the way Align does, and check where it lands.
//
//   flutter test test/property/bubble_side_property_test.dart
import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/src/bubble_side.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/generators.dart';

class _Case {
  _Case(Random r)
    : alignment = r.pick(BubbleAlignment.values),
      direction = r.pick(TextDirection.values),
      row = 120 + r.nextDouble() * 900,
      bubbleFraction = 0.05 + r.nextDouble() * 0.9;

  final BubbleAlignment alignment;
  final TextDirection direction;

  /// The width the bubble is placed in.
  final double row;
  final double bubbleFraction;

  double get bubble => row * bubbleFraction;

  /// The bubble's left edge in [dir], as Align places it.
  double leftIn(TextDirection dir) {
    final slack = Size(row - bubble, 0);
    return bubbleSide(alignment).resolve(dir).alongSize(slack).dx;
  }

  @override
  String toString() =>
      '$alignment $direction row=${row.toStringAsFixed(1)} '
      'bubble=${bubble.toStringAsFixed(1)}';
}

const _cases = 400;
const _eps = 1e-6;

void main() {
  test('RTL places every bubble where LTR does, reflected', () {
    forAll(_Case.new, (c) {
      final ltrLeft = c.leftIn(TextDirection.ltr);
      final rtlLeft = c.leftIn(TextDirection.rtl);
      expect(rtlLeft, closeTo(c.row - c.bubble - ltrLeft, _eps));
    }, cases: _cases);
  });

  test('a sent message touches the end edge: the right in LTR, the left in '
      'RTL', () {
    forAll((r) => _Case(r), (c) {
      if (c.alignment != BubbleAlignment.right) return;
      final left = c.leftIn(c.direction);
      if (c.direction == TextDirection.ltr) {
        expect(left + c.bubble, closeTo(c.row, _eps));
      } else {
        expect(left, closeTo(0, _eps));
      }
    }, cases: _cases);
  });

  test('a received message (and every message in a leftAligned list) '
      'touches the start edge', () {
    forAll((r) => _Case(r), (c) {
      if (c.alignment != BubbleAlignment.left) return;
      final left = c.leftIn(c.direction);
      if (c.direction == TextDirection.ltr) {
        expect(left, closeTo(0, _eps));
      } else {
        expect(left + c.bubble, closeTo(c.row, _eps));
      }
    }, cases: _cases);
  });

  test('an action message is centred in both directions', () {
    forAll((r) => _Case(r), (c) {
      if (c.alignment != BubbleAlignment.center) return;
      expect(c.leftIn(c.direction), closeTo((c.row - c.bubble) / 2, _eps));
    }, cases: _cases);
  });

  test('sent and received always land on opposite sides', () {
    forAll((r) => (r.pick(TextDirection.values), 120 + r.nextDouble() * 900), (
      input,
    ) {
      final (dir, row) = input;
      const bubble = 60.0;
      double leftOf(BubbleAlignment a) {
        final slack = Size(row - bubble, 0);
        return bubbleSide(a).resolve(dir).alongSize(slack).dx;
      }

      final sent = leftOf(BubbleAlignment.right);
      final received = leftOf(BubbleAlignment.left);
      expect(sent, isNot(closeTo(received, _eps)));
      expect(
        sent > received,
        dir == TextDirection.ltr,
        reason: 'sent is right of received only in LTR',
      );
    }, cases: _cases);
  });
}
