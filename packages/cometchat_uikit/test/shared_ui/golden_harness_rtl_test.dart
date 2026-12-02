// FL5.1 (ENG-41279), Phase 4 batches 2 and 3: both shared golden harnesses
// render an Arabic, right-to-left variant of every light/dark golden. These
// check the variant really is Arabic and RTL, and that a scenario placed
// with a physical alignment lands on the mirrored side.
//
//   flutter test test/shared_ui/golden_harness_rtl_test.dart
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/golden_harness.dart';
import '../helpers/golden_message_harness.dart' as message;

const _box = Size(375, 200);

Future<BuildContext> _pump(
  WidgetTester tester, {
  Locale locale = const Locale('en'),
  TextDirection textDirection = TextDirection.ltr,
  AlignmentGeometry alignment = Alignment.topCenter,
}) async {
  late BuildContext inside;
  await tester.pumpWidget(
    Center(
      child: SizedBox.fromSize(
        size: _box,
        child: goldenThemed(
          brightness: Brightness.light,
          size: goldenScreen,
          locale: locale,
          textDirection: textDirection,
          alignment: alignment,
          child: Builder(
            builder: (context) {
              inside = context;
              return const SizedBox(key: Key('probe'), width: 40, height: 40);
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return inside;
}

void main() {
  testWidgets('by default a scenario is English and left to right', (
    tester,
  ) async {
    final context = await _pump(tester);
    expect(Directionality.of(context), TextDirection.ltr);
    expect(Translations.of(context).localeName, 'en');
  });

  testWidgets('the RTL variant is Arabic and right to left', (tester) async {
    final context = await _pump(
      tester,
      locale: goldenRtlLocale,
      textDirection: TextDirection.rtl,
    );
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Translations.of(context).localeName, 'ar');
  });

  testWidgets('English in RTL keeps English strings', (tester) async {
    final context = await _pump(tester, textDirection: TextDirection.rtl);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Translations.of(context).localeName, 'en');
  });

  for (final (name, physical) in [
    ('topLeft', Alignment.topLeft),
    ('centerRight', Alignment.centerRight),
  ]) {
    testWidgets('a physical $name is mirrored in RTL', (tester) async {
      await _pump(tester, alignment: physical);
      final ltr = tester.getRect(find.byKey(const Key('probe')));
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        alignment: physical,
        textDirection: TextDirection.rtl,
      );
      final rtl = tester.getRect(find.byKey(const Key('probe')));
      final left = tester.getTopLeft(find.byType(MaterialApp)).dx;
      final right = tester.getTopRight(find.byType(MaterialApp)).dx;
      expect(rtl.left - left, closeTo(right - ltr.right, 0.01));
      expect(rtl.top, ltr.top);
    });
  }

  testWidgets('a directional alignment is left to follow the direction', (
    tester,
  ) async {
    await _pump(
      tester,
      alignment: AlignmentDirectional.topStart,
      textDirection: TextDirection.rtl,
    );
    final probe = tester.getRect(find.byKey(const Key('probe')));
    final right = tester.getTopRight(find.byType(MaterialApp)).dx;
    expect(probe.right, closeTo(right, 0.01));
  });

  group('message harness', () {
    Future<Rect> probe(
      WidgetTester tester,
      TextDirection direction,
      AlignmentGeometry alignment,
    ) async {
      late BuildContext inside;
      await tester.pumpWidget(
        Center(
          child: SizedBox.fromSize(
            size: _box,
            child: message.goldenThemed(
              brightness: Brightness.light,
              size: _box,
              textDirection: direction,
              alignment: alignment,
              padding: EdgeInsets.zero,
              child: Builder(
                builder: (context) {
                  inside = context;
                  return const SizedBox(
                    key: Key('probe'),
                    width: 40,
                    height: 40,
                  );
                },
              ),
            ),
          ),
        ),
      );
      expect(Directionality.of(inside), direction);
      return tester.getRect(find.byKey(const Key('probe')));
    }

    testWidgets('a sent bubble moves to the left in RTL, as in the list', (
      tester,
    ) async {
      final sent = message.goldenRowAlignment(BubbleAlignment.right);
      final ltr = await probe(tester, TextDirection.ltr, sent);
      await tester.pumpWidget(const SizedBox());
      final rtl = await probe(tester, TextDirection.rtl, sent);
      final box = tester.getRect(find.byType(SizedBox).first);
      expect(ltr.right, closeTo(box.right, 0.01));
      expect(rtl.left, closeTo(box.left, 0.01));
    });

    testWidgets('a directional alignment is left to follow the direction', (
      tester,
    ) async {
      final rtl = await probe(
        tester,
        TextDirection.rtl,
        AlignmentDirectional.centerStart,
      );
      final box = tester.getRect(find.byType(SizedBox).first);
      expect(rtl.right, closeTo(box.right, 0.01));
    });
  });
}
