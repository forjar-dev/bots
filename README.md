# Forjar Bots

A native macOS app and a headless daemon for running AI bots that work with your coding CLIs
(Claude Code, Codex, OpenCode, Cursor, Antigravity, Copilot), on your Mac and on machines you reach
over SSH. Bots keep chats, tickets, Git-worktree workers and scheduled automations, and keep working
when the app is closed. Written in [Blood](https://blood-lang.org).

Pre-users. The current version is in [`VERSION`](VERSION).

Licensed under the [MIT License](LICENSE).

## Platforms

| | macOS (Apple silicon, 15+) | Linux x86-64 | Linux arm64 |
|---|---|---|---|
| Desktop app (`forjar-bots`) | yes | no | no |
| Daemon and CLI (`forjar-botsd`) | yes | yes | yes |

There is no Linux or Windows desktop app. Linux machines run the daemon and are driven from the
Mac over SSH. Linux x86-64 needs AVX2. The released Linux
binaries need glibc 2.38+ (Ubuntu 24.04+, Debian 13+), because they are built on Ubuntu 24.04.

## Architecture

```mermaid
flowchart LR
    app["forjar-bots<br/>macOS app"]
    local["forjar-botsd<br/>this Mac"]
    remote["forjar-botsd<br/>Linux / macOS"]
    app -- Unix socket --> local
    app -- Unix socket over SSH --> remote
    local --> engines1["coding CLIs · git · gh"]
    remote --> engines2["coding CLIs · git · gh"]
    local --- db1[("SQLite")]
    remote --- db2[("SQLite")]
```

Each daemon is the only authority for its machine. Details in
[`docs/architecture.md`](docs/architecture.md).

**Permissions.** Bots are `Full` by default: they run commands and edit files without asking, with
your user account. `Ask` makes them wait for your approval. Neither is a sandbox, and the local
socket does not authenticate callers: read the
[trust model](docs/architecture.md#4-trust-model) first.

## Quickstart

Needs: Xcode Command Line Tools 16.3+ (macOS) or Clang (Linux: 16+ on x86-64, 18+ on arm64), `git`, Python 3, and at least
one of the coding CLIs above. `gh` for pull requests. Tests also use `sqlite3`.

```sh
./scripts/install-blood.sh               # Blood 0.0.30, pinned in workspace.blood
export PATH="$HOME/.blood/bin:$PATH"

mkdir -p out
blood build daemon.main -o out/forjar-botsd
blood build desktop.main -o out/forjar-bots    # macOS only
./out/forjar-bots                              # starts the local daemon if needed

./scripts/check                                # full macOS gate
./scripts/check --daemon-only                  # Linux, or daemon work only
```

To install the app bundle: `./scripts/package-macos.sh`, then copy `out/Forjar Bots.app` to
`/Applications`.

Building and checking need only the Command Line Tools. Packaging the `.app` asset catalog (the
light and dark app icon) requires Xcode, because `actool` ships only with it. Without Xcode the
bundle is built with the plain `.icns` icon, and `--release-archives` stops with an error.

## Scripts

| Script | What it does |
|---|---|
| `scripts/install-blood.sh` | Installs the pinned Blood toolchain; exits at once if present |
| `scripts/check` | Full macOS gate. `--quick`, `--daemon-only`, `--drift-only` |
| `scripts/package-macos.sh` | Builds and signs the `.app`. `--release-archives` adds DMG, ZIP, daemon tarball and checksums in `out/release/` |
| `scripts/package-linux.sh` | On Linux, daemon tarball and checksum; on macOS, Docker build or cross-target check |
| `scripts/build-linux.sh` | `package-linux.sh --target x86_64`, kept for existing callers |
| `scripts/smoke-daemon.sh` | Starts a built daemon on a throwaway home, pings it and shuts it down |

## macOS signing and Gatekeeper

Release builds (the `.app`, also inside the `.dmg` and `.zip`) are ad-hoc signed by default and not
notarized; no Apple Developer ID is required to build them. macOS Gatekeeper therefore blocks the
first launch of a downloaded copy. After copying the app to `/Applications`, remove the quarantine
attribute:

```sh
xattr -dr com.apple.quarantine "/Applications/Forjar Bots.app"
```

Or try to open the app once, then choose **Open Anyway** in System Settings → Privacy & Security.
On macOS 15 and later, Right-click → Open no longer bypasses Gatekeeper.

Developer ID signing and notarization are optional and already wired into
`scripts/package-macos.sh`: set `APPLE_SIGN_IDENTITY` and `APPLE_NOTARY_PROFILE` (or
`APPLE_NOTARY_KEY`, `APPLE_NOTARY_KEY_ID`, `APPLE_NOTARY_ISSUER`).

## CI and releases

- **CI** (`.github/workflows/ci.yml`): script lint and doc drift, `--daemon-only` on Ubuntu, and the
  full gate on macOS.
- **Release** (`.github/workflows/release.yml`):
  1. Set `VERSION`, add the matching `## [x.y.z]` section to `CHANGELOG.md`, commit.
  2. Optionally run the workflow by hand (dry run: builds the archives, publishes nothing).
  3. Push the tag `vX.Y.Z`. It must equal `VERSION`. The gates run (macOS, Linux x86-64 and arm64), then the GitHub Release is
     created with the macOS and Linux archives and `SHA256SUMS.txt`.

## Documentation

| File | Contents |
|---|---|
| [`GLOSSARY.md`](GLOSSARY.md) | Canonical terms |
| [`docs/architecture.md`](docs/architecture.md) | Topology, protocol, trust model, execution, storage |
| [`docs/ui-spec.md`](docs/ui-spec.md) | Screens, tokens, shortcuts |
| [`docs/brand-book.md`](docs/brand-book.md) | Visual components |
| [`docs/references.md`](docs/references.md) | Blood quirks and design lessons |
| [`CHANGELOG.md`](CHANGELOG.md) | Releases |
| [`AGENTS.md`](AGENTS.md) | Working rules for contributors and agents |
