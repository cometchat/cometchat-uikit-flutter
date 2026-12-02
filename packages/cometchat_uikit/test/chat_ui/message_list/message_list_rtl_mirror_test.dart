// FL1.1 (ENG-41272) batch 2 and ENG-41363: the message list's pieces and
// the bubbles sit on start and end sides, so RTL draws what LTR draws,
// reflected. A sent message stays a sent message (BubbleAlignment.right)
// and lands at the end side in either direction.
//
//   flutter test test/chat_ui/message_list/message_list_rtl_mirror_test.dart
import 'package:cometchat_chat_uikit/chat_ui/src/message_list/widgets/cometchat_message_action_overlay.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../../helpers/rtl_mirror.dart';

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;

final _alice = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob');
final _team = Group(guid: 'g1', name: 'Team', type: 'public');

Widget _app(TextDirection direction, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Directionality(
    textDirection: direction,
    child: Scaffold(body: child),
  ),
);

TextMessage _text({
  User? sender,
  AppEntity? receiver,
  DateTime? editedAt,
  String text = 'hello there',
}) => TextMessage(
  id: 7,
  text: text,
  receiverUid: 'u2',
  receiverType: CometChatReceiverType.user,
  type: MessageTypeConstants.text,
  sender: sender ?? _alice,
  receiver: receiver,
  editedAt: editedAt,
  sentAt: DateTime(2024, 5, 1, 9),
);

const _bubbleKey = Key('bubble');

/// Where the first [length] characters of [text] are drawn, in global
/// coordinates. With a short line above a longer one, the short line's
/// position shows the paragraph's alignment, which the box alone doesn't.
Rect _glyphs(WidgetTester tester, String text, int length) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.text(text, findRichText: true),
  );
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: length),
  );
  final local = boxes
      .map((b) => b.toRect())
      .reduce((a, b) => a.expandToInclude(b));
  return local.shift(paragraph.localToGlobal(Offset.zero));
}

void main() {
  group('long-press overlay (audit A7)', () {
    Widget overlay(TextDirection d, BubbleAlignment alignment) => _app(
      d,
      CometChatMessageActionOverlay(
        message: _text(),
        bubbleWidget: const SizedBox(key: _bubbleKey, width: 140, height: 44),
        actionItems: [
          ActionItem(id: MessageOptionConstants.replyMessage, title: 'Reply'),
        ],
        bubbleAlignment: alignment,
      ),
    );

    for (final alignment in [BubbleAlignment.right, BubbleAlignment.left]) {
      testWidgets('${alignment.name}: bubble copy, reactions row and options '
          'mirror', (tester) async {
        await expectMirrored(
          tester,
          build: (d) => overlay(d, alignment),
          frame: find.byType(Scaffold),
          settle: () => tester.pumpAndSettle(),
          measure: () => [
            tester.getRect(find.byKey(_bubbleKey)),
            tester.getRect(find.text('Reply')),
            ...rectsOf(
              tester,
              find.descendant(
                of: find.byType(CometChatMessageActionOverlay),
                matching: find.text('👍'),
              ),
            ),
          ],
        );
      });
    }

    testWidgets('RTL: a sent message\'s copy sits on the left, a received '
        'one\'s on the right, as in the list', (tester) async {
      await tester.pumpWidget(overlay(_rtl, BubbleAlignment.right));
      await tester.pumpAndSettle();
      final screen = tester.getRect(find.byType(Scaffold));
      expect(
        tester.getRect(find.byKey(_bubbleKey)).center.dx,
        lessThan(screen.center.dx),
      );

      await tester.pumpWidget(overlay(_rtl, BubbleAlignment.left));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(_bubbleKey)).center.dx,
        greaterThan(screen.center.dx),
      );
    });
  });

  testWidgets('a bubble\'s time and receipts sit at its end side', (
    tester,
  ) async {
    const content = Key('content');
    const status = Key('status');
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 260,
            child: CometChatMessageBubble(
              alignment: BubbleAlignment.right,
              contentView: SizedBox(key: content, width: 220, height: 30),
              statusInfoView: SizedBox(key: status, width: 50, height: 12),
            ),
          ),
        ),
      ),
      frame: find.byType(CometChatMessageBubble),
      measure: () => [
        tester.getRect(find.byKey(content)),
        tester.getRect(find.byKey(status)),
      ],
    );
  });

  group('MessageUtils.getMessageBubble', () {
    Widget bubble(
      TextDirection d,
      BaseMessage message,
      BubbleAlignment alignment,
    ) => _app(
      d,
      Builder(
        builder: (context) => MessageUtils.getMessageBubble(
          message: message,
          template: CometChatMessageTemplate(
            type: MessageTypeConstants.text,
            category: MessageCategoryConstants.message,
            contentView: (_, _, _, {additionalConfigurations}) =>
                const SizedBox(key: _bubbleKey, width: 120, height: 30),
          ),
          bubbleAlignment: alignment,
          colorPalette: CometChatThemeHelper.getColorPalette(context),
          typography: CometChatThemeHelper.getTypography(context),
          spacing: CometChatThemeHelper.getSpacing(context),
          context: context,
          receiptsVisibility: true,
        ),
      ),
    );

    testWidgets('a received group message\'s avatar gap mirrors', (
      tester,
    ) async {
      await expectMirrored(
        tester,
        build: (d) => bubble(
          d,
          _text(sender: _bob, receiver: _team),
          BubbleAlignment.left,
        ),
        frame: find.byType(Scaffold),
        measure: () => [
          tester.getRect(find.byType(CometChatAvatar)),
          tester.getRect(find.byKey(_bubbleKey)),
        ],
      );
    });

    testWidgets('a sent, edited message\'s "Edited" label and receipt gaps '
        'mirror', (tester) async {
      await expectMirrored(
        tester,
        build: (d) => bubble(
          d,
          _text(editedAt: DateTime(2024, 5, 1, 10)),
          BubbleAlignment.right,
        ),
        frame: find.byType(Scaffold),
        measure: () => [
          tester.getRect(find.text('Edited')),
          tester.getRect(find.byType(CometChatReceipt)),
          tester.getRect(find.byKey(_bubbleKey)),
        ],
      );
    });
  });

  for (final alignment in [BubbleAlignment.right, BubbleAlignment.left]) {
    testWidgets('${alignment.name} reactions keep their gap and count spacing '
        'on the mirrored side', (tester) async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: 300,
              child: CometChatReactions(
                alignment: alignment,
                reactionList: [
                  ReactionCount(reaction: '👍', count: 3, reactedByMe: true),
                  ReactionCount(reaction: '🔥', count: 1),
                ],
              ),
            ),
          ),
        ),
        frame: find.byType(CometChatReactions),
        measure: () => [
          tester.getRect(find.text('👍')),
          tester.getRect(find.text('🔥')),
          tester.getRect(find.text(' 3')),
          tester.getRect(find.text(' 1')),
        ],
      );
    });
  }

  // FL3.1 (ENG-41276): a message reads in its own language's direction, not
  // the screen's, so its text starts on the same side in LTR and RTL:
  // English on the left, Arabic on the right (design: Text Bubble › Mixed
  // Languages).
  for (final (text, lang) in [
    ('Hi\nthere, a longer second line', 'English'),
    ('مرحبا\nهذا سطر ثان أطول قليلا', 'Arabic'),
  ]) {
    testWidgets('a text bubble in $lang starts its text on its own side in '
        'both directions', (tester) async {
      await expectUnmirrored(
        tester,
        build: (d) => _app(
          d,
          Align(
            alignment: Alignment.topCenter,
            child: CometChatTextBubble(
              text: text,
              width: 240,
              alignment: BubbleAlignment.left,
            ),
          ),
        ),
        frame: find.byType(CometChatTextBubble),
        // Each line is its own paragraph (RTL, 16 Nov); measure the first.
        measure: () => [_glyphs(tester, text.split('\n').first, 2)],
      );
    });
  }

  testWidgets('a media caption starts on its own side in both directions', (
    tester,
  ) async {
    await expectUnmirrored(
      tester,
      build: (d) => _app(
        d,
        const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 240,
            child: CometChatMediaCaption(
              caption: 'Nice\nview from the top of the hill',
              alignment: BubbleAlignment.left,
            ),
          ),
        ),
      ),
      frame: find.byType(CometChatMediaCaption),
      measure: () => [
        _glyphs(tester, 'Nice\nview from the top of the hill', 4),
      ],
    );
  });

  testWidgets('a markdown quote draws its bar on its own start side: left '
      'for English, right for Arabic, in both directions', (tester) async {
    BoxBorder? quoteBorder() => tester
        .widgetList<Container>(find.byType(Container))
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .map((d) => d.border)
        .whereType<Border>()
        .firstWhere((b) => b.left.width == 3 || b.right.width == 3);

    Future<Border> barIn(TextDirection d, String text) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          d,
          Align(
            alignment: Alignment.topCenter,
            child: CometChatTextBubble(
              text: text,
              width: 260,
              alignment: BubbleAlignment.left,
              formatters: [MarkdownTextFormatter()],
            ),
          ),
        ),
      );
      await tester.pump();
      return quoteBorder()! as Border;
    }

    for (final d in [_ltr, _rtl]) {
      final english = await barIn(d, '> quoted line');
      expect(english.left.width, 3, reason: '$d English');
      expect(english.right, BorderSide.none);
      final arabic = await barIn(d, '> سطر مقتبس');
      expect(arabic.right.width, 3, reason: '$d Arabic');
      expect(arabic.left, BorderSide.none);
    }
  });

  testWidgets('the scroll-to-bottom button sits at the bottom end corner '
      '(audit A2)', (tester) async {
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Stack(
          key: const Key('frame'),
          children: [
            ScrollToBottomButton(
              animation: const AlwaysStoppedAnimation<double>(1),
              onPressed: () {},
            ),
          ],
        ),
      ),
      frame: find.byKey(const Key('frame')),
      measure: () => [tester.getRect(find.byIcon(Icons.keyboard_arrow_down))],
    );
  });

  // FL4.2 (ENG-41278): a voice note is a player, so its play button, bars,
  // duration and download stay left to right in RTL too.
  testWidgets('a voice note stays left to right in RTL', (tester) async {
    final bubble = find.byType(CometChatVoiceNoteBubble);
    await expectUnmirrored(
      tester,
      build: (d) => _app(
        d,
        const Align(
          alignment: Alignment.topCenter,
          child: CometChatVoiceNoteBubble(
            audioUrl: 'https://files.invalid/voice-note.m4a',
            title: 'voice-note.m4a',
            alignment: BubbleAlignment.left,
            id: 4202,
            muid: 'rtl-voice-note',
            metadata: {
              CometChatVoiceNoteBubble.audioTypeKey:
                  CometChatVoiceNoteBubble.audioTypeVoiceNote,
            },
          ),
        ),
      ),
      frame: bubble,
      measure: () => [
        ...rectsOf(
          tester,
          find.descendant(of: bubble, matching: find.byType(DecoratedBox)),
        ),
        ...rectsOf(
          tester,
          find.descendant(of: bubble, matching: find.byType(Icon)),
        ),
        ...rectsOf(
          tester,
          find.descendant(of: bubble, matching: find.byType(Text)),
        ),
      ],
    );
  });

  testWidgets('a file bubble\'s icon and text gaps mirror', (tester) async {
    final bubble = find.byType(CometChatFileBubble);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: CometChatFileBubble(
            fileUrl: 'https://files.invalid/Q3-roadmap.pdf',
            fileMimeType: 'application/pdf',
            alignment: BubbleAlignment.left,
            title: 'Q3-roadmap.pdf',
            id: 4201,
            fileSize: 2048,
            fileExtension: 'pdf',
            dateTime: DateTime(2024, 5, 1, 9),
          ),
        ),
      ),
      frame: bubble,
      measure: () => [
        tester.getRect(find.text('Q3-roadmap.pdf')),
        ...rectsOf(
          tester,
          find.descendant(of: bubble, matching: find.byType(Icon)),
        ),
      ],
    );
  });

  testWidgets('a deleted message\'s icon gap mirrors', (tester) async {
    final bubble = find.byType(CometChatDeletedBubble);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        const Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: 240, child: CometChatDeletedBubble()),
        ),
      ),
      frame: bubble,
      measure: () => [
        tester.getRect(find.byIcon(Icons.block)),
        tester.getRect(
          find.descendant(of: bubble, matching: find.byType(Text)),
        ),
      ],
    );
  });

  testWidgets('a not-supported message\'s icon gap mirrors', (tester) async {
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            key: const Key('frame'),
            width: 600,
            child: Builder(
              builder: (context) =>
                  MessageTemplateUtils.getMessageNotSupportedWidget(
                    _text(),
                    context,
                  ),
            ),
          ),
        ),
      ),
      frame: find.byKey(const Key('frame')),
      measure: () => [
        tester.getRect(find.byIcon(Icons.block)),
        ...rectsOf(tester, find.byType(Text)),
      ],
    );
  });

  testWidgets('a video tile\'s duration chip sits at the bottom start', (
    tester,
  ) async {
    final grid = find.byType(CometChatMediaGrid);
    await mockNetworkImagesFor(() async {
      await expectMirrored(
        tester,
        build: (d) => _app(
          d,
          Align(
            alignment: Alignment.topCenter,
            child: CometChatMediaGrid(
              width: 240,
              // A server thumbnail, so the tile doesn't try to decode the
              // video (no decoder in tests) and fall to "no preview".
              thumbs: const [
                'https://example.com/a.jpg',
                'https://example.com/b.jpg',
              ],
              media: [
                for (final n in ['a', 'b'])
                  Attachment(
                    'https://example.com/$n.mp4',
                    '$n.mp4',
                    'mp4',
                    'video/mp4',
                    4096,
                  ),
              ],
            ),
          ),
        ),
        frame: grid,
        measure: () => rectsOf(
          tester,
          find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == '_VideoDurationChip',
          ),
        ),
      );
    });
  });

  testWidgets('the media viewer\'s next arrow sits at the end, previous at '
      'the start', (tester) async {
    Attachment audio(String name) =>
        Attachment('https://files.invalid/$name', name, 'mp3', 'audio/mpeg', 1);
    Widget viewer(TextDirection d) => _app(
      d,
      CometChatMediaViewer(
        mediaItems: [audio('a.mp3'), audio('b.mp3'), audio('c.mp3')],
        startIndex: 1,
      ),
    );
    // Measured one at a time, so the two swapping places fails (as a set
    // they would look the same).
    for (final icon in [Icons.chevron_right, Icons.chevron_left]) {
      await expectMirrored(
        tester,
        build: viewer,
        frame: find.byType(CometChatMediaViewer),
        measure: () => [tester.getRect(find.byIcon(icon))],
      );
    }
    // And in RTL, "next" is the left one.
    await tester.pumpWidget(viewer(_rtl));
    await tester.pump();
    expect(
      tester.getRect(find.byIcon(Icons.chevron_right)).center.dx,
      lessThan(tester.getRect(find.byIcon(Icons.chevron_left)).center.dx),
    );
  });

  testWidgets('a poll\'s option and vote-count gaps mirror', (tester) async {
    final bubble = find.byType(CometChatPollsBubble);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 300,
            child: CometChatPollsBubble(
              pollQuestion: 'Lunch?',
              options: [
                PollOptions(
                  id: '1',
                  optionText: 'Pizza',
                  voteCount: 2,
                  votersUid: const ['u3', 'u4'],
                  voters: [
                    User(uid: 'u3', name: 'C'),
                    User(uid: 'u4', name: 'D'),
                  ],
                ),
                PollOptions(
                  id: '2',
                  optionText: 'Salad',
                  voteCount: 0,
                  votersUid: const [],
                  voters: const [],
                ),
              ],
              pollId: 'poll',
              loggedInUser: 'u1',
              senderUid: 'u2',
              alignment: BubbleAlignment.left,
              choosePoll: (_, _) async {},
            ),
          ),
        ),
      ),
      frame: bubble,
      measure: () => [
        tester.getRect(find.text('Pizza')),
        tester.getRect(find.text('Salad')),
        ...rectsOf(
          tester,
          find.descendant(of: bubble, matching: find.text('2')),
        ),
      ],
    );
  });

  testWidgets('the create-poll form\'s title and error row mirror', (
    tester,
  ) async {
    await expectMirrored(
      tester,
      build: (d) =>
          _app(d, const CometChatCreatePoll(title: 'Start a poll', user: 'u2')),
      // Create with nothing filled in shows the error row.
      settle: () async {
        await tester.pump();
        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();
      },
      frame: find.byType(Scaffold),
      measure: () => [
        tester.getRect(find.text('Start a poll')),
        tester.getRect(find.byIcon(Icons.error_outline)),
      ],
    );
  });
}
