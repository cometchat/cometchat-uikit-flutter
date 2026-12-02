// Phase 4 decision D-d: a sentence the kit writes itself ("Delete this
// chat?", "Couldn't update. Please try again.", "Bob Stone: typing...")
// reads in the kit language's direction, lined up with the screen's start
// or centred as before. In Arabic that is right to left, the same as the
// screen; in an English kit set to RTL the sentence stays left to right, so
// its full stop or question mark stays at its end instead of jumping to the
// left (".New activity will appear here when available").
//
//   flutter test test/shared_ui/kit_sentences_rtl_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/thread_toast.dart';
import 'package:cometchat_chat_uikit/src/locale_format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

class _HeaderBloc extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {}

class _FeedBloc extends MockBloc<NotificationFeedEvent, NotificationFeedState>
    implements NotificationFeedBloc {}

class _InfoBloc
    extends MockBloc<MessageInformationEvent, MessageInformationState>
    implements MessageInformationBloc {}

const _ltr = TextDirection.ltr;
const _rtl = TextDirection.rtl;
const _en = Locale('en');
const _ar = Locale('ar');

/// [child] in [locale], laid out in [direction] (the kit's setting).
Widget _app(Locale locale, TextDirection direction, Widget child) =>
    MaterialApp(
      localizationsDelegates: Translations.localizationsDelegates,
      locale: locale,
      supportedLocales: [locale],
      builder: (context, page) =>
          Directionality(textDirection: direction, child: page!),
      home: Scaffold(body: child),
    );

/// The paragraph that shows [needle].
RenderParagraph _paragraph(WidgetTester tester, String needle) => tester
    .renderObjectList<RenderParagraph>(find.byType(RichText))
    .firstWhere((p) => p.text.toPlainText().contains(needle));

/// [needle]'s paragraph in [direction], aligned to [align].
void _expectLaidOut(
  WidgetTester tester,
  String needle,
  TextDirection direction,
  TextAlign align,
) {
  final p = _paragraph(tester, needle);
  expect(p.textDirection, direction, reason: needle);
  expect(p.textAlign, align, reason: needle);
}

void main() {
  testWidgets('the helper: the kit language decides, not the screen', (
    tester,
  ) async {
    for (final (locale, expected) in [(_en, _ltr), (_ar, _rtl)]) {
      late TextDirection got;
      await tester.pumpWidget(
        _app(
          locale,
          _rtl,
          Builder(
            builder: (context) {
              got = kitTextDirection(context);
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      expect(got, expected, reason: '$locale');
    }
  });

  testWidgets('the confirm dialog\'s default title keeps its "?" at the end '
      'in an English kit set to RTL; Arabic stays right to left', (
    tester,
  ) async {
    for (final (locale, expected) in [(_en, _ltr), (_ar, _rtl)]) {
      await tester.pumpWidget(
        _app(
          locale,
          _rtl,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => CometChatConfirmDialog(context: context).show(),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final title = Translations.of(
        tester.element(find.text('open')),
      ).blockContact;
      final p = _paragraph(tester, title);
      expect(p.textDirection, expected, reason: '$locale "$title"');
      Navigator.of(tester.element(find.text(title))).pop();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('the chats empty state\'s sentence reads left to right, still '
      'centred', (tester) async {
    await tester.pumpWidget(
      _app(
        _en,
        _rtl,
        Builder(
          builder: (context) => ConversationsEmptyView(
            style: const CometChatConversationsStyle(),
            colorPalette: CometChatThemeHelper.getColorPalette(context),
            spacing: CometChatThemeHelper.getSpacing(context),
            typography: CometChatThemeHelper.getTypography(context),
          ),
        ),
      ),
    );
    await tester.pump();
    final sentence = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .firstWhere((t) => t.contains('.'));
    _expectLaidOut(tester, sentence, _ltr, TextAlign.center);
  });

  testWidgets('a thread toast reads left to right, still centred', (
    tester,
  ) async {
    const text = "Couldn't update. Please try again.";
    await tester.pumpWidget(
      _app(
        _en,
        _rtl,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => CometChatThreadToast.show(context, text),
            child: const Text('toast'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('toast'));
    await tester.pump();
    _expectLaidOut(tester, text, _ltr, TextAlign.center);
    await tester.pump(const Duration(seconds: 5)); // let it go
    await tester.pumpAndSettle();
  });

  testWidgets('the group header\'s typing line reads left to right, lined up '
      'with the screen\'s start (right)', (tester) async {
    final team = Group(guid: 'g1', name: 'Team', type: 'public');
    final state = MessageHeaderState(
      status: MessageHeaderStatus.loaded,
      group: team,
      memberCount: 4,
      isTyping: true,
      typingUser: User(uid: 'u2', name: 'Bob Stone'),
    );
    final bloc = _HeaderBloc();
    whenListen(bloc, Stream.value(state), initialState: state);
    when(() => bloc.isClosed).thenReturn(false);
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _app(
          _en,
          _rtl,
          CometChatMessageHeader(group: team, messageHeaderBloc: bloc),
        ),
      );
      await tester.pump();
    });
    _expectLaidOut(tester, 'Bob Stone', _ltr, TextAlign.right);
  });

  testWidgets('the notifications empty state keeps its full stop at the end', (
    tester,
  ) async {
    final state = NotificationFeedState(
      screenState: NotificationFeedScreenState.empty,
      hasMorePages: false,
    );
    final bloc = _FeedBloc();
    whenListen(bloc, Stream.value(state), initialState: state);
    when(() => bloc.isClosed).thenReturn(false);
    await tester.pumpWidget(
      _app(_en, _rtl, CometChatNotificationFeed(notificationFeedBloc: bloc)),
    );
    await tester.pump();
    _expectLaidOut(
      tester,
      'New activity will appear here when available.',
      _ltr,
      TextAlign.center,
    );
  });

  testWidgets('Message Information\'s receipt times keep their order: left '
      'to right in an English kit set to RTL, lined up with the screen\'s '
      'start; right to left in Arabic', (tester) async {
    // Storybook RTL audit (16 Nov): "16/11/2026, 11:27 AM" showed as
    // "AM 11:27 ,16/11/2026" in an English kit set to RTL.
    final me = User(uid: 'u-me', name: 'Sam');
    final peer = User(uid: 'u-p', name: 'Priya');
    final at = DateTime(2025, 5, 15, 10, 42);
    final message = TextMessage(
      id: 1,
      text: 'Hi',
      sender: me,
      receiver: peer,
      receiverUid: peer.uid,
      type: MessageTypeConstants.text,
      receiverType: ReceiverTypeConstants.user,
      category: MessageCategoryConstants.message,
      sentAt: at,
      deliveredAt: at,
      readAt: at,
    );
    final state = MessageInformationState(
      status: MessageInformationStatus.loaded,
      parentMessage: message,
      receipts: [
        MessageReceipt(
          messageId: 1,
          sender: peer,
          receiverType: ReceiverTypeConstants.user,
          receiverId: me.uid,
          timestamp: at,
          receiptType: MessageReceipt.receiptTypeRead,
          deliveredAt: at,
          readAt: at,
        ),
      ],
      user: peer,
    );
    CometChatUIKit.loggedInUser = me;
    addTearDown(() => CometChatUIKit.loggedInUser = null);
    for (final (locale, expected) in [(_en, _ltr), (_ar, _rtl)]) {
      final bloc = _InfoBloc();
      whenListen(bloc, Stream.value(state), initialState: state);
      await tester.pumpWidget(
        _app(
          locale,
          _rtl,
          CometChatMessageInformation(
            message: message,
            messageInformationBloc: bloc,
          ),
        ),
      );
      await tester.pump();
      final stamps = tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .where((p) => RegExp(r'2025|٢٠٢٥').hasMatch(p.text.toPlainText()))
          .toList();
      expect(stamps, isNotEmpty, reason: '$locale');
      for (final p in stamps) {
        expect(p.textDirection, expected, reason: '$locale');
        expect(p.textAlign, TextAlign.right, reason: '$locale');
      }
    }
  });

  testWidgets('a file bubble\'s own date line keeps its order in an English '
      'kit set to RTL; Arabic stays right to left; an app\'s subtitle '
      'follows the screen', (tester) async {
    // Storybook RTL audit (16 Nov): "15 May, 2025 • 1 MB • PDF" drew as
    // "May, 2025 • 1 MB • PDF 15" in an English kit set to RTL.
    Future<TextDirection> lineDirection(
      Locale locale, {
      String? subtitle,
    }) async {
      await tester.pumpWidget(
        _app(
          locale,
          _rtl,
          Center(
            child: CometChatFileBubble(
              title: 'report.pdf',
              fileExtension: 'pdf',
              fileSize: 2048000,
              dateTime: DateTime(2025, 5, 15),
              subtitle: subtitle,
              alignment: BubbleAlignment.right,
            ),
          ),
        ),
      );
      await tester.pump();
      return tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .firstWhere((p) => p.text.toPlainText().contains('•'))
          .textDirection;
    }

    expect(await lineDirection(_en), _ltr);
    expect(await lineDirection(_ar), _rtl);
    expect(await lineDirection(_en, subtitle: 'Shared • today'), _rtl);
  });

  testWidgets('a multi-file bubble\'s "2 KB • TXT" line keeps its order in '
      'an English kit set to RTL; Arabic stays right to left', (tester) async {
    // Found checking the fixes on the phone (16 Nov): "5 B • TXT" drew as
    // "B • TXT 5" in an English kit set to RTL.
    final message =
        MediaMessage(
            receiverUid: 'u2',
            receiverType: ReceiverTypeConstants.user,
            type: MessageTypeConstants.file,
            sender: User(uid: 'u1', name: 'Bob'),
            muid: 'kit-sentences-files',
          )
          ..attachments = [
            for (var i = 0; i < 2; i++)
              Attachment(
                'https://x/f$i.txt',
                'f$i.txt',
                'txt',
                'text/plain',
                2048,
              ),
          ];
    for (final (locale, expected) in [(_en, _ltr), (_ar, _rtl)]) {
      await tester.pumpWidget(
        _app(
          locale,
          _rtl,
          Center(
            child: CometChatFilesBubble(
              message: message,
              alignment: BubbleAlignment.left,
            ),
          ),
        ),
      );
      await tester.pump();
      final lines = tester
          .renderObjectList<RenderParagraph>(find.byType(RichText))
          .where((p) => p.text.toPlainText().contains('•'))
          .toList();
      expect(lines, isNotEmpty, reason: '$locale');
      for (final p in lines) {
        expect(p.textDirection, expected, reason: '$locale');
      }
    }
  });
}
