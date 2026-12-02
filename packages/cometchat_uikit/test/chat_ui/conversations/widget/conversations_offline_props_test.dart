// Render-verified matrix for the offline prop W1 (ENG-41091) adds to
// [CometChatConversations] (PROP5): `hideOfflineNotices`.
//
// The bloc is injected through the public `conversationsBloc` seam with its
// list-local notice stream registered, so a notice can be pushed and the rendered
// SnackBar asserted.

import 'package:flutter/services.dart';
import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/offline/offline_hub.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/offline/offline_notice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockConversationsBloc
    extends MockBloc<ConversationsEvent, ConversationsState>
    implements ConversationsBloc {
  @override
  // ignore: must_call_super
  void add(ConversationsEvent event) {}
}

MockConversationsBloc _bloc(Stream<OfflineNotice> notices) {
  final bloc = MockConversationsBloc();
  const emptyState = ConversationsEmpty();
  when(() => bloc.state).thenReturn(emptyState);
  whenListen(bloc, Stream.fromIterable([emptyState]), initialState: emptyState);
  registerOfflineNotices(bloc, notices);
  return bloc;
}

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Scaffold(body: child),
);

void main() {
  group('CometChatConversations offline props', () {
    testWidgets('hideOfflineNotices: false shows a pushed notice', (
      tester,
    ) async {
      final notices = StreamController<OfflineNotice>.broadcast();
      addTearDown(notices.close);
      await tester.pumpWidget(
        _wrap(
          CometChatConversations(
            conversationsBloc: _bloc(notices.stream),
            hideOfflineNotices: false,
          ),
        ),
      );
      await tester.pump();
      notices.add(const UnsentLost(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(
        find.text("2 unsent messages couldn't be recovered"),
        findsOneWidget,
      );
    });

    testWidgets('hideOfflineNotices: true suppresses a pushed notice', (
      tester,
    ) async {
      final notices = StreamController<OfflineNotice>.broadcast();
      addTearDown(notices.close);
      await tester.pumpWidget(
        _wrap(
          CometChatConversations(
            conversationsBloc: _bloc(notices.stream),
            hideOfflineNotices: true,
          ),
        ),
      );
      await tester.pump();
      notices.add(const UnsentLost(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
      'a hub notice queued with no list mounted shows once after mount',
      (tester) async {
        final hub = OfflineHub.instance;
        hub.debugReset();
        CometChat.debugSetOfflineEnabledOverride(true);
        addTearDown(() {
          CometChat.debugSetOfflineEnabledOverride(null);
          hub.debugReset();
        });
        hub.postNotice(const UnsentLost(3)); // no sink attached: queued

        await tester.pumpWidget(
          _wrap(
            CometChatConversations(
              conversationsBloc: _bloc(const Stream<OfflineNotice>.empty()),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(
          find.text("3 unsent messages couldn't be recovered"),
          findsOneWidget,
        );

        // Delivered once: a second list taking the queue gets nothing.
        hub.attachNoticeSink((_) => fail('queued notice delivered twice'));
      },
    );
  });

  // RTL ENG-41329: an offline notice opens in the list's direction, like the
  // UI Kit's other snackbars. SnackBar places its action in the app's
  // direction, so when the list's direction differs, Copy moves into the
  // content to sit on the list's side.
  group('CometChatConversations offline notices in RTL', () {
    Future<StreamController<OfflineNotice>> pumpList(
      WidgetTester tester, {
      CometChatLayoutDirection? layoutDirection,
      TextDirection appDirection = TextDirection.ltr,
    }) async {
      final notices = StreamController<OfflineNotice>.broadcast();
      addTearDown(notices.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: Translations.localizationsDelegates,
          supportedLocales: const [Locale('en')],
          builder: (context, child) =>
              Directionality(textDirection: appDirection, child: child!),
          home: Scaffold(
            body: CometChatConversations(
              conversationsBloc: _bloc(notices.stream),
              layoutDirection: layoutDirection,
            ),
          ),
        ),
      );
      await tester.pump();
      return notices;
    }

    Future<void> showRemoved(
      WidgetTester tester,
      StreamController<OfflineNotice> notices,
    ) async {
      notices.add(const UnsentRemoved('hello'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('an LTR app with the list set to RTL: the text reads from '
        'the right and Copy sits on the left', (tester) async {
      final notices = await pumpList(
        tester,
        layoutDirection: CometChatLayoutDirection.rtl,
      );
      await showRemoved(tester, notices);

      final message = tester.widget<Text>(find.text('Unsent message removed'));
      expect(message.textAlign, TextAlign.right);
      expect(message.textDirection, TextDirection.ltr);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).action, isNull);
      expect(
        tester.getCenter(find.text('Copy')).dx,
        lessThan(tester.getCenter(find.text('Unsent message removed')).dx),
      );
    });

    testWidgets('Copy in the content copies the text and closes the notice', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final notices = await pumpList(
        tester,
        layoutDirection: CometChatLayoutDirection.rtl,
      );
      await showRemoved(tester, notices);
      // Let the snackbar finish sliding in before tapping it.
      await tester.pump(const Duration(milliseconds: 500));

      await tester.tap(find.text('Copy'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(copied, 'hello');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('the same direction as the app keeps Copy as the SnackBar '
        'action', (tester) async {
      final notices = await pumpList(tester, appDirection: TextDirection.rtl);
      await showRemoved(tester, notices);

      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.action, isA<SnackBarAction>());
      expect(
        tester.widget<Text>(find.text('Unsent message removed')).textAlign,
        TextAlign.right,
      );
      expect(
        tester.getCenter(find.text('Copy')).dx,
        lessThan(tester.getCenter(find.text('Unsent message removed')).dx),
      );
    });

    testWidgets('an Arabic kit writes a notice\'s count in Arabic digits', (
      tester,
    ) async {
      final notices = StreamController<OfflineNotice>.broadcast();
      addTearDown(notices.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: Translations.localizationsDelegates,
          supportedLocales: const [Locale('ar')],
          locale: const Locale('ar'),
          home: Scaffold(
            body: CometChatConversations(
              conversationsBloc: _bloc(notices.stream),
            ),
          ),
        ),
      );
      await tester.pump();
      notices.add(const MessagesNotSent(3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('لم يتم إرسال ٣ رسائل'), findsOneWidget);
      expect(find.text('لم يتم إرسال 3 رسائل'), findsNothing);
    });
  });
}
