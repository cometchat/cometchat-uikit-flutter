import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';
import 'package:cometchat_chat_uikit/src/content_direction.dart';
import 'package:cometchat_chat_uikit/src/locale_format.dart';

/// Shows an offline notice ([text], with a Copy action when [copyText] is
/// set) as a snackbar in the direction of the list that shows it, like the UI
/// Kit's other snackbars (RTL ENG-41329). [layoutDirection] is the list's own
/// `layoutDirection`.
///
/// [text] is the kit's own sentence, so its counts ("3 messages not sent")
/// are written in the kit language's digits. [copyText] is copied as given.
///
/// SnackBar lays its action out in the direction around the Scaffold, which
/// is the app's. When the list's direction is the same, the action stays a
/// SnackBar action. When it differs (an LTR app with the UI Kit set to RTL,
/// or the other way round), Copy goes at the end of the content instead, so
/// it sits on the list's side.
void showOfflineNoticeSnackBar(
  BuildContext context, {
  required String text,
  required String copyLabel,
  String? copyText,
  CometChatLayoutDirection? layoutDirection,
}) {
  final listDirection = CometChatLayoutDirectionScope.resolve(
    context,
    layoutDirection: layoutDirection,
  );
  final scaffoldContext = Scaffold.maybeOf(context)?.context;
  final snackBarDirection = scaffoldContext != null
      ? Directionality.of(scaffoldContext)
      : Directionality.of(context);
  final copy = (copyText != null && copyText.isNotEmpty)
      ? SnackBarAction(
          label: copyLabel,
          onPressed: () => Clipboard.setData(ClipboardData(text: copyText)),
        )
      : null;
  final copyInContent = copy != null && listDirection != snackBarDirection;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: CometChatLayoutDirectionScope(
        layoutDirection: CometChatLayoutDirection.values.byName(
          listDirection.name,
        ),
        child: Builder(
          builder: (context) {
            final message = Text(
              kitDigits(context, text),
              textDirection: kitTextDirection(context),
              textAlign: screenStartAlign(context),
            );
            if (!copyInContent) return message;
            return Row(
              children: [
                Expanded(child: message),
                copy,
              ],
            );
          },
        ),
      ),
      duration: const Duration(seconds: 2),
      action: copyInContent ? null : copy,
    ),
  );
}
