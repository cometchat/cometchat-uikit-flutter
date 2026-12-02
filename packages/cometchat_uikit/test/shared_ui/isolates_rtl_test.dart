// FL3.1 (ENG-41276), batch 4d: lines the kit builds from a name and text
// ("Bob: hello", "Bob is typing...") keep the screen's direction, with the
// name and the message sealed so each reads in its own (design: Conversation
// Item › With Sender Label in RTL). A preview shown on its own reads in its
// own direction, lined up with the screen's start, and the composer's
// placeholder reads in its own language's direction.
//
//   flutter test test/shared_ui/isolates_rtl_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/chat_ui/src/conversations/utils/conversation_subtitle_utils.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/presentation/views/misc/message_preview_subtitle.dart';
import 'package:cometchat_chat_uikit/src/content_direction.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:cometchat_chat_uikit/src/keyboard_direction.dart';

class _HeaderBloc extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {}

class _SearchBloc extends MockBloc<SearchEvent, SearchState>
    implements SearchBloc {}

const _rtl = TextDirection.rtl;
const _ltr = TextDirection.ltr;
const _fsi = '\u2068';
const _pdi = '\u2069';

final _me = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob Stone');
final _team = Group(guid: 'g1', name: 'Team', type: 'public');

Widget _app(TextDirection d, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) => Directionality(textDirection: d, child: page!),
  home: Scaffold(
    body: Align(alignment: Alignment.topCenter, child: child),
  ),
);

Future<void> _pumpBuilt(
  WidgetTester tester,
  TextDirection d,
  Widget Function(BuildContext) build,
) async {
  await tester.pumpWidget(
    _app(d, SizedBox(width: 320, child: Builder(builder: build))),
  );
  await tester.pump();
}

/// Where [text]'s glyphs are drawn on screen (not its box, which can span
/// the whole field).
Rect _inkOf(WidgetTester tester, String text) {
  final p = tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .firstWhere((p) => p.text.toPlainText() == text);
  final boxes = p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: text.length),
  );
  final local = boxes
      .map((b) => b.toRect())
      .reduce((a, b) => a.expandToInclude(b));
  return local.shift(p.localToGlobal(Offset.zero));
}

TextMessage _text(String body, {User? sender, AppEntity? to}) {
  final receiver = to ?? _me;
  return TextMessage(
    id: 1,
    text: body,
    sender: sender ?? _bob,
    receiver: receiver,
    receiverUid: receiver is Group ? receiver.guid : (receiver as User).uid,
    type: MessageTypeConstants.text,
    receiverType: receiver is Group
        ? ReceiverTypeConstants.group
        : ReceiverTypeConstants.user,
    sentAt: DateTime(2026, 11, 11),
  );
}

MediaMessage _image({User? sender, AppEntity? to, String? caption}) {
  final receiver = to ?? _me;
  final m =
      MediaMessage(
          id: 2,
          sender: sender ?? _bob,
          receiver: receiver,
          receiverUid: receiver is Group
              ? receiver.guid
              : (receiver as User).uid,
          type: MessageTypeConstants.image,
          receiverType: receiver is Group
              ? ReceiverTypeConstants.group
              : ReceiverTypeConstants.user,
          sentAt: DateTime(2026, 11, 11),
        )
        ..attachment = Attachment(
          'https://x/p.png',
          'photo.png',
          'png',
          'image/png',
          1,
        );
  m.caption = caption;
  return m;
}

Conversation _conversation(BaseMessage last, AppEntity with_) => Conversation(
  conversationId: with_ is Group ? 'group_g1' : 'user_u2',
  conversationType: with_ is Group ? 'group' : 'user',
  conversationWith: with_,
  lastMessage: last,
);

/// The on-screen x of the composer's cursor at [offset].
double _caretX(WidgetTester tester, int offset) {
  final editable = tester.allRenderObjects.whereType<RenderEditable>().first;
  final caret = editable.getLocalRectForCaret(TextPosition(offset: offset));
  return editable.localToGlobal(caret.center).dx;
}

/// The direction the paragraph showing [needle] is laid out in.
TextDirection _paragraphDirection(WidgetTester tester, String needle) => tester
    .renderObjectList<RenderParagraph>(find.byType(RichText))
    .firstWhere((p) => p.text.toPlainText().contains(needle))
    .textDirection;

/// The x of the first glyph of [needle] in the paragraph that holds it.
double _glyphX(WidgetTester tester, String needle) {
  final p = tester
      .renderObjectList<RenderParagraph>(find.byType(RichText))
      .firstWhere((p) => p.text.toPlainText().contains(needle));
  final start = p.text.toPlainText().indexOf(needle);
  final box = p
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + 1),
      )
      .first;
  return p.localToGlobal(Offset(box.left, 0)).dx;
}

List<String> _strings(WidgetTester tester) => [
  for (final r in tester.widgetList<RichText>(find.byType(RichText)))
    r.text.toPlainText(),
];

void main() {
  setUp(() => CometChatUIKit.loggedInUser = _me);
  tearDown(() => CometChatUIKit.loggedInUser = null);

  group('helpers', () {
    test('isolated seals a non-empty string', () {
      expect(isolated('Bob'), '${_fsi}Bob$_pdi');
      expect(isolated(''), '');
    });

    testWidgets('screenStartAlign is the screen\'s start side', (tester) async {
      for (final (d, align) in [
        (_ltr, TextAlign.left),
        (_rtl, TextAlign.right),
      ]) {
        late TextAlign got;
        await tester.pumpWidget(
          Directionality(
            textDirection: d,
            child: Builder(
              builder: (c) {
                got = screenStartAlign(c);
                return const SizedBox();
              },
            ),
          ),
        );
        expect(got, align);
      }
    });
  });

  group('chat list previews', () {
    testWidgets('a group text preview in RTL puts the sender\'s name at the '
        'start (right) and the message after it', (tester) async {
      await _pumpBuilt(
        tester,
        _rtl,
        (c) => ConversationSubtitleUtils.getConversationSubtitle(
          _conversation(_text('hello there', to: _team), _team),
          c,
          null,
          null,
          additionalConfigurations: AdditionalConfigurations(
            textFormatters: [MarkdownTextFormatter()],
          ),
        ),
      );
      final line = _strings(tester).firstWhere((s) => s.contains('hello'));
      expect(line, contains('${_fsi}Bob Stone$_pdi: '));
      // The message is not sealed: the line follows the screen's direction,
      // as the design's conversation item does (decision D-c).
      expect(line, isNot(contains('${_fsi}hello')));
      // The name is to the right of the message on an RTL screen.
      expect(_glyphX(tester, 'Bob'), greaterThan(_glyphX(tester, 'hello')));
    });

    testWidgets('a one-to-one text preview follows the screen\'s direction, '
        'as the design\'s conversation item does (D-c)', (tester) async {
      await _pumpBuilt(
        tester,
        _rtl,
        (c) => ConversationSubtitleUtils.getConversationSubtitle(
          _conversation(
            _text('Checking on the phone and see if it fits'),
            _bob,
          ),
          c,
          null,
          null,
          additionalConfigurations: AdditionalConfigurations(
            textFormatters: [MarkdownTextFormatter()],
          ),
        ),
      );
      expect(_paragraphDirection(tester, 'Checking'), _rtl);
    });

    // Batch 8 (FL0.1 re-audit): a sentence the kit writes reads in the kit
    // language's direction, not its first letter's: the caller's English
    // name used to set a whole Arabic sentence left to right. Here the kit
    // is English in an RTL list; Arabic is checked below.
    for (final (what, message) in [
      (
        'a group call started by someone else',
        CustomMessage(
          customData: const {'callType': 'video', 'sessionId': 's-1'},
          receiverUid: 'g1',
          receiverType: ReceiverTypeConstants.group,
          type: MessageTypeConstants.meeting,
          category: MessageCategoryConstants.custom,
          sender: _bob,
          sentAt: DateTime(2026, 11, 11),
        ),
      ),
      (
        'a call',
        Call(
          sessionId: 's-2',
          callStatus: CallStatusConstants.ended,
          receiverUid: _me.uid,
          receiverType: ReceiverTypeConstants.user,
          type: MessageTypeConstants.audio,
          sender: _bob,
          callInitiator: _bob,
          sentAt: DateTime(2026, 11, 11),
        ),
      ),
    ]) {
      testWidgets("$what: the kit's sentence reads in the kit language's "
          'direction', (tester) async {
        await _pumpBuilt(
          tester,
          _rtl,
          (c) => ConversationSubtitleUtils.getConversationSubtitle(
            _conversation(message, message is Call ? _bob : _team),
            c,
            null,
            null,
          ),
        );
        final line = tester
            .widgetList<Text>(find.byType(Text))
            .firstWhere((t) => (t.data ?? '').contains(RegExp('[a-z]{4}')));
        // The kit's language here is English: the sentence stays left to
        // right inside the RTL list, lined up with its start (right).
        expect(line.textDirection, _ltr, reason: line.data);
        expect(line.textAlign, TextAlign.right);
        if (message is CustomMessage) {
          expect(line.data, startsWith('${_fsi}Bob Stone$_pdi '));
        }
      });
    }

    testWidgets('in Arabic, "{name} has initiated a group call" reads right '
        'to left with the English name first, on the right (Storybook: '
        'action label)', (tester) async {
      final meeting = CustomMessage(
        customData: const {'callType': 'video', 'sessionId': 's-1'},
        receiverUid: 'g1',
        receiverType: ReceiverTypeConstants.group,
        type: MessageTypeConstants.meeting,
        category: MessageCategoryConstants.custom,
        sender: _bob,
        sentAt: DateTime(2026, 11, 11),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: Translations.localizationsDelegates,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: Builder(
                builder: (c) =>
                    ConversationSubtitleUtils.getConversationSubtitle(
                      _conversation(meeting, _team),
                      c,
                      null,
                      null,
                    ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final line = tester
          .widgetList<Text>(find.byType(Text))
          .firstWhere((t) => (t.data ?? '').contains('Bob'));
      expect(line.textDirection, _rtl, reason: line.data);
      expect(line.data, startsWith('${_fsi}Bob Stone$_pdi '));
    });

    testWidgets('a group media preview: "You:" sealed; the kit\'s "Image" '
        'label reads in the kit language\'s direction (D-d)', (tester) async {
      await _pumpBuilt(
        tester,
        _rtl,
        (c) => ConversationSubtitleUtils.getConversationSubtitle(
          _conversation(_image(sender: _me, to: _team), _team),
          c,
          null,
          null,
        ),
      );
      final texts = tester.widgetList<Text>(find.byType(Text)).toList();
      expect(
        texts.any((t) => t.data == '${_fsi}You$_pdi: '),
        isTrue,
        reason: texts.map((t) => t.data).toList().toString(),
      );
      // The preview: the drawn text that is not the sealed prefix.
      final preview = texts.firstWhere(
        (t) => (t.data ?? '').isNotEmpty && !t.data!.contains(_fsi),
      );
      // The kit's language here is English: left to right, lined up with
      // the RTL list's start (right).
      expect(_paragraphDirection(tester, preview.data!), _ltr);
      expect(preview.textAlign, TextAlign.right);
    });

    testWidgets('a captioned media preview with formatters follows the '
        'screen\'s direction (D-c)', (tester) async {
      await _pumpBuilt(
        tester,
        _rtl,
        (c) => ConversationSubtitleUtils.getConversationSubtitle(
          _conversation(_image(caption: 'sunset at the beach'), _bob),
          c,
          null,
          null,
          additionalConfigurations: AdditionalConfigurations(
            textFormatters: [MarkdownTextFormatter()],
          ),
        ),
      );
      expect(_paragraphDirection(tester, 'sunset'), _rtl);
    });

    testWidgets('typing in a group list row and the subtitle view: the name '
        'is sealed', (tester) async {
      final typing = [
        TypingIndicator(
          sender: _bob,
          receiverId: 'g1',
          receiverType: ReceiverTypeConstants.group,
        ),
      ];
      final conversation = _conversation(_text('hi', to: _team), _team);
      await _pumpBuilt(
        tester,
        _rtl,
        (c) => ConversationsSubtitleView(
          conversation: conversation,
          style: const CometChatConversationsStyle(),
          receiptStyle: CometChatMessageReceiptStyle(),
          typingStyle: const CometChatTypingIndicatorStyle(),
          colorPalette: CometChatThemeHelper.getColorPalette(c),
          spacing: CometChatThemeHelper.getSpacing(c),
          typography: CometChatThemeHelper.getTypography(c),
          typingIndicators: typing,
        ),
      );
      expect(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.data),
        contains('${_fsi}Bob Stone$_pdi is typing...'),
      );

      await mockNetworkImagesFor(() async {
        await _pumpBuilt(
          tester,
          _rtl,
          (c) => CometChatConversationListItem(
            conversation: conversation,
            onItemClick: (_) {},
            typingIndicators: typing,
          ),
        );
      });
      expect(
        _strings(tester).any((s) => s.contains('${_fsi}Bob Stone$_pdi')),
        isTrue,
        reason: '${_strings(tester)}',
      );
    });
  });

  group('shared previews (saved, search)', () {
    testWidgets('sender prefixes are sealed; a typed preview follows the '
        'screen\'s direction (D-c), a kit label the kit language\'s (D-d)', (
      tester,
    ) async {
      await _pumpBuilt(
        tester,
        _rtl,
        (c) => MessagePreviewSubtitle(
          message: _image(),
          textStyle: const TextStyle(),
        ),
      );
      final texts = tester.widgetList<Text>(find.byType(Text)).toList();
      expect(texts.map((t) => t.data), contains('${_fsi}Bob$_pdi:'));
      expect(_paragraphDirection(tester, texts.last.data!), _ltr);
      expect(texts.last.textAlign, TextAlign.right);

      await _pumpBuilt(
        tester,
        _rtl,
        (c) => MessagePreviewSubtitle(
          message: _image(sender: _me),
          textStyle: const TextStyle(),
        ),
      );
      expect(
        tester.widgetList<Text>(find.byType(Text)).map((t) => t.data),
        contains('${_fsi}You$_pdi:'),
      );

      await _pumpBuilt(
        tester,
        _rtl,
        (c) => MessagePreviewSubtitle(
          message: _text('see you soon'),
          textStyle: const TextStyle(),
        ),
      );
      expect(_paragraphDirection(tester, 'see you'), _rtl);
    });

    testWidgets('search results: media rows\' sender prefixes are sealed', (
      tester,
    ) async {
      final state = SearchState(
        searchText: 'photo',
        visibleFilters: const [],
        messagesStatus: SearchStatus.loaded,
        messages: [
          _image(),
          _image(sender: _me)..id = 3,
        ],
      );
      final bloc = _SearchBloc();
      whenListen(bloc, const Stream<SearchState>.empty(), initialState: state);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(
          _app(_rtl, CometChatSearch(searchBloc: bloc, onBack: () {})),
        );
        await tester.pump();
      });
      final all = [
        ...tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? ''),
        ..._strings(tester),
      ];
      expect(
        all.any((s) => s.contains('${_fsi}Bob$_pdi:')),
        isTrue,
        reason: '$all',
      );
      expect(
        all.any((s) => s.contains('${_fsi}You$_pdi:')),
        isTrue,
        reason: '$all',
      );
    });
  });

  testWidgets('the group header\'s typing line seals the name', (tester) async {
    final state = MessageHeaderState(
      status: MessageHeaderStatus.loaded,
      group: _team,
      memberCount: 4,
      isTyping: true,
      typingUser: _bob,
    );
    final bloc = _HeaderBloc();
    whenListen(bloc, Stream.value(state), initialState: state);
    when(() => bloc.isClosed).thenReturn(false);
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _app(
          _rtl,
          CometChatMessageHeader(group: _team, messageHeaderBloc: bloc),
        ),
      );
      await tester.pump();
    });
    final all = [
      ...tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? ''),
      ..._strings(tester),
    ];
    expect(
      all.any((s) => s.startsWith('${_fsi}Bob Stone$_pdi: ')),
      isTrue,
      reason: '$all',
    );
  });

  group('composer placeholder', () {
    testWidgets('reads in its own language\'s direction', (tester) async {
      await tester.pumpWidget(_app(_rtl, const CometChatMessageInput()));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byType(TextField))
            .decoration
            ?.hintTextDirection,
        _ltr,
      );

      final controller = SegmentComposerController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          _rtl,
          SegmentComposerWidget(
            controller: controller,
            placeholder: 'اكتب رسالتك',
          ),
        ),
      );
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byType(TextField))
            .decoration
            ?.hintTextDirection,
        _rtl,
      );
    });

    // RTL, 16 Nov: as Android's text field, the line the cursor is on
    // decides the composer's direction and alignment by its first letter
    // (a Flutter field has one direction for all its lines); an empty line
    // follows the screen. On iOS the keyboard language decides instead.
    for (final screen in [_rtl, _ltr]) {
      testWidgets('empty, the placeholder and the cursor sit at the screen\'s '
          'start; typing English moves them to the left ($screen)', (
        tester,
      ) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _app(
            screen,
            SizedBox(
              width: 320,
              child: CometChatMessageInput(textEditingController: controller),
            ),
          ),
        );
        await tester.pump();
        final field = tester.getRect(find.byType(EditableText));
        final hint = _inkOf(tester, 'Type your message...');
        if (screen == _rtl) {
          expect(field.right - hint.right, lessThan(4));
        } else {
          expect(hint.left - field.left, lessThan(4));
        }

        controller.text = 'Hello';
        controller.selection = const TextSelection.collapsed(offset: 5);
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byType(TextField)).textDirection,
          _ltr,
        );
        // The cursor after "Hello" is on the left half, in both screens.
        final caret = _caretX(tester, 5);
        expect(caret - field.left, lessThan(80));
        expect(field.right - caret, greaterThan(150));
      });
    }

    testWidgets('a new line in Arabic turns the field right to left; moving '
        'the cursor back into the English line turns it left to right', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          _ltr,
          SizedBox(
            width: 320,
            child: CometChatMessageInput(textEditingController: controller),
          ),
        ),
      );
      await tester.pump();
      TextDirection? field() =>
          tester.widget<TextField>(find.byType(TextField)).textDirection;
      const text = 'Hello\nمرحبا';
      controller.value = const TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      await tester.pump();
      expect(field(), _rtl);
      final editable = tester.getRect(find.byType(EditableText));
      expect(editable.right - _caretX(tester, text.length), lessThan(80));

      controller.selection = const TextSelection.collapsed(offset: 3);
      await tester.pump();
      expect(field(), _ltr);

      // A new, still empty line follows the screen.
      controller.value = const TextEditingValue(
        text: '$text\n',
        selection: TextSelection.collapsed(offset: text.length + 1),
      );
      await tester.pump();
      expect(field(), _ltr);
    });

    testWidgets('on iOS the keyboard language decides: an Arabic keyboard '
        'turns the field right to left even over English text', (tester) async {
      KeyboardDirection.debugSet(_rtl);
      addTearDown(() => KeyboardDirection.debugSet(null));
      final controller = TextEditingController(text: 'Hello');
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          _ltr,
          SizedBox(
            width: 320,
            child: CometChatMessageInput(textEditingController: controller),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).textDirection,
        _rtl,
      );
    });

    testWidgets('the rich-text composer follows the cursor\'s line too', (
      tester,
    ) async {
      final controller = SegmentComposerController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(
          _rtl,
          SizedBox(
            width: 320,
            child: SegmentComposerWidget(
              controller: controller,
              placeholder: 'Message',
            ),
          ),
        ),
      );
      await tester.pump();
      final field = tester.getRect(find.byType(EditableText));
      final hint = _inkOf(tester, 'Message');
      expect(field.right - hint.right, lessThan(4));

      controller.segments.first.controller
        ..text = 'Hi'
        ..selection = const TextSelection.collapsed(offset: 2);
      await tester.pump();
      // English moves the cursor to the left in an RTL screen.
      expect(_caretX(tester, 2) - field.left, lessThan(80));
    });
  });
}
