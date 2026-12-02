/// Properties of the resolver that decides every kit component's layout
/// direction (FL1.4, ENG-41329): for any mix of player flag, component
/// setting, enclosing setting, global setting and app direction.
///
///   flutter test test/property/layout_direction_property_test.dart
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/generators.dart';

class _Case {
  _Case(this.r)
    : isMediaPlayer = r.chance(0.2),
      component = r.pick<CometChatLayoutDirection?>([
        null,
        ...CometChatLayoutDirection.values,
      ]),
      enclosing = r.pick<TextDirection?>([null, ...TextDirection.values]),
      global = r.pick(CometChatLayoutDirection.values),
      ambient = r.pick<TextDirection?>([null, ...TextDirection.values]);

  final Random r;
  final bool isMediaPlayer;
  final CometChatLayoutDirection? component;
  final TextDirection? enclosing;
  final CometChatLayoutDirection global;
  final TextDirection? ambient;

  TextDirection get resolved => resolveLayoutDirection(
    isMediaPlayer: isMediaPlayer,
    component: component,
    enclosing: enclosing,
    global: global,
    ambient: ambient,
  );

  @override
  String toString() =>
      'player=$isMediaPlayer component=$component enclosing=$enclosing '
      'global=$global ambient=$ambient';
}

const _cases = 400;

void main() {
  test('the result is always the first rule that gives a direction', () {
    forAll(
      _Case.new,
      (c) {
        final rules = <TextDirection?>[
          c.isMediaPlayer ? TextDirection.ltr : null,
          c.component?.toTextDirection(),
          c.enclosing,
          c.global.toTextDirection(),
          c.ambient,
          TextDirection.ltr,
        ];
        expect(c.resolved, rules.firstWhere((d) => d != null));
      },
      cases: _cases,
      describe: (c) => '$c',
    );
  });

  test('a media player is LTR whatever else is set', () {
    forAll(
      _Case.new,
      (c) {
        if (!c.isMediaPlayer) return;
        expect(c.resolved, TextDirection.ltr);
      },
      cases: _cases,
      describe: (c) => '$c',
    );
  });

  test("a component's own ltr or rtl always wins, players aside", () {
    forAll(
      _Case.new,
      (c) {
        final own = c.component?.toTextDirection();
        if (c.isMediaPlayer || own == null) return;
        expect(c.resolved, own);
      },
      cases: _cases,
      describe: (c) => '$c',
    );
  });

  test('with nothing set the kit follows the app, as it does today', () {
    forAll(
      _Case.new,
      (c) {
        final nothingSet =
            !c.isMediaPlayer &&
            c.component?.toTextDirection() == null &&
            c.enclosing == null &&
            c.global == CometChatLayoutDirection.auto;
        if (!nothingSet) return;
        expect(c.resolved, c.ambient ?? TextDirection.ltr);
      },
      cases: _cases,
      describe: (c) => '$c',
    );
  });

  test("a global ltr or rtl makes the app's own direction irrelevant", () {
    forAll(
      _Case.new,
      (c) {
        if (c.global == CometChatLayoutDirection.auto) return;
        TextDirection under(TextDirection? ambient) => resolveLayoutDirection(
          isMediaPlayer: c.isMediaPlayer,
          component: c.component,
          enclosing: c.enclosing,
          global: c.global,
          ambient: ambient,
        );
        expect(under(TextDirection.ltr), under(TextDirection.rtl));
        expect(under(null), under(TextDirection.ltr));
      },
      cases: _cases,
      describe: (c) => '$c',
    );
  });

  test('a component setting of auto behaves exactly like no setting', () {
    forAll(
      _Case.new,
      (c) {
        TextDirection withComponent(CometChatLayoutDirection? component) =>
            resolveLayoutDirection(
              isMediaPlayer: c.isMediaPlayer,
              component: component,
              enclosing: c.enclosing,
              global: c.global,
              ambient: c.ambient,
            );
        expect(
          withComponent(CometChatLayoutDirection.auto),
          withComponent(null),
        );
      },
      cases: _cases,
      describe: (c) => '$c',
    );
  });
}
