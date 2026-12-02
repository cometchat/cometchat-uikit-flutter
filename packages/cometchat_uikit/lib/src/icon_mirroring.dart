import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../shared_ui/src/clean_architecture/core/constants/asset_constants.dart';
import '../shared_ui/src/layout_direction/cometchat_layout_direction.dart';
import '../shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';
import '../shared_ui/src/rich_text_formatting/domain/entities/format_type.dart';

/// How an icon behaves in a right-to-left layout (FL2.1, ENG-41275; design:
/// Icons › Usage, RTL).
///
/// * [always]: arrows that point along the reading direction (back, forward,
///   send, reply) and call-direction arrows. They flip on every platform.
/// * [androidAndWeb]: video camera, copy, chat and sticker. They flip on
///   Android and web but stay as drawn on Apple platforms, following Apple's
///   guidelines.
/// * [never]: everything else (handset, mic, attach, emoji, close, search,
///   receipt ticks, pin, media controls, file types, logos, flags).
///
/// Material's own arrows (`Icons.arrow_back`, `Icons.send`, `Icons.reply`,
/// `Icons.call_made`…) already carry `matchTextDirection` and need nothing.
enum IconMirroring {
  /// Stays as drawn in every direction.
  never,

  /// Flips in RTL on every platform.
  always,

  /// Flips in RTL on Android and web; stays as drawn on Apple platforms.
  androidAndWeb,
}

/// Whether an icon with [rule] flips in RTL on the platform the app runs on.
///
/// A web build is checked first: on the web `defaultTargetPlatform` reports
/// the OS of the device running the browser, so Safari on an iPhone would
/// otherwise be treated as iOS (O12).
bool iconMirrors(IconMirroring rule) => switch (rule) {
  IconMirroring.never => false,
  IconMirroring.always => true,
  // Android and web only, as documented: desktop Linux, Windows and Fuchsia
  // keep these icons as drawn, like Apple platforms.
  IconMirroring.androidAndWeb =>
    kIsWeb || defaultTargetPlatform == TargetPlatform.android,
};

const Map<String, IconMirroring> _assetRules = {
  // Always: reading-direction arrows.
  AssetConstants.back: IconMirroring.always,
  AssetConstants.send: IconMirroring.always,
  AssetConstants.forward: IconMirroring.always,
  AssetConstants.replyPrivately: IconMirroring.always,
  AssetConstants.mediaRecorderSendIcon: IconMirroring.always,
  // Always: call-direction arrows. The video ones draw the arrow inside a
  // camera; the arrow carries the meaning, so they follow the arrow's rule.
  AssetConstants.voiceOutgoing: IconMirroring.always,
  AssetConstants.voiceIncoming: IconMirroring.always,
  AssetConstants.videoOutgoing: IconMirroring.always,
  AssetConstants.videoIncoming: IconMirroring.always,
  AssetConstants.audioMissed: IconMirroring.always,
  AssetConstants.videoMissed: IconMirroring.always,
  AssetConstants.outgoingAudioCallNoFill: IconMirroring.always,
  AssetConstants.outgoingVideoCallNoFill: IconMirroring.always,
  AssetConstants.incomingAudioCallNoFill: IconMirroring.always,
  AssetConstants.incomingVideoCallNoFill: IconMirroring.always,
  // Android and web only.
  AssetConstants.videocamNoFill: IconMirroring.androidAndWeb,
  AssetConstants.videoCall: IconMirroring.androidAndWeb,
  SvgAssetConstants.videoCall: IconMirroring.androidAndWeb,
  AssetConstants.stickerFilled: IconMirroring.androidAndWeb,
  AssetConstants.smile: IconMirroring.androidAndWeb,
  AssetConstants.copy: IconMirroring.androidAndWeb,
};

/// Whether the kit's icon asset at [asset] flips in RTL on this platform.
/// Pass the result as `matchTextDirection` to `Image.asset` or
/// `SvgPicture.asset` (both `AssetConstants` and `SvgAssetConstants` paths). Unknown paths, and null, never flip.
bool assetMirrorsInRtl(String? asset) =>
    asset != null && iconMirrors(_assetRules[asset] ?? IconMirroring.never);

// Copies of the Material icons in the android-and-web list that flip with
// the text direction. They are constants, so icon tree shaking keeps working;
// test/src/icon_mirroring_test.dart checks they still match Flutter's icons.
const IconData _videocam = IconData(
  0xe6a8,
  fontFamily: 'MaterialIcons',
  matchTextDirection: true,
);
const IconData _videocamOutlined = IconData(
  0xf48c,
  fontFamily: 'MaterialIcons',
  matchTextDirection: true,
);
const IconData _videocamRounded = IconData(
  0xf027e,
  fontFamily: 'MaterialIcons',
  matchTextDirection: true,
);
const IconData _contentCopy = IconData(
  0xe190,
  fontFamily: 'MaterialIcons',
  matchTextDirection: true,
);
const IconData _contentCopyRounded = IconData(
  0xf66c,
  fontFamily: 'MaterialIcons',
  matchTextDirection: true,
);

/// The direction-following copy of each android-and-web Material icon,
/// keyed by its code point.
const Map<int, IconData> mirroredMaterialIcons = {
  0xe6a8: _videocam,
  0xf48c: _videocamOutlined,
  0xf027e: _videocamRounded,
  0xe190: _contentCopy,
  0xf66c: _contentCopyRounded,
};

/// Whether the layout at [context] is right to left, with [layoutDirection]
/// as the component's own setting when the caller sits above its scope.
bool _rtlAt(BuildContext context, CometChatLayoutDirection? layoutDirection) =>
    CometChatLayoutDirectionScope.resolve(
      context,
      layoutDirection: layoutDirection,
    ) ==
    TextDirection.rtl;

/// [icon], or its direction-following copy when it is a Material video
/// camera or copy icon, this platform mirrors those (Android and web) and
/// the layout at [context] is right to left. Pass the component's
/// [layoutDirection] when [context] is above the component's own scope.
///
/// In a left-to-right layout the copy would draw the same pixels, but it is
/// a different [IconData], so `find.byIcon(Icons.videocam)` would stop
/// matching. Returning [icon] there keeps left-to-right apps unchanged.
/// Any other icon is returned unchanged.
IconData platformMirroredIcon(
  IconData icon,
  BuildContext context, {
  CometChatLayoutDirection? layoutDirection,
}) {
  if (icon.fontFamily != 'MaterialIcons' || icon.fontPackage != null) {
    return icon;
  }
  final copy = mirroredMaterialIcons[icon.codePoint];
  if (copy == null || !iconMirrors(IconMirroring.androidAndWeb)) return icon;
  return _rtlAt(context, layoutDirection) ? copy : icon;
}

/// The reply-in-thread arrow: Material's `subdirectory_arrow_right`, which
/// flips with the text direction on every platform, as the design's message
/// menu does in RTL (Main Actions › Pin). Material's own copy doesn't carry
/// `matchTextDirection`, so in RTL it kept pointing right.
const IconData threadArrowIcon = IconData(
  0xe615,
  fontFamily: 'MaterialIcons',
  matchTextDirection: true,
);

/// The reply-in-thread arrow for the layout at [context]: [threadArrowIcon]
/// in RTL, and Material's own `Icons.subdirectory_arrow_right` in LTR, where
/// both draw the same, so `find.byIcon` in left-to-right apps keeps matching.
IconData threadArrowIconAt(
  BuildContext context, {
  CometChatLayoutDirection? layoutDirection,
}) => _rtlAt(context, layoutDirection)
    ? threadArrowIcon
    : Icons.subdirectory_arrow_right;

/// [type]'s formatting-toolbar icon in [direction]. In RTL the numbered list
/// takes Material's right-to-left icon, numbers on the right and digits still
/// upright, as the design's toolbar does; flipping the left-to-right icon
/// would mirror the digits. The bulleted list's own icon already flips, and
/// the rest are unchanged.
IconData formatIconFor(FormatType type, TextDirection direction) =>
    type == FormatType.orderedList && direction == TextDirection.rtl
    ? Icons.format_list_numbered_rtl
    : type.icon;
