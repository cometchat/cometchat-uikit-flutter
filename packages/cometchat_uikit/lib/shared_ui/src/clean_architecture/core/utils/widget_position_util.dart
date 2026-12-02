import 'package:flutter/material.dart';
import '../../../logging/cometchat_log.dart';

class WidgetPositionUtil {
  /// Where to open a menu for the widget at [widgetKey]: towards its end
  /// side, 65% of the screen width in. [textDirection] is the layout the
  /// widget sits in; it defaults to the direction at the widget itself.
  static RelativeRect? getWidgetPosition(
    BuildContext context,
    GlobalKey widgetKey, {
    TextDirection? textDirection,
  }) {
    // Check if widget is mounted
    if (widgetKey.currentContext == null ||
        !widgetKey.currentContext!.mounted) {
      ccLog("Widget is not mounted, skipping position calculation.");
      return null;
    }

    try {
      final RenderBox? renderBox =
          widgetKey.currentContext?.findRenderObject() as RenderBox?;

      if (renderBox != null) {
        final Offset offset = renderBox.localToGlobal(Offset.zero);

        // Optional: Adjustments for alignment
        final screenWidth = MediaQuery.sizeOf(context).width;
        double horizontalOffset = screenWidth * 0.65;
        const double verticalOffset = 30.0;

        final direction =
            textDirection ??
            Directionality.maybeOf(widgetKey.currentContext!) ??
            TextDirection.ltr;
        if (direction == TextDirection.rtl) {
          // The LTR position mirrored: the same gaps measured from the right
          // edge, so the menu opens on the row's end side (F9, PR 661). With
          // left > right, showMenu lines the menu's right edge up with
          // screenWidth - right.
          final rightGap = screenWidth - offset.dx - renderBox.size.width;
          // rtl-guard: ignore the mirrored physical rect for RTL, built above
          return RelativeRect.fromLTRB(
            rightGap + renderBox.size.width + horizontalOffset,
            offset.dy + verticalOffset,
            rightGap + horizontalOffset,
            offset.dy + renderBox.size.height + verticalOffset,
          );
        }

        // rtl-guard: ignore the LTR position; RTL takes the mirrored one above
        return RelativeRect.fromLTRB(
          offset.dx + horizontalOffset,
          offset.dy + verticalOffset,
          offset.dx + renderBox.size.width + horizontalOffset,
          offset.dy + renderBox.size.height + verticalOffset,
        );
      } else {
        ccLog("RenderBox is null, position calculation failed.");
      }
    } catch (e, stackTrace) {
      ccLog("Exception while calculating position: $e");
      ccLog("Stack trace: $stackTrace");
    }

    return null;
  }
}
