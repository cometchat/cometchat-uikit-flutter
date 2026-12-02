// FL1.1 (ENG-41272), composer batch: every piece the batch moved to start/end
// lands, in RTL, exactly where LTR puts it reflected across the widget's
// centre line. A gap or position still written as left/right breaks the
// reflection, so each test fails for a fixed side anywhere in what it
// measures.
//
//   flutter test test/chat_ui/message_composer/composer_rtl_mirror_test.dart
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/attachment_options_overlay.dart';
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/message_composer_suggestion_list.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/presentation/views/misc/message_preview_subtitle.dart';
import 'package:cometchat_chat_uikit/src/sticker_popup_position.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/rtl_mirror.dart';

class _MockRepository extends Mock implements MessageComposerRepository {}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'u1';
  @override
  String get name => 'Alice';
  @override
  String? get avatar => null;
  @override
  String get status => 'online';
  @override
  bool get blockedByMe => false;
  @override
  bool get hasBlockedMe => false;
}

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;

Widget _app(TextDirection direction, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Directionality(
    textDirection: direction,
    child: Scaffold(body: child),
  ),
);

void main() {
  setUp(() {
    final repo = _MockRepository();
    when(
      () => repo.getLoggedInUser(),
    ).thenAnswer((_) async => Success(_FakeUser()));
    when(
      () => repo.startTyping(
        receiverUid: any(named: 'receiverUid'),
        receiverType: any(named: 'receiverType'),
      ),
    ).thenAnswer((_) async => const Success(null));
    when(
      () => repo.endTyping(
        receiverUid: any(named: 'receiverUid'),
        receiverType: any(named: 'receiverType'),
      ),
    ).thenAnswer((_) async => const Success(null));
    MessageComposerServiceLocator.instance.reset();
    MessageComposerServiceLocator.instance.setup(repository: repo);
  });

  tearDown(() => MessageComposerServiceLocator.instance.reset());

  group('the composer row mirrors: buttons, gaps, text field, toolbar', () {
    // Every icon and image the composer draws (attachment, sticker, mic,
    // send, the toolbar's buttons) plus the placeholder. Together they pin
    // the send button's gap, the mic/sticker gaps, the text field's
    // alignment and the toolbar's spacing.
    for (final layout in CometChatComposerLayout.values) {
      for (final aux in AuxiliaryButtonsAlignment.values) {
        testWidgets('${layout.name}, auxiliary buttons ${aux.name}', (
          tester,
        ) async {
          final composer = find.byType(CometChatMessageComposer);
          await expectMirrored(
            tester,
            build: (d) => _app(
              d,
              Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 420,
                  child: CometChatMessageComposer(
                    user: _FakeUser(),
                    layout: layout,
                    auxiliaryButtonsAlignment: aux,
                  ),
                ),
              ),
            ),
            frame: composer,
            measure: () => [
              ...rectsOf(
                tester,
                find.descendant(of: composer, matching: find.byType(Icon)),
              ),
              ...rectsOf(
                tester,
                find.descendant(of: composer, matching: find.byType(Image)),
              ),
              ...rectsOf(
                tester,
                find.descendant(
                  of: composer,
                  matching: find.textContaining('Type your message'),
                ),
              ),
            ],
          );
          await tester.pump(const Duration(seconds: 5));
        });
      }
    }
  });

  testWidgets('the link dialog\'s Edit and Open buttons mirror', (
    tester,
  ) async {
    final dialog = find.byType(AlertDialog);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.bottomCenter,
          child: CometChatMessageComposer(
            user: _FakeUser(),
            layout: CometChatComposerLayout.doubleLine,
          ),
        ),
      ),
      settle: () async {
        await tester.pump();
        final controller =
            tester
                    .widget<EditableText>(find.byType(EditableText).first)
                    .controller
                as RichTextEditingController;
        controller.onLinkTap!(
          const LinkTapDetails(
            displayText: 'docs',
            url: 'https://example.com',
            start: 0,
            end: 4,
          ),
        );
        await tester.pumpAndSettle();
      },
      frame: dialog,
      measure: () => rectsOf(
        tester,
        find.descendant(of: dialog, matching: find.byType(TextButton)),
      ),
    );
  });

  testWidgets('the emoji keyboard\'s category title sits at the start', (
    tester,
  ) async {
    final keyboard = find.byType(CometChatEmojiKeyboard);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        SizedBox(
          width: 400,
          height: 500,
          child: Builder(
            builder: (context) => CometChatEmojiKeyboard(
              colorPalette: CometChatThemeHelper.getColorPalette(context),
            ),
          ),
        ),
      ),
      frame: keyboard,
      measure: () => rectsOf(
        tester,
        find
            .descendant(
              of: find.descendant(of: keyboard, matching: find.byType(Align)),
              matching: find.byType(Text),
            )
            .first,
      ),
    );
  });

  testWidgets('a mention suggestion\'s avatar gap mirrors', (tester) async {
    final list = find.byType(MessageComposerSuggestionList);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        SizedBox(
          width: 360,
          height: 200,
          child: MessageComposerSuggestionList(
            suggestions: [
              SuggestionListItem(id: '1', title: 'Alice', avatarName: 'Alice'),
            ],
            onItemTap: (_) {},
            onScrollToBottom: () {},
            scrollController: scroll,
            hasMore: false,
          ),
        ),
      ),
      frame: list,
      measure: () => [
        tester.getRect(find.byType(CometChatAvatar)),
        // The title is sealed in its own direction in RTL only (RTL D-a);
        // in LTR it is drawn as it is.
        tester.getRect(
          find
              .byWidgetPredicate(
                (w) =>
                    w is Text &&
                    w.data?.replaceAll(RegExp('[\u2068\u2069]'), '') == 'Alice',
              )
              .last,
        ),
      ],
    );
  });

  testWidgets('the recorder waveform\'s bars and gaps mirror', (tester) async {
    final visualizer = find.byType(AudioWaveformVisualizer);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Center(
          child: SizedBox(
            width: 300,
            child: AudioWaveformVisualizer(
              isAnimating: false,
              barCount: 8,
              amplitudes: const [0.2, 0.4, 0.6, 0.8, 1.0, 0.7, 0.5, 0.3],
            ),
          ),
        ),
      ),
      settle: () async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      },
      frame: visualizer,
      measure: () => rectsOf(
        tester,
        find.descendant(of: visualizer, matching: find.byType(DecoratedBox)),
      ),
    );
  });

  group('attachment tiles', () {
    Widget tile(TextDirection d, String name, String mime, {int? millis}) =>
        _app(
          d,
          Center(
            child: CometChatAttachmentTile(
              tile: AttachmentTile(
                fileId: name,
                name: name,
                mimeType: mime,
                size: 2048,
                status: AttachmentTileStatus.done,
                durationMillis: millis,
              ),
              onCancelOrRemove: () {},
            ),
          ),
        );

    testWidgets('a video\'s duration pill sits at the bottom start', (
      tester,
    ) async {
      final frame = find.byType(CometChatAttachmentTile);
      await expectMirrored(
        tester,
        build: (d) => tile(d, 'clip.mp4', 'video/mp4', millis: 5000),
        frame: frame,
        measure: () => [
          tester.getRect(find.text('0:05')),
          tester.getRect(find.byIcon(Icons.close)),
        ],
      );
    });

    testWidgets('a GIF\'s tag sits at the top start', (tester) async {
      final frame = find.byType(CometChatAttachmentTile);
      await expectMirrored(
        tester,
        build: (d) => tile(d, 'fun.gif', 'image/gif'),
        frame: frame,
        measure: () => [tester.getRect(find.text('GIF'))],
      );
    });
  });

  testWidgets('the reply preview\'s media icon and its gap mirror', (
    tester,
  ) async {
    final preview = find.byType(CometChatMessagePreview);
    final photo = MediaMessage(
      receiverUid: 'u1',
      type: 'image',
      receiverType: 'user',
    );
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 360,
            child: CometChatMessagePreview(
              messagePreviewTitle: 'Alice',
              messagePreviewSubtitle: 'Photo',
              message: photo,
            ),
          ),
        ),
      ),
      frame: preview,
      measure: () => [
        tester.getRect(find.byIcon(Icons.image_outlined)),
        tester.getRect(find.text('Photo')),
      ],
    );
  });

  testWidgets('the reply preview\'s sticker thumbnail and its gap mirror', (
    tester,
  ) async {
    final preview = find.byType(CometChatMessagePreview);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 360,
            child: CometChatMessagePreview(
              messagePreviewTitle: 'Alice',
              messagePreviewSubtitle: 'Sticker',
              stickerUrl: 'https://example.com/sticker.png',
            ),
          ),
        ),
      ),
      // One frame only: the 40 px image box is laid out while it loads.
      frame: preview,
      measure: () => [
        tester.getRect(
          find.descendant(of: preview, matching: find.byType(Image)),
        ),
        tester.getRect(find.text('Sticker')),
      ],
    );
  });

  testWidgets('a trailing toolbar action keeps its gap on the end side', (
    tester,
  ) async {
    final toolbar = find.byType(CometChatRichTextToolbar);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 600,
            child: CometChatRichTextToolbar(
              onFormatTap: (_) {},
              trailingActions: [
                CometChatMessageComposerAction(
                  id: 'ai',
                  title: 'Rewrite',
                  icon: const Icon(Icons.auto_awesome),
                  onToolbarTap: (_, _) {},
                ),
              ],
              trailingTapController: RichTextEditingController(),
            ),
          ),
        ),
      ),
      frame: toolbar,
      measure: () => rectsOf(
        tester,
        find.descendant(of: toolbar, matching: find.byType(Icon)),
      ),
    );
  });

  testWidgets('a preview subtitle\'s thread arrow, prefix and icon gaps '
      'mirror', (tester) async {
    final subtitle = find.byType(MessagePreviewSubtitle);
    // Not a text message, so the subtitle draws [text] rather than the
    // message's own rich text.
    final reply = MediaMessage(
      receiverUid: 'u1',
      type: 'image',
      receiverType: 'user',
    )..parentMessageId = 7;
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 300,
            child: MessagePreviewSubtitle(
              message: reply,
              textStyle: const TextStyle(fontSize: 14),
              prefix: 'Bob:',
              icon: Icons.image,
              text: 'Photo',
            ),
          ),
        ),
      ),
      frame: subtitle,
      measure: () => [
        // Flutter's own arrow in LTR, the direction-following copy in RTL.
        tester.getRect(
          find.byWidgetPredicate(
            (w) =>
                w is Icon &&
                w.icon?.codePoint == Icons.subdirectory_arrow_right.codePoint,
          ),
        ),
        tester.getRect(find.text('Bob:')),
        tester.getRect(find.byIcon(Icons.image)),
        tester.getRect(find.text('Photo')),
      ],
    );
  });

  testWidgets('the attachment menu mirrors while it zooms in, not only once '
      'open', (tester) async {
    const attach = Key('attach');
    final screen = find.byType(Scaffold);
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Align(
          alignment: Alignment.bottomCenter,
          child: CometChatMessageComposer(
            user: _FakeUser(),
            attachmentIcon: const Icon(Icons.add, key: attach),
          ),
        ),
      ),
      settle: () async {
        await tester.pump();
        await tester.tap(find.byKey(attach));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
      },
      frame: screen,
      measure: () => [tester.getRect(find.byType(AttachmentOptionsOverlay))],
    );
    await tester.pump(const Duration(seconds: 5));
  });

  group('the web sticker popup lines up with the composer\'s end edge', () {
    const screenWidth = 1200.0;
    const popupWidth = 360.0;
    const composerLeft = 100.0;
    const composerWidth = 600.0;

    test('LTR: its right edge meets the composer\'s right edge', () {
      final end = stickerPopupEndInset(
        direction: _ltr,
        screenWidth: screenWidth,
        composerLeft: composerLeft,
        composerWidth: composerWidth,
        popupWidth: popupWidth,
      );
      expect(screenWidth - end, composerLeft + composerWidth);
    });

    test('RTL: its left edge meets the composer\'s left edge', () {
      final end = stickerPopupEndInset(
        direction: _rtl,
        screenWidth: screenWidth,
        composerLeft: composerLeft,
        composerWidth: composerWidth,
        popupWidth: popupWidth,
      );
      expect(end, composerLeft);
    });

    test('it stays at least 8 px from the screen edge either way', () {
      for (final d in [_ltr, _rtl]) {
        expect(
          stickerPopupEndInset(
            direction: d,
            screenWidth: screenWidth,
            composerLeft: 0,
            composerWidth: screenWidth,
            popupWidth: popupWidth,
          ),
          8,
        );
      }
    });
  });
}
