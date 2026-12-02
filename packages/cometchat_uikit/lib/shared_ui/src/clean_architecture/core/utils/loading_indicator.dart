import 'package:flutter/material.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';

void showLoadingIndicatorDialog(
  BuildContext context, {
  Color? background,
  Color? shadowColor,
  Color? progressIndicatorColor,
}) {
  final openerDirection = CometChatLayoutDirection.values.byName(
    CometChatLayoutDirectionScope.resolve(context).name,
  );
  showDialog(
    context: context,
    barrierDismissible: false,
    barrierColor: shadowColor ?? const Color(0xff000000).withValues(alpha: 0.2),
    builder: (_) => CometChatLayoutDirectionScope(
      layoutDirection: openerDirection,
      child: Builder(
        builder: (BuildContext context) {
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 80),
            backgroundColor: background ?? const Color(0xffFFFFFF),
            content: Container(
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.rectangle,
                color: background ?? const Color(0xffFFFFFF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: CircularProgressIndicator(
                  color: progressIndicatorColor ?? const Color(0xff3399FF),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}
