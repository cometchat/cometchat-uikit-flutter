// FL1.1 (ENG-41272), composer batch: the composer's pieces sit on the start
// and end sides, so they mirror in RTL. Each test pumps the same widget in
// LTR and RTL and checks the side, so a fixed left or right fails in one of
// them.
//
//   flutter test test/chat_ui/message_composer/composer_rtl_layout_test.dart
import 'package:cometchat_chat_uikit/chat_ui/src/message_composer/widgets/attachment_options_overlay.dart';
import 'package:cometchat_chat_uikit/cometchat_chat_uikit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepository extends Mock implements MessageComposerRepository {}

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'u1';
  @override
  String get name => 'Alice';
  @override
  String? get avatar => null;
  @override
  String get status => 'online';
  @override
  bool get blockedByMe => false;
  @override
  bool get hasBlockedMe => false;
}

Widget _app(TextDirection direction, Widget child) => MaterialApp(
  localizationsDelegates: Translations.localizationsDelegates,
  supportedLocales: const [Locale('en')],
  home: Directionality(
    textDirection: direction,
    child: Scaffold(body: child),
  ),
);

const _attachKey = Key('attach');

void main() {
  setUp(() {
    final repo = _MockRepository();
    when(
      () => repo.getLoggedInUser(),
    ).thenAnswer((_) async => Success(_FakeUser()));
    when(
      () => repo.startTyping(
        receiverUid: any(named: 'receiverUid'),
        receiverType: any(named: 'receiverType'),
      ),
    ).thenAnswer((_) async => const Success(null));
    when(
      () => repo.endTyping(
        receiverUid: any(named: 'receiverUid'),
        receiverType: any(named: 'receiverType'),
      ),
    ).thenAnswer((_) async => const Success(null));
    MessageComposerServiceLocator.instance.reset();
    MessageComposerServiceLocator.instance.setup(repository: repo);
  });

  tearDown(() => MessageComposerServiceLocator.instance.reset());

  group('attachment tile', () {
    Future<(Rect, Rect)> pumpTile(
      WidgetTester tester,
      TextDirection direction,
    ) async {
      await tester.pumpWidget(
        _app(
          direction,
          Center(
            child: CometChatAttachmentTile(
              tile: AttachmentTile(
                fileId: 'f1',
                name: 'report.pdf',
                mimeType: 'application/pdf',
                size: 1024,
                status: AttachmentTileStatus.done,
              ),
              onCancelOrRemove: () {},
            ),
          ),
        ),
      );
      final card = tester.getRect(
        find.byKey(const Key('cometchat_attachment_file_card')),
      );
      final badge = tester.getRect(find.byIcon(Icons.close));
      return (card, badge);
    }

    testWidgets('the remove badge sits on the top end corner', (tester) async {
      final (ltrCard, ltrBadge) = await pumpTile(tester, TextDirection.ltr);
      expect(ltrBadge.center.dx, greaterThan(ltrCard.center.dx));
      expect(ltrBadge.center.dy, lessThan(ltrCard.center.dy));

      final (rtlCard, rtlBadge) = await pumpTile(tester, TextDirection.rtl);
      expect(rtlBadge.center.dx, lessThan(rtlCard.center.dx));
      expect(rtlBadge.center.dy, lessThan(rtlCard.center.dy));
    });
  });

  testWidgets('the reply preview draws its accent line on the start side', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        TextDirection.rtl,
        const CometChatMessagePreview(
          messagePreviewTitle: 'Alice',
          messagePreviewSubtitle: 'See you at 5',
        ),
      ),
    );

    final border =
        tester
                .widgetList<Container>(
                  find.descendant(
                    of: find.byType(CometChatMessagePreview),
                    matching: find.byType(Container),
                  ),
                )
                .map((c) => (c.decoration as BoxDecoration?)?.border)
                .firstWhere((b) => b != null)
            as BorderDirectional;
    expect(border.start.width, 2);
    expect(border.end, BorderSide.none);
  });

  group('attachment menu (audit A3)', () {
    Future<(Rect, Rect, Size)> openMenu(
      WidgetTester tester,
      TextDirection direction,
    ) async {
      await tester.pumpWidget(
        _app(
          direction,
          Align(
            alignment: Alignment.bottomCenter,
            child: CometChatMessageComposer(
              user: _FakeUser(),
              attachmentIcon: const Icon(Icons.add, key: _attachKey),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(_attachKey));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.byKey(_attachKey));
      final menu = tester.getRect(find.byType(AttachmentOptionsOverlay));
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      return (button, menu, screen);
    }

    testWidgets('LTR: opens above the + button, growing to the right', (
      tester,
    ) async {
      final (button, menu, screen) = await openMenu(tester, TextDirection.ltr);
      expect(menu.bottom, lessThanOrEqualTo(button.top));
      expect(menu.left, greaterThanOrEqualTo(0));
      expect(menu.right, lessThanOrEqualTo(screen.width));
      expect(menu.left, lessThanOrEqualTo(button.left + 1));
    });

    testWidgets('RTL: opens above the + button, growing to the left and '
        'staying on screen', (tester) async {
      final (button, menu, screen) = await openMenu(tester, TextDirection.rtl);
      expect(menu.bottom, lessThanOrEqualTo(button.top));
      expect(menu.left, greaterThanOrEqualTo(0));
      expect(menu.right, lessThanOrEqualTo(screen.width));
      expect(menu.right, greaterThanOrEqualTo(button.right - 1));
    });
  });
}
