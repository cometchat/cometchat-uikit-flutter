/// RTL (FL3.1): a poll's question and options are typed by someone, so they
/// read in their own language's direction, like a text message. An English
/// "Favorite color?" keeps its question mark at the end in an RTL chat, and
/// an Arabic question reads right to left in an LTR one.
///
///   flutter test test/chat_ui/extensions/polls/polls_bubble_rtl_test.dart
library;

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _me = User(uid: 'u1', name: 'Alice');

Widget _bubble({
  required String question,
  required List<String> options,
  required TextDirection screen,
  bool voted = false,
}) => MaterialApp(
  builder: (context, child) =>
      Directionality(textDirection: screen, child: child!),
  home: Scaffold(
    body: CometChatPollsBubble(
      loggedInUser: 'u1',
      senderUid: 'u2',
      pollQuestion: question,
      pollId: 'p1',
      choosePoll: (vote, id) async {},
      options: [
        for (final (i, text) in options.indexed)
          PollOptions(
            optionText: text,
            voteCount: voted && i == 0 ? 1 : 0,
            id: '$i',
            votersUid: voted && i == 0 ? const ['u1'] : const [],
            voters: voted && i == 0 ? [_me] : [],
          ),
      ],
    ),
  ),
);

TextDirection? _directionOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).textDirection;

void main() {
  for (final voted in [false, true]) {
    final state = voted ? 'after voting' : 'before voting';

    testWidgets('$state: an English poll in an RTL chat reads left to right', (
      tester,
    ) async {
      await tester.pumpWidget(
        _bubble(
          question: 'Favorite color?',
          options: const ['Red', 'Blue'],
          screen: TextDirection.rtl,
          voted: voted,
        ),
      );
      expect(_directionOf(tester, 'Favorite color?'), TextDirection.ltr);
      expect(_directionOf(tester, 'Red'), TextDirection.ltr);
      expect(_directionOf(tester, 'Blue'), TextDirection.ltr);
    });

    testWidgets('$state: an Arabic poll in an LTR chat reads right to left', (
      tester,
    ) async {
      await tester.pumpWidget(
        _bubble(
          question: 'ما لونك المفضل؟',
          options: const ['أحمر', 'أزرق'],
          screen: TextDirection.ltr,
          voted: voted,
        ),
      );
      expect(_directionOf(tester, 'ما لونك المفضل؟'), TextDirection.rtl);
      expect(_directionOf(tester, 'أحمر'), TextDirection.rtl);
      expect(_directionOf(tester, 'أزرق'), TextDirection.rtl);
    });
  }

  testWidgets('a question with no letters (only digits) follows the chat', (
    tester,
  ) async {
    await tester.pumpWidget(
      _bubble(
        question: '1 + 1 = ?',
        options: const ['2', '3'],
        screen: TextDirection.rtl,
      ),
    );
    expect(_directionOf(tester, '1 + 1 = ?'), TextDirection.rtl);
    expect(_directionOf(tester, '2'), TextDirection.rtl);
  });
}
