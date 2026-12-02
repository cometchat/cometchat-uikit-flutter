import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show Bidi;

/// The direction of the language of the keyboard the user has selected, on
/// iOS only (Phase 4, 16 Nov). Null on every other platform, and on iOS
/// until the keyboard reports a language.
///
/// Flutter can't see the keyboard language, so the kit's plugin tells it:
/// on iOS it listens for the system's keyboard-language change notification
/// and reports the focused field's language. Android, web and desktop use
/// the first letter of the cursor's line instead (see `cursorLineDirection`);
/// Android doesn't announce a language switch inside the same keyboard, and
/// browsers and desktop don't expose the language at all.
class KeyboardDirection {
  KeyboardDirection._();

  static const MethodChannel _channel = MethodChannel(
    'cometchat_chat_uikit/keyboard',
  );

  static final ValueNotifier<TextDirection?> _direction = ValueNotifier(null);
  static bool _started = false;

  /// The keyboard language's direction; starts listening on first use.
  static ValueListenable<TextDirection?> get listenable {
    _start();
    return _direction;
  }

  /// Test hook: sets the direction as the plugin would.
  @visibleForTesting
  static void debugSet(TextDirection? direction) {
    _started = true;
    _direction.value = direction;
  }

  /// The direction of [language] (a BCP 47 tag such as "ar" or "en-US"), or
  /// null when it isn't a written language ("emoji", "dictation", none).
  @visibleForTesting
  static TextDirection? directionOf(String? language) {
    if (language == null || language.isEmpty) return null;
    final code = language.split(RegExp('[-_]')).first.toLowerCase();
    if (code == 'emoji' || code == 'dictation' || code.length < 2) return null;
    return Bidi.isRtlLanguage(code) ? TextDirection.rtl : TextDirection.ltr;
  }

  static void _start() {
    if (_started) return;
    _started = true;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'keyboardLanguage') {
        _update(call.arguments as String?);
      }
    });
    _channel
        .invokeMethod<String>('startKeyboardLanguage')
        .then(_update, onError: (_) {});
  }

  /// Keeps the last written language when the emoji keyboard or dictation
  /// comes up.
  static void _update(String? language) {
    final direction = directionOf(language);
    if (direction != null) _direction.value = direction;
  }
}
