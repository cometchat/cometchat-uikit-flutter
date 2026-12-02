import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:sample_app/utils/display_preferences.dart';

/// Opens a small menu at [anchor] to pick the UI Kit's layout direction:
/// Auto, LTR or RTL. The current one is ticked. See [DisplayPreferences].
///
/// Auto follows the phone's language. LTR and RTL set the direction whatever
/// the language, for the app's own screens at once and for the UI Kit's
/// screens opened afterwards.
Future<void> showDirectionMenu(BuildContext anchor) async {
  final box = anchor.findRenderObject() as RenderBox?;
  final overlay = Overlay.of(anchor).context.findRenderObject() as RenderBox?;
  if (box == null || overlay == null) return;
  // rtl-guard: ignore the menu anchors on the button's own on-screen rect
  final position = RelativeRect.fromRect(
    Rect.fromPoints(
      box.localToGlobal(box.size.bottomLeft(Offset.zero), ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    ),
    Offset.zero & overlay.size,
  );
  final colors = CometChatThemeHelper.getColorPalette(anchor);
  final current = DisplayPreferences.direction;

  PopupMenuItem<CometChatLayoutDirection> item(
    CometChatLayoutDirection value,
    String label,
  ) => PopupMenuItem(
    key: ValueKey('direction-${value.name}'),
    value: value,
    height: 44,
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 14, color: colors.textPrimary),
          ),
        ),
        if (value == current)
          Icon(Icons.check, size: 20, color: colors.primary),
      ],
    ),
  );

  final picked = await showMenu<CometChatLayoutDirection>(
    context: anchor,
    position: position,
    color: colors.background1,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    items: [
      item(CometChatLayoutDirection.auto, 'Auto'),
      item(CometChatLayoutDirection.ltr, 'LTR'),
      item(CometChatLayoutDirection.rtl, 'RTL'),
    ],
  );
  if (picked != null && picked != current) {
    await DisplayPreferences.setDirection(picked);
  }
}
