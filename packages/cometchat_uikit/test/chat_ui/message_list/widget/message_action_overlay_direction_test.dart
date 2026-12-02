/// F5 (PR 661 review): the long-press overlay opens in the direction of the
/// component that opened it, including a component's own `layoutDirection`.
///
/// `CometChatMessageList` opens the overlay from its State's context, which
/// sits above the list's own direction scope. These tests open it the same
/// way, from a context with no kit scope around it, so the opener's setting
/// can only arrive through the `layoutDirection` argument.
///
///   flutter test test/chat_ui/message_list/widget/message_action_overlay_direction_test.dart
library;

import 'dart:async';

import 'package:cometchat_chat_uikit/chat_ui/src/message_list/widgets/cometchat_message_action_overlay.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _me = User(uid: 'me', name: 'Me');

TextMessage _message() => TextMessage(
  id: 7,
  text: 'hello there',
  sender: _me,
  receiverUid: 'them',
  type: MessageTypeConstants.text,
  receiverType: ReceiverTypeConstants.user,
  sentAt: DateTime(2024, 5, 1, 9),
);

/// Opens the overlay from a context outside any kit scope in an app laid
/// out in [app], passing [opener] as the opening component's own setting,
/// and returns the direction the overlay lays out in.
Future<TextDirection> _openFrom(
  WidgetTester tester, {
  required TextDirection app,
  CometChatLayoutDirection? opener,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: Translations.localizationsDelegates,
      supportedLocales: const [Locale('en')],
      builder: (context, page) =>
          Directionality(textDirection: app, child: page!),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => unawaited(
                showMessageActionOverlay(
                  context: context,
                  layoutDirection: opener,
                  message: _message(),
                  bubbleWidget: const SizedBox(width: 120, height: 40),
                  actionItems: [ActionItem(id: 'copy', title: 'Copy')],
                  bubbleAlignment: BubbleAlignment.right,
                  hideReactions: true,
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  // The route wraps the overlay in the opener's scope, so the direction is
  // the one in force at the overlay itself.
  return Directionality.of(
    tester.element(find.byType(CometChatMessageActionOverlay)),
  );
}

void main() {
  setUp(() => CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto));
  tearDown(
    () => CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto),
  );

  testWidgets('a component set to RTL in an LTR app opens an RTL overlay', (
    tester,
  ) async {
    expect(
      await _openFrom(
        tester,
        app: TextDirection.ltr,
        opener: CometChatLayoutDirection.rtl,
      ),
      TextDirection.rtl,
    );
  });

  testWidgets('a component set to LTR in an RTL app opens an LTR overlay', (
    tester,
  ) async {
    expect(
      await _openFrom(
        tester,
        app: TextDirection.rtl,
        opener: CometChatLayoutDirection.ltr,
      ),
      TextDirection.ltr,
    );
  });

  for (final app in TextDirection.values) {
    testWidgets('with no setting of its own it follows the ${app.name} app', (
      tester,
    ) async {
      expect(await _openFrom(tester, app: app), app);
    });
  }
}
