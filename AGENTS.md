# AGENTS.md

Guidance for coding agents working in this repository. Keep it short and factual;
link to existing docs instead of copying them.

## What this repo is

Muse Framework (MF): the shared C++/Qt 6 framework used by MuseScore Studio
(`musescore/MuseScore`) and Audacity (`audacity/audacity`). Both apps include it
as the `muse/` git submodule. A change here affects both apps.

Before contributing with AI assistance, read [AI_POLICY.md](AI_POLICY.md).
PR checklist: [.github/pull_request_template.md](.github/pull_request_template.md).

## Layout

- `framework/` - one directory per module (`global`, `ui`, `audio`, `actions`,
  `shortcuts_v2`, `vst`, ...). Many modules have a `README.md`; read it before
  changing the module.
  - Most modules put interfaces in `i*.h` headers in the module root,
    implementations in `internal/`, and unit tests in `tests/` (with `mocks/`).
  - `framework/global/modularity/` - the IoC/module system the other modules use.
  - `framework/stubs/` - stub implementations used when a real module is disabled.
  - `framework/testing/` - unit test infrastructure (Google Test).
  - `framework/cmake/` - CMake helpers; module options are declared in
    `framework/cmake/MuseDeclareOptions.cmake`.
- `buildscripts/` - CMake modules, CI scripts (`buildscripts/ci/`), packaging.
  `buildscripts/muse_deps.ref` pins the `musescore/muse_deps` revision
  (prebuilt third-party dependencies and tools).
- `tools/codestyle/` - code formatting scripts (uncrustify).

## Build and test standalone

MF builds on its own (top-level `CMakeLists.txt`, C++20, Qt 6). Compiler minimums
are checked in `CMakeLists.txt`, which points to the MuseScore
[developer environment](https://github.com/musescore/MuseScore/wiki/Set-up-developer-environment)
page for setup.

Unit tests (what CI runs, see `.github/workflows/check_unit_tests.yml`), on Linux/macOS
with `QT_DIR` pointing at the Qt install:

```sh
bash ./ninja_build_utests.sh          # configures and builds build/debug with MUSE_ENABLE_UNIT_TESTS=ON
cd build/debug && QT_QPA_PLATFORM=minimal:enable_fonts ctest -V
```

Per-module tests can be toggled with `MUSE_MODULE_<NAME>_TESTS`.

<!-- TODO(Anton): no documented Windows standalone build; and is building against
     an app (MSS/AU) the expected way to verify most changes? -->

## Code style

- Coding rules: [dev-docs CodeGuidelines](https://github.com/musescore/dev-docs/blob/main/CodeGuidelines.md).
- Formatting: uncrustify 0.74 with `tools/codestyle/uncrustify_muse.cfg`
  (`code_width = 140`). The pinned uncrustify is fetched from `muse_deps`.
  - one file: `cmake -P tools/codestyle/format_file.cmake <file>`
  - a directory: `cmake -P tools/codestyle/format_dir.cmake <dir>`
  - CI check: `cmake -P buildscripts/ci/checkcodestyle/checkcodestyle.cmake ./framework/`
    (formats in place, then fails if `git diff` is not empty).
- Before each commit, format every `.h/.hpp/.cpp` file you created or changed
  with `format_file.cmake` (one file per call), then stage it again. Skip files
  under a directory that contains a `.untidy` file. In an app that includes the
  framework as `muse/`, run `cmake -P muse/tools/codestyle/format_file.cmake <file>`
  from the app root, for files under `src/` and `muse/`.
- In Claude Code, `.claude/settings.json` registers
  `tools/agents/hooks/dispatch.cmake` before Bash commands. Before a
  `git commit` it formats the C++ files the commit may take and stages the
  staged ones again; it refuses the commit if a staged file needs formatting
  but also has unstaged changes. Apps that include the framework as `muse/`
  register the same dispatcher.

## Pull requests

- Follow [.github/pull_request_template.md](.github/pull_request_template.md) and,
  for AI-assisted work, [AI_POLICY.md](AI_POLICY.md).
- Every pull request to `main` needs exactly one label, `semver:minor` or
  `semver:patch`, set on the pull request (rules in
  [docs/versioning.md](docs/versioning.md)). Merging tags `main` with the next version.
  - `semver:minor`: an app (MuseScore Studio, Audacity) may need changes to take
    it, e.g. a changed or removed interface, function, signal, QML type or
    property, CMake option; changed behavior apps rely on; new API for apps.
  - `semver:patch`: apps need no changes: fixes, internal refactoring, tests,
    docs, CI.
  - If in doubt, `semver:minor`.
- When you open a pull request: set the label (`gh pr create --label semver:...`,
  or `gh pr edit --add-label` if the PR already exists) and add a `## Version`
  section to the description with one sentence on why you chose it. For
  `semver:minor`, also add a `## Migration` section: what an app has to change, or
  "None". If you can't set labels (no write access), say which label you propose
  in the `## Version` section.

## Scripts

Cross-platform helper scripts (`tools/codestyle/`, several in `buildscripts/ci/`)
are `cmake -P` scripts; platform-specific CI steps are shell scripts.
