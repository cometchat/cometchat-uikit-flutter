/// Shared pieces for the list-screen properties (ENG-57645): generated names,
/// lists and widths, fake blocs that hand a screen a fixed state, a pump that
/// collects every error a frame reports, and the avatar-geometry reader the
/// RTL mirror property uses.
///
/// Each property builds the real `CometChatConversations`, `CometChatUsers`,
/// `CometChatGroups` or `CometChatGroupMembers` with an injected bloc. No SDK
/// call is made: an injected bloc skips the screen's service locator, and the
/// fake blocs record nothing and fetch nothing.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:bloc_test/bloc_test.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:network_image_mock/network_image_mock.dart';

import '../../support/generators.dart';

export '../../support/generators.dart';

/// Cases per property. The ticket asks for about 50; each case pumps a full
/// screen, so this is what keeps `pr-tests.yml` time flat.
const int kScreenCases = 50;

/// The logged-in user every screen sees.
final User kMe = User(uid: 'property-me', name: 'Me');

/// Screen height for every case. Width is what the properties vary.
const double kScreenHeight = 720;

// ---------------------------------------------------------------------------
// Generators
// ---------------------------------------------------------------------------

const List<String> _latin = [
  'Alice',
  'Bruno',
  'Chen',
  'Dana',
  'Émile',
  'Zoë',
  'Team',
  'Design',
  'Engineering',
  'support',
];

const List<String> _arabic = [
  'مرحبا',
  'أحمد',
  'فاطمة',
  'المهندسين',
  'فريق التصميم',
  'محمد',
];

const List<String> _emoji = [
  '😀',
  '👍🏽',
  '👨‍👩‍👧‍👦',
  '🇮🇳',
  '❤️',
  '🏳️‍🌈',
  '🧑🏿‍🚀',
];

/// A display name of 0 to 200 UTF-16 units mixing Latin, Arabic, emoji and
/// long unbroken words, which a row cannot wrap and has to ellipsize.
String genDisplayName(Random r) {
  final target = r.between(0, 200);
  final b = StringBuffer();
  while (b.length < target) {
    switch (r.nextInt(5)) {
      case 0:
        b.write(r.pick(_latin));
      case 1:
        b.write(r.pick(_arabic));
      case 2:
        b.write(r.pick(_emoji));
      case 3:
        // One word, no break opportunity: 20 to 120 letters.
        b.write(genAlnum(r, min: 20, max: 120));
      default:
        b.write(' ');
    }
  }
  return _truncateRunes(b.toString(), target);
}

/// [s] cut to at most [max] UTF-16 units without splitting a surrogate pair.
String _truncateRunes(String s, int max) {
  final b = StringBuffer();
  for (final rune in s.runes) {
    final piece = String.fromCharCode(rune);
    if (b.length + piece.length > max) break;
    b.write(piece);
  }
  return b.toString();
}

/// A logical screen width in `[280, 1024]`.
double genWidth(Random r) => r.between(280, 1024).toDouble();

/// A text scale in `[1.0, 2.0]`, in steps of 0.25 (ENG-57743 AC1).
double genTextScale(Random r) => 1.0 + r.between(0, 4) * 0.25;

/// One generated case: a list of items, the width it is shown at and the
/// text scale.
class ListCase<T> {
  ListCase(this.items, this.width, [this.textScale = 1.0]);

  final List<T> items;
  final double width;
  final double textScale;

  @override
  String toString() =>
      'width: $width, text scale: $textScale, ${items.length} items';
}

/// Fixed so every run of a seed renders the same dates.
final DateTime _when = DateTime.utc(2026, 11, 3, 9, 41);

User genUser(Random r, int i) => User(
  uid: 'u$i',
  name: genDisplayName(r),
  status: r.nextBool()
      ? UserStatusConstants.online
      : UserStatusConstants.offline,
  role: 'default',
  blockedByMe: false,
  hasBlockedMe: false,
);

Group genGroup(Random r, int i) => Group(
  guid: 'g$i',
  name: genDisplayName(r),
  type: r.pick(const [
    GroupTypeConstants.public,
    GroupTypeConstants.private,
    GroupTypeConstants.password,
  ]),
  membersCount: r.pick(const [0, 1, 2, 99, 1000, 123456]),
  hasJoined: true,
);

GroupMember genMember(Random r, int i) => GroupMember(
  uid: 'm$i',
  name: genDisplayName(r),
  scope: r.pick(const [
    GroupMemberScope.participant,
    GroupMemberScope.moderator,
    GroupMemberScope.admin,
  ]),
  status: r.nextBool()
      ? UserStatusConstants.online
      : UserStatusConstants.offline,
);

Conversation genConversation(Random r, int i) {
  final AppEntity peer = r.nextBool() ? genUser(r, i) : genGroup(r, i);
  final isUser = peer is User;
  final receiverId = isUser ? peer.uid : (peer as Group).guid;
  final receiverType = isUser
      ? CometChatReceiverType.user
      : CometChatReceiverType.group;
  final last = r.chance(0.8)
      ? TextMessage(
          id: 1000 + i,
          text: genDisplayName(r),
          sender: r.nextBool()
              ? kMe
              : User(uid: 'x$i', name: genDisplayName(r)),
          receiverUid: receiverId,
          type: MessageTypeConstants.text,
          receiverType: receiverType,
          category: MessageCategoryConstants.message,
          sentAt: _when,
        )
      : null;
  return Conversation(
    conversationId: '${receiverType}_$receiverId',
    conversationType: receiverType,
    conversationWith: peer,
    lastMessage: last,
    updatedAt: _when,
    unreadMessageCount: r.pick(const [0, 0, 1, 9, 99, 100, 9999]),
  );
}

/// A list of [min] to [max] generated items at a generated width, and, when
/// [scaleText] is set, a generated text scale. U5's screens leave it unset,
/// so their seeds draw the same cases as before.
ListCase<T> Function(Random) genListCase<T>(
  T Function(Random r, int i) item, {
  int min = 0,
  int max = 50,
  bool scaleText = false,
}) => (r) {
  final n = r.between(min, max);
  final items = List.generate(n, (i) => item(r, i));
  final width = genWidth(r);
  return ListCase<T>(items, width, scaleText ? genTextScale(r) : 1.0);
};

// ---------------------------------------------------------------------------
// Fake blocs: hold one state, fetch nothing, record nothing
// ---------------------------------------------------------------------------

class FakeConversationsBloc
    extends MockBloc<ConversationsEvent, ConversationsState>
    implements ConversationsBloc {
  FakeConversationsBloc(ConversationsState state) {
    _seed(this, state);
  }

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

class FakeUsersBloc extends MockBloc<UsersEvent, UsersState>
    implements UsersBloc {
  FakeUsersBloc(UsersState state) {
    _seed(this, state);
  }

  final _status = <String, ValueNotifier<String>>{};

  @override
  ValueNotifier<String> getStatusNotifier(String uid) =>
      _status.putIfAbsent(uid, () => ValueNotifier(UserStatusConstants.online));

  @override
  // ignore: must_call_super
  void add(UsersEvent event) {}
}

class FakeGroupsBloc extends MockBloc<GroupsEvent, GroupsState>
    implements GroupsBloc {
  FakeGroupsBloc(GroupsState state) {
    _seed(this, state);
  }

  @override
  List<Group> getSelectedGroups() => const [];

  @override
  // ignore: must_call_super
  void add(GroupsEvent event) {}
}

class FakeGroupMembersBloc
    extends MockBloc<GroupMembersEvent, GroupMembersState>
    implements GroupMembersBloc {
  FakeGroupMembersBloc(GroupMembersState state) {
    _seed(this, state);
  }

  @override
  User? get loggedInUser => kMe;

  @override
  List<GroupMember>? getSelectedList() => const [];

  @override
  List<CometChatGroupMemberOption> getDefaultOptions(
    GroupMember member,
    BuildContext context,
    CometChatColorPalette colorPalette,
    CometChatTypography typography,
    CometChatSpacing spacing,
  ) => const [];

  @override
  // ignore: must_call_super
  void add(GroupMembersEvent event) {}
}

/// Blocs a case built for its screen and has to close: a screen leaves an
/// injected bloc open, and some (the notification feed's unread poll) hold a
/// timer that must not outlive the test (ENG-57743).
final List<BlocBase<Object?>> _owned = [];

/// Registers [bloc] to be closed by [closeOwnedBlocs], and returns it.
T ownBloc<T extends BlocBase<Object?>>(T bloc) {
  _owned.add(bloc);
  return bloc;
}

/// Closes every bloc [ownBloc] registered since the last call. Call it after
/// each case, once nothing more is measured.
///
/// Not awaited: inside a widget test's fake-async zone `Bloc.close` waits on
/// stream teardown that never finishes. What has to happen at once (a timer
/// cancelled, SDK listeners removed) happens synchronously in `close`.
void closeOwnedBlocs() {
  final blocs = List.of(_owned);
  _owned.clear();
  for (final b in blocs) {
    unawaited(b.close());
  }
}

/// [forAllAsync] for screen cases: closes the blocs each case owned (see
/// [ownBloc]) after it, pass or fail, and unmounts the last screen.
Future<void> forAllScreens<T>(
  WidgetTester tester,
  T Function(Random r) gen,
  Future<void> Function(T input) body, {
  int cases = kScreenCases,
  String Function(T input)? describe,
}) async {
  try {
    await forAllAsync(
      gen,
      (c) async {
        try {
          await body(c);
        } finally {
          await tester.pumpWidget(const SizedBox.shrink());
          closeOwnedBlocs();
        }
      },
      cases: cases,
      describe: describe,
    );
  } finally {
    closeOwnedBlocs();
  }
}

/// Pins [bloc] to [state] for its whole life.
void _seed<E, S>(MockBloc<E, S> bloc, S state) {
  when(() => bloc.state).thenReturn(state);
  whenListen(bloc, Stream<S>.value(state), initialState: state);
}

// ---------------------------------------------------------------------------
// Pumping
// ---------------------------------------------------------------------------

/// Sets the test view to [width] × [kScreenHeight] logical pixels.
void setScreenWidth(WidgetTester tester, double width) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, kScreenHeight);
}

/// Declares the setUp/tearDown every list-screen group needs: the logged-in
/// user the screens read, cleared after each test.
void useListScreenHarness() {
  setUp(() => CometChatUIKit.loggedInUser = kMe);
  tearDown(() => CometChatUIKit.loggedInUser = null);
}

/// Pumps [screen] at [width] in [direction] (RTL also switches the Kit's
/// strings to Arabic, as an RTL user sees them) and returns every error the
/// framework reported while building, laying out and painting it: a
/// RenderFlex overflow, a failed assertion, an exception out of a build.
///
/// [textScale] scales every text in the app, as the system font size does.
/// [frames] is how long the screen gets after its first frame; a screen
/// whose bloc debounces or loads in steps may need more. [interact] runs
/// after them, for a screen that shows its data only once the user acts.
Future<List<FlutterErrorDetails>> pumpListScreen(
  WidgetTester tester,
  Widget screen, {
  required double width,
  TextDirection direction = TextDirection.ltr,
  double textScale = 1.0,
  List<Duration> frames = const [
    Duration(milliseconds: 300),
    Duration(milliseconds: 300),
  ],
  Future<void> Function()? interact,
}) async {
  setScreenWidth(tester, width);
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await mockNetworkImagesFor(() async {
      // A fresh tree per case, so no state survives from the case before.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: Translations.localizationsDelegates,
          supportedLocales: Translations.supportedLocales,
          locale: direction == TextDirection.rtl
              ? const Locale('ar')
              : const Locale('en'),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(textScale)),
              child: Directionality(
                textDirection: direction,
                child: Scaffold(body: screen),
              ),
            ),
          ),
        ),
      );
      // Bounded, not pumpAndSettle: a shimmer or marquee never settles.
      await tester.pump();
      for (final frame in frames) {
        await tester.pump(frame);
      }
      // What a user does before the screen shows what is checked, such as
      // typing a search. Its errors are collected with the rest.
      if (interact != null) await interact();
    });
  } finally {
    FlutterError.onError = previous;
  }
  return errors;
}

/// One line per reported error, for a failure message.
///
/// An overflow names the Kit source line of the widget that overflowed, so
/// a failure points at the code to fix.
String describeErrors(List<FlutterErrorDetails> errors) => errors
    .map((e) {
      final first = e.exceptionAsString().split('\n').first;
      final at = errorSite(e);
      return at == null ? first : '$first (at $at)';
    })
    .toSet()
    .join('\n    ');

/// `lib/<path>.dart:<line>` of the widget a framework error blames.
final RegExp _creator = RegExp(r'(lib/[\w/]+\.dart:\d+)');

/// Where in the Kit [error] was raised, as `lib/<path>.dart:<line>`, or null.
String? errorSite(FlutterErrorDetails error) =>
    _creator.firstMatch(error.toString())?.group(1);

/// A product bug a property is known to hit: a RenderFlex overflow raised by
/// the widget created in [file] near the code [near], tracked by [ticket].
///
/// Keyed by a snippet of the code rather than a line number, so an edit that
/// only moves the widget (the 6.5.0 RTL merge moved most of them) keeps the
/// entry working. [near] must occur exactly once in [file], and within
/// [_nearLinesBefore] lines before or [_nearLinesAfter] lines after the line
/// the overflow names; a [near] that no longer occurs once fails the test, so
/// a stale entry is found instead of silently letting nothing through.
class KnownBug {
  const KnownBug(this.file, {required this.near, required this.ticket});

  /// `lib/<path>.dart`, as [errorSite] names it.
  final String file;

  /// Code that sits next to the overflowing widget, unique in [file].
  final String near;

  /// The product bug's ticket. Drop the entry with the fix (ENG-57743).
  final String ticket;

  @override
  String toString() => '$file near `$near` ($ticket)';
}

const int _nearLinesBefore = 8;
const int _nearLinesAfter = 6;

final Map<String, List<String>> _sourceCache = {};

List<String> _sourceLines(String file) =>
    _sourceCache[file] ??= File(file).readAsLinesSync();

/// Fails if [bug]'s [KnownBug.near] does not occur exactly once in its file.
void _checkKnownBug(KnownBug bug) {
  final source = File(bug.file);
  if (!source.existsSync()) {
    fail('Known bug $bug: ${bug.file} does not exist. Update or drop the entry.');
  }
  final count = bug.near.allMatches(source.readAsStringSync()).length;
  if (count != 1) {
    fail(
      'Known bug $bug: `${bug.near}` occurs $count time(s) in ${bug.file}, '
      'not once. The code moved or changed: update the entry, or drop it if '
      'the bug is fixed.',
    );
  }
}

/// Whether [error] is an overflow that [bug] covers.
bool _isKnownBug(FlutterErrorDetails error, KnownBug bug) {
  if (!error.exceptionAsString().contains('overflowed')) return false;
  final site = errorSite(error);
  if (site == null) return false;
  final colon = site.lastIndexOf(':');
  if (site.substring(0, colon) != bug.file) return false;
  final line = int.parse(site.substring(colon + 1));
  final lines = _sourceLines(bug.file);
  final from = (line - 1 - _nearLinesBefore).clamp(0, lines.length);
  final to = (line + _nearLinesAfter).clamp(0, lines.length);
  return lines.sublist(from, to).any((l) => l.contains(bug.near));
}

/// Fails with every error [pumpListScreen] reported, overflows first.
///
/// [known] lists product bugs found in the Kit (see [KnownBug]): an overflow
/// one of them covers is let through, so the property keeps checking
/// everything else until the ticket is fixed. Only overflows are let through;
/// any other error at the same place still fails.
///
/// [knownInside] maps a widget type to the ticket of a product bug that
/// widget causes in a row it sits in: an overflow whose overflowing flex
/// holds that widget is let through, wherever the flex is. For a bug whose
/// site is a shared row that every other part also passes through, where
/// letting the whole site through would hide unrelated overflows.
void expectNoErrors(
  List<FlutterErrorDetails> errors, {
  required String on,
  List<KnownBug> known = const [],
  Map<Type, String> knownInside = const {},
}) {
  if (known.isNotEmpty) {
    known.forEach(_checkKnownBug);
    errors = errors
        .where((e) => !known.any((bug) => _isKnownBug(e, bug)))
        .toList();
  }
  if (knownInside.isNotEmpty) {
    errors = errors
        .where((e) => !_overflowHolds(e, knownInside.keys.toSet()))
        .toList();
  }
  if (errors.isEmpty) return;
  final overflows = errors
      .where((e) => e.exceptionAsString().contains('overflowed'))
      .toList();
  fail(
    '$on reported ${errors.length} error(s), '
    '${overflows.length} of them overflows:\n    ${describeErrors(errors)}\n'
    '  first one at:\n      '
    '${errors.first.stack.toString().split('\n').take(10).join('\n      ')}',
  );
}

/// Whether [error] is an overflow whose overflowing flex holds a widget of
/// one of [types], read from the render object the overflow report names.
bool _overflowHolds(FlutterErrorDetails error, Set<Type> types) {
  if (!error.exceptionAsString().contains('overflowed')) return false;
  final flex = error.informationCollector
      ?.call()
      .whereType<DiagnosticsNode>()
      .map((p) => p.value)
      .whereType<RenderObject>()
      .firstOrNull;
  if (flex == null) return false;
  var found = false;
  void visit(RenderObject o) {
    if (found) return;
    final creator = o.debugCreator;
    if (creator is DebugCreator) {
      creator.element.visitAncestorElements((e) {
        if (types.contains(e.widget.runtimeType)) found = true;
        // Stop at the flex itself: only what it lays out counts.
        return !found && e.renderObject != flex;
      });
      if (types.contains(creator.element.widget.runtimeType)) found = true;
    }
    o.visitChildren(visit);
  }

  flex.visitChildren(visit);
  return found;
}

// ---------------------------------------------------------------------------
// RTL mirror
// ---------------------------------------------------------------------------

/// The rect of each row's leading avatar, top to bottom.
///
/// Only avatars inside the scrolling list count: a header avatar, if a screen
/// grows one, is a different property. The rows themselves differ per screen
/// (`CometChatListItem`, the conversation row, the group row), so the list,
/// not the row type, is what is matched.
List<Rect> rowAvatarRects(WidgetTester tester) => rectsOf(
  find.descendant(
    of: find.byType(Scrollable),
    matching: find.byType(CometChatAvatar),
  ),
);

/// The on-screen rect of every match of [finder], top to bottom.
List<Rect> rectsOf(Finder finder) {
  final rects = finder.evaluate().map((e) {
    final box = e.renderObject! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }).toList()..sort((a, b) => a.top.compareTo(b.top));
  return rects;
}

/// Checks that each RTL avatar sits where its LTR twin would after a mirror:
/// `rtl.left == width - ltr.right`, same top, within 1 px. [sameTop] off
/// drops the top check, for rows whose height follows a translated label.
void expectMirrored(
  List<Rect> ltr,
  List<Rect> rtl,
  double width, {
  String what = 'avatar',
  bool edgeOnly = false,
  bool sameTop = true,
}) {
  expect(ltr, isNotEmpty, reason: 'no row $what was rendered in LTR');
  expect(
    rtl.length,
    ltr.length,
    reason: 'LTR shows ${ltr.length} row ${what}s, RTL ${rtl.length}',
  );
  for (var i = 0; i < ltr.length; i++) {
    if (edgeOnly) {
      _expectEdgeMirrored(ltr[i], rtl[i], width, '$what $i', sameTop);
      continue;
    }
    expect(
      rtl[i].left,
      moreOrLessEquals(width - ltr[i].right, epsilon: 1.0),
      reason:
          'row $i: LTR $what spans ${ltr[i].left}–${ltr[i].right}, so in RTL '
          'it should start at ${width - ltr[i].right}, not ${rtl[i].left}',
    );
    if (sameTop) {
      expect(
        rtl[i].top,
        moreOrLessEquals(ltr[i].top, epsilon: 1.0),
        reason: 'row $i moved vertically between LTR and RTL',
      );
    }
  }
}

/// Checks only the edge [ltr] is laid out against: the one nearer its side
/// of the screen. For a part whose width changes with the locale (a bubble
/// whose footer reads its time in Arabic digits, a translated label), only
/// that edge has a mirrored position to check (ENG-57743).
void _expectEdgeMirrored(
  Rect ltr,
  Rect rtl,
  double width,
  String what, [
  bool sameTop = true,
]) {
  final startGap = ltr.left;
  final endGap = width - ltr.right;
  if (startGap.abs() <= 1.0 && endGap.abs() <= 1.0) {
    // It fills the width in LTR, so neither edge is its anchor: in RTL it
    // has only to touch one of them (a translated label may be shorter).
    final rtlGap = min(rtl.left, width - rtl.right);
    expect(
      rtlGap,
      moreOrLessEquals(0, epsilon: 1.0),
      reason:
          '$what fills the width in LTR, so in RTL it should touch an edge, '
          'not sit ${rtlGap}px from the nearer one',
    );
  } else if (startGap <= endGap) {
    expect(
      width - rtl.right,
      moreOrLessEquals(startGap, epsilon: 1.0),
      reason:
          '$what sits ${startGap}px from the left in LTR, so in RTL it should '
          'sit as far from the right, not ${width - rtl.right}px',
    );
  } else {
    expect(
      rtl.left,
      moreOrLessEquals(endGap, epsilon: 1.0),
      reason:
          '$what sits ${endGap}px from the right in LTR, so in RTL it should '
          'sit as far from the left, not ${rtl.left}px',
    );
  }
  if (sameTop) {
    expect(
      rtl.top,
      moreOrLessEquals(ltr.top, epsilon: 1.0),
      reason: '$what moved vertically between LTR and RTL',
    );
  }
}

// ---------------------------------------------------------------------------
// The three properties, declared once for every list screen
// ---------------------------------------------------------------------------

/// What a list screen needs to be put through [listScreenProperties].
class ListScreenSubject<T> {
  const ListScreenSubject({
    required this.name,
    required this.item,
    required this.loaded,
    required this.empty,
    required this.error,
    this.loading,
    this.mirrorSkip,
    this.scaleText = false,
    this.leading,
    this.leadingName = 'avatar',
    this.edgeOnly = false,
    this.frames,
    this.interact,
    this.knownBugs = const [],
    this.knownInside = const {},
  });

  /// Shown in the test names, e.g. `CometChatUsers`.
  final String name;

  /// Generates item `i` of a list.
  final T Function(Random r, int i) item;

  /// The screen showing [items].
  final Widget Function(List<T> items) loaded;

  /// The screen in its empty state.
  final Widget Function() empty;

  /// The screen in its error state; [previous] is what it showed before.
  final Widget Function(List<T>? previous) error;

  /// The screen in its loading state, for a screen that has one the test
  /// can hold (ENG-57743). Null leaves loading out, as U5 did.
  final Widget Function()? loading;

  /// Why the RTL mirror property is skipped for this screen: the ticket of
  /// the product bug it found. Null runs it.
  final String? mirrorSkip;

  /// Generate a text scale in `[1.0, 2.0]` per case (ENG-57743 AC1). Off for
  /// U5's four screens, which were specified at the default scale.
  final bool scaleText;

  /// Finds each row's leading element, for the mirror property. Null uses
  /// [rowAvatarRects]: every avatar inside the scrolling list.
  final Finder Function()? leading;

  /// What [leading] finds, for a failure message.
  final String leadingName;

  /// Check only the edge each leading element is anchored to, for an
  /// element whose width may change with the locale.
  final bool edgeOnly;

  /// Frames after the first, for a screen that loads through a real bloc
  /// and needs more than the default. Null uses [pumpListScreen]'s default.
  final List<Duration>? frames;

  /// What the user does once the screen is up, before anything is checked
  /// (the search screen shows results only after a keyword is typed).
  final Future<void> Function(WidgetTester tester)? interact;

  /// Product bugs this screen is known to have (see [KnownBug]).
  final List<KnownBug> knownBugs;

  /// Product bugs a widget causes in whatever row holds it, by the widget's
  /// type (see [expectNoErrors]). Each value is the bug's ticket.
  final Map<Type, String> knownInside;

  Future<List<FlutterErrorDetails>> pump(
    WidgetTester tester,
    Widget screen, {
    required double width,
    TextDirection direction = TextDirection.ltr,
    double textScale = 1.0,
  }) => pumpListScreen(
    tester,
    screen,
    width: width,
    direction: direction,
    textScale: textScale,
    frames:
        frames ??
        const [Duration(milliseconds: 300), Duration(milliseconds: 300)],
    interact: interact == null ? null : () => interact!(tester),
  );

  List<Rect> leadingRects(WidgetTester tester) =>
      leading == null ? rowAvatarRects(tester) : rectsOf(leading!());
}

/// Declares the ENG-57605 AC8 properties for [s]:
///
/// 1. any generated list, at any width in [280, 1024], renders with no
///    overflow and no other framework error;
/// 2. the leading avatar of every row mirrors under RTL;
/// 3. the empty and error states (and the loading state, where the subject
///    gives one) render without throwing, at any width and in both
///    directions.
void listScreenProperties<T>(ListScreenSubject<T> s) {
  group('${s.name} (property)', () {
    useListScreenHarness();

    testWidgets('any generated list renders without overflow', (tester) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, genListCase(s.item, scaleText: s.scaleText), (
        c,
      ) async {
        for (final dir in TextDirection.values) {
          final errors = await s.pump(
            tester,
            s.loaded(c.items),
            width: c.width,
            direction: dir,
            textScale: c.textScale,
          );
          expectNoErrors(
            errors,
            on: '${s.name} ${dir.name} at ${c.width} × ${c.textScale}',
            known: s.knownBugs,
            knownInside: s.knownInside,
          );
        }
      });
    });

    final mirrorName = s.mirrorSkip == null
        ? 'the leading ${s.leadingName} of every row mirrors under RTL'
        : 'the leading ${s.leadingName} of every row mirrors under RTL '
              '(skipped: ${s.mirrorSkip})';
    testWidgets(mirrorName, skip: s.mirrorSkip != null, (tester) async {
      addTearDown(tester.view.reset);
      await forAllScreens(tester, genListCase(s.item, min: 1), (c) async {
        expectNoErrors(
          await s.pump(tester, s.loaded(c.items), width: c.width),
          on: '${s.name} ltr at ${c.width}',
          known: s.knownBugs,
          knownInside: s.knownInside,
        );
        final ltr = s.leadingRects(tester);
        expectNoErrors(
          await s.pump(
            tester,
            s.loaded(c.items),
            width: c.width,
            direction: TextDirection.rtl,
          ),
          on: '${s.name} rtl at ${c.width}',
          known: s.knownBugs,
          knownInside: s.knownInside,
        );
        final rtl = s.leadingRects(tester);
        expectMirrored(
          ltr,
          rtl,
          c.width,
          what: s.leadingName,
          edgeOnly: s.edgeOnly,
        );
      });
    });

    final statesName = s.loading == null
        ? 'the empty and error states render without throwing'
        : 'the empty, loading and error states render without throwing';
    testWidgets(statesName, (tester) async {
      addTearDown(tester.view.reset);
      await forAllScreens(
        tester,
        genListCase(s.item, max: 5, scaleText: s.scaleText),
        (c) async {
          final states = <String, Widget Function()>{
            'empty': s.empty,
            if (s.loading != null) 'loading': s.loading!,
            'error': () => s.error(null),
            'error after a list': () => s.error(c.items),
          };
          for (final state in states.entries) {
            for (final dir in TextDirection.values) {
              final errors = await s.pump(
                tester,
                state.value(),
                width: c.width,
                direction: dir,
                textScale: c.textScale,
              );
              expectNoErrors(
                errors,
                on:
                    '${s.name} ${state.key} ${dir.name} at ${c.width} '
                    '× ${c.textScale}',
                known: s.knownBugs,
                knownInside: s.knownInside,
              );
            }
          }
        },
      );
    });
  });
}
