import 'package:flutter/widgets.dart';

import '../shared_ui/src/layout_direction/cometchat_layout_direction.dart';

/// Mixed into the State of every kit component that takes a
/// `layoutDirection`.
///
/// A component builds its `CometChatLayoutDirectionScope` inside `build()`,
/// so the State's own `context` sits above that scope. Confirm dialogs,
/// sheets, toasts, icons and isolates are often opened or picked with that
/// context; `CometChatLayoutDirectionScope.resolve` reads the component's
/// setting from here, so they follow a per-component override too (PR 661
/// review round 2, F1 and F2).
mixin LayoutDirectionOwner<T extends StatefulWidget> on State<T> {
  /// The component's own `layoutDirection`. Null or `auto` inherits.
  CometChatLayoutDirection? get ownLayoutDirection;
}

/// The setting of the kit component whose State's context is [context], or
/// null when [context] is not a kit component's own context.
CometChatLayoutDirection? ownerLayoutDirection(BuildContext context) {
  if (context is! StatefulElement) return null;
  final state = context.state;
  return state is LayoutDirectionOwner ? state.ownLayoutDirection : null;
}
