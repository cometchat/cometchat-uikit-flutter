// FL1.4 step 5, QA row 30: a dialog, sheet, menu, toast or snack bar opened
// from a kit component uses that component's direction, not the app's, even
// though Flutter builds it next to MaterialApp.
//
// The "component" here is a CometChatLayoutDirectionScope with its own
// setting, the way every public component wraps its root.
import 'package:cometchat_chat_uikit/chat_ui/src/shared/list_options_menu.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/clean_architecture/core/utils/thread_toast.dart';
import 'package:cometchat_chat_uikit/shared_ui/src/layout_direction/cometchat_layout_direction_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps an app whose own direction is [app], holding one kit component set
/// to [component], and returns a context inside that component to open popups
/// from. MaterialApp.builder sets the app's direction above the Navigator, so
/// popups inherit it unless the kit passes the component's on.
Future<BuildContext> _openerIn(
  WidgetTester tester,
  CometChatLayoutDirection component, {
  TextDirection app = TextDirection.ltr,
}) async {
  late BuildContext opener;
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: CometChatLocalize.localizationsDelegates,
      supportedLocales: const [Locale('en')],
      builder: (context, child) =>
          Directionality(textDirection: app, child: child!),
      home: Scaffold(
        body: CometChatLayoutDirectionScope(
          layoutDirection: component,
          child: Builder(
            builder: (context) {
              opener = context;
              return const SizedBox(width: 200, height: 40);
            },
          ),
        ),
      ),
    ),
  );
  return opener;
}

TextDirection _directionOf(WidgetTester tester, Finder finder) =>
    Directionality.of(tester.element(finder.first));

/// Each way the kit opens something outside the component, with what to
/// find once it is open.
final _popups = <String, (void Function(BuildContext), Finder)>{
  'confirm dialog': (
    (c) => CometChatConfirmDialog(
      context: c,
      title: const Text('Delete?'),
      confirmButtonText: 'Delete',
      cancelButtonText: 'Cancel',
    ).show(),
    find.text('Delete?'),
  ),
  'bottom sheet': (
    (c) => showCometChatAttachmentOptionSheet(
      context: c,
      actionItems: const [ActionItem(id: 'photo', title: 'Photo')],
      colorPalette: CometChatThemeHelper.getColorPalette(c),
    ),
    find.text('Photo'),
  ),
  'snack bar': ((c) => SnackBarUtils.show('Copied', c), find.text('Copied')),
  'menu': (
    (c) => showListOptionsMenu(
      rowContext: c,
      options: [CometChatOption(id: 'pin', title: 'Pin')],
      colorPalette: CometChatThemeHelper.getColorPalette(c),
      spacing: CometChatThemeHelper.getSpacing(c),
    ),
    find.text('Pin'),
  ),
  'overlay toast': (
    (c) => CometChatThreadToast.show(c, 'Subscribed'),
    find.text('Subscribed'),
  ),
};

void main() {
  tearDown(
    () => CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.auto),
  );

  for (final entry in _popups.entries) {
    final (open, shown) = entry.value;

    testWidgets('[30] ${entry.key} opened from an RTL component in an LTR '
        'app is RTL', (tester) async {
      final opener = await _openerIn(tester, CometChatLayoutDirection.rtl);

      open(opener);
      await tester.pumpAndSettle();

      expect(shown, findsWidgets);
      expect(_directionOf(tester, shown), TextDirection.rtl);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('[30] ${entry.key} opened from an LTR component follows it '
        'in an RTL app with a global rtl', (tester) async {
      CometChatUIKit.setLayoutDirection(CometChatLayoutDirection.rtl);
      final opener = await _openerIn(
        tester,
        CometChatLayoutDirection.ltr,
        app: TextDirection.rtl,
      );

      open(opener);
      await tester.pumpAndSettle();

      expect(shown, findsWidgets);
      expect(_directionOf(tester, shown), TextDirection.ltr);
      await tester.pump(const Duration(seconds: 5));
    });
  }
}
