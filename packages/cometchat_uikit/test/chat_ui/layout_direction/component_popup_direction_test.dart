// PR 661 review round 2, F1 to F3: a component's own layoutDirection reaches
// the popups and helpers it opens from its State's context.
//
// A component builds its CometChatLayoutDirectionScope inside build(), so its
// State's context sits above that scope. Confirm dialogs, sheets, toasts,
// icons and isolates are opened or picked with that context. These tests use
// a real CometChatConversations set to RTL in an LTR app, open the delete
// confirm through the component's own long-press flow, and open the other
// popups and helpers with the component's own context, as the kit does.
//
//   flutter test test/chat_ui/layout_direction/component_popup_direction_test.dart
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/thread_toast.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';
import 'package:cometchat_chat_uikit/src/content_direction.dart';
import 'package:cometchat_chat_uikit/src/icon_mirroring.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../conversations/widget/conversations_props_test.dart'
    show FakeConversation, FakeUser, MockConversationsBloc;
import 'package:bloc_test/bloc_test.dart';
import 'package:mocktail/mocktail.dart';

MockConversationsBloc _bloc() {
  final bloc = MockConversationsBloc();
  final state = ConversationsLoaded(
    conversations: [
      FakeConversation(
        conversationWith: FakeUser(name: 'Alice', uid: 'u1'),
        conversationId: 'user_u1',
      ),
    ],
    hasMore: false,
  );
  when(() => bloc.state).thenReturn(state);
  whenListen(bloc, Stream.fromIterable([state]), initialState: state);
  return bloc;
}

/// A real CometChatConversations in an LTR English app, with
/// [layoutDirection] as its own setting.
Future<void> _pump(
  WidgetTester tester, {
  CometChatLayoutDirection? layoutDirection,
}) async {
  await mockNetworkImagesFor(() async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: Translations.localizationsDelegates,
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: CometChatConversations(
            conversationsBloc: _bloc(),
            layoutDirection: layoutDirection,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  });
}

/// The component's own context: the State's, above its scope.
BuildContext _own(WidgetTester tester) =>
    tester.element(find.byType(CometChatConversations));

/// The direction in force at the widget showing [text].
TextDirection _at(WidgetTester tester, String text) =>
    Directionality.of(tester.element(find.text(text).last));

void main() {
  setUp(() => CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto));
  tearDown(
    () => CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto),
  );

  group('the delete confirm, through the component', () {
    Future<TextDirection> openDelete(WidgetTester tester) async {
      await tester.longPress(find.text('Alice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      // The dialog's confirm button.
      return _at(tester, 'Delete');
    }

    testWidgets('a conversations list set to RTL in an LTR app opens it RTL', (
      tester,
    ) async {
      await _pump(tester, layoutDirection: CometChatLayoutDirection.rtl);
      expect(await openDelete(tester), TextDirection.rtl);
    });

    testWidgets('with no setting of its own it opens LTR', (tester) async {
      await _pump(tester);
      expect(await openDelete(tester), TextDirection.ltr);
    });
  });

  group('popups opened with the component\'s own context', () {
    testWidgets('a confirm dialog', (tester) async {
      await _pump(tester, layoutDirection: CometChatLayoutDirection.rtl);
      CometChatConfirmDialog(
        context: _own(tester),
        title: const Text('Sure?'),
        confirmButtonText: 'Yes',
        cancelButtonText: 'No',
        onConfirm: (_) {},
        onCancel: (_) {},
      ).show();
      await tester.pumpAndSettle();
      expect(_at(tester, 'Sure?'), TextDirection.rtl);
    });

    testWidgets('a thread toast', (tester) async {
      await _pump(tester, layoutDirection: CometChatLayoutDirection.rtl);
      CometChatThreadToast.show(_own(tester), 'Subscribed');
      await tester.pump();
      expect(_at(tester, 'Subscribed'), TextDirection.rtl);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('helpers picked with the component\'s own context', () {
    testWidgets('follow the component set to RTL in an LTR app', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await _pump(tester, layoutDirection: CometChatLayoutDirection.rtl);
      final own = _own(tester);
      expect(CometChatLayoutDirectionScope.resolve(own), TextDirection.rtl);
      expect(screenStartAlign(own), TextAlign.right);
      expect(isolatedAt(own, 'Bob'), '\u2068Bob\u2069');
      expect(
        platformMirroredIcon(Icons.videocam, own).matchTextDirection,
        isTrue,
      );
      expect(threadArrowIconAt(own), same(threadArrowIcon));
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('stay LTR for a component with no setting of its own', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await _pump(tester);
      final own = _own(tester);
      expect(CometChatLayoutDirectionScope.resolve(own), TextDirection.ltr);
      expect(screenStartAlign(own), TextAlign.left);
      expect(isolatedAt(own, 'Bob'), 'Bob');
      expect(platformMirroredIcon(Icons.videocam, own), same(Icons.videocam));
      expect(threadArrowIconAt(own), same(Icons.subdirectory_arrow_right));
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
