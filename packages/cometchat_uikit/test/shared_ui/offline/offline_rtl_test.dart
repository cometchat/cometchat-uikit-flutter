// RTL ENG-41329: offline's own screens follow the UI Kit's RTL rules.
//
// - The offline state's title and subtitle read in the kit language's
//   direction, so an English sentence keeps its full stop at the end in an
//   RTL screen.
// - The media placeholder's file name reads in its own direction (its "…" at
//   the end of an English name), and its size is in the kit language's
//   digits, like the file bubble's.

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/offline/offline_list_states.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/offline/offline_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(
  Widget child, {
  String language = 'en',
  TextDirection direction = TextDirection.rtl,
}) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: [Locale(language)],
  locale: Locale(language),
  builder: (context, child) =>
      Directionality(textDirection: direction, child: child!),
  home: Scaffold(body: SizedBox(width: 300, height: 300, child: child)),
);

Attachment _att({String name = 'photo.png', int size = 2048}) =>
    Attachment('https://cdn.example/x?sig=1', name, 'png', 'image/png', size);

void main() {
  group('Offline state in RTL', () {
    testWidgets('an English kit in an RTL screen: the title and subtitle read '
        'left to right, so the full stop stays at the end', (tester) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => OfflineListStates.view(
              context,
              'Connect to search',
              subtitle: 'Search needs an internet connection.',
            ),
          ),
        ),
      );
      final title = tester.widget<Text>(find.text('Connect to search'));
      final subtitle = tester.widget<Text>(
        find.text('Search needs an internet connection.'),
      );
      expect(title.textDirection, TextDirection.ltr);
      expect(subtitle.textDirection, TextDirection.ltr);
      expect(subtitle.textAlign, TextAlign.center);
    });

    testWidgets('an Arabic kit: right to left', (tester) async {
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) =>
                OfflineListStates.view(context, 'title', subtitle: 'subtitle'),
          ),
          language: 'ar',
        ),
      );
      expect(
        tester.widget<Text>(find.text('title')).textDirection,
        TextDirection.rtl,
      );
      expect(
        tester.widget<Text>(find.text('subtitle')).textDirection,
        TextDirection.rtl,
      );
    });
  });

  group('Offline media placeholder in RTL', () {
    testWidgets('an English file name in an RTL screen reads left to right, '
        'so its "…" lands at the end', (tester) async {
      await tester.pumpWidget(
        _app(OfflineMediaPlaceholder(attachment: _att())),
      );
      expect(
        tester.widget<Text>(find.text('photo.png')).textDirection,
        TextDirection.ltr,
      );
      expect(
        tester.widget<Text>(find.text('Available when online')).textDirection,
        TextDirection.ltr,
      );
    });

    testWidgets('an Arabic file name in an LTR screen reads right to left', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          OfflineMediaPlaceholder(attachment: _att(name: 'صورة.png')),
          direction: TextDirection.ltr,
        ),
      );
      expect(
        tester.widget<Text>(find.text('صورة.png')).textDirection,
        TextDirection.rtl,
      );
    });

    testWidgets('an Arabic kit writes the size in Arabic digits', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          OfflineMediaPlaceholder(attachment: _att(size: 3 * 1024 * 1024)),
          language: 'ar',
        ),
      );
      expect(find.text('٣.٠ MB'), findsOneWidget);
      expect(find.text('3.0 MB'), findsNothing);
    });

    testWidgets('an English kit keeps Western digits', (tester) async {
      await tester.pumpWidget(
        _app(OfflineMediaPlaceholder(attachment: _att())),
      );
      expect(find.text('2 KB'), findsOneWidget);
    });
  });
}
