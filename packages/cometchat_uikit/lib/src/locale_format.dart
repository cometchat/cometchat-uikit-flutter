import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../shared_ui/l10n/translations.dart';

/// Dates, times and digits in the kit's own language (FL3.1, ENG-41276).
///
/// The kit's language is the one its strings resolved to
/// ([Translations.localeName]): the app's locale when the kit has a
/// translation for it, English otherwise. It is not the layout direction, so
/// an English app forced to RTL keeps English dates and Western digits.
///
/// Only text the kit formats itself goes through here. Strings a developer
/// supplies (a `dateTimeFormatterCallback`, a custom date string) are shown
/// as given.

/// The kit's language at [context], for example `ar` or `en`.
String kitLocaleOf(BuildContext context) => Translations.of(context).localeName;

/// Whether [locale] writes numbers with Arabic-Indic digits (٠١٢٣٤٥٦٧٨٩).
///
/// Arabic does, as the design shows ("٤:٥٦ م", "١٢ يناير"). Flutter's date
/// formatting prints Western digits for `ar` and most Arabic regions, so the
/// kit converts them itself.
bool usesArabicIndicDigits(String locale) =>
    Intl.shortLocale(locale).toLowerCase() == 'ar';

const _arabicIndic = '٠١٢٣٤٥٦٧٨٩';

/// [text] with its Western digits written the way [locale] writes them.
String withLocaleDigits(String text, String locale) {
  if (!usesArabicIndicDigits(locale)) return text;
  final out = StringBuffer();
  for (final unit in text.runes) {
    final i = unit >= 0x30 && unit <= 0x39 ? unit - 0x30 : -1;
    out.write(i >= 0 ? _arabicIndic[i] : String.fromCharCode(unit));
  }
  return out.toString();
}

/// The text direction of [locale]'s script: right to left for Arabic,
/// left to right otherwise. A date takes the direction of the language it is
/// written in, so "4:56 PM" stays in that order inside an RTL screen.
TextDirection textDirectionOfLocale(String locale) =>
    Bidi.isRtlLanguage(locale) ? TextDirection.rtl : TextDirection.ltr;

/// The direction of a sentence the kit writes itself ("Delete this chat?",
/// "Loading...", "Cara is typing..."): its language's, not the screen's
/// (Phase 4 decision D-d). In Arabic both are right to left; in an English
/// kit set to RTL the sentence stays left to right, so its full stop or
/// question mark stays at its end. Pair it with the screen's start
/// alignment (`screenStartAlign`) where the text is not centred.
TextDirection kitTextDirection(BuildContext context) =>
    textDirectionOfLocale(kitLocaleOf(context));

/// [date] formatted with [pattern] in [locale], with the locale's digits.
///
/// Falls back to the default locale (English) when the app hasn't loaded
/// [locale]'s date data. It is loaded by `GlobalMaterialLocalizations.delegate`,
/// which `Translations.localizationsDelegates` includes.
String formatDateIn(String locale, String pattern, DateTime date) {
  String text;
  try {
    text = DateFormat(pattern, locale).format(date);
  } catch (_) {
    // The default locale needs no loaded data; it is what the kit used
    // before (FL3.1).
    text = DateFormat(pattern).format(date);
  }
  return withLocaleDigits(text, locale);
}

/// [date] formatted with [pattern] in the kit's language at [context].
String formatKitDate(BuildContext context, String pattern, DateTime date) =>
    formatDateIn(kitLocaleOf(context), pattern, date);

/// [text] sealed in the direction of [locale]'s script with invisible
/// Unicode isolates (LRI U+2066 or RLI U+2067, closed by PDI U+2069).
///
/// For a date or time the kit formats and hands to a widget that draws it in
/// the screen's direction, so "11 November, 5:40 PM" keeps its order inside
/// an RTL screen. Only for text that is drawn, never for text that is sent,
/// stored or copied (O10).
///
/// When [screen] is given and the locale already reads in that direction,
/// [text] is returned as it is: nothing needs sealing, and an English app in
/// a left-to-right screen keeps the same date strings as before 6.5.0.
String isolateInLocaleDirection(
  String text,
  String locale, {
  TextDirection? screen,
}) {
  final direction = textDirectionOfLocale(locale);
  if (screen != null && direction == screen) return text;
  final open = direction == TextDirection.rtl ? '\u2067' : '\u2066';
  return '$open$text\u2069';
}

/// [text] with its digits written the way the kit's language at [context]
/// writes them (FL3.1): for counts, durations and sizes the kit draws.
String kitDigits(BuildContext context, String text) =>
    withLocaleDigits(text, kitLocaleOf(context));
