import 'package:flutter/painting.dart';

import '../shared_ui/src/clean_architecture/core/constants/enums.dart'
    show BubbleAlignment;

/// The side of the conversation a message sits on (ENG-41363).
///
/// [BubbleAlignment] keeps its LTR names so custom templates that test for
/// `BubbleAlignment.right` still mean "sent". The side is direction-aware:
/// a received message ([BubbleAlignment.left], or every message in a
/// `ChatAlignment.leftAligned` list) sits at the start, a sent one
/// ([BubbleAlignment.right]) at the end, and an action message
/// ([BubbleAlignment.center]) in the middle. So in RTL a sent message is on
/// the left, as the design wants, without the value changing.
AlignmentDirectional bubbleSide(BubbleAlignment alignment) =>
    switch (alignment) {
      BubbleAlignment.left => AlignmentDirectional.centerStart,
      BubbleAlignment.right => AlignmentDirectional.centerEnd,
      BubbleAlignment.center => AlignmentDirectional.center,
    };
