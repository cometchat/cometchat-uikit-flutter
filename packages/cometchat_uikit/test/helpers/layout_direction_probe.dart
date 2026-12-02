import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The direction a kit component lays out in: the [Directionality] its root
/// `CometChatLayoutDirectionScope` applies, which is the first one under
/// [component].
TextDirection directionInside(WidgetTester tester, Finder component) => tester
    .widget<Directionality>(
      find
          .descendant(of: component, matching: find.byType(Directionality))
          .first,
    )
    .textDirection;
