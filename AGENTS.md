# CometChat UI Kit for Flutter

This repository holds the CometChat Flutter UI Kit, published to pub.dev as `cometchat_chat_uikit`
(source in `packages/cometchat_uikit`, currently 6.5.0), plus two sample apps in `examples/` and agent
skills in `skills/`. App developers use the kit to add chat and calls to a Flutter app. `README.md` is
for people who install the kit; this file is for coding agents and people who change the kit.

Releases are published to this repository from CometChat's internal source. A change
merged here is overwritten by the next release unless a maintainer carries it upstream, so small
fixes are welcome as pull requests and larger changes should start with an issue.

## Commands
- Toolchain (from `packages/cometchat_uikit/pubspec.yaml`): Flutter >= 3.38.9, Dart SDK >= 3.10.8.
- Run these from `packages/cometchat_uikit` (run `flutter pub get` there once first):
  - `dart tool/analyze_gate.dart` (the analyzer check a PR must pass: it fails only on new diagnostics in `lib/`
    and `test/`, and the counts in `packages/cometchat_uikit/tool/lint_backlog.json` may only fall. Plain
    `flutter analyze` also lists the existing backlog, so it exits 1 on a clean checkout.)
  - `flutter test` (a single file: `flutter test test/attachment_utils_test.dart`)
  - `dart run tool/rtl_guard.dart --check` (fails if layout code names a physical left or right side instead of start and end)
  - `dart run tool/dead_code.dart --check` (fails on files under `lib/` that nothing reaches)
  - `dart tool/coverage.dart report <lcov.info> --baseline tool/coverage_baseline.json --check` (line coverage must not drop below the committed floor)
  - `dart run tool/api_baseline.dart` (regenerates `packages/cometchat_uikit/tool/api/api_baseline.txt`; needs `dart pub global activate dart_apitool`)
- Sample apps: in `examples/sample_app` or `examples/ai_sample_app`, `flutter pub get` then `flutter run`.
  Both depend on the published package (`cometchat_chat_uikit: ^6.5.0`), not on `packages/cometchat_uikit`.
- CI: this public repository has no GitHub Actions workflows, so no automated check runs on a PR. Run
  `dart tool/analyze_gate.dart` and `flutter test` in `packages/cometchat_uikit` before opening one, and the `tool/`
  checks above when you touched layout code, public API or file structure.

## Layout
- `packages/cometchat_uikit/lib/cometchat_chat_uikit.dart` and `packages/cometchat_uikit/lib/cometchat_calls_uikit.dart`: the two
  public barrels; `packages/cometchat_uikit/lib/cometchat_chat_uikit_web.dart` is the web entry point. Because `lib/` has no top-level
  `src/` folder, pub treats every file beneath it as importable (see `packages/cometchat_uikit/tool/api/README.md`).
- `packages/cometchat_uikit/lib/chat_ui/src/<feature>`: one folder per component (`conversations`, `users`, `groups`,
  `message_list`, `message_composer`, ...). Features that have state use bloc, domain, data, di and
  widgets subfolders.
- `packages/cometchat_uikit/lib/call_ui`: calling components. `packages/cometchat_uikit/lib/shared_ui`: shared widgets, theming and localisation.
- `packages/cometchat_uikit/lib/src`: shared helpers (calls lifecycle, layout direction, locale formatting).
- `packages/cometchat_uikit/test`: unit, widget, golden (alchemist), accessibility and property tests.
- `packages/cometchat_uikit/tool`: the gate scripts listed above and the public API baseline in `packages/cometchat_uikit/tool/api`.
- `examples/sample_app`, `examples/ai_sample_app`: sample apps. `skills/`: 15 agent skills
  (`cometchat-flutter-*`, each a `SKILL.md`) that help an agent integrate the kit into an app.

## Conventions
- Lints (`packages/cometchat_uikit/analysis_options.yaml`): `flutter_lints` plus `public_member_api_docs`,
  `avoid_print`, `avoid_dynamic_calls`, `unawaited_futures` and `require_trailing_commas`. Document every
  new public member and keep trailing commas.
- Layout code uses directional values (`EdgeInsetsDirectional`, `PositionedDirectional`, `AlignmentDirectional`),
  never left/right; `dart run tool/rtl_guard.dart --check` enforces it.
- Strings are localised: add new text to the translation classes in `packages/cometchat_uikit/lib/shared_ui/l10n` (one
  translations file per language, plus a base `Translations` class), not as literals in widgets.
- Components keep state in a BLoC with domain, data and di layers (see `packages/cometchat_uikit/lib/chat_ui/src/users`).
- Commit messages follow Conventional Commits, `type(scope): summary`.
- Branch names are lowercase kebab-case with only hyphens as special characters:
  - CometChat team: `feature/<name>`, `docs/<name>`, `release/<version>`, `chore/<task>`, `hotfix/<issue>`
  - Community contributors: `fix/<description>`, `docs/<description>`, `community/<description>`

## Boundaries
- **Always:** run `dart tool/analyze_gate.dart` and `flutter test` in `packages/cometchat_uikit` before a PR and report
  the exit codes; add an entry to `CHANGELOG.md` for user-visible changes (the root file and
  `packages/cometchat_uikit/CHANGELOG.md` are identical, so change both); keep the public API backwards
  compatible (see `packages/cometchat_uikit/DEPRECATION_POLICY.md`); take CometChat behaviour from the docs
  (https://www.cometchat.com/docs/ui-kit/flutter/overview) or the code, never from memory; when a command
  or path in this file changes, update this file in the same PR.
- **Ask first:** public API changes or breaking changes, new dependencies, version bumps, changes to
  `analysis_options.yaml`, the `tool/` scripts or other build and release files, and changes to how the
  sample apps take credentials.
- **Never:**
  - Commit App IDs, auth keys, REST keys or tokens. The sample app asks for them on first launch
    (`examples/sample_app/lib/app_credentials.dart` defaults are blank). Not enforced by a check.
  - Hand-edit `packages/cometchat_uikit/tool/api/api_baseline.txt` (it says "Generated. Do not hand-edit";
    regenerate it with `dart run tool/api_baseline.dart`). Not enforced by a check in this repository.
  - Bump the version in `packages/cometchat_uikit/pubspec.yaml` or publish a release. Not enforced by a
    check; publishing is done by maintainers.
  - Commit with `--no-verify`. This repository defines no git hooks, so nothing enforces it.

## More context
- [README.md](README.md), [CONTRIBUTING.md](CONTRIBUTING.md), [CHANGELOG.md](CHANGELOG.md),
  `packages/cometchat_uikit/DEPRECATION_POLICY.md`, SECURITY.md (security reports go to
  security@cometchat.com, never a public issue).
- Docs for this kit: https://www.cometchat.com/docs/ui-kit/flutter/overview
- https://www.cometchat.com/docs/agent-skills lists the CometChat skills that help agents integrate the
  kit into an app; this file is about changing the kit itself.
