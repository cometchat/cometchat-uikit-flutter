// N6 (Phase 4 batch 5, ENG-41279): one mirror property across the kit's
// building blocks. Whatever the content — names and messages in Latin,
// Arabic, mixed scripts, emoji or digits, short or long, any unread count,
// online or not, sent or received, selected or not — a piece rendered right
// to left is the same piece rendered left to right, reflected. Every bubble,
// avatar, badge, status dot, receipt, icon, image and line of text must land
// on its mirrored rect.
//
// The language stays Arabic in both directions, so text widths match and
// only the direction differs. Players are left out on purpose: they stay
// left to right in every language (FL4.2).
//
//   flutter test test/property/rtl_mirror_property_test.dart
//
// A failure names its seed; replay it by setting `_firstSeed` to it and
// `_cases` to 1.
import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/src/bubble_side.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/rtl_mirror.dart' show mirrorRect, rectsOf;
import 'support/generators.dart';

const _firstSeed = 0;
const _cases = 120;

// ─── Generated content ───────────────────────────────────────────────────────

const _words = [
  'Priya', 'Andre', 'Chen', 'Team', 'launch', 'Thursday', 'design', //
  'سارة', 'أحمد', 'فريق', 'التصميم', 'الخميس', 'مرحبا', //
  '🚀', '🎉', '42', '٣', 'v2.1', '(ok)', '#5', 'a@b.co',
];

String _phrase(Random r, int min, int max) => List.generate(
  min + r.nextInt(max - min + 1),
  (_) => r.pick(_words),
).join(' ');

class _FakeUser extends Fake implements User {
  _FakeUser(this.name, this.uid, this.status);
  @override
  final String name;
  @override
  final String uid;
  @override
  final String status;
  @override
  String? get avatar => null;
  @override
  String? get role => 'default';
}

class _FakeGroup extends Fake implements Group {
  _FakeGroup(this.name, this.guid, this.type);
  @override
  final String name;
  @override
  final String guid;
  @override
  final String type;
  @override
  String? get icon => null;
}

class _FakeConversation extends Fake implements Conversation {
  _FakeConversation(this.conversationWith, this.unreadMessageCount);
  @override
  final AppEntity conversationWith;
  @override
  final int unreadMessageCount;
  @override
  String get conversationId => 'c1';
  @override
  BaseMessage? get lastMessage => null;
  @override
  DateTime? get pinnedAt => null;
  @override
  String? get pinnedBy => null;
}

/// One generated piece: what to build, in a frame of what width.
class _Case {
  _Case(this.seed) {
    final r = Random(seed);
    frameWidth = 280 + r.nextInt(150).toDouble();
    kind = r.nextInt(3);
    name = _phrase(r, 1, 3);
    text = _phrase(r, 1, 14);
    alignment = r.pick(const [BubbleAlignment.left, BubbleAlignment.right]);
    withHeader = r.nextBool();
    online = r.nextBool();
    group = r.nextBool();
    groupType = r.pick(const [
      GroupTypeConstants.public,
      GroupTypeConstants.private,
      GroupTypeConstants.password,
    ]);
    unread = r.pick(const [0, 0, 1, 9, 42, 999, 1500]);
    selecting = r.nextInt(4) == 0;
    selected = r.nextBool();
    fileSize = r.nextInt(50 * 1024 * 1024);
    extension = r.pick(const ['pdf', 'xlsx', 'zip', 'docx', 'txt']);
  }

  final int seed;
  late final double frameWidth;
  late final int kind;
  late final String name, text, groupType, extension;
  late final BubbleAlignment alignment;
  late final bool withHeader, online, group, selecting, selected;
  late final int unread, fileSize;

  Widget build() => switch (kind) {
    0 => _conversationRow(),
    1 => _messageRow(CometChatTextBubble(text: text, alignment: alignment)),
    _ => _messageRow(
      CometChatFileBubble(
        title: '$name.$extension',
        fileExtension: extension,
        fileSize: fileSize,
        alignment: alignment,
      ),
    ),
  };

  Widget _conversationRow() => CometChatConversationListItem(
    conversation: _FakeConversation(
      group
          ? _FakeGroup(name, 'g1', groupType)
          : _FakeUser(name, 'u1', online ? 'online' : 'offline'),
      unread,
    ),
    onItemClick: (_) {},
    selectionMode: selecting ? SelectionMode.multiple : SelectionMode.none,
    isSelected: selecting && selected,
  );

  /// A bubble placed the way the message list places it, with its time and
  /// receipt, and the sender's avatar and name on a received one.
  Widget _messageRow(Widget content) {
    final sent = alignment == BubbleAlignment.right;
    return Align(
      alignment: bubbleSide(alignment),
      child: CometChatMessageBubble(
        alignment: alignment,
        contentView: content,
        leadingView: !sent && withHeader
            ? CometChatAvatar(name: name, width: 32, height: 32)
            : null,
        headerView: !sent && withHeader ? Text(name) : null,
        statusInfoView: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('٩:٣٠ ص'),
            if (sent) const CometChatReceipt(status: ReceiptStatus.read),
          ],
        ),
      ),
    );
  }

  String get _what => switch (kind) {
    0 =>
      'conversation row "$name" '
          '${group ? 'group $groupType' : 'user ${online ? 'online' : 'offline'}'} '
          'unread=$unread selecting=$selecting/$selected',
    1 => 'text bubble $alignment header=$withHeader "$text"',
    _ => 'file bubble $alignment "$name.$extension" $fileSize bytes',
  };

  @override
  String toString() => '$_what in ${frameWidth.toInt()} px';
}

// ─── Rendering ───────────────────────────────────────────────────────────────

const _frame = Key('frame');

Widget _arabic(TextDirection direction, _Case c) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  locale: const Locale('ar'),
  supportedLocales: const [Locale('ar')],
  builder: (context, page) =>
      Directionality(textDirection: direction, child: page!),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: SizedBox(key: _frame, width: c.frameWidth, child: c.build()),
    ),
  ),
);

const _measured = [
  RichText,
  Icon,
  Image,
  CometChatAvatar,
  CometChatBadge,
  CometChatStatusIndicator,
  CometChatReceipt,
  CometChatMessageBubble,
];

Iterable<Rect> _drawn(WidgetTester tester) => [
  for (final type in _measured)
    ...rectsOf(
      tester,
      find.descendant(of: find.byKey(_frame), matching: find.byType(type)),
    ),
];

Future<(Rect, List<Rect>)> _render(
  WidgetTester tester,
  _Case c,
  TextDirection direction,
) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_arabic(direction, c));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return (tester.getRect(find.byKey(_frame)), _drawn(tester).toList());
}

/// The same piece shaped in the other base direction can come out a fraction
/// of a pixel narrower or wider: a mixed-script line such as "🚀 التصميم.pdf"
/// measured 0.7 px apart (seed 78). A mirroring mistake moves something by a
/// whole padding or gap, 4 px or more, so 1 px tells them apart.
const _tolerance = 1.0;

/// Every rect in [expected] has its own rect in [actual] within [_tolerance].
void _expectMatch(List<Rect> actual, List<Rect> expected, String reason) {
  expect(actual.length, expected.length, reason: reason);
  final left = [...actual];
  bool near(Rect a, Rect b) =>
      (a.left - b.left).abs() <= _tolerance &&
      (a.top - b.top).abs() <= _tolerance &&
      (a.right - b.right).abs() <= _tolerance &&
      (a.bottom - b.bottom).abs() <= _tolerance;
  for (final want in expected) {
    final i = left.indexWhere((got) => near(got, want));
    if (i < 0) {
      fail(
        '$reason\nno drawn rect near the mirrored $want\n'
        'drawn in RTL: $actual',
      );
    }
    left.removeAt(i);
  }
}

void main() {
  setUp(() {
    // The kit sizes a bubble off the screen's width; make the screen a phone.
    final view =
        TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view
      ..physicalSize = const Size(430, 900)
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
  });

  testWidgets('every piece drawn right to left is the left-to-right one '
      'reflected', (tester) async {
    // Seeded like forAll: case i is Random(i), so a failure replays from
    // the seed it names (set `_firstSeed` to it and `_cases` to 1).
    final cases = [
      for (var seed = _firstSeed; seed < _firstSeed + _cases; seed++)
        _Case(seed),
    ];
    final kinds = <int, int>{};
    for (final c in cases) {
      kinds.update(c.kind, (n) => n + 1, ifAbsent: () => 1);
      final (ltrFrame, ltr) = await _render(tester, c, TextDirection.ltr);
      final (rtlFrame, rtl) = await _render(tester, c, TextDirection.rtl);
      final reason = 'seed ${c.seed}: $c';
      expect(ltr, isNotEmpty, reason: reason);
      expect(rtlFrame, ltrFrame, reason: reason);
      _expectMatch(rtl, [for (final r in ltr) mirrorRect(r, ltrFrame)], reason);
    }
    // Every kind of piece was tried.
    expect(kinds.keys.toSet(), {0, 1, 2}, reason: '$kinds');
  });
}
