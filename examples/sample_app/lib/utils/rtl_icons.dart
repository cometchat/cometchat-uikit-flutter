import 'package:flutter/widgets.dart';

/// Copies of Material's exit icons that flip in a right-to-left layout, as
/// the design's Leave icon does (Info Area › Group Info, RTL). Material's own
/// `Icons.logout` and `Icons.exit_to_app` don't follow the direction, so the
/// arrow kept pointing right. Same glyphs; constants, so icon tree shaking
/// keeps working.
class RtlIcons {
  RtlIcons._();

  /// `Icons.logout`, flipping in RTL.
  static const IconData logout = IconData(
    0xe3b3,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );

  /// `Icons.exit_to_app`, flipping in RTL.
  static const IconData exitToApp = IconData(
    0xe243,
    fontFamily: 'MaterialIcons',
    matchTextDirection: true,
  );
}
