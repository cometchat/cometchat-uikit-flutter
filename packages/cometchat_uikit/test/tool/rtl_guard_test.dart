// FL1.3 (ENG-41274): what tool/rtl_guard.dart flags as left/right layout
// code, and what it lets through.
//
//   flutter test test/tool/rtl_guard_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/rtl_guard.dart' show Finding, scanSource;

/// The kinds found in [code], in order.
List<String> _kinds(String code) =>
    scanSource('x.dart', code).map((Finding f) => f.kind).toList();

void main() {
  group('EdgeInsets.only', () {
    test('one side is flagged', () {
      expect(_kinds('final a = EdgeInsets.only(left: 8);'), [
        'EdgeInsets.only',
      ]);
      expect(_kinds('final a = EdgeInsets.only(right: 8);'), [
        'EdgeInsets.only',
      ]);
    });

    test('both sides with different values are flagged', () {
      expect(_kinds('final a = EdgeInsets.only(left: 8, right: 4);'), [
        'EdgeInsets.only',
      ]);
    });

    test('symmetric sides pass, whatever the spacing', () {
      expect(
        _kinds('final a = EdgeInsets.only(left: x ?? 8, right: x??8, top: 2);'),
        isEmpty,
      );
    });

    test('top and bottom only pass', () {
      expect(_kinds('final a = EdgeInsets.only(top: 8, bottom: 4);'), isEmpty);
    });

    test('a left inside a nested call is not the outer call\'s', () {
      expect(_kinds('final a = EdgeInsets.only(top: f(left: 1));'), isEmpty);
    });

    test('a call over several lines is flagged on its first line', () {
      final List<Finding> found = scanSource('x.dart', '''
void f() {
  final a = EdgeInsets.only(
    top: 4,
    left: 8,
  );
}
''');
      expect(found.single.line, 2);
      expect(found.single.snippet, 'EdgeInsets.only( top: 4, left: 8, )');
    });

    test('EdgeInsetsDirectional is not flagged', () {
      expect(
        _kinds('final a = EdgeInsetsDirectional.only(start: 8);'),
        isEmpty,
      );
    });
  });

  group('EdgeInsets.fromLTRB', () {
    test('different left and right are flagged', () {
      expect(_kinds('final a = EdgeInsets.fromLTRB(8, 2, 4, 2);'), [
        'EdgeInsets.fromLTRB',
      ]);
    });

    test('the same left and right pass', () {
      expect(_kinds('final a = EdgeInsets.fromLTRB(8, 2, 8, 6);'), isEmpty);
    });
  });

  group('Positioned', () {
    test('one side is flagged', () {
      expect(_kinds('Widget w = Positioned(left: 0, child: c);'), [
        'Positioned',
      ]);
    });

    test('symmetric sides pass', () {
      expect(
        _kinds('Widget w = Positioned(left: 0, right: 0, child: c);'),
        isEmpty,
      );
    });

    test('Positioned.fill with one side is flagged; with none it passes', () {
      expect(
        _kinds('''
Widget a = Positioned.fill(left: 4, child: c);
Widget b = Positioned.fill(child: c);
'''),
        ['Positioned.fill'],
      );
    });

    test('PositionedDirectional is not flagged', () {
      expect(
        _kinds('Widget a = PositionedDirectional(start: 0, child: c);'),
        isEmpty,
      );
    });
  });

  group('Border and BorderRadius', () {
    test('Border with one side is flagged; BorderSide and Border.all are '
        'not', () {
      expect(
        _kinds('''
final a = Border(left: BorderSide(width: 1));
final b = Border.all(width: 1);
final c = BorderSide(width: 1);
'''),
        ['Border'],
      );
    });

    test('BorderRadius.only with one top corner is flagged', () {
      expect(_kinds('final a = BorderRadius.only(topLeft: r);'), [
        'BorderRadius.only',
      ]);
    });

    test('BorderRadius.only with matching pairs passes', () {
      expect(
        _kinds(
          'final a = BorderRadius.only(topLeft: r, topRight: r, '
          'bottomLeft: s, bottomRight: s);',
        ),
        isEmpty,
      );
    });

    test('BorderRadius.horizontal with one side is flagged', () {
      expect(_kinds('final a = BorderRadius.horizontal(left: r);'), [
        'BorderRadius.horizontal',
      ]);
    });
  });

  group('Alignment and TextAlign', () {
    test('a left or right Alignment is flagged; directional and centred ones '
        'are not', () {
      expect(
        _kinds('''
final a = Alignment.centerLeft;
final b = Alignment.bottomRight;
final c = AlignmentDirectional.centerStart;
final d = Alignment.center;
final e = Alignment.topCenter;
'''),
        ['Alignment', 'Alignment'],
      );
    });

    test('choosing TextAlign.left or right is flagged', () {
      expect(
        _kinds('''
final a = Text('', textAlign: TextAlign.left);
final b = TextAlign.right;
final c = TextAlign.start;
'''),
        ['TextAlign', 'TextAlign'],
      );
    });

    test('reading TextAlign.left or right is not', () {
      expect(
        _kinds('''
void f(TextAlign a) {
  switch (a) {
    case TextAlign.left:
      break;
    default:
  }
  if (a == TextAlign.right || a != TextAlign.left) {}
}
'''),
        isEmpty,
      );
    });
  });

  group('comments and strings', () {
    test('code in comments and doc comments is not flagged', () {
      expect(
        _kinds('''
// Alignment.topRight puts the menu on the right.
/// Uses `EdgeInsets.only(left: 8)`.
/* Positioned(left: 0) */
final a = 1;
'''),
        isEmpty,
      );
    });

    test('code in strings is not flagged', () {
      expect(
        _kinds(r"""
final a = 'Alignment.centerLeft';
final b = "EdgeInsets.only(left: ${x})";
final c = '''
TextAlign.left
''';
final d = r'Positioned(left: 0)';
"""),
        isEmpty,
      );
    });

    test('code after a string on the same line is still flagged', () {
      expect(_kinds("final a = Text('hi', textAlign: TextAlign.left);"), [
        'TextAlign',
      ]);
    });
  });

  group('the ignore marker', () {
    test('a marker with a reason on the line or the line above ignores it', () {
      expect(
        _kinds('''
// rtl-guard: ignore the seek bar runs left to right in every language
final a = Alignment.centerLeft;
final b = Alignment.centerRight; // rtl-guard: ignore media stays LTR
'''),
        isEmpty,
      );
    });

    test('a marker without a reason does not count', () {
      expect(
        _kinds('''
// rtl-guard: ignore
final a = Alignment.centerLeft;
'''),
        ['Alignment'],
      );
    });

    test('a marker two lines above does not count', () {
      expect(
        _kinds('''
// rtl-guard: ignore the seek bar runs left to right
final unrelated = 1;
final a = Alignment.centerLeft;
'''),
        ['Alignment'],
      );
    });
  });

  // ENG-41274 (FL1.3), Phase 4 batch 9: CI runs the guard with --check, so it
  // has to fail on a new left/right value and pass otherwise. These run the
  // real command, from a package root holding only the file under test.
  group('--check, as CI runs it', () {
    final guard = File('tool/rtl_guard.dart').absolute.path;

    Future<int> runIn(String root) async => (await Process.run('dart', [
      guard,
      '--check',
    ], workingDirectory: root)).exitCode;

    Future<int> checkSource(String source) async {
      final root = await Directory.systemTemp.createTemp('rtl_guard_');
      addTearDown(() => root.delete(recursive: true));
      final file = await File(
        '${root.path}/lib/piece.dart',
      ).create(recursive: true);
      file.writeAsStringSync(source);
      return runIn(root.path);
    }

    test('a new left/right value fails', () async {
      expect(await checkSource('final p = EdgeInsets.only(left: 8);\n'), 1);
    });

    test('start/end passes', () async {
      expect(
        await checkSource('final p = EdgeInsetsDirectional.only(start: 8);\n'),
        0,
      );
    });

    test('a physical side marked on purpose passes', () async {
      expect(
        await checkSource(
          '// rtl-guard: ignore the overlay is placed in screen space\n'
          'final p = EdgeInsets.only(left: 8);\n',
        ),
        0,
      );
    });

    test("the kit's own lib/ passes today", () async {
      expect(await runIn(Directory.current.path), 0);
    });

    // F9 (PR 661 review): CI scans the sample app too.
    test("master_app's lib/ passes today", () async {
      expect(await runIn('${Directory.current.parent.path}/master_app'), 0);
    });
  });

  // F9 (PR 661 review): physical positions the original rules didn't name.
  group('physical positions', () {
    test('Alignment(x, y) with x not 0 is flagged; x 0 passes', () {
      expect(_kinds('final a = Alignment(-1.0, -0.3);'), ['Alignment(x, y)']);
      expect(_kinds('final a = const Alignment(0.5, 0);'), ['Alignment(x, y)']);
      expect(_kinds('final a = Alignment(0, -1);'), isEmpty);
      expect(_kinds('final a = Alignment(0.0, 0.3);'), isEmpty);
      expect(_kinds('final a = AlignmentDirectional(-1.0, 0);'), isEmpty);
    });

    test('RelativeRect.fromLTRB with left and right different is flagged', () {
      expect(_kinds('final r = RelativeRect.fromLTRB(x + 10, 0, x, 0);'), [
        'RelativeRect.fromLTRB',
      ]);
      expect(_kinds('final r = RelativeRect.fromLTRB(0, 0, 0, 0);'), isEmpty);
    });

    test('RelativeRect.fromRect and fromSize are flagged', () {
      expect(_kinds('final r = RelativeRect.fromRect(a, b);'), [
        'RelativeRect.fromRect',
      ]);
      expect(_kinds('final r = RelativeRect.fromSize(a, b);'), [
        'RelativeRect.fromRect',
      ]);
    });

    test('a painter Rect at a physical x is flagged; a full-width one '
        'passes', () {
      expect(_kinds('final r = Rect.fromLTWH(left, 0, 4, h);'), [
        'Rect.fromLTWH',
      ]);
      expect(_kinds('final r = Rect.fromLTRB(8, 0, 20, h);'), [
        'Rect.fromLTWH',
      ]);
      expect(
        _kinds('final r = Rect.fromLTWH(0, 0, size.width, size.height);'),
        isEmpty,
      );
    });

    test('Transform.translate moving sideways is flagged; up/down passes', () {
      expect(
        _kinds(
          'final t = Transform.translate(offset: Offset(8, 0), child: c);',
        ),
        ['Transform.translate'],
      );
      expect(
        _kinds(
          'final t = Transform.translate(offset: const Offset(0, -5), child: c);',
        ),
        isEmpty,
      );
      // A variable offset can't be checked from source.
      expect(
        _kinds('final t = Transform.translate(offset: o, child: c);'),
        isEmpty,
      );
    });

    test('Tween<Offset> sliding sideways is flagged; up/down passes', () {
      expect(
        _kinds(
          'final t = Tween<Offset>(begin: const Offset(1.5, 0.0), end: Offset.zero);',
        ),
        ['Tween<Offset>'],
      );
      expect(
        _kinds(
          'final t = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero);',
        ),
        isEmpty,
      );
    });

    test('a marked physical position passes', () {
      expect(
        _kinds(
          '// rtl-guard: ignore the waveform stays left to right\n'
          'final r = Rect.fromLTWH(left, 0, 4, h);',
        ),
        isEmpty,
      );
    });
  });
}
