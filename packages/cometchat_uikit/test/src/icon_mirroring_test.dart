// FL2.1 (ENG-41275): which icons flip in RTL, per platform. The design
// (Icons › Usage, RTL) has three lists: always, Android and web only, never.
//
//   flutter test test/src/icon_mirroring_test.dart
import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/src/icon_mirroring.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _always = [
  AssetConstants.back,
  AssetConstants.send,
  AssetConstants.forward,
  AssetConstants.replyPrivately,
  AssetConstants.mediaRecorderSendIcon,
  AssetConstants.voiceOutgoing,
  AssetConstants.voiceIncoming,
  AssetConstants.videoOutgoing,
  AssetConstants.videoIncoming,
  AssetConstants.audioMissed,
  AssetConstants.videoMissed,
  AssetConstants.outgoingAudioCallNoFill,
  AssetConstants.outgoingVideoCallNoFill,
  AssetConstants.incomingAudioCallNoFill,
  AssetConstants.incomingVideoCallNoFill,
];

const _androidAndWeb = [
  AssetConstants.videocamNoFill,
  AssetConstants.videoCall,
  SvgAssetConstants.videoCall,
  AssetConstants.stickerFilled,
  AssetConstants.smile,
  AssetConstants.copy,
];

const _never = [
  AssetConstants.callNoFill,
  AssetConstants.close,
  AssetConstants.download,
  AssetConstants.microphone,
  AssetConstants.info,
  AssetConstants.refreshIcon,
  AssetConstants.shareOutlined,
  AssetConstants.translate,
  AssetConstants.filePdf,
];

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  void on(TargetPlatform p) => debugDefaultTargetPlatformOverride = p;

  group('the rule for each platform', () {
    // Android and web only, as the changelog and docs say: Apple platforms
    // and desktop Linux, Windows and Fuchsia keep these icons as drawn.
    // (Tests don't run on the web, so only Android answers true here.)
    for (final p in TargetPlatform.values) {
      test('$p', () {
        on(p);
        expect(iconMirrors(IconMirroring.always), isTrue);
        expect(iconMirrors(IconMirroring.never), isFalse);
        expect(
          iconMirrors(IconMirroring.androidAndWeb),
          p == TargetPlatform.android,
        );
      });
    }
  });

  group('assets', () {
    test('reading-direction and call-direction arrows flip everywhere', () {
      for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
        on(p);
        for (final a in _always) {
          expect(assetMirrorsInRtl(a), isTrue, reason: '$a on $p');
        }
      }
    });

    test('video camera, sticker and copy flip on Android, not on iOS', () {
      on(TargetPlatform.android);
      for (final a in _androidAndWeb) {
        expect(assetMirrorsInRtl(a), isTrue, reason: '$a on Android');
      }
      on(TargetPlatform.iOS);
      for (final a in _androidAndWeb) {
        expect(assetMirrorsInRtl(a), isFalse, reason: '$a on iOS');
      }
    });

    test('everything else, unknown paths and null never flip', () {
      on(TargetPlatform.android);
      for (final a in [..._never, 'assets/icons/nope.png', '']) {
        expect(assetMirrorsInRtl(a), isFalse, reason: a);
      }
      expect(assetMirrorsInRtl(null), isFalse);
    });

    // Property: over random platforms and random picks from the three lists,
    // the answer is always the list's rule on that platform.
    test('property: an asset flips exactly when its list says so', () {
      final r = Random(41275);
      for (var i = 0; i < 500; i++) {
        final p =
            TargetPlatform.values[r.nextInt(TargetPlatform.values.length)];
        on(p);
        final android = p == TargetPlatform.android;
        switch (r.nextInt(3)) {
          case 0:
            final a = _always[r.nextInt(_always.length)];
            expect(assetMirrorsInRtl(a), isTrue, reason: '$a on $p');
          case 1:
            final a = _androidAndWeb[r.nextInt(_androidAndWeb.length)];
            expect(assetMirrorsInRtl(a), android, reason: '$a on $p');
          default:
            final a = _never[r.nextInt(_never.length)];
            expect(assetMirrorsInRtl(a), isFalse, reason: '$a on $p');
        }
      }
    });
  });

  group('Material icons', () {
    const pairs = [
      Icons.videocam,
      Icons.videocam_outlined,
      Icons.videocam_rounded,
      Icons.content_copy,
      Icons.content_copy_rounded,
    ];

    test('each copy is the same glyph as Flutter\'s icon, set to follow the '
        'direction (guards against code points moving between Flutter '
        'versions)', () {
      for (final icon in pairs) {
        final copy = mirroredMaterialIcons[icon.codePoint];
        expect(copy, isNotNull, reason: '$icon');
        expect(copy!.codePoint, icon.codePoint);
        expect(copy.fontFamily, icon.fontFamily);
        expect(copy.fontPackage, icon.fontPackage);
        expect(copy.matchTextDirection, isTrue);
      }
      expect(mirroredMaterialIcons, hasLength(pairs.length));
    });

    /// [platformMirroredIcon] of [icon] in a screen laid out in [d].
    Future<IconData> mirroredIn(
      WidgetTester tester,
      TextDirection d,
      IconData icon, {
      CometChatLayoutDirection? layoutDirection,
    }) async {
      late IconData out;
      await tester.pumpWidget(
        Directionality(
          textDirection: d,
          child: Builder(
            builder: (context) {
              out = platformMirroredIcon(
                icon,
                context,
                layoutDirection: layoutDirection,
              );
              return const SizedBox();
            },
          ),
        ),
      );
      return out;
    }

    testWidgets('on Android in RTL they come back set to flip; on iOS '
        'unchanged', (tester) async {
      on(TargetPlatform.android);
      for (final icon in pairs) {
        final out = await mirroredIn(tester, TextDirection.rtl, icon);
        expect(out.matchTextDirection, isTrue);
        expect(out.codePoint, icon.codePoint);
      }
      on(TargetPlatform.iOS);
      for (final icon in pairs) {
        expect(await mirroredIn(tester, TextDirection.rtl, icon), same(icon));
      }
      debugDefaultTargetPlatformOverride = null;
    });

    // F4 (PR 661 review): in LTR the copy draws the same pixels but is a
    // different IconData, so find.byIcon(Icons.videocam) would stop matching
    // in apps that never use RTL.
    testWidgets('in LTR every platform gets Flutter\'s own icon back, so '
        'find.byIcon keeps matching', (tester) async {
      on(TargetPlatform.android);
      for (final icon in pairs) {
        expect(await mirroredIn(tester, TextDirection.ltr, icon), same(icon));
      }
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a component\'s own layoutDirection decides over the screen', (
      tester,
    ) async {
      on(TargetPlatform.android);
      final out = await mirroredIn(
        tester,
        TextDirection.ltr,
        Icons.videocam,
        layoutDirection: CometChatLayoutDirection.rtl,
      );
      expect(out.matchTextDirection, isTrue);
      expect(
        await mirroredIn(
          tester,
          TextDirection.rtl,
          Icons.videocam,
          layoutDirection: CometChatLayoutDirection.ltr,
        ),
        same(Icons.videocam),
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('other icons, and icons from another font, are left alone', (
      tester,
    ) async {
      on(TargetPlatform.android);
      for (final icon in [Icons.call, Icons.mic, Icons.close, Icons.photo]) {
        expect(await mirroredIn(tester, TextDirection.rtl, icon), same(icon));
      }
      const other = IconData(0xe6a8, fontFamily: 'Other');
      expect(await mirroredIn(tester, TextDirection.rtl, other), same(other));
      const packaged = IconData(
        0xe6a8,
        fontFamily: 'MaterialIcons',
        fontPackage: 'x',
      );
      expect(
        await mirroredIn(tester, TextDirection.rtl, packaged),
        same(packaged),
      );
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('the thread arrow is Flutter\'s own in LTR and the '
        'direction-following copy in RTL', (tester) async {
      Future<IconData> arrowIn(TextDirection d) async {
        late IconData out;
        await tester.pumpWidget(
          Directionality(
            textDirection: d,
            child: Builder(
              builder: (context) {
                out = threadArrowIconAt(context);
                return const SizedBox();
              },
            ),
          ),
        );
        return out;
      }

      expect(
        await arrowIn(TextDirection.ltr),
        same(Icons.subdirectory_arrow_right),
      );
      expect(await arrowIn(TextDirection.rtl), same(threadArrowIcon));
    });

    test('the thread arrow is Flutter\'s subdirectory_arrow_right, set to '
        'follow the direction on every platform', () {
      expect(
        threadArrowIcon.codePoint,
        Icons.subdirectory_arrow_right.codePoint,
      );
      expect(
        threadArrowIcon.fontFamily,
        Icons.subdirectory_arrow_right.fontFamily,
      );
      expect(
        threadArrowIcon.fontPackage,
        Icons.subdirectory_arrow_right.fontPackage,
      );
      expect(threadArrowIcon.matchTextDirection, isTrue);
      // Flutter's own doesn't follow the direction, which is why the copy
      // exists; if that changes, the copy can go.
      expect(Icons.subdirectory_arrow_right.matchTextDirection, isFalse);
    });

    test('the numbered list takes its right-to-left icon in RTL only; other '
        'format icons are unchanged', () {
      expect(
        formatIconFor(FormatType.orderedList, TextDirection.rtl),
        Icons.format_list_numbered_rtl,
      );
      expect(
        formatIconFor(FormatType.orderedList, TextDirection.ltr),
        Icons.format_list_numbered,
      );
      for (final type in FormatType.values) {
        if (type == FormatType.orderedList) continue;
        for (final d in TextDirection.values) {
          expect(formatIconFor(type, d), type.icon, reason: '$type $d');
        }
      }
    });

    testWidgets('a copy really draws flipped in RTL', (tester) async {
      on(TargetPlatform.android);
      Future<bool> flipped(TextDirection d) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: d,
            child: Builder(
              builder: (context) =>
                  Icon(platformMirroredIcon(Icons.videocam, context)),
            ),
          ),
        );
        final t = find.descendant(
          of: find.byType(Icon),
          matching: find.byType(Transform),
        );
        return t.evaluate().isNotEmpty;
      }

      expect(await flipped(TextDirection.ltr), isFalse);
      expect(await flipped(TextDirection.rtl), isTrue);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
