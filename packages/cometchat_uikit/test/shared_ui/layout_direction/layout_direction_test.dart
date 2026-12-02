// The kit's layout direction setting (FL1.4, ENG-41329): the enum, the global
// setting and the resolver behind every component's root.
//
// The widget tests use a stand-in "component" that wraps its subtree in
// CometChatLayoutDirectionScope, the way each public component will. The
// numbers in brackets are the QA rows in the RTL developer-experience doc §6.
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _rtl = TextDirection.rtl;
const _ltr = TextDirection.ltr;

/// Records the direction it sees, the way a base component inside a kit
/// component reads it.
class _Probe extends StatelessWidget {
  const _Probe(this.name, this.seen);

  final String name;
  final Map<String, TextDirection> seen;

  @override
  Widget build(BuildContext context) {
    seen[name] = Directionality.of(context);
    return const SizedBox();
  }
}

/// A stand-in for a public kit component.
Widget _component(
  String name,
  Map<String, TextDirection> seen, {
  CometChatLayoutDirection? layoutDirection,
  bool isMediaPlayer = false,
  List<Widget> children = const [],
}) {
  return CometChatLayoutDirectionScope(
    layoutDirection: layoutDirection,
    isMediaPlayer: isMediaPlayer,
    child: Column(children: [_Probe(name, seen), ...children]),
  );
}

/// An app whose own direction is [appDirection], hosting [body].
Widget _app(TextDirection appDirection, Widget body) {
  return Directionality(
    textDirection: appDirection,
    child: MediaQuery(
      data: const MediaQueryData(),
      child: Column(children: [body]),
    ),
  );
}

void main() {
  tearDown(
    () => CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto),
  );

  group('CometChatLayoutDirection', () {
    test('ltr and rtl map to TextDirection; auto has none of its own', () {
      expect(CometChatLayoutDirection.ltr.toTextDirection(), _ltr);
      expect(CometChatLayoutDirection.rtl.toTextDirection(), _rtl);
      expect(CometChatLayoutDirection.auto.toTextDirection(), isNull);
    });
  });

  group('global setting', () {
    test('UIKitSettings defaults to auto, so existing apps see no change', () {
      final settings = UIKitSettingsBuilder().build();
      expect(settings.layoutDirection, CometChatLayoutDirection.auto);
    });

    test('UIKitSettingsBuilder carries the value into UIKitSettings', () {
      final settings =
          (UIKitSettingsBuilder()
                ..layoutDirection = CometChatLayoutDirection.rtl)
              .build();
      expect(settings.layoutDirection, CometChatLayoutDirection.rtl);
    });

    test('CometChatUIKit starts at auto', () {
      expect(CometChatUIKit.layoutDirection, CometChatLayoutDirection.auto);
    });

    test('setLayoutDirection updates the value', () {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      expect(CometChatUIKit.layoutDirection, CometChatLayoutDirection.rtl);

      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.ltr);
      expect(CometChatUIKit.layoutDirection, CometChatLayoutDirection.ltr);
    });
  });

  group('resolveLayoutDirection, one rule at a time', () {
    test('1. media players are LTR under every other setting', () {
      expect(
        resolveLayoutDirection(
          isMediaPlayer: true,
          component: CometChatLayoutDirection.rtl,
          enclosing: _rtl,
          global: CometChatLayoutDirection.rtl,
          ambient: _rtl,
        ),
        _ltr,
      );
    });

    test('2. the component setting wins over enclosing, global and app', () {
      expect(
        resolveLayoutDirection(
          component: CometChatLayoutDirection.ltr,
          enclosing: _rtl,
          global: CometChatLayoutDirection.rtl,
          ambient: _rtl,
        ),
        _ltr,
      );
    });

    test('3. an enclosing component setting wins over global and app', () {
      expect(
        resolveLayoutDirection(
          enclosing: _ltr,
          global: CometChatLayoutDirection.rtl,
          ambient: _rtl,
        ),
        _ltr,
      );
    });

    test('4. a global ltr or rtl wins over the app', () {
      expect(
        resolveLayoutDirection(
          global: CometChatLayoutDirection.rtl,
          ambient: _ltr,
        ),
        _rtl,
      );
    });

    test('5. global auto follows the app, and LTR when there is none', () {
      expect(resolveLayoutDirection(ambient: _rtl), _rtl);
      expect(resolveLayoutDirection(), _ltr);
    });

    test('a component setting of auto counts as unset', () {
      expect(
        resolveLayoutDirection(
          component: CometChatLayoutDirection.auto,
          global: CometChatLayoutDirection.rtl,
          ambient: _ltr,
        ),
        _rtl,
      );
    });
  });

  group('CometChatLayoutDirectionScope', () {
    testWidgets('[26] global rtl in an English app: the kit is RTL, the '
        "app's own widgets are not", (tester) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _ltr,
          Column(children: [_component('kit', seen), _Probe('app', seen)]),
        ),
      );

      expect(seen['kit'], _rtl);
      expect(seen['app'], _ltr);
    });

    testWidgets('[27] global rtl with one component set to ltr: that '
        'component and the base widgets inside it are LTR', (tester) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _ltr,
          Column(
            children: [
              _component(
                'list',
                seen,
                layoutDirection: CometChatLayoutDirection.ltr,
                children: [_Probe('avatar in list', seen)],
              ),
              _component('header', seen),
            ],
          ),
        ),
      );

      expect(seen['list'], _ltr);
      expect(seen['avatar in list'], _ltr);
      expect(seen['header'], _rtl);
    });

    testWidgets('[28] global auto in an RTL app with one component set to '
        'ltr: only that one is LTR', (tester) async {
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _rtl,
          Column(
            children: [
              _component(
                'list',
                seen,
                layoutDirection: CometChatLayoutDirection.ltr,
              ),
              _component('header', seen),
            ],
          ),
        ),
      );

      expect(seen['list'], _ltr);
      expect(seen['header'], _rtl);
    });

    testWidgets('[29] a nested component inherits the outer setting ahead of '
        'the global one, unless it has its own', (tester) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _ltr,
          _component(
            'messages',
            seen,
            layoutDirection: CometChatLayoutDirection.ltr,
            children: [
              _component('header', seen),
              _component(
                'composer',
                seen,
                layoutDirection: CometChatLayoutDirection.rtl,
                children: [_component('inside composer', seen)],
              ),
            ],
          ),
        ),
      );

      expect(seen['messages'], _ltr);
      expect(seen['header'], _ltr);
      expect(seen['composer'], _rtl);
      expect(seen['inside composer'], _rtl);
    });

    testWidgets('a component between two others passes the outer setting '
        'through', (tester) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _ltr,
          _component(
            'outer',
            seen,
            layoutDirection: CometChatLayoutDirection.ltr,
            children: [
              _component('middle', seen, children: [_component('inner', seen)]),
            ],
          ),
        ),
      );

      expect(seen['inner'], _ltr);
    });

    testWidgets('[31] media players stay LTR under every setting', (
      tester,
    ) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _rtl,
          _component(
            'bubble',
            seen,
            layoutDirection: CometChatLayoutDirection.rtl,
            children: [_component('player', seen, isMediaPlayer: true)],
          ),
        ),
      );

      expect(seen['bubble'], _rtl);
      expect(seen['player'], _ltr);
    });

    testWidgets('[32] global auto with nothing set follows the app, as today', (
      tester,
    ) async {
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(_app(_ltr, _component('ltr app', seen)));
      await tester.pumpWidget(_app(_rtl, _component('rtl app', seen)));

      expect(seen['ltr app'], _ltr);
      expect(seen['rtl app'], _rtl);
    });

    testWidgets('wrapping a component in Directionality only overrides it '
        'while the global setting is auto', (tester) async {
      final seen = <String, TextDirection>{};
      Widget wrapped(String name) =>
          Directionality(textDirection: _rtl, child: _component(name, seen));

      await tester.pumpWidget(_app(_ltr, wrapped('under auto')));
      // A fresh component, since the setting applies to components created
      // after it changes.
      await tester.pumpWidget(const SizedBox());
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.ltr);
      await tester.pumpWidget(_app(_ltr, wrapped('under ltr')));

      expect(seen['under auto'], _rtl);
      expect(seen['under ltr'], _ltr);
    });

    testWidgets('a global change applies to components created afterwards; '
        'one already on screen keeps its direction (ENG-41244 decision 3)', (
      tester,
    ) async {
      final seen = <String, TextDirection>{};
      Widget screen({required bool withSecond}) => _app(
        _ltr,
        Column(
          children: [
            _component('open', seen, children: const [_Counter()]),
            if (withSecond) _component('opened later', seen),
          ],
        ),
      );

      await tester.pumpWidget(screen(withSecond: false));
      expect(seen['open'], _ltr);

      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      await tester.pumpWidget(screen(withSecond: true));

      expect(seen['open'], _ltr);
      expect(seen['opened later'], _rtl);
    });

    testWidgets('a component created inside an open one after a global change '
        'keeps the open one\'s direction, so a screen never mixes the two', (
      tester,
    ) async {
      final seen = <String, TextDirection>{};
      Widget screen({required bool withRow}) => _app(
        _ltr,
        _component(
          'list',
          seen,
          children: [if (withRow) _component('row scrolled in', seen)],
        ),
      );

      await tester.pumpWidget(screen(withRow: false));
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      await tester.pumpWidget(screen(withRow: true));

      expect(seen['list'], _ltr);
      expect(seen['row scrolled in'], _ltr);
    });

    testWidgets('resolve inside an open component uses the global setting it '
        'was created with', (tester) async {
      late TextDirection resolved;
      final seen = <String, TextDirection>{};
      Widget screen() => _app(
        _ltr,
        _component(
          'list',
          seen,
          children: [
            Builder(
              builder: (context) {
                resolved = CometChatLayoutDirectionScope.resolve(context);
                return const SizedBox();
              },
            ),
          ],
        ),
      );

      await tester.pumpWidget(screen());
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      await tester.pumpWidget(screen());

      expect(resolved, _ltr);
    });

    testWidgets('a component setting can change without losing the '
        "subtree's state", (tester) async {
      final seen = <String, TextDirection>{};
      Widget build(CometChatLayoutDirection? d) => _app(
        _ltr,
        _component(
          'kit',
          seen,
          layoutDirection: d,
          children: const [_Counter()],
        ),
      );

      await tester.pumpWidget(build(null));
      await tester.tap(find.byType(_Counter));
      await tester.pumpWidget(build(CometChatLayoutDirection.rtl));

      expect(seen['kit'], _rtl);
      expect(find.text('1'), findsOneWidget);
    });

    testWidgets('resolve gives the same answer the scope applies', (
      tester,
    ) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      late TextDirection resolved;
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _ltr,
          _component(
            'outer',
            seen,
            layoutDirection: CometChatLayoutDirection.ltr,
            children: [
              Builder(
                builder: (context) {
                  resolved = CometChatLayoutDirectionScope.resolve(context);
                  return const SizedBox();
                },
              ),
            ],
          ),
        ),
      );

      expect(resolved, _ltr);
    });

    testWidgets('a component given auto inherits, the same as not set '
        '(ENG-41244 decision 2)', (tester) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final seen = <String, TextDirection>{};
      await tester.pumpWidget(
        _app(
          _ltr,
          _component(
            'outer',
            seen,
            layoutDirection: CometChatLayoutDirection.ltr,
            children: [
              _component(
                'given auto',
                seen,
                layoutDirection: CometChatLayoutDirection.auto,
              ),
            ],
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(
          _ltr,
          _component(
            'auto on its own',
            seen,
            layoutDirection: CometChatLayoutDirection.auto,
          ),
        ),
      );

      expect(seen['given auto'], _ltr);
      expect(seen['auto on its own'], _rtl);
    });
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => _count++),
      child: Text('$_count'),
    );
  }
}
