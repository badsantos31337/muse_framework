# Versioning

Muse Framework is versioned with [semantic versioning](https://semver.org/) tags
`vMAJOR.MINOR.PATCH`, starting at `v0.1.0`. Every commit on `main` gets a version:
when a pull request is merged, the
[release workflow](../.github/workflows/release.yml) tags the merge commit and
publishes a GitHub release with the list of changes. Nobody tags by hand.

The framework has no stable public API yet, so the major version stays `0`.
Changes that require changes in the apps bump the minor version.

## Labels

Every pull request to `main` has exactly one of these labels before it is merged.
The [label check](../.github/workflows/check_semver_label.yml) fails without it.

| Label | Bump | When |
|---|---|---|
| `semver:minor` | `0.4.2` → `0.5.0` | An app that uses the framework may need changes to take this version: a changed or removed interface, class, function, signal, QML type or property, CMake option or target; changed behavior an app relies on; a new module or a new API that apps are meant to use |
| `semver:patch` | `0.4.2` → `0.4.3` | Apps need no changes: bug fixes, internal refactoring, tests, docs, CI, code style |

If in doubt, pick `semver:minor`.

A `semver:minor` pull request has a `## Migration` section in its description: what
an app has to change to take it (for example "replace `CommandState(bool)` with
`CommandState(make_ret(cond))`"), or "None" for a new API that needs no changes in
the apps. The label check fails without the section.

Labels are set on the pull request, not on the issue. Contributors without write
access can't set labels; the reviewer sets one before merging.

## Releases

- The release workflow runs on every push to `main`. It tags each new first-parent
  commit since the last tag, in order: the bump comes from the label of the pull
  request that the commit belongs to, `semver:patch` if there is none.
- The GitHub release lists the merged pull request and links to the full diff
  since the previous version. The releases page is the changelog.
- Tags are never moved or deleted.

## Using a version in an app

MuseScore Studio and Audacity include the framework as the `muse/` submodule.

- `git -C muse describe --tags` tells which version an app uses.
- To move an app to a newer framework, update the submodule to a tag and read the
  `semver:minor` releases in between: their Migration sections say what to change.
