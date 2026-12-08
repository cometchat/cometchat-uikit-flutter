# Contributing to CometChat UI Kit for Flutter

Thank you for your interest in contributing to the CometChat Flutter UI Kit. Bug reports, fixes and
documentation improvements all help.

Releases are published to this repository from CometChat's internal source.
A change merged here is overwritten by the next release unless a maintainer carries it upstream. Small
fixes are welcome as pull requests; for anything larger, please open an issue first so we can agree the
approach before you write the code.

## Reporting issues

Open an issue at https://github.com/cometchat/cometchat-uikit-flutter/issues (the bug report and feature
request forms ask for the details) and include:

- The kit version (`cometchat_chat_uikit` in your `pubspec.yaml`) and the CometChat chat SDK version
- Platform and OS version (Android, iOS or web, device or emulator)
- The Flutter and Dart versions (`flutter --version`)
- Steps to reproduce, expected behaviour and actual behaviour
- Relevant logs or a screenshot, with your App ID, Auth Key and any other credential removed

To report a security vulnerability, follow [SECURITY.md](SECURITY.md). Never open a public issue for a security report.

## Submitting changes

1. Fork this repository.
2. Create a branch from `v6`, the default branch, using the [branch naming](#branch-naming) rules below.
3. Make your change in `packages/cometchat_uikit` (the kit) or `examples/` (the sample apps).
4. Run the checks from `packages/cometchat_uikit`: `dart tool/analyze_gate.dart` and `flutter test`. The gate fails only on new analyzer
   diagnostics; plain `flutter analyze` also lists the existing backlog, which you do not need to fix.
5. Commit with a clear message in [Conventional Commits](https://www.conventionalcommits.org/) form,
   `type(scope): summary`, for example `fix(message-list): keep scroll position when a message is deleted`.
6. Push the branch to your fork.
7. Open a pull request against `v6`.

## Branch naming

- CometChat team: `feature/<name>`, `docs/<name>`, `release/<version>`, `chore/<task>`, `hotfix/<issue>`
- Community contributors: `fix/<description>`, `docs/<description>`, `community/<description>`

`feature/`, `release/`, `chore/` and `hotfix/` branches are for CometChat organization members.
Use lowercase kebab-case with no special characters except hyphens.
Examples: `fix/composer-crash-on-empty-input`, `docs/clarify-install-steps`, `community/add-hungarian-strings`.

## Pull request checklist

- [ ] `dart tool/analyze_gate.dart` and `flutter test` pass in `packages/cometchat_uikit`
- [ ] Tests are added or updated where the change can be tested
- [ ] `CHANGELOG.md` has an entry for any user-visible change (the root file and `packages/cometchat_uikit/CHANGELOG.md` are identical)
- [ ] The README or the docs are updated if behaviour changed
- [ ] No App ID, Auth Key, REST key or token is in the diff
- [ ] The description says what changed, why, and how you tested it

## Using an AI coding agent?

[AGENTS.md](AGENTS.md) has the commands and rules for this repository. Claude Code, Codex, Cursor, GitHub
Copilot and Gemini CLI read it.

## License

By contributing, you agree that your contributions are licensed under the same terms as this kit, the MIT
License in [LICENSE](LICENSE).

## Questions?

Open an issue, or see https://www.cometchat.com/docs.
