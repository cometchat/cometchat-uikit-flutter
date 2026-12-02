/// Shared harness for the light + dark component goldens.
///
/// Every golden built on this renders the real Kit widget twice, once under
/// `ThemeData.light()` and once under `ThemeData.dark()`, side by side in one
/// PNG. Each scenario gets its own `MaterialApp`, so the widget under test has
/// the ancestors it has in an app: Navigator, Overlay, ScaffoldMessenger,
/// Directionality, Material, the Kit's localizations and a real MediaQuery
/// size (several Kit widgets size themselves off `MediaQuery.sizeOf`).
library;

import 'package:alchemist/alchemist.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The Arabic, right-to-left variant every [lightDarkGolden] also renders
/// (FL5.1, ENG-41279), into `<fileName>_rtl.png` next to the LTR one.
const Locale goldenRtlLocale = Locale('ar');

/// One themed scenario: [child] on the Kit's `background1` for [brightness],
/// in [locale] and [textDirection] (English, left to right by default). A
/// physical [alignment] is mirrored in RTL (see [_forDirection]).
Widget goldenThemed({
  required Brightness brightness,
  required Size size,
  required Widget child,
  AlignmentGeometry alignment = Alignment.topCenter,
  Locale locale = const Locale('en'),
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MediaQuery(
    data: MediaQueryData(size: size, platformBrightness: brightness),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark
          ? ThemeData.dark()
          : ThemeData.light(),
      localizationsDelegates: Translations.localizationsDelegates,
      locale: locale,
      supportedLocales: [locale],
      // The direction is set on its own, not left to the locale, so a
      // scenario can also be English in RTL (the kit's global setting).
      builder: (context, page) =>
          Directionality(textDirection: textDirection, child: page!),
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: CometChatThemeHelper.getColorPalette(
            context,
          ).background1,
          body: Align(
            alignment: _forDirection(alignment, textDirection),
            child: child,
          ),
        ),
      ),
    ),
  );
}

/// The phone the scenarios pretend to run on. Kit widgets read this through
/// `MediaQuery.sizeOf`: the avatar derives its initials size from it and the
/// bubbles their maximum width, so it has to be a real screen and not the
/// (often much smaller) scenario box.
const Size goldenScreen = Size(375, 812);

/// Loads every asset image in the tree, then pumps.
///
/// The Kit's icons are `Image.asset`s, and an asset resolves on a real async
/// turn that a bare `pump` never reaches, so without this they are missing
/// from the picture. With [settle] false a fixed number of frames is pumped
/// instead of settling, for widgets that animate forever (shimmer, marquee,
/// ringing avatars).
PumpAction loadImagesThenPump({bool settle = true, int frames = 3}) {
  return (WidgetTester tester) async {
    Future<void> pump() async {
      if (settle) {
        await tester.pumpAndSettle();
        return;
      }
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await pump();
    await tester.runAsync(() async {
      final pending = <Future<void>>[];
      for (final element in find.byType(Image).evaluate()) {
        pending.add(precacheImage((element.widget as Image).image, element));
      }
      await Future.wait(pending);
    });
    await pump();
  };
}

/// A golden with a `light` and a `dark` scenario of the same widget.
///
/// [builder] is called once per theme so the two scenarios never share a
/// widget instance, a bloc or a controller. Pass `settle: false` for widgets
/// that never stop animating.
///
/// Unless [rtl] is false, a second golden, `<fileName>_rtl`, renders the same
/// scenarios in Arabic and right to left (FL5.1, ENG-41279). The CI variant
/// draws text as blocks, so it checks the layout; text direction, digits and
/// dates are checked by widget tests.
void lightDarkGolden(
  String description, {
  required String fileName,
  required Size size,
  required Widget Function() builder,
  Size screen = goldenScreen,
  AlignmentGeometry alignment = Alignment.topCenter,
  bool settle = true,
  Future<void> Function(WidgetTester tester)? interact,
  Duration? drain,
  bool rtl = true,
}) {
  for (final (suffix, label, locale, direction) in [
    ('', '', const Locale('en'), TextDirection.ltr),
    if (rtl) ('_rtl', ' (RTL, Arabic)', goldenRtlLocale, TextDirection.rtl),
  ]) {
    _lightDarkGolden(
      '$description$label',
      fileName: '$fileName$suffix',
      size: size,
      builder: builder,
      screen: screen,
      alignment: alignment,
      settle: settle,
      interact: interact,
      drain: drain,
      locale: locale,
      textDirection: direction,
    );
  }
}

void _lightDarkGolden(
  String description, {
  required String fileName,
  required Size size,
  required Widget Function() builder,
  required Size screen,
  required AlignmentGeometry alignment,
  required bool settle,
  required Future<void> Function(WidgetTester tester)? interact,
  required Duration? drain,
  required Locale locale,
  required TextDirection textDirection,
}) {
  goldenTest(
    description,
    fileName: fileName,
    pumpBeforeTest: loadImagesThenPump(settle: settle),
    // [interact] drives the widgets into the state to capture (alchemist does
    // not pump after it, so it pumps itself). [drain] then runs the clock
    // forward once the picture is taken, for widgets that leave timers
    // pending (typing debounce, snack bars) which would fail the test.
    whilePerforming: (tester) async {
      await interact?.call(tester);
      return () async {
        if (drain != null) await tester.pump(drain);
      };
    },
    builder: () => GoldenTestGroup(
      scenarioConstraints: BoxConstraints.tightFor(
        width: size.width,
        height: size.height,
      ),
      children: [
        for (final brightness in Brightness.values.reversed)
          GoldenTestScenario(
            name: brightness.name,
            child: goldenThemed(
              brightness: brightness,
              size: screen,
              alignment: alignment,
              locale: locale,
              textDirection: textDirection,
              child: builder(),
            ),
          ),
      ],
    ),
  );
}

/// [alignment] as the scenario should place it in [direction]: a physical
/// [Alignment] (`topLeft`) is mirrored in RTL, so the RTL golden places the
/// widget where the LTR one would after mirroring. Directional values already
/// follow the direction.
AlignmentGeometry _forDirection(
  AlignmentGeometry alignment,
  TextDirection direction,
) => alignment is Alignment && direction == TextDirection.rtl
    ? Alignment(-alignment.x, alignment.y)
    : alignment;
