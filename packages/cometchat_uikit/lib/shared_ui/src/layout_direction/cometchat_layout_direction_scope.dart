import 'package:flutter/widgets.dart';

import 'cometchat_layout_direction.dart';
import '../../../src/layout_direction_owner.dart';

/// Holds the kit-wide layout direction.
///
/// Apps set it through `UIKitSettingsBuilder.layoutDirection` or
/// `CometChatUIKit.setLayoutDirection`. A component reads it once, when it is
/// created (decision 3 of ENG-41244): a change applies to components created
/// afterwards, and screens already open keep theirs until they are reopened.
class LayoutDirectionStore {
  LayoutDirectionStore._();

  /// The current global setting. Defaults to [CometChatLayoutDirection.auto].
  static CometChatLayoutDirection global = CometChatLayoutDirection.auto;
}

/// Decides the direction a kit component lays out in. The first rule that
/// gives a direction wins:
///
/// 1. Audio and video players ([isMediaPlayer]) are always left to right.
/// 2. The component's own setting ([component]), when it is ltr or rtl.
/// 3. The nearest enclosing kit component that has its own setting
///    ([enclosing]).
/// 4. The global setting ([global]), when it is ltr or rtl.
/// 5. The app's direction ([ambient]), or left to right when there is none.
///
/// A component setting of `auto` counts as unset: `auto` only has a meaning
/// as the global setting.
TextDirection resolveLayoutDirection({
  bool isMediaPlayer = false,
  CometChatLayoutDirection? component,
  TextDirection? enclosing,
  CometChatLayoutDirection global = CometChatLayoutDirection.auto,
  TextDirection? ambient,
}) {
  if (isMediaPlayer) return TextDirection.ltr;
  return component?.toTextDirection() ??
      enclosing ??
      global.toTextDirection() ??
      ambient ??
      TextDirection.ltr;
}

/// Applies the UI Kit's layout direction to a component's subtree.
///
/// Every public kit component wraps its root in one of these, passing its own
/// `layoutDirection` parameter. Everything inside, base components included,
/// then reads the result through `Directionality.of(context)`.
///
/// The global setting is read once, when the outermost kit component is
/// created, and handed down to the components inside it. So a screen keeps
/// one direction for as long as it is open, even when parts of it (a list
/// row scrolled into view, a header shown later) are created after
/// `CometChatUIKit.setLayoutDirection` changed the setting.
class CometChatLayoutDirectionScope extends StatefulWidget {
  /// Wraps [child] in the direction resolved for a component whose own
  /// setting is [layoutDirection]. A setting of `auto` counts as unset, so
  /// the component inherits (decision 2 of ENG-41244).
  const CometChatLayoutDirectionScope({
    super.key,
    this.layoutDirection,
    this.isMediaPlayer = false,
    required this.child,
  });

  /// The component's own setting. Null or `auto` inherits.
  final CometChatLayoutDirection? layoutDirection;

  /// Set for audio and video players, which stay left to right under every
  /// setting.
  final bool isMediaPlayer;

  /// The component's subtree.
  final Widget child;

  /// The direction a component with [layoutDirection] resolves to at
  /// [context], read without building a scope.
  ///
  /// Inside a kit component this uses the global setting that component was
  /// created with. With no kit component above [context], it reads the
  /// current global setting.
  ///
  /// When [context] is a kit component's own State context, which sits above
  /// the scope the component builds, the component's own setting is used
  /// unless [layoutDirection] is given.
  static TextDirection resolve(
    BuildContext context, {
    CometChatLayoutDirection? layoutDirection,
    bool isMediaPlayer = false,
  }) {
    final marker = _ExplicitLayoutDirection.maybeOf(context);
    return resolveLayoutDirection(
      isMediaPlayer: isMediaPlayer,
      component: layoutDirection ?? ownerLayoutDirection(context),
      enclosing: marker?.direction,
      global: marker?.global ?? LayoutDirectionStore.global,
      ambient: Directionality.maybeOf(context),
    );
  }

  @override
  State<CometChatLayoutDirectionScope> createState() =>
      _CometChatLayoutDirectionScopeState();
}

class _CometChatLayoutDirectionScopeState
    extends State<CometChatLayoutDirectionScope> {
  /// The global setting when this scope was created. Only used when no kit
  /// component encloses this one; otherwise the enclosing one's is used.
  final CometChatLayoutDirection _globalAtCreation =
      LayoutDirectionStore.global;

  @override
  Widget build(BuildContext context) {
    final enclosing = _ExplicitLayoutDirection.maybeOf(context);
    final global = enclosing?.global ?? _globalAtCreation;
    final direction = resolveLayoutDirection(
      isMediaPlayer: widget.isMediaPlayer,
      component: widget.layoutDirection,
      enclosing: enclosing?.direction,
      global: global,
      ambient: Directionality.maybeOf(context),
    );
    final explicit = widget.isMediaPlayer
        ? TextDirection.ltr
        : widget.layoutDirection?.toTextDirection();
    // The marker is always present, so the subtree keeps its shape (and its
    // state) when a setting changes. It carries this component's own
    // setting, or passes the enclosing one through, and the global setting
    // the components inside should use.
    return _ExplicitLayoutDirection(
      direction: explicit ?? enclosing?.direction,
      global: global,
      child: Directionality(textDirection: direction, child: widget.child),
    );
  }
}

/// Marks the direction a kit component was given explicitly, so a nested kit
/// component inherits it ahead of the global setting, and the global setting
/// the outermost kit component was created with. Plain [Directionality]
/// can't carry this: it doesn't say whether the app or a kit component set
/// it.
class _ExplicitLayoutDirection extends InheritedWidget {
  const _ExplicitLayoutDirection({
    required this.direction,
    required this.global,
    required super.child,
  });

  final TextDirection? direction;
  final CometChatLayoutDirection global;

  static _ExplicitLayoutDirection? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ExplicitLayoutDirection>();

  @override
  bool updateShouldNotify(_ExplicitLayoutDirection oldWidget) =>
      oldWidget.direction != direction || oldWidget.global != global;
}
