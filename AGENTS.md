# This fork

What this section says comes before anything below it. The rest of the file, if there is any, is
upstream's.

## Rules

The rules are those of DSX: read
[`AGENTS.md` on the `develop` branch of `thisisthepy/desktop-subsystem-for-everything`](https://github.com/thisisthepy/desktop-subsystem-for-everything/blob/develop/AGENTS.md)
first, all of it. The decisions, the requirements and the plan are in
[GalapagOS](https://github.com/OpenGalapagOS/GalapagOS), on its `develop`, for every repository of the
project. They are not copied here.

## Branches

This repository has three branches, and no `preview` or `release`.

- `develop`: where work happens, through pull requests from `feat/<topic>`.
- `main`: the default branch and what is published. It gets `develop` through a pull request.
- `sync`: upstream's `main` as it is, under another name. Upstream is
  [OpenSwiftUIProject/OpenSwiftUI](https://github.com/OpenSwiftUIProject/OpenSwiftUI), of which this repository is a fork.

1. **Never commit to `sync`.** It only moves forward to where upstream is. With a commit of ours on it,
   `sync-upstream.sh` stops.
2. **Upstream comes in like this:**
   1. "Upstream sync" (`.github/workflows/upstream-sync.yml`) moves `sync`, merges it on
      `feat/merge-upstream` and opens the pull request into `develop`. It runs when `develop` moves,
      and by hand.
   2. Merge that pull request with a merge commit. After a squash or a rebase git no longer knows
      which upstream commits `develop` has, and every later merge conflicts on them again.
3. **Never merge `sync` with a plain `git merge`.** It would bring in the files that are kept out. From
   a clone, for example after the workflow stopped at a conflict:

   ```sh
   git fetch origin
   bash .github/scripts/sync/sync-upstream.sh --push         # moves sync, if it is behind
   git fetch origin && git switch -c feat/merge-upstream origin/develop
   bash .github/scripts/sync/merge-upstream.sh               # names what conflicts, if anything does
   bash .github/scripts/sync/merge-upstream.sh --continue    # after solving it
   ```
4. **Do not press "Sync fork" on GitHub.** It looks for the upstream branch by name, so on `main` it
   can merge upstream past `sync`, with everything that is kept out.
5. **Name this repository when you open a pull request.** In a fork `gh pr create` offers upstream
   first: run `gh repo set-default OpenGalapagOS/OpenSwiftUI` once in each clone.
6. **A workflow's own token may not push a change to a workflow file.** When upstream changed one,
   "Upstream sync" fails and lists it. Do the steps of 3 then, with your own credentials.

The names of the upstream repository and its branch are in `.github/scripts/sync/upstream`, and
nowhere else that a script reads.

## Files that are kept out

`develop` and `main` have no file that is under the GPL, and no file of Apple's SDK. Such files of
upstream's are only on `sync`, as they came.

- `barred.sh` says which they are. It reads every file, since upstream's `LICENSE` does not hold for
  all of them. `upstream`, beside it, names the exceptions, each with its reason.
- `excluded.txt` is the list, and `missing.txt` says where the code here still names one of them.
  While `missing.txt` has a line, that part does not build. Both are written by `merge-upstream.sh`.
- **What is written anew takes no code from upstream's file.** That file may be read to understand the
  structure, and nothing more. A file of ours under the same name stays when upstream is merged.

## What is ours

- Everything this fork adds for its upkeep is in `.github/`, so that merging upstream does not touch
  it. Upstream's workflows are left as they are, and are switched off in the repository's Actions.
- A file of upstream's that we change keeps upstream's licence and its header. What is written new
  goes in a file of its own, under Apache-2.0, and says so in its first lines.
- A change that is not only for GalapagOS is offered upstream, in upstream's own form.

---

# AGENTS.md

Guidance for AI agents working in the OpenSwiftUI repository (`OpenSwiftUI_SPI` → `OpenSwiftUICore` → `OpenSwiftUI`).

## Verification Scope

- Default Apple-platform scope is **iOS, macOS, and visionOS** (include watchOS/tvOS only when requested; preserve public `@available` annotations without adding watchOS/tvOS implementation branches or guards; Linux/Windows support is unchanged).
- After changing `Package.swift`, delete `Package.resolved` and run `swift package resolve` (normal remote dependencies) to regenerate `originHash`; review the diff and include the lockfile with the manifest change. Never edit `originHash` manually.
- The commands below are references, not a post-edit checklist. Use source inspection and `git diff --check` for small Swift-only edits and audits. Do **not** run package, Xcode, Tuist, XCFramework, or DocC builds unless requested or required for header/interface verification.
- For Swift-only tests that need execution, run `swift test --filter <SuiteName>` (use Xcode schemes/simulators only when requested or when SwiftPM cannot exercise the change; honor explicit instructions to skip builds/tests).
- Keep throwaway probes under `/tmp` (`swift <file>`), never in `Tests/`. Complete required checks once and repeat/broaden only for new changes or failures.

## Build, Test & Dependency Reference

```bash
./Scripts/build.sh                           # Standard SwiftPM build
./Scripts/build_swiftinterface.sh            # Library evolution interfaces
Scripts/build_xcframework_slice.sh osuicore  # Fast iOS Simulator arm64 slice (or `osui`)
./Scripts/test.sh                            # Full SwiftPM test suite
Scripts/CI/darwin_setup_build.sh             # Check out sibling local dependencies
```

Key environment variables: `OPENSWIFTUI_BUILD_FOR_DARWIN_PLATFORM`, `OPENSWIFTUI_DEVELOPMENT`, `OPENSWIFTUI_USE_LOCAL_DEPS`, `OPENSWIFTUI_LIBRARY_EVOLUTION`, `OPENSWIFTUI_COMPATIBILITY_TEST`.

## Test Authoring, Commits & Pull Requests

- **Tests**: follow [`.agents/skills/openswiftui-test-authoring/SKILL.md`](.agents/skills/openswiftui-test-authoring/SKILL.md).
- **Commits & PRs**: use Conventional Commits per [`CONTRIBUTING.md`](CONTRIBUTING.md#commit-messages-and-pull-request-titles) and follow [`.agents/skills/openswiftui-pr-authoring/SKILL.md`](.agents/skills/openswiftui-pr-authoring/SKILL.md).
- **CI Fixes**: inspect failing logs and prepare local edits first; present the diff and validation results before committing or pushing unless already explicitly authorized.
- **Releases & `VERSION.txt`**: follow [`Docs/Release.md`](Docs/Release.md#next-release-version) (including separate `[skip ci]` version-bump commits and `mise exec -- tuist clean manifests`).

## Snapshot Test CI

UI (`Example/Tests/OpenSwiftUIUITests`) and interaction (`Example/Tests/OpenSwiftUIInteractionTests`) snapshot tests compare against SwiftUI baselines stored only in CI, so new/changed cases fail verification until `update` records them. After creating or updating such a PR, propose the exact comment (leave platform unset so both iOS and macOS run; post only after user approval):

- UI tests: `/uitest osui-iag update [only-testing=<identifier>]`
- Interaction tests: `/interactiontest osui-iag update [only-testing=<identifier>]`

Pass `only-testing=<Target>/<Suite>[/<test>()]` when scoped to one suite or test; omit it when spanning multiple suites. See [`Docs/CI/UITest.md`](Docs/CI/UITest.md).

## Documentation

Use `swift-docc` matching SwiftUI documentation style. Because `CDDefaultCodeListingLanguage` is Swift, indent Swift code examples by 4 spaces after a blank `///` line instead of wrapping them in ```` ```swift ```` fences:

```swift
/// Example:
///
///     struct MyView: View {
///         var body: some View { EmptyView() }
///     }
```
