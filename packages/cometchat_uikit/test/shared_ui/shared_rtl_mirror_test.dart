// FL1.1 (ENG-41272) batch 7: AI chat history, the notification feed and the
// shared pieces (menu row, confirm dialog, quick view, single select, the AI
// table and code block) sit on start and end sides. Each test renders the
// piece in LTR and RTL and checks RTL is LTR reflected. Where a side only
// shows in paint (a border or a rounded corner that moves nothing), the test
// resolves it for each direction instead.
//
// The code block is the exception: code reads left to right in every
// language, so its line numbers and code stay put in RTL.
//
//   flutter test test/shared_ui/shared_rtl_mirror_test.dart
import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/rtl_mirror.dart';

class _HistoryBloc
    extends MockBloc<AIAssistantChatHistoryEvent, AIAssistantChatHistoryState>
    implements AIAssistantChatHistoryBloc {}

/// The feed card reports its own visibility into a bloc; this one swallows
/// every event.
class _FeedBloc extends Bloc<NotificationFeedEvent, NotificationFeedState> {
  _FeedBloc() : super(NotificationFeedState()) {
    on<NotificationFeedEvent>((event, emit) {});
  }
}

const _rtl = TextDirection.rtl;

/// The app in direction [d]. Set through `builder` so dialogs, which sit
/// above `home`, get it too.
Widget _app(TextDirection d, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  builder: (context, page) => Directionality(textDirection: d, child: page!),
  home: Scaffold(body: child),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Every text, icon and image inside [of].
Iterable<Rect> _pieces(WidgetTester tester, Finder of) => [
  for (final type in [Text, RichText, Icon, Image])
    ...rectsOf(tester, find.descendant(of: of, matching: find.byType(type))),
];

Future<void> _mirrored(
  WidgetTester tester,
  Widget Function(TextDirection) build,
  Finder frame, {
  Iterable<Rect> Function()? measure,
}) => expectMirrored(
  tester,
  build: build,
  frame: frame,
  settle: () => _settle(tester),
  measure: measure ?? () => _pieces(tester, frame),
);

/// The width a border paints on the physical left and right in direction [d].
({double left, double right}) _sides(BoxBorder? border, TextDirection d) =>
    switch (border) {
      Border b => (left: b.left.width, right: b.right.width),
      BorderDirectional b =>
        d == _rtl
            ? (left: b.end.width, right: b.start.width)
            : (left: b.start.width, right: b.end.width),
      _ => (left: 0, right: 0),
    };

void main() {
  group('AI assistant chat history', () {
    final me = User(uid: 'u1', name: 'Alice');
    final bot = User(uid: 'bot', name: 'Assistant');

    _HistoryBloc bloc() {
      final message = TextMessage(
        id: 1,
        text: 'What is RTL?',
        sender: me,
        receiverUid: 'bot',
        type: MessageTypeConstants.text,
        receiverType: ReceiverTypeConstants.user,
        sentAt: DateTime(2023, 11, 15, 9),
      );
      final state = AIAssistantChatHistoryState(
        status: AIAssistantChatHistoryStatus.loaded,
        loggedInUser: me,
        messages: [message],
      );
      final b = _HistoryBloc();
      whenListen(
        b,
        Stream<AIAssistantChatHistoryState>.value(state),
        initialState: state,
      );
      when(
        () => b.stickyDateNotifier,
      ).thenReturn(ValueNotifier<DateTime?>(DateTime(2023, 11, 15, 9)));
      when(() => b.stickyDateString).thenReturn('15 Nov');
      when(() => b.items).thenReturn([message]);
      return b;
    }

    testWidgets('the close button\'s start gap, the sticky date at the start '
        'and the new-chat icon\'s end gap mirror', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final history = find.byType(CometChatAIAssistantChatHistory);
      await _mirrored(
        tester,
        (d) => _app(
          d,
          CometChatAIAssistantChatHistory(
            user: bot,
            aiAssistantChatHistoryBloc: bloc(),
            onClose: () {},
            onNewChatButtonClicked: () {},
          ),
        ),
        history,
      );
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.text('15 Nov'), findsOneWidget);
    });
  });

  group('notification feed', () {
    testWidgets('the filter chips\' end gaps mirror', (tester) async {
      final chips = find.byType(NotificationFeedFilterChips);
      await _mirrored(
        tester,
        (d) => _app(
          d,
          NotificationFeedFilterChips(
            categories: [
              NotificationCategory(id: 'orders', label: 'Orders'),
              NotificationCategory(id: 'alerts', label: 'Alerts'),
            ],
            activeCategory: 'orders',
            totalUnreadCount: 5,
            categoryUnreadCounts: const {'orders': 3, 'alerts': 2},
            style: const CometChatNotificationFeedStyle(),
            onCategorySelected: (_) {},
          ),
        ),
        chips,
      );
    });

    testWidgets('an unread card\'s indicator sits at the start with its '
        'outer corners rounded', (tester) async {
      final card = find.byType(FeedItemCard);
      final indicator = find.descendant(
        of: card,
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.constraints?.maxWidth == 4,
        ),
      );
      await _mirrored(
        tester,
        (d) => _app(
          d,
          ListView(
            children: [
              FeedItemCard(
                feedItem: NotificationFeedItem(
                  id: 'n1',
                  category: 'orders',
                  categoryId: 'orders',
                  content: const {'title': 'Order shipped'},
                  sentAt: 1700000000,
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
        card,
        measure: () => rectsOf(tester, indicator),
      );
      final radius =
          (tester.widget<Container>(indicator).decoration as BoxDecoration)
              .borderRadius!;
      // The outer corners are the ones on the card's edge: left in LTR,
      // right in RTL.
      final ltr = radius.resolve(TextDirection.ltr);
      final rtl = radius.resolve(_rtl);
      expect([ltr.topLeft.x, ltr.topRight.x], [12, 0]);
      expect([rtl.topLeft.x, rtl.topRight.x], [0, 12]);
    });
  });

  testWidgets('a menu row\'s icon-to-title gap mirrors', (tester) async {
    final row = find.byType(GetMenuView);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 240,
            child: GetMenuView(
              option: CometChatOption(
                id: 'delete',
                title: 'Delete',
                iconWidget: const Icon(Icons.delete),
              ),
            ),
          ),
        ),
      ),
      row,
    );
  });

  testWidgets('the confirm dialog\'s button gap mirrors', (tester) async {
    await expectMirrored(
      tester,
      build: (d) => _app(
        d,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => CometChatConfirmDialog(
              context: context,
              title: const Text('Delete conversation'),
              messageText: const Text('This cannot be undone.'),
              confirmButtonText: 'Delete',
              cancelButtonText: 'Cancel',
            ).show(),
            child: const Text('open'),
          ),
        ),
      ),
      settle: () async {
        await tester.pump();
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
      },
      frame: find.byType(AlertDialog),
      measure: () => rectsOf(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextButton),
        ),
      ),
    );
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('the quick view\'s leading bar sits at the start', (
    tester,
  ) async {
    final view = find.byType(CometChatQuickView);
    await _mirrored(
      tester,
      (d) => _app(
        d,
        const SizedBox(
          width: 300,
          child: CometChatQuickView(
            title: 'Alexandra',
            subtitle: 'Are we on for lunch?',
            quickViewStyle: QuickViewStyle(leadingBarTint: Colors.blue),
          ),
        ),
      ),
      view,
    );
    final bar = tester
        .widgetList<Container>(
          find.descendant(of: view, matching: find.byType(Container)),
        )
        .map((c) => (c.decoration as BoxDecoration?)?.border)
        .whereType<BorderDirectional>()
        .single;
    expect(_sides(bar, TextDirection.ltr), (left: 4.0, right: 0.0));
    expect(_sides(bar, _rtl), (left: 0.0, right: 4.0));
  });

  group('single select: the divider before each option after the first sits '
      'on its start side', () {
    for (final count in [2, 3]) {
      testWidgets('$count options', (tester) async {
        final select = find.byType(CometChatSingleSelect);
        await _mirrored(
          tester,
          (d) => _app(
            d,
            SizedBox(
              width: 300,
              child: CometChatSingleSelect(
                options: [
                  for (var i = 0; i < count; i++)
                    OptionElement(value: 'v$i', label: 'Option ${i + 1}'),
                ],
              ),
            ),
          ),
          select,
        );
        final borders = tester
            .widgetList<DecoratedBox>(
              find.descendant(of: select, matching: find.byType(DecoratedBox)),
            )
            .map((b) => (b.decoration as BoxDecoration).border)
            .whereType<BoxBorder>()
            .toList();
        expect(borders, hasLength(count - 1));
        for (final border in borders) {
          expect(_sides(border, TextDirection.ltr), (left: 1.0, right: 0.0));
          expect(_sides(border, _rtl), (left: 0.0, right: 1.0));
        }
      });
    }
  });

  testWidgets('an AI table: a column with no alignment starts at the start '
      'side, and a right-aligned one at the end', (tester) async {
    final table = find.byType(CometChatAiAssistantTableBuilder);
    CustomTableRow row(List<String> cells, TextAlign align) => CustomTableRow(
      isHeader: false,
      fields: [
        for (final c in cells) CustomTableField(data: c, alignment: align),
      ],
    );
    await _mirrored(
      tester,
      (d) => _app(
        d,
        Builder(
          builder: (context) => SizedBox(
            width: 400,
            child: CometChatAiAssistantTableBuilder(
              tableRows: [
                row(['Name', 'Price'], TextAlign.left),
                row(['A much longer name', 'Total price'], TextAlign.left),
                row(['B', 'C'], TextAlign.right),
              ],
              colorPalette: CometChatThemeHelper.getColorPalette(context),
              spacing: CometChatThemeHelper.getSpacing(context),
              typography: CometChatThemeHelper.getTypography(context),
            ),
          ),
        ),
      ),
      table,
      measure: () => [
        for (final t in ['Name', 'Price', 'B', 'C'])
          tester.getRect(find.text(t)),
      ],
    );
  });

  testWidgets('an AI code block keeps its line numbers on the left and its '
      'code left to right in RTL', (tester) async {
    Future<List<Rect>> render(TextDirection d) async {
      await tester.pumpWidget(
        _app(
          d,
          Builder(
            builder: (context) => SizedBox(
              width: 400,
              child: CometChatAiAssistantCodeBlock(
                language: 'dart',
                codes: 'final x = 1;\nprint(x);\n',
                colorPalette: CometChatThemeHelper.getColorPalette(context),
                spacing: CometChatThemeHelper.getSpacing(context),
                typography: CometChatThemeHelper.getTypography(context),
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      return [
        for (final t in ['1', '2', 'final x = 1;', 'print(x);'])
          tester.getRect(find.text(t)),
      ];
    }

    final ltr = await render(TextDirection.ltr);
    final rtl = await render(_rtl);
    expectSameRects(rtl, ltr);
    expect(ltr[0].right, lessThan(ltr[2].left));
  });
}
