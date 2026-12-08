# Pull request

> **Before you spend time on this:** the contents of this repository are
> generated from CometChat's internal monorepo by an automated release
> pipeline. Anything merged here is overwritten on the next release unless a
> maintainer ports it upstream first.
>
> Small fixes are still very welcome - open the PR, and a maintainer will
> carry it into the internal repository and credit you in the changelog. For
> anything larger, please open an issue first so we can agree the approach
> before you write the code.

## What does this change?

<!-- A short description of the change and the problem it solves. -->

## Related issue

<!-- e.g. Fixes #123. If there is no issue, say why this does not need one. -->

## How was this tested?

<!--
Which platforms did you run this on, and how? If you added or changed a
widget, note whether golden tests were updated.
-->

- [ ] Android
- [ ] iOS
- [ ] Web

## Checklist

- [ ] `dart tool/analyze_gate.dart` passes in `packages/cometchat_uikit` (no new analyzer diagnostics)
- [ ] `flutter test` passes for `packages/cometchat_uikit`
- [ ] No credentials (App ID, Auth Key, REST API key) appear in the diff
- [ ] Public API changes are documented, and breaking changes are called out below

## Breaking changes

<!-- List any breaking API changes, or write "None". -->

None
