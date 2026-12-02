// FL3.1 (ENG-41276), batch 4a: every date and time the kit formats is in the
// kit's language (Arabic month names, "م", Arabic-Indic digits in an Arabic
// app) and reads in that language's direction, so an English app forced to
// RTL shows "4:56 pm", not "pm 4:56". Dates a developer supplies are shown
// as given.
//
//   flutter test test/shared_ui/dates_locale_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_calls_uikit.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

class _HeaderBloc extends MockBloc<MessageHeaderEvent, MessageHeaderState>
    implements MessageHeaderBloc {}

class _InfoBloc
    extends MockBloc<MessageInformationEvent, MessageInformationState>
    implements MessageInformationBloc {}

class _CallLogsBloc extends MockBloc<CallLogsEvent, CallLogsState>
    implements CallLogsBloc {}

class _FeedBloc extends Bloc<NotificationFeedEvent, NotificationFeedState> {
  _FeedBloc() : super(NotificationFeedState()) {
    on<NotificationFeedEvent>((event, emit) {});
  }
}

class _CallUser extends Fake implements CallUser {
  _CallUser(this.name, this.uid);
  @override
  final String? name;
  @override
  final String? uid;
  @override
  String? get avatar => null;
}

class _OldCallLog extends Fake implements CallLog {
  @override
  CallEntity? get initiator => _CallUser('Alice', 'u1');
  @override
  CallEntity? get receiver => _CallUser('Bob', 'u2');
  @override
  String? get type => 'audio';
  @override
  String? get status => 'ended';
  // 1 Sep 2025, long before "yesterday".
  @override
  int? get initiatedAt => 1756700000;
  @override
  double? get totalDurationInMinutes => 3;
  @override
  String? get sessionId => 's-1';
}

final _alice = User(uid: 'u1', name: 'Alice');
final _bob = User(uid: 'u2', name: 'Bob');
final _old = DateTime(2025, 3, 14, 16, 56);

const _arabic = Locale('ar');

/// An app in [locale], laid out in [direction].
Widget _app(
  Widget child, {
  Locale locale = _arabic,
  TextDirection? direction,
}) => MaterialApp(
  locale: locale,
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: Translations.supportedLocales,
  builder: (context, page) => direction == null
      ? page!
      : Directionality(textDirection: direction, child: page!),
  home: Scaffold(body: child),
);

final _westernDigit = RegExp('[0-9]');
final _arabicDigit = RegExp('[٠-٩]');

/// Every Text and RichText string under the app.
List<String> _strings(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(find.byType(Text)))
    if (t.data != null) t.data!,
  for (final r in tester.widgetList<RichText>(find.byType(RichText)))
    r.text.toPlainText(),
];

/// Expects a drawn string matching [test], written with Arabic-Indic digits
/// and no Western ones.
void _expectArabicDigits(WidgetTester tester, bool Function(String) test) {
  final hits = _strings(tester).where(test).toList();
  expect(hits, isNotEmpty, reason: 'no matching text in ${_strings(tester)}');
  for (final s in hits) {
    expect(s, matches(_arabicDigit), reason: s);
    expect(s, isNot(matches(_westernDigit)), reason: s);
  }
}

void main() {
  setUp(() => CometChatUIKit.loggedInUser = _alice);
  tearDown(() {
    CometChatUIKit.loggedInUser = null;
    CometChatUIKit.authenticationSettings = null;
  });

  group('CometChatDate', () {
    testWidgets('a time in an Arabic app: Arabic digits and "م", right to '
        'left', (tester) async {
      await tester.pumpWidget(
        _app(
          CometChatDate(
            date: DateTime(2026, 11, 11, 16, 56),
            pattern: DateTimePattern.timeFormat,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(CometChatDate),
          matching: find.byType(Text),
        ),
      );
      expect(text.data, '٤:٥٦ م');
      expect(text.textDirection, TextDirection.rtl);
    });

    testWidgets('a time in an English app forced to RTL keeps "4:56 pm" in '
        'order and lines up with the screen\'s start', (tester) async {
      await tester.pumpWidget(
        _app(
          CometChatDate(
            date: DateTime(2026, 11, 11, 16, 56),
            pattern: DateTimePattern.timeFormat,
          ),
          locale: const Locale('en'),
          direction: TextDirection.rtl,
        ),
      );
      await tester.pumpAndSettle();
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(CometChatDate),
          matching: find.byType(Text),
        ),
      );
      expect(text.data, '4:56 pm');
      expect(text.textDirection, TextDirection.ltr);
      expect(text.textAlign, TextAlign.right);
    });

    testWidgets('older dates and last week\'s days in Arabic', (tester) async {
      for (final date in [
        _old,
        DateTime.now().subtract(const Duration(days: 3)),
      ]) {
        await tester.pumpWidget(
          _app(
            CometChatDate(date: date, pattern: DateTimePattern.dayDateFormat),
          ),
        );
        await tester.pumpAndSettle();
        final s = tester
            .widget<Text>(
              find.descendant(
                of: find.byType(CometChatDate),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(s, isNot(matches(_westernDigit)), reason: s);
        expect(s, isNot(matches(RegExp('[A-Za-z]'))), reason: s);
      }
    });

    testWidgets('day-and-time and default patterns in Arabic', (tester) async {
      final now = DateTime.now();
      for (final (pattern, date) in [
        (DateTimePattern.dayDateTimeFormat, now),
        (
          DateTimePattern.dayDateTimeFormat,
          now.subtract(const Duration(days: 3)),
        ),
        (DateTimePattern.dayDateTimeFormat, _old),
        (null, now),
      ]) {
        await tester.pumpWidget(
          _app(CometChatDate(date: date, pattern: pattern)),
        );
        await tester.pumpAndSettle();
        final s = tester
            .widget<Text>(
              find.descendant(
                of: find.byType(CometChatDate),
                matching: find.byType(Text),
              ),
            )
            .data!;
        expect(s, isNot(matches(_westernDigit)), reason: '$pattern $date: $s');
        expect(s, isNot(matches(RegExp('[A-Za-z]'))), reason: s);
      }
    });

    testWidgets('an app-wide date callback\'s string is shown as given', (
      tester,
    ) async {
      CometChatUIKit.authenticationSettings =
          (UIKitSettingsBuilder()..dateTimeFormatterCallback = _AtFour())
              .build();
      await tester.pumpWidget(
        _app(
          CometChatDate(
            date: DateTime(2026, 11, 11, 16, 56),
            pattern: DateTimePattern.timeFormat,
          ),
        ),
      );
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(CometChatDate),
          matching: find.byType(Text),
        ),
      );
      expect(text.data, 'at 4');
      expect(text.textDirection, isNull);
    });

    testWidgets('a developer\'s own string is shown as given', (tester) async {
      await tester.pumpWidget(
        _app(
          CometChatDate(
            date: DateTime(2026, 11, 11, 16, 56),
            pattern: DateTimePattern.timeFormat,
            customDateString: 'at 4:56',
          ),
        ),
      );
      final text = tester.widget<Text>(
        find.descendant(
          of: find.byType(CometChatDate),
          matching: find.byType(Text),
        ),
      );
      expect(text.data, 'at 4:56');
      expect(text.textDirection, isNull);
    });
  });

  testWidgets('a bubble\'s time in the message list', (tester) async {
    final message = TextMessage(
      id: 1,
      text: 'hi',
      sender: _bob,
      receiver: _alice,
      receiverUid: 'u1',
      type: MessageTypeConstants.text,
      receiverType: ReceiverTypeConstants.user,
      sentAt: DateTime(2026, 11, 11, 13, 14),
    );
    final state = MessageListState(
      status: MessageListStatus.loaded,
      messages: [message],
      loggedInUser: _alice,
    );
    registerFallbackValue(message);
    final bloc = _ListBloc();
    whenListen(
      bloc,
      Stream<MessageListState>.value(state),
      initialState: state,
    );
    when(() => bloc.operationsStream).thenAnswer(
      (_) => Stream<MessageOperation>.fromIterable([
        MessageOperation.set([message], animated: false),
      ]),
    );
    when(() => bloc.findMessageIndex(any())).thenReturn(null);
    when(
      () => bloc.getReceiptNotifierForMessage(any()),
    ).thenReturn(ValueNotifier(MessageReceiptStatus.sent));
    when(
      () => bloc.getThreadReplyCountNotifier(any()),
    ).thenReturn(ValueNotifier<int>(0));
    when(
      () => bloc.initializeThreadReplyCount(any(), any()),
    ).thenAnswer((_) {});
    when(() => bloc.notifyMessageChanged(any())).thenAnswer((_) {});

    for (final (locale, expected, direction) in [
      (_arabic, '١:١٤ م', TextDirection.rtl),
      (const Locale('en'), '1:14 pm', TextDirection.ltr),
    ]) {
      await tester.pumpWidget(
        _app(
          CometChatMessageList(user: _bob, messageListBloc: bloc),
          locale: locale,
          direction: TextDirection.rtl,
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final time = tester.widget<Text>(find.text(expected));
      expect(time.textDirection, direction, reason: '$locale');
    }
  });

  testWidgets('the header\'s "last seen" date and time', (tester) async {
    final offline = User(
      uid: 'u2',
      name: 'Bob',
      status: 'offline',
      lastActiveAt: _old,
    );
    final state = MessageHeaderState(
      status: MessageHeaderStatus.loaded,
      user: offline,
    );
    final bloc = _HeaderBloc();
    whenListen(bloc, Stream.value(state), initialState: state);
    when(() => bloc.isClosed).thenReturn(false);
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _app(CometChatMessageHeader(user: offline, messageHeaderBloc: bloc)),
      );
      await tester.pumpAndSettle();
    });
    _expectArabicDigits(tester, (s) => s.contains('١٤'));
  });

  testWidgets('Message Information receipt times', (tester) async {
    final group = Group(guid: 'g1', name: 'Team', type: 'private');
    final message = TextMessage(
      id: 1,
      text: 'hi',
      sender: _alice,
      receiver: group,
      receiverUid: 'g1',
      type: MessageTypeConstants.text,
      receiverType: ReceiverTypeConstants.group,
      sentAt: _old,
    );
    MessageReceipt receipt({required bool read}) => MessageReceipt(
      messageId: 1,
      sender: _bob,
      receiverType: ReceiverTypeConstants.group,
      receiverId: 'g1',
      timestamp: _old,
      receiptType: read
          ? MessageReceipt.receiptTypeRead
          : MessageReceipt.receiptTypeDelivered,
      deliveredAt: _old,
      readAt: read ? _old : null,
    );
    final state = MessageInformationState(
      status: MessageInformationStatus.loaded,
      parentMessage: message,
      receipts: [receipt(read: true), receipt(read: false)],
      group: group,
    );
    final bloc = _InfoBloc();
    whenListen(bloc, Stream.value(state), initialState: state);
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _app(
          CometChatMessageInformation(
            message: message,
            messageInformationBloc: bloc,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
    _expectArabicDigits(tester, (s) => s.contains('/٣/'));

    // A one-to-one message lists its receipt times in another layout.
    final oneToOne = TextMessage(
      id: 2,
      text: 'hi',
      sender: _alice,
      receiver: _bob,
      receiverUid: 'u2',
      type: MessageTypeConstants.text,
      receiverType: ReceiverTypeConstants.user,
      sentAt: _old,
    );
    final userState = MessageInformationState(
      status: MessageInformationStatus.loaded,
      parentMessage: oneToOne,
      receipts: [
        MessageReceipt(
          messageId: 2,
          sender: _bob,
          receiverType: ReceiverTypeConstants.user,
          receiverId: 'u1',
          timestamp: _old,
          receiptType: MessageReceipt.receiptTypeRead,
          deliveredAt: _old,
          readAt: _old,
        ),
      ],
      user: _bob,
    );
    final userBloc = _InfoBloc();
    whenListen(userBloc, Stream.value(userState), initialState: userState);
    // A fresh sheet: the old one would keep its first bloc.
    await tester.pumpWidget(const SizedBox());
    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(
        _app(
          CometChatMessageInformation(
            message: oneToOne,
            messageInformationBloc: userBloc,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
    _expectArabicDigits(tester, (s) => s.contains('/٣/'));
  });

  testWidgets('a file bubble\'s date', (tester) async {
    await tester.pumpWidget(
      _app(
        CometChatFileBubble(
          title: 'report.pdf',
          fileUrl: 'https://x/report.pdf',
          fileExtension: 'pdf',
          fileSize: 2048,
          dateTime: _old,
        ),
      ),
    );
    await tester.pump();
    // The date part; the file size is a count (batch 4b).
    final subtitle = _strings(tester).firstWhere((s) => s.contains('PDF'));
    final date = subtitle.split('•').first;
    expect(date, matches(_arabicDigit), reason: subtitle);
    expect(date, isNot(matches(_westernDigit)), reason: subtitle);
  });

  testWidgets('a pinned message\'s sent date next to the name', (tester) async {
    final message = TextMessage(
      text: 'hello there',
      receiverUid: 'g1',
      receiverType: ReceiverTypeConstants.group,
      type: MessageTypeConstants.text,
      sender: _bob,
      receiver: Group(guid: 'g1', name: 'Team', type: 'public'),
      sentAt: _old,
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => MessageUtils.getMessageBubble(
            message: message,
            bubbleAlignment: BubbleAlignment.left,
            colorPalette: CometChatThemeHelper.getColorPalette(context),
            typography: CometChatThemeHelper.getTypography(context),
            spacing: CometChatThemeHelper.getSpacing(context),
            context: context,
            showSentDateInHeader: true,
          ),
        ),
      ),
    );
    await tester.pump();
    _expectArabicDigits(tester, (s) => s.contains('•'));
  });

  group('calls', () {
    testWidgets('a call log row\'s time is sealed in its language\'s '
        'direction only in a screen of the other direction', (tester) async {
      const ltr = TextDirection.ltr;
      const rtl = TextDirection.rtl;
      // null: no isolates, the string is the same as before 6.5.0.
      for (final (locale, direction, open) in [
        (_arabic, rtl, null),
        (_arabic, ltr, '\u2067'),
        (const Locale('en'), ltr, null),
        (const Locale('en'), rtl, '\u2066'),
      ]) {
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => CallLogsUtils.getTime(
                context,
                1756700000,
                CometChatThemeHelper.getColorPalette(context),
                CometChatThemeHelper.getTypography(context),
                CometChatThemeHelper.getSpacing(context),
                const CometChatCallLogsStyle(),
                const CometChatDateStyle(),
              ),
            ),
            locale: locale,
            direction: direction,
          ),
        );
        await tester.pump();
        final s = tester
            .widget<Text>(
              find.descendant(
                of: find.byType(CometChatDate),
                matching: find.byType(Text),
              ),
            )
            .data!;
        final why = '$locale in $direction: $s';
        if (open == null) {
          expect(s, isNot(matches('[\u2066-\u2069]')), reason: why);
        } else {
          expect(s.startsWith(open), isTrue, reason: why);
          expect(s.endsWith('\u2069'), isTrue, reason: why);
        }
        if (locale == _arabic) {
          expect(s, isNot(matches(_westernDigit)), reason: s);
        }
      }
    });

    testWidgets('a meeting\'s call bubble subtitle', (tester) async {
      CometChatUIKit.authenticationSettings =
          (UIKitSettingsBuilder()..enableCalls = true).build();
      final template = MessageTemplateUtils.getMessageTemplate(
        messageType: MessageTypeConstants.meeting,
        messageCategory: MessageCategoryConstants.custom,
      )!;
      final meeting = CustomMessage(
        customData: const {'callType': 'video', 'sessionId': 's-1'},
        receiverUid: 'u2',
        receiverType: ReceiverTypeConstants.user,
        type: MessageTypeConstants.meeting,
        category: MessageCategoryConstants.custom,
        sender: _bob,
        sentAt: _old,
      );
      // An Arabic kit in a left-to-right screen, so the date is sealed.
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (c) =>
                template.contentView!(meeting, c, BubbleAlignment.left)!,
          ),
          direction: TextDirection.ltr,
        ),
      );
      await tester.pump();
      final subtitle = _strings(
        tester,
      ).firstWhere((s) => s.startsWith('\u2067'));
      expect(subtitle, isNot(matches(_westernDigit)), reason: subtitle);
    });

    testWidgets('the call logs\' date headers', (tester) async {
      registerFallbackValue(const LoadCallLogs());
      final list = [_OldCallLog()];
      final state = CallLogsState(
        status: CallLogsStatus.loaded,
        callLogs: list,
        hasMore: false,
        loggedInUser: _alice,
        groupedEntries: {'k': list},
      );
      final bloc = _CallLogsBloc();
      when(() => bloc.state).thenReturn(state);
      whenListen(bloc, Stream.fromIterable([state]), initialState: state);
      await mockNetworkImagesFor(() async {
        await tester.pumpWidget(_app(CometChatCallLogs(callLogsBloc: bloc)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      });
      _expectArabicDigits(tester, (s) => s.contains('٢٠٢٥'));
    });
  });

  group('notification feed', () {
    test('relative times use the kit\'s language and digits', () {
      final now = DateTime.now();
      int secs(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
      final today = getRelativeTime(secs(now), 'ar');
      expect(today, isNot(matches(_westernDigit)), reason: today);
      final lastWeek = getRelativeTime(
        secs(now.subtract(const Duration(days: 3))),
        'ar',
      );
      expect(lastWeek, isNot(matches(RegExp('[A-Za-z]'))), reason: lastWeek);
      final older = getRelativeTime(secs(_old), 'ar');
      expect(older, '١٤/٠٣/٢٠٢٥');
      expect(getRelativeTime(secs(_old), 'en'), '14/03/2025');
    });

    testWidgets('a feed card passes the kit\'s language', (tester) async {
      await tester.pumpWidget(
        _app(
          ListView(
            children: [
              FeedItemCard(
                feedItem: NotificationFeedItem(
                  id: 'n1',
                  category: 'orders',
                  categoryId: 'orders',
                  content: const {'title': 'Order shipped'},
                  sentAt: _old.millisecondsSinceEpoch ~/ 1000,
                  sender: 'system',
                  receiver: 'u1',
                  receiverType: ReceiverTypeConstants.user,
                ),
                style: const CometChatNotificationFeedStyle(),
                cardThemeMode: CometChatCardThemeMode.light,
                cardThemeOverride: CometChatCardThemeOverride(),
                visibilityTracker: FeedVisibilityTracker(bloc: _FeedBloc()),
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(find.text('١٤/٠٣/٢٠٢٥'), findsOneWidget);
    });
  });
}

class _AtFour extends DateTimeFormatterCallback {
  @override
  String? time(int? timestamp) => 'at 4';
}

class _ListBloc extends MockBloc<MessageListEvent, MessageListState>
    implements MessageListBloc {}
