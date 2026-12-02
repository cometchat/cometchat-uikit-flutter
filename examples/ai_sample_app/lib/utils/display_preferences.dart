import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The UI Kit's layout direction picked in the profile menu's "Layout
/// direction" menu (RTL ENG-41329 FL1.4), kept across launches.
///
/// The direction goes to the UI Kit: `UIKitSettings.layoutDirection` at init
/// and [CometChatUIKit.setLayoutDirection] after, which applies to screens
/// opened afterwards (ENG-41244 decision 3). Like a customer's app that sets
/// the kit to RTL, the app lays out its own screens the same way: main.dart
/// wraps the app in [directionListenable] when it is LTR or RTL. Auto follows
/// the language, so a phone in Arabic is right to left.
///
/// The language is the phone's: the app has no language picker.
class DisplayPreferences {
  DisplayPreferences._();

  /// Where earlier builds saved a language picked in the app. Cleared at
  /// launch, so a phone left on a picked language follows its own again.
  static const String _legacyLanguageKey = 'cc_language';
  static const String _directionKey = 'cc_layout_direction';

  /// The direction picked, for `UIKitSettings.layoutDirection` and for the
  /// app's own screens; main.dart rebuilds the app when it changes.
  static final ValueNotifier<CometChatLayoutDirection> directionListenable =
      ValueNotifier(CometChatLayoutDirection.auto);

  /// The direction for `UIKitSettings.layoutDirection`, so every init (at
  /// launch and after new credentials) starts in the one picked.
  static CometChatLayoutDirection get direction => directionListenable.value;

  /// Restores the saved direction. Call before the UI Kit's init and
  /// `runApp`.
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyLanguageKey);
    directionListenable.value =
        CometChatLayoutDirection.values.asNameMap()[prefs.getString(
          _directionKey,
        )] ??
        CometChatLayoutDirection.auto;
  }

  /// Lays the UI Kit out in [direction], from the next screen opened.
  static Future<void> setDirection(CometChatLayoutDirection direction) async {
    directionListenable.value = direction;
    CometChatUIKit.setLayoutDirection(direction);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_directionKey, direction.name);
  }
}
