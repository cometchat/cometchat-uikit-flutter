import 'package:flutter/widgets.dart';

/// The direction the UI Kit lays its components out in.
///
/// Set it for the whole kit with `UIKitSettingsBuilder.layoutDirection`, or
/// change it later with `CometChatUIKit.setLayoutDirection`. A component's own
/// `layoutDirection` parameter overrides it for that component.
///
/// Layout direction and language are separate settings: this decides which
/// side things sit on, the app's locale decides which strings are shown.
/// Message text always keeps its own direction, whatever this is set to.
enum CometChatLayoutDirection {
  /// Follow the direction the app is already using: the [Directionality]
  /// that `MaterialApp` derives from its locale, or one the app sets itself.
  ///
  /// This is the default global value. Given to a single component, it
  /// means the same as not setting it: the component inherits.
  auto,

  /// Left to right.
  ltr,

  /// Right to left.
  rtl;

  /// The [TextDirection] this value stands for, or null for [auto], which has
  /// no fixed direction of its own.
  ///
  /// To find the direction actually in effect at a place in the widget tree,
  /// read `Directionality.of(context)` there.
  TextDirection? toTextDirection() => switch (this) {
    CometChatLayoutDirection.auto => null,
    CometChatLayoutDirection.ltr => TextDirection.ltr,
    CometChatLayoutDirection.rtl => TextDirection.rtl,
  };
}
