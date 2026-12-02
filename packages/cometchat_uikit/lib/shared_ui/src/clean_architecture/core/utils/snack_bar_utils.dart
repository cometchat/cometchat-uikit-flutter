import 'package:flutter/material.dart';
import '../../../../cometchat_uikit_shared.dart' show SnackBarConfiguration;
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';

class SnackBarUtils {
  static void show(
    String text,
    BuildContext context, {
    SnackBarConfiguration? snackBarConfiguration,
  }) {
    final openerDirection = CometChatLayoutDirection.values.byName(
      CometChatLayoutDirectionScope.resolve(context).name,
    );
    SnackBar snackBar = SnackBar(
      backgroundColor: snackBarConfiguration?.backgroundColor,
      elevation: snackBarConfiguration?.elevation,
      margin: snackBarConfiguration?.margin,
      // SnackBar asserts `margin == null` unless the behavior is floating, so
      // setting SnackBarConfiguration.margin used to crash the frame outright.
      // Only opt into floating when a margin is actually supplied, so the
      // default appearance is unchanged for everyone else.
      behavior: snackBarConfiguration?.margin != null
          ? SnackBarBehavior.floating
          : null,
      padding: snackBarConfiguration?.padding,
      duration: snackBarConfiguration?.duration ?? const Duration(seconds: 2),
      content: CometChatLayoutDirectionScope(
        layoutDirection: openerDirection,
        child: Text(text, style: snackBarConfiguration?.contentTextStyle),
      ),
    );

    ScaffoldMessenger.of(context).showSnackBar(snackBar);
  }
}
