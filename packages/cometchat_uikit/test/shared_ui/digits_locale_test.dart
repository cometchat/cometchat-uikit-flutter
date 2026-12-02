// FL3.1 (ENG-41276), batch 4b: counts, durations and sizes the kit draws are
// written with Arabic-Indic digits in an Arabic app, as the design shows.
// Each test renders a place that draws a number in Arabic and checks it.
//
//   flutter test test/shared_ui/digits_locale_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:video_player/video_player.dart' as vp;

import '../helpers/fake_video_player_platform.dart';

class _ThreadBloc extends MockBloc<ThreadedHeaderEvent, ThreadedHeaderState>
    implements ThreadedHeaderBloc {}

class _HeaderBloc extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {}

class _RecorderBloc extends MockBloc<MediaRecorderEvent, MediaRecorderState>
    implements MediaRecorderBloc {}

class _ReactionBloc extends MockBloc<ReactionListEvent, ReactionListState>
    implements ReactionListBloc {}

class _UsersBloc extends MockBloc<UsersEvent, UsersState> implements UsersBloc {
  final _status = <String, ValueNotifier<String>>{};
  @override
  ValueNotifier<String> getStatusNotifier(String uid) =>
      _status.putIfAbsent(uid, () => ValueNotifier<String>('online'));
  @override
  // ignore: must_call_super
  void add(UsersEvent event) {}
}

class _GroupsBloc extends MockBloc<GroupsEvent, GroupsState>
    implements GroupsBloc {
  @override
  List<Group> getSelectedGroups() => const [];
  @override
  // ignore: must_call_super
  void add(GroupsEvent event) {}
}

class _ConversationsBloc
    extends MockBloc<ConversationsEvent, ConversationsState>
    implements ConversationsBloc {
  final _typing = <String, ValueNotifier<List<TypingIndicator>>>{};
  @override
  ValueNotifier<List<TypingIndicator>> getTypingNotifier(String id) =>
      _typing.putIfAbsent(id, () => ValueNotifier(const []));
  @override
  List<TypingIndicator> getTypingIndicators(String conversationId) => const [];
  @override
  // ignore: must_call_super
  void add(ConversationsEvent event) {}
}

final _me = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob');
final _team = Group(guid: 'g1', name: 'Team', type: 'public', membersCount: 6);

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('ar'),
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: Translations.supportedLocales,
  home: Scaffold(body: child),
);

final _western = RegExp('[0-9]');
final _arabic = RegExp('[٠-٩]');

List<String> _strings(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    if (t.data != null) t.data!,
  for (final r in tester.widgetList<RichText>(find.byType(RichText)))
    r.text.toPlainText(),
];

/// Expects [expected] (Arabic-Indic) among the drawn strings, and no drawn
/// string that holds [expected]'s Western spelling.
void _expectDrawn(WidgetTester tester, String expected) {
  final all = _strings(tester);
  expect(
    all.any((s) => s.contains(expected)),
    isTrue,
    reason: '"$expected" not in $all',
  );
  final western = String.fromCharCodes(
    expected.runes.map(
      (c) => c >= 0x0660 && c <= 0x0669 ? c - 0x0660 + 0x30 : c,
    ),
  );
  if (western != expected) {
    expect(
      all.where((s) => s.contains(western)),
      isEmpty,
      reason: 'Western "$western" still drawn',
    );
  }
}

MediaMessage _media(String type, int count, {String mime = 'audio/mpeg'}) =>
    MediaMessage(
        receiverUid: 'u2',
        receiverType: ReceiverTypeConstants.user,
        type: type,
        sender: _bob,
        muid: 'digits-$type-$count',
      )
      ..attachments = [
        for (var i = 0; i < count; i++)
          Attachment(
            'https://x/f$i.${_extFor(mime)}',
            'f$i.${_extFor(mime)}',
            _extFor(mime),
            mime,
            2048,
          ),
      ];

/// A file extension matching [mime], so the bubbles treat the attachment as
/// the kind it says it is.
String _extFor(String mime) => switch (mime) {
  'video/mp4' => 'mp4',
  'image/png' => 'png',
  'application/pdf' => 'pdf',
  _ => 'mp3',
};

void main() {
  const channel = MethodChannel('cometchat_chat_uikit');

  setUp(() {
    CometChatUIKit.loggedInUser = _me;
    installFakeVideoPlayerPlatform();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'startRecordingAudio') return true;
          return null;
        });
  });
  tearDown(() {
    CometChatUIKit.loggedInUser = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> releaseAudio(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    AudioStateManager().clearAll();
    await tester.pump();
  }

  group('counts', () {
    testWidgets('unread badge, scroll-to-bottom count, notification chip '
        'badge', (tester) async {
      await tester.pumpWidget(_app(const CometChatBadge(count: 8)));
      _expectDrawn(tester, '٨');

      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              ScrollToBottomButton(
                animation: const AlwaysStoppedAnimation<double>(1),
                onPressed: () {},
                unreadCount: 12,
              ),
            ],
          ),
        ),
      );
      _expectDrawn(tester, '١٢');

      await tester.pumpWidget(
        _app(
          NotificationFeedFilterChips(
            categories: [NotificationCategory(id: 'o', label: 'Orders')],
            activeCategory: null,
            totalUnreadCount: 5,
            categoryUnreadCounts: const {'o': 3},
            style: const CometChatNotificationFeedStyle(),
            onCategorySelected: (_) {},
          ),
        ),
      );
      _expectDrawn(tester, '٥');
      _expectDrawn(tester, '٣');
    });

    testWidgets('reaction counts and the reaction list tabs', (tester) async {
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 360,
            child: CometChatReactions(
              alignment: BubbleAlignment.left,
              reactionList: [
                ReactionCount(reaction: '👍', count: 3, reactedByMe: true),
                ReactionCount(reaction: '🔥', count: 2),
                ReactionCount(reaction: '🎉', count: 1),
                ReactionCount(reaction: '😂', count: 1),
                ReactionCount(reaction: '❤️', count: 1),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      _expectDrawn(tester, '٣');
      expect(
        _strings(tester).any((s) => s.startsWith('+') && s.contains(_arabic)),
        isTrue,
        reason: '${_strings(tester)}',
      );

      final reaction = Reaction(
        id: 'r1',
        messageId: 1,
        reaction: '👍',
        uid: 'u2',
        reactedAt: 1700000000,
        reactedBy: _bob,
      );
      final state = ReactionListLoaded(
        messageReactions: {
          'all': [reaction, reaction],
          '👍': [reaction, reaction],
        },
        selectedReaction: 'all',
        totalReactions: 2,
        canFetchMore: false,
      );
      final bloc = _ReactionBloc();
      whenListen(
        bloc,
        Stream<ReactionListState>.value(state),
        initialState: state,
      );
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            CometChatReactionList(
              message: TextMessage(
                id: 1,
                text: 'hi',
                receiverUid: 'u2',
                type: MessageTypeConstants.text,
                receiverType: ReceiverTypeConstants.user,
                sender: _me,
              ),
              reactionListBloc: bloc,
            ),
          ),
        );
        await tester.pump();
      });
      expect(
        _strings(tester).where((s) => s.contains('👍') && s.contains('٢')),
        isNotEmpty,
        reason: '${_strings(tester)}',
      );
    });

    testWidgets('reply counts: thread header and a bubble\'s thread row', (
      tester,
    ) async {
      final parent = TextMessage(
        id: 1,
        text: 'hello',
        sender: _me,
        receiver: _bob,
        receiverUid: 'u2',
        type: MessageTypeConstants.text,
        receiverType: ReceiverTypeConstants.user,
        sentAt: DateTime(2026, 11, 11, 9),
      );
      final state = ThreadedHeaderState(
        status: ThreadedHeaderStatus.loaded,
        parentMessage: parent,
        replyCount: 3,
        loggedInUser: _me,
      );
      final bloc = _ThreadBloc();
      whenListen(bloc, Stream.value(state), initialState: state);
      await tester.pumpWidget(
        _app(
          CometChatThreadedHeader(
            parentMessage: parent,
            loggedInUser: _me,
            threadedHeaderBloc: bloc,
            template: MessageTemplateUtils.getTextMessageTemplate(),
          ),
        ),
      );
      await tester.pump();
      _expectDrawn(tester, '٣');

      // The message list's own thread-replies row.
      final listState = MessageListState(
        status: MessageListStatus.loaded,
        messages: [parent..replyCount = 4],
        loggedInUser: _me,
      );
      final listBloc = _ListBloc();
      registerFallbackValue(parent);
      whenListen(
        listBloc,
        Stream<MessageListState>.value(listState),
        initialState: listState,
      );
      when(() => listBloc.operationsStream).thenAnswer(
        (_) => Stream<MessageOperation>.fromIterable([
          MessageOperation.set([parent], animated: false),
        ]),
      );
      when(() => listBloc.findMessageIndex(any())).thenReturn(null);
      when(
        () => listBloc.getReceiptNotifierForMessage(any()),
      ).thenReturn(ValueNotifier(MessageReceiptStatus.sent));
      when(
        () => listBloc.getThreadReplyCountNotifier(any()),
      ).thenReturn(ValueNotifier<int>(4));
      when(
        () => listBloc.initializeThreadReplyCount(any(), any()),
      ).thenAnswer((_) {});
      when(() => listBloc.notifyMessageChanged(any())).thenAnswer((_) {});
      await tester.pumpWidget(
        _app(CometChatMessageList(user: _bob, messageListBloc: listBloc)),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      _expectDrawn(tester, '٤');
    });

    testWidgets('member counts: group header and group list row', (
      tester,
    ) async {
      final state = MessageHeaderState(
        status: MessageHeaderStatus.loaded,
        group: _team,
        memberCount: 6,
      );
      final bloc = _HeaderBloc();
      whenListen(bloc, Stream.value(state), initialState: state);
      when(() => bloc.isClosed).thenReturn(false);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(CometChatMessageHeader(group: _team, messageHeaderBloc: bloc)),
        );
        await tester.pump();
      });
      _expectDrawn(tester, '٦');

      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            SizedBox(
              width: 360,
              child: CometChatGroupListItem(group: _team, onItemClick: (_) {}),
            ),
          ),
        );
        await tester.pump();
      });
      _expectDrawn(tester, '٦');
    });

    testWidgets('"last seen N minutes / hours ago" in the header', (
      tester,
    ) async {
      for (final (ago, expected) in [
        (const Duration(minutes: 1), '١'),
        (const Duration(minutes: 5), '٥'),
        (const Duration(hours: 1), '١'),
        (const Duration(hours: 3), '٣'),
      ]) {
        final user = User(
          uid: 'u2',
          name: 'Bob',
          status: 'offline',
          lastActiveAt: DateTime.now().subtract(ago),
        );
        final state = MessageHeaderState(
          status: MessageHeaderStatus.loaded,
          user: user,
        );
        final bloc = _HeaderBloc();
        whenListen(bloc, Stream.value(state), initialState: state);
        when(() => bloc.isClosed).thenReturn(false);
        await mockNetworkImagesFor(() async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _app(CometChatMessageHeader(user: user, messageHeaderBloc: bloc)),
          );
          await tester.pump();
        });
        _expectDrawn(tester, expected);
      }
    });

    testWidgets('poll vote counts', (tester) async {
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            CometChatPollsBubble(
              pollQuestion: 'Lunch?',
              options: [
                PollOptions(
                  id: '1',
                  optionText: 'Pizza',
                  voteCount: 7,
                  votersUid: const ['u3'],
                  voters: [User(uid: 'u3', name: 'C')],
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
        );
        await tester.pump();
      });
      _expectDrawn(tester, '٧');
    });

    testWidgets('selection counts in users, groups and conversations', (
      tester,
    ) async {
      final users = _UsersBloc();
      final usersState = UsersLoaded(users: [_bob], selectedUsers: {'u2'});
      whenListen(users, Stream.value(usersState), initialState: usersState);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(_app(CometChatUsers(usersBloc: users)));
        await tester.pump();
      });
      _expectDrawn(tester, '١');

      final groups = _GroupsBloc();
      final groupsState = GroupsLoaded(groups: [_team], selectedGroups: {'g1'});
      whenListen(groups, Stream.value(groupsState), initialState: groupsState);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(_app(CometChatGroups(groupsBloc: groups)));
        await tester.pump();
      });
      _expectDrawn(tester, '١');

      final conversation = Conversation(
        conversationId: 'user_u2',
        conversationType: 'user',
        conversationWith: _bob,
      );
      final conversations = _ConversationsBloc();
      final convState = ConversationsLoaded(
        conversations: [conversation],
        selectedConversations: {'user_u2'},
      );
      whenListen(
        conversations,
        Stream<ConversationsState>.value(convState),
        initialState: convState,
      );
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(CometChatConversations(conversationsBloc: conversations)),
        );
        await tester.pump();
      });
      _expectDrawn(tester, '١');
    });

    testWidgets('"N Audios" reply subtitles for multi-attachment messages', (
      tester,
    ) async {
      final subtitles = <String>[];
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              for (final m in [
                _media(MessageTypeConstants.audio, 3),
                _media(MessageTypeConstants.image, 3, mime: 'image/png'),
                _media(MessageTypeConstants.file, 3, mime: 'application/pdf')
                  ..caption = 'notes',
              ]) {
                subtitles.add(AttachmentUtils.replySubtitleFor(m, context));
                // The chat list's preview ("3 صور" on the phone).
                subtitles.add(AttachmentUtils.previewSubtitleFor(m, context));
              }
              return const SizedBox();
            },
          ),
        ),
      );
      for (final s in subtitles) {
        expect(s, contains('٣'), reason: s);
        expect(s, isNot(matches(_western)), reason: s);
      }
    });
  });

  group('durations and sizes', () {
    testWidgets('audio player and voice note durations', (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 260,
            child: CometChatAudioPlayer(
              audioUrl: 'https://files.invalid/clip.m4a',
              title: 'clip.m4a',
              alignment: BubbleAlignment.left,
              id: 9301,
              metadata: {'audioDurationMs': 32000},
            ),
          ),
        ),
      );
      await tester.pump();
      _expectDrawn(tester, '٣٢');
      await releaseAudio(tester);

      await tester.pumpWidget(
        _app(
          const Center(
            child: CometChatVoiceNoteBubble(
              audioUrl: 'https://files.invalid/voice-note.m4a',
              title: 'voice-note.m4a',
              alignment: BubbleAlignment.left,
              id: 9302,
              muid: 'digits-voice-note',
            ),
          ),
        ),
      );
      await tester.pump();
      _expectDrawn(tester, '٠٠:٠٠');
      await releaseAudio(tester);
    });

    testWidgets('multi-audio bubble: clock and "show more" count', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: CometChatAudiosBubble(
              message: _media(MessageTypeConstants.audio, 5),
              alignment: BubbleAlignment.left,
              maxWidth: 280,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        _strings(tester).any((s) => s.contains('٢')),
        isTrue,
        reason: '"+2 more" in ${_strings(tester)}',
      );
      // Before the audio loads, each row's clock shows the file size.
      _expectDrawn(tester, '٢ KB');
      await releaseAudio(tester);
    });

    testWidgets('recorders: media recorder and inline recorder timers', (
      tester,
    ) async {
      const recording = MediaRecorderRecording(
        duration: Duration(seconds: 7),
        amplitudes: [0.4],
      );
      final bloc = _RecorderBloc();
      whenListen(
        bloc,
        Stream<MediaRecorderState>.value(recording),
        initialState: recording,
      );
      await tester.pumpWidget(
        _app(CometChatMediaRecorder(mediaRecorderBloc: bloc)),
      );
      await tester.pump();
      _expectDrawn(tester, '٠٧');

      await tester.pumpWidget(
        _app(const SizedBox(width: 400, child: CometChatInlineAudioRecorder())),
      );
      await tester.pump(const Duration(milliseconds: 10));
      expect(
        _strings(tester).any((s) => s.contains(_arabic) && s.contains(':')),
        isTrue,
        reason: '${_strings(tester)}',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('attachment tiles: video duration, file size and audio clock', (
      tester,
    ) async {
      for (final (name, mime, millis) in [
        ('clip.mp4', 'video/mp4', 5000),
        ('report.pdf', 'application/pdf', null),
        ('memo.mp3', 'audio/mpeg', 5000),
      ]) {
        await tester.pumpWidget(
          _app(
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
          ),
        );
        await tester.pump();
        await tester.pump();
        // The file name and its type label ("MP3") are the file's own and
        // keep their characters (F7, PR 661 review).
        final type = name.split('.').last.toUpperCase();
        final numbers = _strings(tester).where(
          (s) =>
              s != name &&
              s != type &&
              (s.contains(_arabic) || s.contains(_western)),
        );
        // A PDF tile shows its type only; the others show a number.
        if (!name.endsWith('.pdf')) expect(numbers, isNotEmpty, reason: name);
        for (final s in numbers) {
          expect(s, isNot(matches(_western)), reason: '$name: $s');
        }
      }
    });

    testWidgets('file bubble size and multi-file bubble sizes and count', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CometChatFileBubble(
            title: 'report.pdf',
            fileUrl: 'https://x/report.pdf',
            fileExtension: 'pdf',
            fileSize: 2048,
          ),
        ),
      );
      await tester.pump();
      _expectDrawn(tester, '٢ KB');

      await tester.pumpWidget(
        _app(
          Center(
            child: CometChatFilesBubble(
              message: _media(
                MessageTypeConstants.file,
                5,
                mime: 'application/pdf',
              ),
              alignment: BubbleAlignment.left,
            ),
          ),
        ),
      );
      await tester.pump();
      _expectDrawn(tester, '٢ KB');
      expect(
        _strings(tester).any((s) => s.contains('٢') && !s.contains('KB')),
        isTrue,
        reason: '"+2 more" in ${_strings(tester)}',
      );
    });

    testWidgets('media grid "+N" overflow', (tester) async {
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            Center(
              child: CometChatImagesBubble(
                message: _media(
                  MessageTypeConstants.image,
                  6,
                  mime: 'image/png',
                ),
                alignment: BubbleAlignment.left,
              ),
            ),
          ),
        );
        await tester.pump();
      });
      _expectDrawn(tester, '+٢');
    });

    testWidgets('a video tile\'s duration chip in the media grid', (
      tester,
    ) async {
      final message = _media(MessageTypeConstants.video, 2, mime: 'video/mp4');
      // Probe the first video's length up front (the fake player reports 30s).
      await tester.runAsync(
        () => MediaDurationCache.of(message.attachments!.first.fileUrl),
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _app(
            Center(
              child: CometChatVideosBubble(
                message: message,
                alignment: BubbleAlignment.left,
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      await tester.pump();
      final chips = _strings(tester).where((s) => s.contains(':'));
      expect(chips, isNotEmpty, reason: '${_strings(tester)}');
      for (final s in chips) {
        expect(s, isNot(matches(_western)), reason: s);
      }
    });

    testWidgets('media viewer: page counter and video times', (tester) async {
      final video = Attachment(
        'https://files.invalid/clip.mp4',
        'clip.mp4',
        'mp4',
        'video/mp4',
        4096,
      );
      await tester.pumpWidget(
        _app(CometChatMediaViewer(mediaItems: [video, video, video])),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();
      _expectDrawn(tester, '١ / ٣');
      expect(find.byType(vp.VideoProgressIndicator), findsWidgets);
      expect(
        _strings(tester).where((s) => s.contains(':') && s.contains(_arabic)),
        isNotEmpty,
        reason: '${_strings(tester)}',
      );
    });

    testWidgets('full-screen video player times', (tester) async {
      await tester.pumpWidget(
        _app(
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
      final surface = tester.getRect(find.byType(vp.VideoPlayer));
      await tester.tapAt(Offset(surface.left + 6, surface.top + 6));
      await tester.pump();
      _expectDrawn(tester, '٣٠');
      await tester.pump(const Duration(seconds: 4));
    });
  });

  // F7 (PR 661 review): only numbers the kit formats take the kit's digits.
  // A file extension or an emoji is the user's own text and is shown as
  // given, so an Arabic kit shows "MP3", not "MP٣", and a keycap keeps its
  // digit.
  group('text the kit did not format keeps its digits', () {
    const keycap = '2\uFE0F\u20E3';

    testWidgets('a file bubble\'s extension', (tester) async {
      for (final ext in ['mp3', '3gp', 'h264', '7z']) {
        await tester.pumpWidget(
          _app(
            CometChatFileBubble(
              title: 'clip.$ext',
              fileUrl: 'https://x/clip.$ext',
              fileExtension: ext,
              fileSize: 2048,
            ),
          ),
        );
        await tester.pump();
        final subtitle = _strings(tester).firstWhere((s) => s.contains('KB'));
        expect(subtitle, contains('٢ KB'), reason: subtitle);
        expect(subtitle, endsWith(ext.toUpperCase()), reason: subtitle);
      }
    });

    testWidgets('a multi-file bubble\'s extension', (tester) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: CometChatFilesBubble(
              message: _media(MessageTypeConstants.file, 2),
              alignment: BubbleAlignment.left,
            ),
          ),
        ),
      );
      await tester.pump();
      final sizes = _strings(tester).where((s) => s.contains('KB')).toList();
      expect(sizes, isNotEmpty);
      for (final s in sizes) {
        expect(s, contains('٢ KB'), reason: s);
        expect(s, endsWith('MP3'), reason: s);
      }
    });

    testWidgets('an attachment tile\'s type label', (tester) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: CometChatAttachmentTile(
              tile: AttachmentTile(
                fileId: 'backup.7z',
                name: 'backup.7z',
                mimeType: 'application/x-7z-compressed',
                size: 2048,
                status: AttachmentTileStatus.done,
              ),
              onCancelOrRemove: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(_strings(tester), contains('7Z'));
      expect(_strings(tester), isNot(contains('٧Z')));
    });

    testWidgets('a keycap reaction in the reaction list tabs', (tester) async {
      final reaction = Reaction(
        id: 'r1',
        messageId: 1,
        reaction: keycap,
        uid: 'u2',
        reactedAt: 1700000000,
        reactedBy: _bob,
      );
      final state = ReactionListLoaded(
        messageReactions: {
          'all': [reaction, reaction, reaction],
          keycap: [reaction, reaction, reaction],
        },
        selectedReaction: 'all',
        totalReactions: 3,
        canFetchMore: false,
      );
      final bloc = _ReactionBloc();
      whenListen(
        bloc,
        Stream<ReactionListState>.value(state),
        initialState: state,
      );
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(
            CometChatReactionList(
              message: TextMessage(
                id: 1,
                text: 'hi',
                receiverUid: 'u2',
                type: MessageTypeConstants.text,
                receiverType: ReceiverTypeConstants.user,
                sender: _me,
              ),
              reactionListBloc: bloc,
            ),
          ),
        );
        await tester.pump();
      });
      final tab = _strings(
        tester,
      ).firstWhere((s) => s.contains('\u20E3'), orElse: () => '');
      expect(tab, '$keycap ٣', reason: '${_strings(tester)}');
    });
  });
}

class _ListBloc extends MockBloc<MessageListEvent, MessageListState>
    implements MessageListBloc {}
