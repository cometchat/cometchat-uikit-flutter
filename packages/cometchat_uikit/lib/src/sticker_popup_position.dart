import 'package:flutter/painting.dart';

/// How far the composer's floating sticker popup (web, wide screens) sits
/// from the screen's end edge: the right edge in LTR, the left edge in RTL.
///
/// It lines the popup up with the composer's end edge, where the sticker
/// button is, and keeps it at least 8 px from that screen edge and 24 px
/// from the other. [composerLeft] is the composer's left edge in global
/// coordinates, whatever the direction.
double stickerPopupEndInset({
  required TextDirection direction,
  required double screenWidth,
  required double composerLeft,
  required double composerWidth,
  required double popupWidth,
}) {
  final double composerEnd = direction == TextDirection.rtl
      ? composerLeft
      : screenWidth - (composerLeft + composerWidth);
  return composerEnd.clamp(8, screenWidth - popupWidth - 24);
}
