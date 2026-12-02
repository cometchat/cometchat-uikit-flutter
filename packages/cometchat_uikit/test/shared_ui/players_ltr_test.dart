// FL4.2 (ENG-41278): audio and video players keep their controls, seek bars
// and waveforms left to right in every language (design, Audio Bubble and
// Media Recorder in RTL). Each test renders a player in LTR and RTL and
// checks the player looks the same both times, and that its seek bar or
// waveform is laid out left to right.
//
// The voice note bubble's test is in
// test/chat_ui/message_list/message_list_rtl_mirror_test.dart.
//
//   flutter test test/shared_ui/players_ltr_test.dart
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/presentation/views/bubbles/audio_bubble/gesture_waveform.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart' as vp;

import '../helpers/fake_video_player_platform.dart';
import '../helpers/rtl_mirror.dart';

const _channel = MethodChannel('cometchat_chat_uikit');

Widget _app(TextDirection d, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) => Directionality(textDirection: d, child: page!),
  home: Scaffold(body: child),
);

/// Every text, icon, image and avatar inside [of].
Iterable<Rect> _pieces(WidgetTester tester, Finder of) => [
  for (final type in [Text, Icon, Image, CircleAvatar])
    ...rectsOf(tester, find.descendant(of: of, matching: find.byType(type))),
];

/// The direction [finder]'s widget lays out in.
TextDirection _directionAt(WidgetTester tester, Finder finder) =>
    Directionality.of(tester.element(finder.first));

/// Like [expectUnmirrored], but measured from [group]'s own top-left
/// corner: for a player that sits at the start side of a row (so it moves
/// with the screen) while its insides stay left to right.
Future<void> _expectUnmirroredWithin(
  WidgetTester tester, {
  required Widget Function(TextDirection direction) build,
  required Finder group,
  required Iterable<Rect> Function() measure,
  Future<void> Function()? settle,
}) async {
  Future<List<Rect>> pass(TextDirection d) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(build(d));
    if (settle != null) {
      await settle();
    } else {
      await tester.pump();
    }
    final origin = tester.getRect(group).topLeft;
    return [for (final r in measure()) r.shift(-origin)];
  }

  final ltr = await pass(TextDirection.ltr);
  final rtl = await pass(TextDirection.rtl);
  expect(ltr, isNotEmpty, reason: 'nothing measured');
  expectSameRects(rtl, ltr);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    installFakeVideoPlayerPlatform();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          if (call.method == 'startRecordingAudio') return true;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  Future<void> releaseAudio(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    AudioStateManager().clearAll();
    await tester.pump();
    await tester.pump();
  }

  testWidgets('the audio player stays left to right in RTL', (tester) async {
    final player = find.byType(CometChatAudioPlayer);
    await expectUnmirrored(
      tester,
      build: (d) => _app(
        d,
        const Center(
          child: SizedBox(
            width: 260,
            child: CometChatAudioPlayer(
              audioUrl: 'https://files.invalid/clip.m4a',
              title: 'clip.m4a',
              alignment: BubbleAlignment.left,
              id: 9101,
              metadata: {'audioDurationMs': 32000},
            ),
          ),
        ),
      ),
      frame: player,
      measure: () => [
        ..._pieces(tester, player),
        tester.getRect(find.byType(GestureWaveform)),
      ],
    );
    expect(
      _directionAt(tester, find.byType(GestureWaveform)),
      TextDirection.ltr,
    );
    await releaseAudio(tester);
  });

  testWidgets('a row in a multi-audio bubble stays left to right in RTL', (
    tester,
  ) async {
    final message =
        MediaMessage(
            receiverUid: 'priya',
            receiverType: ReceiverTypeConstants.user,
            type: MessageTypeConstants.audio,
            muid: 'players-ltr-audios',
          )
          ..attachments = [
            Attachment(
              'https://files.invalid/a.mp3',
              'a.mp3',
              'mp3',
              'audio/mpeg',
              2048,
            ),
            Attachment(
              'https://files.invalid/b.mp3',
              'b.mp3',
              'mp3',
              'audio/mpeg',
              4096,
            ),
          ];
    final bubble = find.byType(CometChatAudiosBubble);
    await expectUnmirrored(
      tester,
      build: (d) => _app(
        d,
        Center(
          child: CometChatAudiosBubble(
            message: message,
            alignment: BubbleAlignment.left,
            maxWidth: 280,
          ),
        ),
      ),
      frame: bubble,
      measure: () => [
        ..._pieces(tester, bubble),
        ...rectsOf(
          tester,
          find.descendant(of: bubble, matching: find.byType(Slider)),
        ),
      ],
    );
    expect(_directionAt(tester, find.byType(Slider)), TextDirection.ltr);
    await releaseAudio(tester);
  });

  testWidgets('the composer\'s audio attachment card stays left to right in '
      'RTL', (tester) async {
    final card = find.byKey(const Key('cometchat_attachment_audio_card'));
    await _expectUnmirroredWithin(
      tester,
      build: (d) => _app(
        d,
        Center(
          child: CometChatAttachmentTile(
            tile: AttachmentTile(
              fileId: 'memo.mp3',
              name: 'memo.mp3',
              mimeType: 'audio/mpeg',
              size: 2048,
              status: AttachmentTileStatus.done,
              durationMillis: 5000,
            ),
            onCancelOrRemove: () {},
          ),
        ),
      ),
      group: card,
      measure: () => [
        ...rectsOf(
          tester,
          find.descendant(of: card, matching: find.byType(Text)),
        ),
        ...rectsOf(
          tester,
          find.descendant(of: card, matching: find.byType(Slider)),
        ),
        // The play circle.
        tester.getRect(
          find.descendant(of: card, matching: find.byType(ClipOval)).first,
        ),
      ],
    );
    expect(_directionAt(tester, find.byType(Slider)), TextDirection.ltr);
  });

  testWidgets('the inline recorder keeps its dot, waveform and time left to '
      'right while delete and send follow the screen', (tester) async {
    final recorder = find.byType(CometChatInlineAudioRecorder);
    Widget build(TextDirection d) => _app(
      d,
      const Center(
        child: SizedBox(width: 400, child: CometChatInlineAudioRecorder()),
      ),
    );
    Future<void> settle() async {
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 300));
    }

    // The player part: dot, waveform and duration keep their left-to-right
    // order inside the group. The group itself moves with the row (the
    // buttons on either side differ in width), so positions are measured
    // from the group's own left edge.
    Future<List<Rect>> playerPart(TextDirection d) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(build(d));
      await settle();
      final waveform = find.byType(AudioWaveformVisualizer);
      final group = find
          .ancestor(of: waveform, matching: find.byType(Row))
          .first;
      final origin = tester.getRect(group).topLeft;
      expect(_directionAt(tester, waveform), TextDirection.ltr);
      return [
        for (final r in [
          ...rectsOf(
            tester,
            find.descendant(of: group, matching: find.byType(Text)),
          ),
          ...rectsOf(
            tester,
            find.descendant(
              of: group,
              matching: find.byType(AudioWaveformVisualizer),
            ),
          ),
        ])
          r.shift(-origin),
      ];
    }

    final ltr = await playerPart(TextDirection.ltr);
    final rtl = await playerPart(TextDirection.rtl);
    expect(ltr, isNotEmpty);
    expectSameRects(rtl, ltr);

    // The buttons around it mirror.
    await expectMirrored(
      tester,
      build: build,
      frame: recorder,
      settle: settle,
      measure: () => [
        tester.getRect(find.bySemanticsLabel('Delete recording').first),
        tester.getRect(find.bySemanticsLabel('Send audio message').first),
      ],
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the full-screen video player keeps its time and progress bar '
      'left to right in RTL', (tester) async {
    final controls = find.byType(vp.VideoProgressIndicator);
    // Each pass lets the player's 3s "hide controls" timer run out before the
    // player is removed: the timer calls setState without checking it is
    // still mounted (an existing bug, not RTL).
    Future<(Rect, List<Rect>)> pass(TextDirection d) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          d,
          Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const VideoPlayer(
                      videoUrl: 'https://cdn.invalid/clip.mp4',
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump();
      // Show the controls: tap the video surface away from the play circle
      // in its middle.
      final surface = tester.getRect(find.byType(vp.VideoPlayer));
      await tester.tapAt(Offset(surface.left + 6, surface.top + 6));
      await tester.pump();
      expect(_directionAt(tester, controls), TextDirection.ltr);
      final result = (
        tester.getRect(find.byType(VideoPlayer)),
        [
          tester.getRect(controls),
          ...rectsOf(
            tester,
            find.descendant(
              of: find.ancestor(of: controls, matching: find.byType(Row)).first,
              matching: find.byType(Text),
            ),
          ),
        ],
      );
      await tester.pump(const Duration(seconds: 4));
      return result;
    }

    final (ltrFrame, ltr) = await pass(TextDirection.ltr);
    final (rtlFrame, rtl) = await pass(TextDirection.rtl);
    expect(rtlFrame, ltrFrame);
    expectSameRects(rtl, ltr);
  });

  testWidgets('the media viewer keeps a video\'s seek bar and times left to '
      'right in RTL', (tester) async {
    final video = Attachment(
      'https://files.invalid/clip.mp4',
      'clip.mp4',
      'mp4',
      'video/mp4',
      4096,
    );
    final bar = find.byType(vp.VideoProgressIndicator);
    await expectUnmirrored(
      tester,
      build: (d) => _app(d, CometChatMediaViewer(mediaItems: [video])),
      frame: find.byType(CometChatMediaViewer),
      settle: () async {
        await tester.pump();
        await tester.pump();
        await tester.pump();
      },
      measure: () => [
        tester.getRect(bar),
        ...rectsOf(
          tester,
          find.descendant(
            of: find.ancestor(of: bar, matching: find.byType(Column)).first,
            matching: find.byType(Text),
          ),
        ),
      ],
    );
    expect(_directionAt(tester, bar), TextDirection.ltr);
  });
}
