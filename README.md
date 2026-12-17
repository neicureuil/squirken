<p align="center">
  <img src="assets/icon/squirken-128.png" width="96" alt="Squirken logo">
</p>

<h1 align="center">Squirken</h1>

<p align="center">
  <strong>A fast, graph-first Git client for macOS, Linux and Windows.</strong><br>
  A Rust core on libgit2, a Flutter interface, no Electron.
</p>

<p align="center">
  <img src="docs/squirken-preview.gif" width="720" alt="Squirken in action: the commit graph, side-by-side diffs, the workspace overview and the command palette">
</p>

---

## Why Squirken

- **The graph comes first.** Every branch, merge and your changes in progress are
  drawn as one painted commit graph, with lane colors, ref pills and
  bezier merges. It pages in as you scroll, so huge histories open instantly.
- **Everything in one window.** Branches on the left, the graph in the middle,
  the selected commit (or your working tree and the commit composer) on the right.
- **Diffs you can read.** Side-by-side or unified, tinted per line,
  syntax-highlighted. Stage, unstage or discard a whole hunk in one click, or
  edit an unstaged file in place.
- **All your repositories at a glance.** Workspaces group repos. The overview
  shows each one's branch, ahead/behind and local changes, with
  *Fetch all* / *Pull all* run in parallel.
- **Keyboard-driven.** `⌘K` (`Ctrl+K`) opens a command palette for every
  command, branch and repository.
- **Native and private.** Secrets go only to the OS keychain. SSH through
  ssh-agent or key files, HTTPS through your git credential helper.

## Features

| Area | What works |
|------|------------|
| **Workspaces** | Named groups of repos, overview with branch / sync / local changes per repo, Fetch all / Pull all, side-by-side view of every repo's changes, add · scan a folder · clone |
| **Graph** | All-refs lane layout painted per 64-row tile, ring dots, ref pills, optional author / date / SHA columns, "Load more" pagination |
| **Branches & tags** | Local / remote with ahead·behind, checkout (with auto-stash when blocked), create, delete, tags, stashes |
| **Remotes** | Fetch / Pull / Push with streamed progress, force-push on rejection, SSH & HTTPS auth |
| **Working tree** | One checkbox list of changes (staged, partly staged, unstaged), stage · unstage · discard |
| **Diffs** | Side-by-side or unified, per-hunk stage / unstage / discard, in-place editing |
| **History ops** | Merge, interactive rebase, cherry-pick, revert, stash — on a conflict, cancel or stop to resolve it in the conflict view |
| **Commit** | Composer, amend, git-config or per-workspace identity, commit details (author, parents, files +/−) |
| **Hosting accounts** | Several GitHub accounts plus Gitea / Forgejo / Codeberg servers and Azure DevOps organizations. Browse and search their repos, clone with progress |
| **Pull requests** | The open repository's pull requests on its account (GitHub, Gitea, Azure DevOps): list open / closed, detail with checks, reviews, conversation, commits and file diffs; create, merge (merge · squash · rebase), close, review, comment, check out |
| **Polish** | Light & dark themes, English & French, file watcher (outside changes show up live), toasts, reduced-motion support |

Not yet: OAuth device flow, GitLab / Bitbucket, issues, commit signing.

## Install

Prebuilt binaries are published on the
[releases page](https://github.com/neicureuil/squirken/releases) for **macOS (Apple Silicon)**,
**Windows (x64 and Arm64)** and **Linux (x64)**. On an Intel Mac or Arm64 Linux machine,
[build it from source](#build-from-source).

**macOS, with Homebrew** (the cask lives in this repository):

```bash
brew tap neicureuil/squirken https://github.com/neicureuil/squirken
```

```bash
brew install --cask squirken
```

`brew upgrade --cask squirken` then follows the releases. The app is signed ad hoc, not notarized; the cask clears
the quarantine flag so macOS lets it open. If you install the zip by hand instead, clear it yourself once:

```bash
xattr -dr com.apple.quarantine /Applications/Squirken.app
```

**Windows**: unzip `Squirken-<version>-windows-x64.zip` (`windows-arm64` on an Arm machine) anywhere and run
`squirken.exe` (keep the files next to it). The executable isn't signed, so SmartScreen may ask you to confirm the
first launch.

**Linux**: unzip `Squirken-<version>-linux-x64.zip` anywhere and run `squirken/squirken` (keep the files next to it).
It needs GTK 3 and glibc 2.39 or later (Ubuntu 24.04, Debian 13, Fedora 40…).

### Where your data lives

| What | Where |
|------|-------|
| Settings (workspaces, recent repos, identity, hosting accounts) | `~/Library/Application Support/fr.neicureuil.squirken/` (macOS) · `~/.config/squirken/` (Linux) · `%APPDATA%\neicureuil\squirken\config\` (Windows) |
| Tokens, SSH passphrase, remembered HTTPS credentials | The OS keychain only, under `fr.neicureuil.squirken.*` |

Set `SQUIRKEN_CONFIG_DIR` to point the app at another settings directory. Squirken sends nothing anywhere except
to your git remotes and the hosting accounts you add.

## Build from source

Requirements: a recent stable **Rust** toolchain and **Flutter 3.50** (pinned in
`apps/flutter/.fvmrc`; with [fvm](https://fvm.app), `fvm use` picks it up).

```bash
git clone https://github.com/neicureuil/squirken.git
```

```bash
cd squirken/apps/flutter && flutter run -d macos     # or -d linux / -d windows
```

The Rust library is built automatically by a Dart native-assets build hook
(`apps/flutter/hook/build.dart`) on `flutter run`, `flutter build` and
`flutter test`. Its toolchain is pinned in `crates/squirken-frb/rust-toolchain.toml`,
and rustup fetches it on first build.

```bash
flutter build macos         # release build (linux / windows likewise)
```

Platform notes:

- **macOS**: Apple Silicon only. Plugins come through Swift Package Manager (no CocoaPods).
- **Linux**: the usual Flutter desktop deps (`clang cmake ninja-build pkg-config libgtk-3-dev`)
  plus `perl` and `make` (OpenSSL is vendored). The keychain is the Secret Service
  (GNOME Keyring / KWallet).
- **Windows**: Visual Studio with the C++ workload. libgit2 uses WinHTTP, and the
  keychain is the Windows Credential Manager.

## Development

From the repository root:

```bash
cargo test --workspace                 # core (git layer + controller) and the driver
cargo clippy --workspace --all-targets # kept at zero warnings
```

From `apps/flutter`:

```bash
flutter analyze                        # kept at zero issues
flutter test                           # graph layout, core text, every string translated
flutter test integration_test -d macos # smoke test in the real app
PERF_REPO=/path/to/big/repo flutter test integration_test/perf_test.dart -d macos   # memory / timing profile
```

- After changing the bridged API (`crates/squirken-frb/src/api.rs` or the records in
  `crates/squirken-ffi`), regenerate the Dart side:
  `cd apps/flutter && flutter_rust_bridge_codegen generate` (FRB 2.13.0).
- Every UI string goes through `tr('<English text>')`. French lives in
  `apps/flutter/lib/l10n/fr_strings.dart` and `fr_extra_*.dart`, and `flutter test`
  fails on a key without a translation.

### Releasing

Run the **Release** workflow with a version: it tags, builds the macOS, Windows and Linux zips and leaves a
draft release. Publishing that draft runs the **Homebrew cask** workflow, which points `Casks/squirken.rb` at the new
zip (version and SHA-256) through a merged pull request.

## Contributing

Bug reports and pull requests are welcome. Before opening a PR, make sure `cargo test`, `cargo clippy`,
`flutter analyze` and `flutter test` pass, and that any new UI string has its French translation.

## License

Squirken is free software, released under the [GNU General Public License v3.0](LICENSE).
