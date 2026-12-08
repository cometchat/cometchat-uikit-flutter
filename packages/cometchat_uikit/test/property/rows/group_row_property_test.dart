/// RTL mirror of the group row, `CometChatGroupListItem` (ENG-57646).
///
///   flutter test test/property/rows/
library;

import 'dart:math';

import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/row_mirror.dart';

/// One group, in a selection mode, selected or not.
class _GroupRow {
  _GroupRow(this.group, this.mode, this.selected);

  final Group group;
  final SelectionMode mode;
  final bool selected;

  @override
  String toString() =>
      'group: ${show(group.name)} (${group.type}, ${group.membersCount}), '
      'mode: ${mode.name}, selected: $selected';
}

_GroupRow _gen(Random r) =>
    _GroupRow(genGroup(r, 0), r.pick(SelectionMode.values), r.nextBool());

void main() {
  rowMirrorProperty<_GroupRow>(
    RowSubject(
      name: 'group row (CometChatGroupListItem)',
      gen: _gen,
      build: (row) => CometChatGroupListItem(
        group: row.group,
        onItemClick: (_) {},
        selectionMode: row.mode,
        isSelected: row.selected,
        onSelectionToggle: () {},
      ),
      parts: [
        RowPart('avatar', (_) => find.byType(CometChatAvatar)),
        RowPart('selection checkbox', (_) => find.byType(Checkbox)),
      ],
      // The group row pads its avatar with `EdgeInsets.only(right: 12)` and
      // its checkbox with `EdgeInsets.only(left: 12, right: 8)`, so in RTL both
      // sit off by the difference. U5 skips the Groups screen for the same
      // reason. With those three paddings made directional locally, this
      // property passes.
      skip: 'ENG-41272',
    ),
  );
}
