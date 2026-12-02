// FL3.1 (ENG-41276), batch 4a: dates and digits in the kit's language.
//
//   flutter test test/src/locale_format_test.dart
import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/src/locale_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _at = DateTime(2026, 11, 11, 16, 56);

Future<String> _localeIn(WidgetTester tester, Locale locale) async {
  late String result;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: Translations.localizationsDelegates,
      supportedLocales: Translations.supportedLocales,
      home: Builder(
        builder: (context) {
          result = kitLocaleOf(context);
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pumpAndSettle();
  return result;
}

void main() {
  group('digits', () {
    test(
      'Arabic writes Arabic-Indic digits; other languages are untouched',
      () {
        expect(
          withLocaleDigits('4:56 - 11/11/2026', 'ar'),
          '٤:٥٦ - ١١/١١/٢٠٢٦',
        );
        expect(withLocaleDigits('0123456789', 'ar_EG'), '٠١٢٣٤٥٦٧٨٩');
        for (final l in ['en', 'en_US', 'de', 'fr', 'hi']) {
          expect(withLocaleDigits('4:56 PM', l), '4:56 PM', reason: l);
        }
        expect(withLocaleDigits('no digits', 'ar'), 'no digits');
        expect(withLocaleDigits('', 'ar'), '');
      },
    );

    // Property: converting keeps every non-digit character and its position,
    // and maps each Western digit to exactly one Arabic-Indic digit.
    test('property: only digits change, one for one', () {
      final r = Random(41276);
      const pool = '0123456789 :/-,.APMampمabc😀';
      for (var i = 0; i < 400; i++) {
        final runes = [
          for (var k = 0; k < r.nextInt(20); k++)
            pool.runes.elementAt(r.nextInt(pool.runes.length)),
        ];
        final input = String.fromCharCodes(runes);
        final out = withLocaleDigits(input, 'ar').runes.toList();
        expect(out.length, runes.length, reason: input);
        for (var k = 0; k < runes.length; k++) {
          final c = runes[k];
          if (c >= 0x30 && c <= 0x39) {
            expect(out[k], 0x0660 + (c - 0x30), reason: input);
          } else {
            expect(out[k], c, reason: input);
          }
        }
      }
    });
  });

  test('direction follows the language\'s script', () {
    expect(textDirectionOfLocale('ar'), TextDirection.rtl);
    expect(textDirectionOfLocale('ar_EG'), TextDirection.rtl);
    expect(textDirectionOfLocale('en'), TextDirection.ltr);
    expect(textDirectionOfLocale('de'), TextDirection.ltr);
  });

  test('isolates seal a string in its language\'s direction', () {
    expect(isolateInLocaleDirection('4:56 PM', 'en'), '\u20664:56 PM\u2069');
    expect(isolateInLocaleDirection('٤:٥٦ م', 'ar'), '\u2067٤:٥٦ م\u2069');
  });

  testWidgets('dates format in the locale, with its digits', (tester) async {
    // Loads the date data the way an app does (GlobalMaterialLocalizations).
    await _localeIn(tester, const Locale('ar'));
    expect(formatDateIn('ar', 'h:mm a', _at), '٤:٥٦ م');
    expect(formatDateIn('ar', 'd MMMM', _at), '١١ نوفمبر');
    expect(formatDateIn('en', 'h:mm a', _at), '4:56 PM');
    expect(formatDateIn('en', 'd MMM, yyyy', _at), '11 Nov, 2026');
  });

  test('a locale with no date data falls back to English', () {
    expect(formatDateIn('zz', 'h:mm a', _at), '4:56 PM');
  });

  testWidgets('the kit\'s language is the one its strings resolved to', (
    tester,
  ) async {
    expect(await _localeIn(tester, const Locale('ar')), 'ar');
    expect(await _localeIn(tester, const Locale('en')), 'en');
  });
}
