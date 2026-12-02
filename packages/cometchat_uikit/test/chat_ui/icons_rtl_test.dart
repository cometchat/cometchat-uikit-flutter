// FL2.1 (ENG-41275): every kit icon on the design's mirror lists is drawn so
// it flips in RTL. Each test renders the place that draws the icon in RTL
// and checks the icon is set to follow the direction: always for
// reading-direction and call-direction arrows, on Android and web only for
// video camera, sticker and copy (the test platform is Android; the iOS
// group checks those stay as drawn).
//
//   flutter test test/chat_ui/icons_rtl_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/chat_ui/src/conversations/utils/conversation_utils.dart'
    as chat_conversations;
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/utils/composer_attachment_utils.dart';
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/message_composer_send_button.dart';
import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/presentation/views/misc/message_preview_subtitle.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../helpers/fake_sdk_moderation.dart';
import '../helpers/fake_video_player_platform.dart';

class _HeaderBloc extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {}

class _CallButtonsBloc extends MockBloc<CallButtonsEvent, CallButtonsState>
    implements CallButtonsBloc {}

class _RecorderBloc extends MockBloc<MediaRecorderEvent, MediaRecorderState>
    implements MediaRecorderBloc {}

class _SearchBloc extends MockBloc<SearchEvent, SearchState>
    implements SearchBloc {}

class _CallLogsBloc extends MockBloc<CallLogsEvent, CallLogsState>
    implements CallLogsBloc {}

class _CallUser extends Fake implements CallUser {
  _CallUser(this.name, this.uid);
  @override
  final String? name;
  @override
  final String? uid;
  @override
  String? get avatar => null;
}

class _VideoCallLog extends Fake implements CallLog {
  @override
  CallEntity? get initiator => _CallUser('Alice', 'u1');
  @override
  CallEntity? get receiver => _CallUser('Bob', 'u2');
  @override
  String? get type => 'video';
  @override
  String? get status => 'ended';
  @override
  int? get initiatedAt => 1756800000;
  @override
  double? get totalDurationInMinutes => 3;
  @override
  String? get sessionId => 's-1';
}

final _alice = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob');

Widget _app(Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) =>
      Directionality(textDirection: TextDirection.rtl, child: page!),
  home: Scaffold(body: child),
);

/// Pumps a widget built from a [BuildContext] inside the RTL app.
Future<void> _pumpBuilt(
  WidgetTester tester,
  Widget Function(BuildContext context) build,
) async {
  await tester.pumpWidget(_app(Builder(builder: build)));
  await tester.pump();
}

/// The asset images drawn for [asset].
Iterable<Image> _images(WidgetTester tester, String asset) => tester
    .widgetList<Image>(find.byType(Image))
    .where(
      (i) =>
          i.image is AssetImage && (i.image as AssetImage).assetName == asset,
    );

void _expectImageFlips(WidgetTester tester, String asset, {bool flips = true}) {
  final images = _images(tester, asset).toList();
  expect(images, isNotEmpty, reason: '$asset not drawn');
  for (final i in images) {
    expect(i.matchTextDirection, flips, reason: asset);
  }
}

/// The icons drawn with [icon]'s glyph.
void _expectIconFlips(WidgetTester tester, IconData icon, {bool flips = true}) {
  final icons = tester
      .widgetList<Icon>(find.byType(Icon))
      .where((i) => i.icon?.codePoint == icon.codePoint)
      .toList();
  expect(icons, isNotEmpty, reason: '$icon not drawn');
  for (final i in icons) {
    expect(i.icon!.matchTextDirection, flips, reason: '$icon');
  }
}

Call _call(String type, String status, {required User initiator}) => Call(
  receiverUid: 'u2',
  receiverType: ReceiverTypeConstants.user,
  type: type,
  category: MessageCategoryConstants.call,
  sender: _alice,
  callStatus: status,
  callInitiator: initiator,
  callReceiver: initiator == _alice ? _bob : _alice,
);

Conversation _conversation(BaseMessage last) => Conversation(
  conversationId: 'user_u2',
  conversationType: 'user',
  conversationWith: _bob,
  lastMessage: last,
);

MediaMessage _video({String mime = 'video/mp4'}) => MediaMessage(
  receiverUid: 'u2',
  receiverType: ReceiverTypeConstants.user,
  type: MessageTypeConstants.video,
  sender: _alice,
)..attachment = Attachment('https://x/clip.mp4', 'clip.mp4', 'mp4', mime, 1);

CustomMessage _custom(String type) => CustomMessage(
  customData: const {'k': 'v'},
  receiverUid: 'u2',
  receiverType: ReceiverTypeConstants.user,
  type: type,
  category: MessageCategoryConstants.custom,
  sender: _alice,
);

void main() {
  setUp(() {
    CometChatUIKit.loggedInUser = _alice;
    installFakeVideoPlayerPlatform();
  });
  tearDown(() {
    CometChatUIKit.loggedInUser = null;
    CometChatUIKit.authenticationSettings = null;
    debugDefaultTargetPlatformOverride = null;
  });

  group('back arrows', () {
    testWidgets('message header', (tester) async {
      final state = MessageHeaderState(
        status: MessageHeaderStatus.loaded,
        user: _bob,
      );
      final bloc = _HeaderBloc();
      whenListen(bloc, Stream.value(state), initialState: state);
      when(() => bloc.isClosed).thenReturn(false);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(CometChatMessageHeader(user: _bob, messageHeaderBloc: bloc)),
        );
        await tester.pump();
      });
      _expectImageFlips(tester, AssetConstants.back);
    });

    testWidgets('list base', (tester) async {
      await tester.pumpWidget(
        _app(
          const CometChatListBase(showBackButton: true, container: Text('x')),
        ),
      );
      await tester.pump();
      _expectImageFlips(tester, AssetConstants.back);
    });

    testWidgets('full-screen video player', (tester) async {
      await tester.pumpWidget(
        _app(const VideoPlayer(videoUrl: 'https://cdn.invalid/clip.mp4')),
      );
      await tester.pump();
      await tester.pump();
      _expectImageFlips(tester, AssetConstants.back);
    });
  });

  group('send arrows', () {
    testWidgets('composer send button', (tester) async {
      await tester.pumpWidget(
        _app(MessageComposerSendButton(onPressed: () {}, isDisabled: false)),
      );
      _expectImageFlips(tester, AssetConstants.send);
    });

    testWidgets('media recorder send button', (tester) async {
      const state = MediaRecorderCompleted(
        duration: Duration(seconds: 3),
        filePath: '/x.m4a',
      );
      final bloc = _RecorderBloc();
      whenListen(
        bloc,
        Stream<MediaRecorderState>.value(state),
        initialState: state,
      );
      await tester.pumpWidget(
        _app(CometChatMediaRecorder(mediaRecorderBloc: bloc)),
      );
      await tester.pump();
      _expectImageFlips(tester, AssetConstants.mediaRecorderSendIcon);
    });
  });

  testWidgets('"Message privately" option', (tester) async {
    await _pumpBuilt(
      tester,
      (c) => MessageTemplateUtils.getSendMessagePrivately(
        c,
        CometChatThemeHelper.getColorPalette(c),
        CometChatThemeHelper.getTypography(c),
        null,
      ).icon!,
    );
    _expectImageFlips(tester, AssetConstants.replyPrivately);
  });

  // Storybook RTL audit (16 Nov): the design's message menu flips the
  // reply-in-thread arrow, and its toolbar swaps in a right-to-left numbered
  // list icon.
  testWidgets('"Reply in thread" option: the arrow flips', (tester) async {
    await _pumpBuilt(
      tester,
      (c) => MessageTemplateUtils.getReplyInThreadOption(
        c,
        CometChatThemeHelper.getColorPalette(c),
        CometChatThemeHelper.getTypography(c),
        null,
      ).icon!,
    );
    _expectIconFlips(tester, Icons.subdirectory_arrow_right);
  });

  testWidgets('formatting toolbar: the numbered list takes its right-to-left '
      'icon in RTL, the left-to-right one in LTR', (tester) async {
    Iterable<int?> drawn() => tester
        .widgetList<Icon>(find.byType(Icon))
        .map((i) => i.icon?.codePoint);
    await tester.pumpWidget(
      _app(CometChatRichTextToolbar(onFormatTap: (_) {})),
    );
    await tester.pump();
    expect(drawn(), contains(Icons.format_list_numbered_rtl.codePoint));
    expect(drawn(), isNot(contains(Icons.format_list_numbered.codePoint)));
    // The bulleted list's own icon already follows the direction.
    _expectIconFlips(tester, Icons.format_list_bulleted);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CometChatRichTextToolbar(onFormatTap: (_) {})),
      ),
    );
    await tester.pump();
    expect(drawn(), contains(Icons.format_list_numbered.codePoint));
    expect(drawn(), isNot(contains(Icons.format_list_numbered_rtl.codePoint)));
  });

  group('call-direction arrows', () {
    testWidgets('call action bubbles (voice and video templates)', (
      tester,
    ) async {
      CometChatUIKit.authenticationSettings =
          (UIKitSettingsBuilder()..enableCalls = true).build();
      for (final (type, asset) in [
        (CallTypeConstants.audioCall, AssetConstants.outgoingAudioCallNoFill),
        (CallTypeConstants.videoCall, AssetConstants.outgoingVideoCallNoFill),
      ]) {
        final template = MessageTemplateUtils.getMessageTemplate(
          messageType: type,
          messageCategory: MessageCategoryConstants.call,
        )!;
        final call = _call(
          type,
          CallStatusConstants.initiated,
          initiator: _alice,
        );
        await _pumpBuilt(
          tester,
          (c) => template.contentView!(call, c, BubbleAlignment.center)!,
        );
        _expectImageFlips(tester, asset);
      }
    });

    testWidgets('call bubble icon', (tester) async {
      await tester.pumpWidget(
        _app(
          CometChatCallBubble(
            title: 'Video call',
            buttonText: 'Call back',
            onTap: (_) {},
            iconUrl: AssetConstants.videoOutgoing,
          ),
        ),
      );
      _expectImageFlips(tester, AssetConstants.videoOutgoing);
    });

    testWidgets('conversation subtitles for calls', (tester) async {
      for (final (call, asset) in [
        (
          _call('audio', CallStatusConstants.initiated, initiator: _bob),
          AssetConstants.voiceIncoming,
        ),
        (
          _call('video', CallStatusConstants.initiated, initiator: _bob),
          AssetConstants.videoIncoming,
        ),
        (
          _call('audio', CallStatusConstants.initiated, initiator: _alice),
          AssetConstants.voiceOutgoing,
        ),
        (
          _call('video', CallStatusConstants.initiated, initiator: _alice),
          AssetConstants.videoOutgoing,
        ),
        (
          _call('audio', CallStatusConstants.unanswered, initiator: _bob),
          AssetConstants.audioMissed,
        ),
        (
          _call('video', CallStatusConstants.unanswered, initiator: _bob),
          AssetConstants.videoMissed,
        ),
      ]) {
        await _pumpBuilt(
          tester,
          (c) =>
              ConversationUtils.getLastCallWidget(_conversation(call), c, null),
        );
        _expectImageFlips(tester, asset);
      }
    });
  });

  group('Android and web only (test platform: Android)', () {
    testWidgets('conversation subtitles: rejected video call, sticker, video '
        'and meeting', (tester) async {
      await _pumpBuilt(
        tester,
        (c) => ConversationUtils.getLastCallWidget(
          _conversation(
            _call('video', CallStatusConstants.rejected, initiator: _bob),
          ),
          c,
          null,
        ),
      );
      _expectImageFlips(tester, AssetConstants.videocamNoFill);

      await _pumpBuilt(
        tester,
        (c) => ConversationUtils.getLastCustomWidget(
          _conversation(_custom(ExtensionType.sticker)),
          c,
          null,
        ),
      );
      _expectImageFlips(tester, AssetConstants.stickerFilled);

      await _pumpBuilt(
        tester,
        (c) => ConversationUtils.getLastCustomWidget(
          _conversation(_custom(MessageTypeConstants.meeting)),
          c,
          null,
        ),
      );
      _expectIconFlips(tester, Icons.videocam);

      await _pumpBuilt(
        tester,
        (c) => ConversationUtils.getLastMessageWidget(
          _conversation(_video()),
          c,
          null,
        ),
      );
      _expectIconFlips(tester, Icons.videocam);

      await _pumpBuilt(
        tester,
        (c) => ConversationUtils.getLastMessageWidget(
          _conversation(
            MediaMessage(
                receiverUid: 'u2',
                receiverType: ReceiverTypeConstants.user,
                type: MessageTypeConstants.file,
                sender: _alice,
              )
              ..attachment = Attachment(
                'https://x/clip.mov',
                'clip.mov',
                'mov',
                'video/quicktime',
                1,
              ),
          ),
          c,
          null,
        ),
      );
      _expectIconFlips(tester, Icons.videocam);
    });

    testWidgets('sticker button, both states', (tester) async {
      await tester.pumpWidget(_app(const StickerAuxiliaryButton()));
      _expectImageFlips(tester, AssetConstants.smile);
      await tester.tap(find.byType(StickerAuxiliaryButton));
      await tester.pump();
      _expectImageFlips(tester, AssetConstants.stickerFilled);
    });

    testWidgets('sticker keyboard, empty', (tester) async {
      await registerFakeSdkBackend();
      addTearDown(clearFakeSdkBackend);
      fakeCallExtension = (_, _, _, _) => <String, dynamic>{
        'defaultStickers': <Map<String, dynamic>>[],
        'customStickers': <Map<String, dynamic>>[],
      };
      await tester.pumpWidget(
        _app(const SizedBox(height: 400, child: CometChatStickerKeyboard())),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      _expectImageFlips(tester, AssetConstants.stickerFilled);
    });

    testWidgets('video call button (SVG)', (tester) async {
      const state = CallButtonsState();
      final bloc = _CallButtonsBloc();
      whenListen(bloc, Stream.value(state), initialState: state);
      when(() => bloc.isClosed).thenReturn(false);
      await tester.pumpWidget(
        _app(CometChatCallButtons(user: _bob, callButtonsBloc: bloc)),
      );
      final svgs = tester.widgetList<SvgPicture>(find.byType(SvgPicture));
      expect(svgs, isNotEmpty);
      expect(svgs.any((s) => s.matchTextDirection), isTrue);
    });

    testWidgets('copy option and the AI bubble\'s copy button', (tester) async {
      await _pumpBuilt(
        tester,
        (c) => MessageTemplateUtils.getCopyOption(
          c,
          CometChatThemeHelper.getColorPalette(c),
          CometChatThemeHelper.getTypography(c),
          null,
        ).icon!,
      );
      _expectIconFlips(tester, Icons.content_copy);

      await tester.pumpWidget(
        _app(const CometChatAIAssistantBubble(text: 'Here you go')),
      );
      _expectIconFlips(tester, Icons.content_copy_rounded);
    });

    testWidgets('video icons in the composer: reply preview and attach '
        'option', (tester) async {
      await _pumpBuilt(
        tester,
        (c) => ComposerUtils.getReplyIcon(_video(), c, null)!,
      );
      _expectIconFlips(tester, Icons.videocam_outlined);

      await _pumpBuilt(
        tester,
        (c) => ComposerAttachmentUtils.attachVideo(
          c,
          CometChatThemeHelper.getColorPalette(c),
          CometChatThemeHelper.getTypography(c),
          null,
        ).icon!,
      );
      _expectIconFlips(tester, Icons.videocam_rounded);
    });

    testWidgets('video icons in message previews', (tester) async {
      late IconData? icon;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (context) {
              icon = chat_conversations.ConversationUtils.getMessageTypeIcon(
                context,
                _video(),
              );
              return const SizedBox();
            },
          ),
        ),
      );
      expect(icon?.codePoint, Icons.videocam_outlined.codePoint);
      expect(icon!.matchTextDirection, isTrue);

      await tester.pumpWidget(
        _app(
          MessagePreviewSubtitle(
            message: _video(),
            textStyle: const TextStyle(),
          ),
        ),
      );
      _expectIconFlips(tester, Icons.videocam_outlined);
    });

    testWidgets('search: the Videos filter chip and a video result', (
      tester,
    ) async {
      final video = _video()
        ..id = 7
        ..sentAt = DateTime(2024, 3, 14);
      final state = SearchState(
        searchText: 'clip',
        visibleFilters: SearchBloc.defaultFilters,
        messagesStatus: SearchStatus.loaded,
        messages: [video],
      );
      final bloc = _SearchBloc();
      whenListen(bloc, const Stream<SearchState>.empty(), initialState: state);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(CometChatSearch(searchBloc: bloc, onBack: () {})),
        );
        await tester.pump();
      });
      _expectIconFlips(tester, Icons.videocam_outlined);
    });

    testWidgets('call logs: a video call row', (tester) async {
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 380,
              child: CallLogsListItem(
                callLog: _VideoCallLog(),
                loggedInUser: _alice,
              ),
            ),
          ),
        );
        await tester.pump();
      });
      _expectIconFlips(tester, Icons.videocam_outlined);

      // The same row inside the call logs screen.
      registerFallbackValue(const LoadCallLogs());
      final list = [_VideoCallLog()];
      final state = CallLogsState(
        status: CallLogsStatus.loaded,
        callLogs: list,
        hasMore: false,
        loggedInUser: _alice,
        groupedEntries: {'Today': list},
      );
      final bloc = _CallLogsBloc();
      when(() => bloc.state).thenReturn(state);
      whenListen(bloc, Stream.fromIterable([state]), initialState: state);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(_app(CometChatCallLogs(callLogsBloc: bloc)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      });
      _expectIconFlips(tester, Icons.videocam_outlined);
    });
  });

  group('on iOS, video camera, sticker and copy stay as drawn', () {
    testWidgets('while call-direction and send arrows still flip', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await _pumpBuilt(
        tester,
        (c) => ConversationUtils.getLastCallWidget(
          _conversation(
            _call('video', CallStatusConstants.rejected, initiator: _bob),
          ),
          c,
          null,
        ),
      );
      _expectImageFlips(tester, AssetConstants.videocamNoFill, flips: false);

      await tester.pumpWidget(_app(const StickerAuxiliaryButton()));
      _expectImageFlips(tester, AssetConstants.smile, flips: false);

      await _pumpBuilt(
        tester,
        (c) => ComposerUtils.getReplyIcon(_video(), c, null)!,
      );
      _expectIconFlips(tester, Icons.videocam_outlined, flips: false);

      await tester.pumpWidget(
        _app(MessageComposerSendButton(onPressed: () {}, isDisabled: false)),
      );
      _expectImageFlips(tester, AssetConstants.send);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
