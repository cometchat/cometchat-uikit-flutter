// Reports layout code under lib/ that names a physical side, left or right,
// where right-to-left layouts need start and end (ENG-41274, FL1.3).
//
//   dart run tool/rtl_guard.dart            # human-readable report
//   dart run tool/rtl_guard.dart --json     # machine-readable
//   dart run tool/rtl_guard.dart --check    # exit 1 if anything is found
//
// CI runs it with --check (package-checks.yml): FL1.1 (ENG-41272) converted
// every left/right value in lib/, so new left/right code fails the PR.
//
// What it flags:
//
//   EdgeInsets.only(left: / right:)     → EdgeInsetsDirectional.only(start: / end:)
//   EdgeInsets.fromLTRB(...)            → EdgeInsetsDirectional.fromSTEB(...)
//   Positioned(left: / right:)          → PositionedDirectional(start: / end:)
//   Positioned.fill(left: / right:)     → PositionedDirectional(start: / end:)
//   Border(left: / right:)              → BorderDirectional(start: / end:)
//   BorderRadius.only(topLeft: ...)     → BorderRadiusDirectional.only(topStart: ...)
//   BorderRadius.horizontal(left: ...)  → BorderRadiusDirectional.horizontal(start: ...)
//   Alignment.centerLeft and the rest   → AlignmentDirectional.centerStart ...
//   TextAlign.left / TextAlign.right    → TextAlign.start / TextAlign.end
//   Alignment(x, y) with x not 0        → AlignmentDirectional(x, y)
//   RelativeRect.fromLTRB(...) where left ≠ right, RelativeRect.fromRect /
//     .fromSize                         → a physical position; mark it if meant
//   Rect.fromLTWH / Rect.fromLTRB that doesn't start at 0 and span
//     size.width                        → a painter drawing at a physical x
//   Transform.translate(offset: Offset(dx, …)) with dx not 0
//                                       → multiply dx by the direction's sign
//   Tween<Offset>(begin/end: Offset(dx, …)) with dx not 0
//                                       → SlideTransition(textDirection: …)
//
// The last four (F9, PR 661 review) only see literals: an Offset or Rect held
// in a variable is not checked.
//
// Symmetric values are fine: EdgeInsets.only(left: 8, right: 8) looks the
// same in both directions, so it is not flagged. The two sides are compared
// as written, so `left: x, right: x` passes and `left: 8, right: 8.0` does
// not. Reading a TextAlign (`case TextAlign.left:`, `== TextAlign.right`)
// is not flagged either; only choosing one is.
//
// Calls are matched across lines, since most of these span several. Comments
// and string contents are blanked first, so examples in doc comments and
// text in strings are never flagged.
//
// When a physical side is right on purpose (media players stay left to
// right in every layout), put a marker on the line, or the line above, with
// the reason:
//
//   // rtl-guard: ignore the seek bar runs left to right in every language
//
// A marker without a reason does not count.
//
// This is a source scan, not the analyser: it matches names, so it misses an
// aliased import (`import ... as m;` then `m.EdgeInsets.only(left: 8)`) and a
// value built elsewhere (`final e = EdgeInsets.only(left: 8);` is flagged
// where it is written, not where it is used).

import 'dart:convert';
import 'dart:io';

/// One place in the source that names a physical side.
class Finding {
  /// Creates a finding.
  const Finding({
    required this.path,
    required this.line,
    required this.kind,
    required this.snippet,
  });

  /// The file, relative to the package root.
  final String path;

  /// The 1-based line the match starts on.
  final int line;

  /// What was matched, such as `EdgeInsets.only`.
  final String kind;

  /// The matched code on one line, whitespace collapsed.
  final String snippet;

  /// The finding as JSON.
  Map<String, Object> toJson() => {
    'path': path,
    'line': line,
    'kind': kind,
    'snippet': snippet,
  };
}

/// A call whose named or positional arguments decide whether it is flagged.
class _CallRule {
  const _CallRule(this.kind, this.pattern, this.isFlagged);

  final String kind;
  final RegExp pattern;

  /// Given the call's arguments, whether it names a side asymmetrically.
  final bool Function(_Args args) isFlagged;
}

/// A name that is flagged wherever it is chosen.
class _NameRule {
  const _NameRule(this.kind, this.pattern, {this.allowReads = false});

  final String kind;
  final RegExp pattern;

  /// Whether `case X:` and `== X` / `!= X` are allowed.
  final bool allowReads;
}

/// Named and positional arguments of one call, as normalised source.
class _Args {
  _Args(this.named, this.positional);

  final Map<String, String> named;
  final List<String> positional;

  /// Whether [a] and [b] are both absent, or both present and the same.
  bool symmetric(String a, String b) => named[a] == named[b];

  bool hasAny(List<String> names) => names.any(named.containsKey);
}

final List<_CallRule> _callRules = [
  _CallRule(
    'EdgeInsets.only',
    RegExp(r'\bEdgeInsets\s*\.\s*only\s*\('),
    (a) => !a.symmetric('left', 'right'),
  ),
  _CallRule(
    'EdgeInsets.fromLTRB',
    RegExp(r'\bEdgeInsets\s*\.\s*fromLTRB\s*\('),
    (a) => a.positional.length < 3 || a.positional[0] != a.positional[2],
  ),
  _CallRule(
    'Positioned',
    RegExp(r'\bPositioned\s*\('),
    (a) => !a.symmetric('left', 'right'),
  ),
  _CallRule(
    'Positioned.fill',
    RegExp(r'\bPositioned\s*\.\s*fill\s*\('),
    (a) => !a.symmetric('left', 'right'),
  ),
  _CallRule(
    'Border',
    RegExp(r'\bBorder\s*\('),
    (a) => !a.symmetric('left', 'right'),
  ),
  _CallRule(
    'BorderRadius.only',
    RegExp(r'\bBorderRadius\s*\.\s*only\s*\('),
    (a) =>
        !a.symmetric('topLeft', 'topRight') ||
        !a.symmetric('bottomLeft', 'bottomRight'),
  ),
  _CallRule(
    'BorderRadius.horizontal',
    RegExp(r'\bBorderRadius\s*\.\s*horizontal\s*\('),
    (a) => !a.symmetric('left', 'right'),
  ),
  // F9 (PR 661 review): physical positions the rules above don't name.
  _CallRule(
    'Alignment(x, y)',
    RegExp(r'\bAlignment\s*\('),
    (a) => a.positional.isNotEmpty && !_isZero(a.positional.first),
  ),
  _CallRule(
    'RelativeRect.fromLTRB',
    RegExp(r'\bRelativeRect\s*\.\s*fromLTRB\s*\('),
    (a) => a.positional.length < 3 || a.positional[0] != a.positional[2],
  ),
  _CallRule(
    'RelativeRect.fromRect',
    RegExp(r'\bRelativeRect\s*\.\s*from(?:Rect|Size)\s*\('),
    (a) => true,
  ),
  _CallRule(
    'Rect.fromLTWH',
    RegExp(r'\bRect\s*\.\s*from(?:LTWH|LTRB)\s*\('),
    (a) => !_spansWidth(a),
  ),
  _CallRule(
    'Transform.translate',
    RegExp(r'\bTransform\s*\.\s*translate\s*\('),
    (a) => _movesSideways(a.named['offset']),
  ),
  _CallRule(
    'Tween<Offset>',
    RegExp(r'\bTween\s*<\s*Offset\s*>\s*\('),
    (a) => _movesSideways(a.named['begin']) || _movesSideways(a.named['end']),
  ),
];

/// Whether [x], an argument as written, is a literal zero.
bool _isZero(String x) => RegExp(r'^-?0+(?:\.0+)?$').hasMatch(x);

/// Whether a Rect starts at x 0 and is `size.width` wide (or ends at it), so
/// it looks the same mirrored.
bool _spansWidth(_Args a) =>
    a.positional.length >= 3 &&
    _isZero(a.positional[0]) &&
    a.positional[2] == 'size.width';

/// Whether [value], a squashed argument, is an `Offset(dx, dy)` literal whose
/// dx is not 0. An offset held in a variable is not checked.
bool _movesSideways(String? value) {
  if (value == null) return false;
  final m = RegExp(r'^(?:const)?Offset\(').firstMatch(value);
  if (m == null || !value.endsWith(')')) return false;
  final args = _parseArgs(value.substring(m.end, value.length - 1));
  return args.positional.isNotEmpty && !_isZero(args.positional.first);
}

final List<_NameRule> _nameRules = [
  _NameRule(
    'Alignment',
    RegExp(r'\bAlignment\s*\.\s*(?:top|center|bottom)(?:Left|Right)\b'),
  ),
  _NameRule(
    'TextAlign',
    RegExp(r'\bTextAlign\s*\.\s*(?:left|right)\b'),
    allowReads: true,
  ),
];

final RegExp _ignoreMarker = RegExp(r'//\s*rtl-guard:\s*ignore\b(.*)$');
final RegExp _readBefore = RegExp(r'(?:\bcase|[=!]=)\s*$');

/// Finds left/right layout code in [source], the contents of [path].
List<Finding> scanSource(String path, String source) {
  final code = _blankCommentsAndStrings(source);
  final lineStarts = _lineStarts(source);
  final lines = source.split('\n');
  final found = <Finding>[];

  void add(int offset, int end, String kind) {
    final line = _lineOf(lineStarts, offset);
    if (_isIgnored(lines, line)) return;
    found.add(
      Finding(
        path: path,
        line: line,
        kind: kind,
        snippet: _collapse(code.substring(offset, end)),
      ),
    );
  }

  for (final rule in _callRules) {
    for (final match in rule.pattern.allMatches(code)) {
      final open = match.end - 1;
      final close = _matchingParen(code, open);
      if (close < 0) continue;
      final args = _parseArgs(code.substring(open + 1, close));
      if (rule.isFlagged(args)) add(match.start, close + 1, rule.kind);
    }
  }

  for (final rule in _nameRules) {
    for (final match in rule.pattern.allMatches(code)) {
      if (rule.allowReads &&
          _readBefore.hasMatch(code.substring(0, match.start))) {
        continue;
      }
      add(match.start, match.end, rule.kind);
    }
  }

  found.sort((a, b) => a.line.compareTo(b.line));
  return found;
}

/// Finds left/right layout code in every Dart file under [root].
List<Finding> scanDirectory(String root) {
  final files =
      Directory(root)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  return [
    for (final file in files) ...scanSource(file.path, file.readAsStringSync()),
  ];
}

void main(List<String> args) {
  final json = args.contains('--json');
  final check = args.contains('--check');

  if (!Directory('lib').existsSync()) {
    stderr.writeln('Run this from a package root with a lib/ folder.');
    exit(2);
  }

  final findings = scanDirectory('lib');
  final byKind = <String, int>{};
  final byFile = <String, List<Finding>>{};
  for (final f in findings) {
    byKind[f.kind] = (byKind[f.kind] ?? 0) + 1;
    (byFile[f.path] ??= []).add(f);
  }

  if (json) {
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert({
        'findings': findings.length,
        'files': byFile.length,
        'byKind': byKind,
        'items': [for (final f in findings) f.toJson()],
      }),
    );
  } else {
    stdout.writeln(
      'left/right layout code: ${findings.length} in ${byFile.length} files',
    );
    for (final kind in byKind.keys.toList()..sort()) {
      stdout.writeln('  ${kind.padRight(24)} ${byKind[kind]}');
    }
    for (final path in byFile.keys) {
      stdout.writeln('');
      stdout.writeln(path);
      for (final f in byFile[path]!) {
        stdout.writeln('  ${'${f.line}'.padLeft(5)}  ${f.snippet}');
      }
    }
    if (findings.isNotEmpty) {
      stdout.writeln('');
      stdout.writeln(
        'Use the directional form (start/end), or mark a deliberate physical '
        'side with "// rtl-guard: ignore <reason>". See tool/rtl_guard.dart.',
      );
    }
  }

  if (check && findings.isNotEmpty) exit(1);
}

/// Whether line [line] (1-based), or the line above it, carries an ignore
/// marker with a reason.
bool _isIgnored(List<String> lines, int line) {
  for (final i in [line - 1, line - 2]) {
    if (i < 0 || i >= lines.length) continue;
    final marker = _ignoreMarker.firstMatch(lines[i]);
    if (marker != null && marker.group(1)!.trim().isNotEmpty) return true;
  }
  return false;
}

/// [source] with every comment and string literal replaced by spaces,
/// newlines kept, so offsets and line numbers still line up.
String _blankCommentsAndStrings(String source) {
  final out = source.codeUnits.toList();
  final n = out.length;
  const space = 0x20, newline = 0x0A, backslash = 0x5C;
  const slash = 0x2F, star = 0x2A, quote = 0x27, dquote = 0x22;
  const dollar = 0x24, lbrace = 0x7B, rbrace = 0x7D;

  void blank(int from, int to) {
    for (var k = from; k < to && k < n; k++) {
      if (out[k] != newline) out[k] = space;
    }
  }

  bool identChar(int c) =>
      (c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      c == 0x5F ||
      c == dollar;

  final s = source.codeUnits;
  var i = 0;
  while (i < n) {
    final c = s[i];
    final next = i + 1 < n ? s[i + 1] : 0;

    if (c == slash && next == slash) {
      var j = i;
      while (j < n && s[j] != newline) {
        j++;
      }
      blank(i, j);
      i = j;
      continue;
    }

    if (c == slash && next == star) {
      var depth = 1;
      var j = i + 2;
      while (j < n && depth > 0) {
        if (s[j] == slash && j + 1 < n && s[j + 1] == star) {
          depth++;
          j += 2;
        } else if (s[j] == star && j + 1 < n && s[j + 1] == slash) {
          depth--;
          j += 2;
        } else {
          j++;
        }
      }
      blank(i, j);
      i = j;
      continue;
    }

    final raw =
        c == 0x72 && // r
        (next == quote || next == dquote) &&
        (i == 0 || !identChar(s[i - 1]));
    if (raw || c == quote || c == dquote) {
      final q = raw ? next : c;
      final start = i;
      var j = raw ? i + 1 : i;
      final triple = j + 2 < n && s[j + 1] == q && s[j + 2] == q;
      j += triple ? 3 : 1;
      var braces = 0;
      while (j < n) {
        final d = s[j];
        if (braces > 0) {
          if (d == lbrace) braces++;
          if (d == rbrace) braces--;
          j++;
          continue;
        }
        if (!raw && d == backslash) {
          j += 2;
          continue;
        }
        if (!raw && d == dollar && j + 1 < n && s[j + 1] == lbrace) {
          braces = 1;
          j += 2;
          continue;
        }
        if (d == q) {
          if (!triple) {
            j++;
            break;
          }
          if (j + 2 < n && s[j + 1] == q && s[j + 2] == q) {
            j += 3;
            break;
          }
        }
        if (!triple && d == newline) break;
        j++;
      }
      blank(start, j);
      i = j;
      continue;
    }

    i++;
  }
  return String.fromCharCodes(out);
}

/// The offset of the `)` closing the `(` at [open], or -1.
int _matchingParen(String code, int open) {
  var depth = 0;
  for (var i = open; i < code.length; i++) {
    final c = code[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') {
      depth--;
      if (depth == 0) return c == ')' ? i : -1;
    }
  }
  return -1;
}

final RegExp _named = RegExp(r'^\s*([A-Za-z_]\w*)\s*:(?!:)\s*([\s\S]*)$');

/// Splits a call's argument list at its top-level commas.
_Args _parseArgs(String inside) {
  final parts = <String>[];
  var depth = 0;
  var from = 0;
  for (var i = 0; i < inside.length; i++) {
    final c = inside[i];
    if (c == '(' || c == '[' || c == '{') depth++;
    if (c == ')' || c == ']' || c == '}') depth--;
    if (c == ',' && depth == 0) {
      parts.add(inside.substring(from, i));
      from = i + 1;
    }
  }
  parts.add(inside.substring(from));

  final named = <String, String>{};
  final positional = <String>[];
  for (final part in parts) {
    if (part.trim().isEmpty) continue;
    final m = _named.firstMatch(part);
    if (m != null) {
      named[m.group(1)!] = _squash(m.group(2)!);
    } else {
      positional.add(_squash(part));
    }
  }
  return _Args(named, positional);
}

/// [code] with all whitespace removed, for comparing two expressions.
String _squash(String code) => code.replaceAll(RegExp(r'\s+'), '');

/// [code] on one line, runs of whitespace collapsed, cut to 100 characters
/// (a Positioned's snippet would otherwise carry its whole child).
String _collapse(String code) {
  final one = code.replaceAll(RegExp(r'\s+'), ' ').trim();
  return one.length <= 100 ? one : '${one.substring(0, 97)}...';
}

List<int> _lineStarts(String source) {
  final starts = <int>[0];
  for (var i = 0; i < source.length; i++) {
    if (source.codeUnitAt(i) == 0x0A) starts.add(i + 1);
  }
  return starts;
}

int _lineOf(List<int> lineStarts, int offset) {
  var lo = 0, hi = lineStarts.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) >> 1;
    if (lineStarts[mid] <= offset) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo + 1;
}
