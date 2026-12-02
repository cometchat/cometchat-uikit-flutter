// FL3.1 (ENG-41276), batch 4c: the direction of text someone typed comes
// from its first letter with a strong direction.
//
//   flutter test test/src/content_direction_test.dart
import 'dart:math';

import 'package:cometchat_chat_uikit/src/content_direction.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;

void main() {
  test('the first strong letter decides', () {
    expect(contentDirection('Hello!'), _ltr);
    expect(contentDirection('مرحبا'), _rtl);
    expect(contentDirection('Hi مرحبا'), _ltr);
    expect(contentDirection('مرحبا hi'), _rtl);
    expect(contentDirection('שלום'), _rtl);
    expect(contentDirection('😏Ndnsj'), _ltr);
    expect(contentDirection('  ...!? 123 مرحبا'), _rtl);
    expect(contentDirection('**bold** text'), _ltr);
  });

  test('mentions, links and emails are skipped', () {
    expect(contentDirection('<@uid:superhero1> مرحبا'), _rtl);
    expect(contentDirection('<@all:all> مرحبا'), _rtl);
    expect(contentDirection('https://example.com مرحبا'), _rtl);
    expect(contentDirection('www.example.com مرحبا'), _rtl);
    expect(contentDirection('a@b.com مرحبا'), _rtl);
    expect(contentDirection('<@uid:abc> hello'), _ltr);
    expect(contentDirection('Email:a@b.com مرحبا'), _rtl);
    expect(contentDirection('(a@b.com) مرحبا'), _rtl);
    expect(contentDirection('<@all:all>مرحبا'), _rtl);
  });

  // A long word with no spaces made the old skip pattern backtrack: 4,000
  // characters of `a@` took about 50 seconds, from a message anyone can send.
  test('long words without spaces stay fast', () {
    for (final unit in ['a', 'a@', 'a.', 'a@b', '@.', '<@uid:', 'https://']) {
      final text = unit * (40000 ~/ unit.length);
      final watch = Stopwatch()..start();
      contentDirection(text);
      contentDirection('$text مرحبا');
      expect(
        watch.elapsedMilliseconds,
        lessThan(1000),
        reason: '"$unit" repeated to ${text.length} characters',
      );
    }
  });

  test('no deciding letter gives null', () {
    for (final t in [
      null,
      '',
      '   ',
      '123',
      '😀👍',
      '...',
      'https://x.com',
      '<@uid:x>',
    ]) {
      expect(contentDirection(t), isNull, reason: '"$t"');
    }
  });

  // Property: neutrals in front never change the answer, and the answer is
  // the direction of the first letter added after them.
  test('property: leading neutrals do not decide', () {
    final r = Random(41276);
    const neutrals = [' ', '1', '!', '😀', '.', '-', '(', '#', '*', '٣'];
    const ltrWords = ['Hello', 'abc', 'Zed', 'été'];
    const rtlWords = ['مرحبا', 'שלום', 'سلام'];
    for (var i = 0; i < 400; i++) {
      final prefix = List.generate(
        r.nextInt(6),
        (_) => neutrals[r.nextInt(neutrals.length)],
      ).join();
      final rtlFirst = r.nextBool();
      final first = rtlFirst
          ? rtlWords[r.nextInt(rtlWords.length)]
          : ltrWords[r.nextInt(ltrWords.length)];
      final rest = r.nextBool() ? ' ${ltrWords.first}' : ' ${rtlWords.first}';
      final text = '$prefix$first$rest';
      expect(contentDirection(text), rtlFirst ? _rtl : _ltr, reason: text);
    }
  });

  testWidgets('with no deciding letter it falls back to the screen', (
    tester,
  ) async {
    late TextDirection got;
    await tester.pumpWidget(
      Directionality(
        textDirection: _rtl,
        child: Builder(
          builder: (context) {
            got = contentDirectionOr(context, '123');
            return const SizedBox();
          },
        ),
      ),
    );
    expect(got, _rtl);
  });

  // F3 (PR 661 review): an app that doesn't use RTL gets the same strings as
  // before 6.5.0, so no isolates in a left-to-right screen around
  // left-to-right text.
  group('isolatedAt', () {
    Future<String> at(
      WidgetTester tester,
      TextDirection screen,
      String text,
    ) async {
      late String out;
      await tester.pumpWidget(
        Directionality(
          textDirection: screen,
          child: Builder(
            builder: (context) {
              out = isolatedAt(context, text);
              return const SizedBox();
            },
          ),
        ),
      );
      return out;
    }

    testWidgets('left-to-right text in an LTR screen is left as it is', (
      tester,
    ) async {
      expect(await at(tester, _ltr, 'Bob'), 'Bob');
      expect(await at(tester, _ltr, 'You'), 'You');
      expect(await at(tester, _ltr, ''), '');
    });

    testWidgets('right-to-left text in an LTR screen is sealed', (
      tester,
    ) async {
      expect(await at(tester, _ltr, 'أحمد'), '\u2068أحمد\u2069');
    });

    testWidgets('any text in an RTL screen is sealed', (tester) async {
      expect(await at(tester, _rtl, 'Bob'), '\u2068Bob\u2069');
      expect(await at(tester, _rtl, 'أحمد'), '\u2068أحمد\u2069');
    });
  });

  // PR 661 round 2, F6: Arabic-Indic digits and Arabic punctuation are not
  // letters, so they don't make LTR text in an LTR app take isolates.
  test('hasRtlLetter counts letters only', () {
    expect(hasRtlLetter('Order \u0663'), isFalse);
    expect(hasRtlLetter('\u06F1\u06F2'), isFalse);
    expect(hasRtlLetter('a\u060C b\u061F'), isFalse);
    expect(hasRtlLetter('Bob'), isFalse);
    expect(hasRtlLetter('\u0623\u062D\u0645\u062F'), isTrue);
    expect(hasRtlLetter('\u05E9\u05DC\u05D5\u05DD'), isTrue);
  });

  testWidgets('isolatedAt leaves LTR text with Arabic digits alone in an LTR '
      'screen', (tester) async {
    late String out;
    await tester.pumpWidget(
      Directionality(
        textDirection: _ltr,
        child: Builder(
          builder: (context) {
            out = isolatedAt(context, 'Order \u0663');
            return const SizedBox();
          },
        ),
      ),
    );
    expect(out, 'Order \u0663');
  });

  // PR 661 round 2, F7: a stray isolate control in a user's text can't close
  // the kit's isolate early or swallow its closing mark.
  test('isolated removes isolate controls already in the text', () {
    expect(isolated('Bo\u2069b'), '\u2068Bob\u2069');
    expect(isolated('\u2067Bob'), '\u2068Bob\u2069');
    expect(isolated('\u2066\u2068x\u2069\u2069'), '\u2068x\u2069');
    expect(isolated('\u2069'), '');
    expect(isolated(''), '');
  });
}
