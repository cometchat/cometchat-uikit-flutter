import 'package:flutter/material.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';

/// A line across the row with a short "New" label at its end (on the right
/// in LTR, on the left in RTL), as the design's New Message Divider.
///
/// Rendered above the first unread message in the message list when
/// `startFromUnreadMessages` is enabled or the user marks a message as unread.
///
/// Default colors use `colorPalette.error` for both divider and text.
class CometChatNewMessageIndicator extends StatelessWidget {
  /// Optional style overrides
  final CometChatNewMessageIndicatorStyle? style;

  /// Override text (defaults to the localized "New"); it is also what
  /// screen readers hear, instead of the localized "new messages".
  final String? text;

  /// Pre-cached color palette (avoids InheritedWidget lookup)
  final CometChatColorPalette? colorPalette;

  /// Pre-cached typography (avoids InheritedWidget lookup)
  final CometChatTypography? typography;

  /// Pre-cached spacing (avoids InheritedWidget lookup)
  final CometChatSpacing? spacing;

  const CometChatNewMessageIndicator({
    super.key,
    this.style,
    this.text,
    this.colorPalette,
    this.typography,
    this.spacing,
  });

  @override
  Widget build(BuildContext context) {
    final palette =
        colorPalette ?? CometChatThemeHelper.getColorPalette(context);
    final typo = typography ?? CometChatThemeHelper.getTypography(context);
    final sp = spacing ?? CometChatThemeHelper.getSpacing(context);

    final dividerColor = style?.dividerColor ?? palette.error;
    final txtColor = style?.textColor ?? palette.error;
    final bgColor = style?.backgroundColor ?? Colors.transparent;
    final label = text ?? Translations.of(context).newLabel;

    // As the design draws it (Chat Area › Action Bubble › Divider › New
    // Message Divider): one line across the row with a short label at its
    // end, on the right in LTR and on the left in RTL, not centred.
    return Container(
      color: bgColor,
      padding: EdgeInsets.symmetric(
        vertical: sp.padding1 ?? 4,
        horizontal: sp.padding3 ?? 12,
      ),
      child: Semantics(
        // Screen readers hear the full phrase, not the short label.
        label: text ?? Translations.of(context).newMessages,
        excludeSemantics: true,
        child: Row(
          children: [
            Expanded(
              child: Divider(color: dividerColor, thickness: 1, height: 1),
            ),
            SizedBox(width: sp.padding2 ?? 8),
            Text(
              label,
              style: TextStyle(
                color: txtColor,
                fontSize: typo.caption1?.medium?.fontSize ?? 12,
                fontWeight:
                    typo.caption1?.medium?.fontWeight ?? FontWeight.w500,
                fontFamily: typo.caption1?.medium?.fontFamily,
              ).merge(style?.textStyle),
            ),
          ],
        ),
      ),
    );
  }
}
