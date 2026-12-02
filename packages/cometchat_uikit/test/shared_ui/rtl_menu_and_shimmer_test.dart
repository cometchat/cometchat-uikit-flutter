// F9 (PR 661 review): two RTL bugs the widened RTL guard found.
//
// * WidgetPositionUtil placed a row's options menu 65% across from the left
//   in every direction, so in RTL it opened on the far side from the row's
//   options. It now opens at the mirrored position.
// * The loading shimmer swept left to right in every direction. It now
//   sweeps from the start side to the end side.
//
//   flutter test test/shared_ui/rtl_menu_and_shimmer_test.dart
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(400, 800);

void main() {
  group('a row\'s options menu', () {
    /// Opens a menu at WidgetPositionUtil's position for a 360-wide row
    /// placed [rowLeft] from the left, in [d], and returns the menu's rect.
    Future<Rect> menuRect(
      WidgetTester tester,
      TextDirection d,
      double rowLeft,
    ) async {
      tester.view.physicalSize = _screen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final row = GlobalKey();
      // A fresh app each time, so the previous menu's route is gone.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, page) =>
              Directionality(textDirection: d, child: page!),
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  left: rowLeft,
                  top: 100,
                  child: SizedBox(key: row, width: 360, height: 56),
                ),
              ],
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(Scaffold));
      final position = WidgetPositionUtil.getWidgetPosition(context, row)!;
      unawaited(
        showMenu<int>(
          context: context,
          position: position,
          items: const [
            PopupMenuItem(
              value: 1,
              child: SizedBox(width: 100, child: Text('x')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      return tester.getRect(find.byType(PopupMenuItem<int>));
    }

    testWidgets('opens at the mirrored position in RTL', (tester) async {
      // The RTL row is the LTR row mirrored: 10 px from the right edge
      // instead of 10 px from the left.
      final ltr = await menuRect(tester, TextDirection.ltr, 10);
      final rtl = await menuRect(
        tester,
        TextDirection.rtl,
        _screen.width - 10 - 360,
      );
      expect(rtl.top, ltr.top);
      expect(rtl.width, ltr.width);
      expect(rtl.right, closeTo(_screen.width - ltr.left, 0.5));
    });
  });

  group('the loading shimmer', () {
    /// The shimmer over a plain full-size box in [d], painted at a fixed
    /// moment of its sweep, as RGBA bytes.
    Future<(Uint8List, int, int)> paint(
      WidgetTester tester,
      TextDirection d, {
      LinearGradient? gradient,
    }) async {
      final boundary = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: d,
          child: Center(
            child: RepaintBoundary(
              key: boundary,
              child: SizedBox(
                width: 200,
                height: 20,
                child: CometChatShimmerEffect(
                  linearGradient: gradient,
                  colorPalette: CometChatThemeHelper.getColorPalette(
                    tester.element(find.byType(Center)),
                  ),
                  child: Container(color: const Color(0xFFFFFFFF)),
                ),
              ),
            ),
          ),
        ),
      );
      // A quarter of the way through the sweep: off-centre, so a sweep in
      // the wrong direction shows.
      await tester.pump(const Duration(milliseconds: 250));
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      late Uint8List bytes;
      late int w, h;
      await tester.runAsync(() async {
        final ui.Image image = await render.toImage();
        w = image.width;
        h = image.height;
        bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        image.dispose();
      });
      return (bytes, w, h);
    }

    testWidgets('sweeps from the start side: RTL is LTR mirrored', (
      tester,
    ) async {
      final (ltr, w, h) = await paint(tester, TextDirection.ltr);
      final (rtl, _, _) = await paint(tester, TextDirection.rtl);
      var mirrored = 0, same = 0, total = 0;
      for (var y = 0; y < h; y += 4) {
        for (var x = 0; x < w; x += 4) {
          final a = (y * w + x) * 4;
          final m = (y * w + (w - 1 - x)) * 4;
          total++;
          if ((rtl[a] - ltr[m]).abs() <= 2) mirrored++;
          if ((rtl[a] - ltr[a]).abs() <= 2) same++;
        }
      }
      // Every sampled pixel of RTL matches its mirror in LTR, and the sweep
      // is off-centre, so RTL is not simply the LTR image.
      expect(mirrored, total, reason: '$mirrored of $total mirrored');
      expect(same, lessThan(total), reason: 'RTL drew the LTR image');
    });

    // PR 661 round 2, F12: a caller's gradient built from Alignment has a
    // fixed orientation, so its slide doesn't flip either.
    testWidgets('a caller\'s non-directional gradient slides the same way '
        'in RTL', (tester) async {
      const gradient = LinearGradient(
        colors: [Color(0xFFDDDDDD), Color(0xFF999999), Color(0xFF555555)],
        stops: [0.1, 0.3, 0.4],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      );
      final (ltr, w, h) = await paint(
        tester,
        TextDirection.ltr,
        gradient: gradient,
      );
      final (rtl, _, _) = await paint(
        tester,
        TextDirection.rtl,
        gradient: gradient,
      );
      var same = 0, total = 0;
      for (var y = 0; y < h; y += 4) {
        for (var x = 0; x < w; x += 4) {
          final a = (y * w + x) * 4;
          total++;
          if ((rtl[a] - ltr[a]).abs() <= 2) same++;
        }
      }
      expect(same, total, reason: '$same of $total unchanged');
    });
  });
}
