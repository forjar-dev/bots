# Forjar Bots

## Project profile
- Stage: pre-users
- Architecture: modular
- Data: persistent (`~/.forjar-bots/data.db` holds the owner's real work)
- High risk: permissions, execution, deletion, migrations, recovery
- Verify: `./scripts/check`
- CI: `.github/workflows/ci.yml` (releases: `.github/workflows/release.yml`)
- Run: `./out/forjar-bots` · ready when the macOS window opens and completes `hello`/`welcome` against the local `forjar-botsd`
- Observe: `~/.forjar-bots/daemon.log` and the `event_log` table of `~/.forjar-bots/data.db`
- Decisions: owners of product, permissions and data deletion → the owner · ask in chat · agents publish nothing (local `main` commits; push, tags and releases are the owner's)
- PR Artifacts: inline (no PRs while pre-users)
- Domain docs: `GLOSSARY.md`, `docs/architecture.md`, `docs/ui-spec.md`

## Product rules
- **`Full` is the default permission and blocks nothing.** Never add a prompt, confirmation or
  restriction to `Full`. The only owner gates that apply to it are the ones listed in
  `docs/architecture.md` (Trust model); adding one is the owner's decision.
- Persist intent in SQLite **before** any external side effect (spawning a CLI, answering an
  approval, deleting a worktree, merging).

## Commands
- `./scripts/install-blood.sh` — Blood `0.0.29` (pinned in `workspace.blood`).
- `export PATH="$HOME/.blood/bin:$PATH"` before any `blood` command.
- `./scripts/check --quick` — inner loop: boundaries, doc drift, types, cached tests, lint.
- `./scripts/check --daemon-only` — headless gate for `protocol` + `daemon` (macOS or Linux).
- `./scripts/check` — full macOS gate: uncached tests, builds, lint, dead code, live daemon smoke.
- `./scripts/package-macos.sh [--skip-check] [--release-archives]` — the `.app` and its archives.
- `./scripts/package-linux.sh` — Linux daemon archive (on Linux) or cross-target check (on macOS).
- Before writing a helper: `blood guide <topic>`, `blood map --sig 'std.*'`, `blood pkg search <kw>`.

## Architecture
- One Blood workspace, two binaries: `forjar-botsd` (no `ui*`; macOS and Linux) and `forjar-bots`
  (macOS desktop). `protocol/` is pure (`caps: []`) and shared.
- Each module under `daemon/` owns its internals, tables and named errors; siblings use only its
  public items. 17 tables, listed in `docs/architecture.md`.
- Blood `service` + `layer` provide ports and test doubles; add no hexagonal wrappers.
- `desktop/` is a thin client: no business rules in the UI, state split in slices.
- A schema, catalog or version change updates the docs in the same commit (`./scripts/check`
  enforces tables, RPCs, events, errors and `VERSION`).

## Working
- Follow the `forjar-*` skills. Work on `main` with Conventional Commits.
- The `forjar-*` skills in `.agents/skills/` (linked from `.claude/skills/`) are a copy: do not edit them here; change them in `forjar-dev/skills`.
- **Tests:** place each one by the [Test Pyramid](docs/architecture.md#9-test-pyramid).
- **One owner of verification:** workers run only the targeted tests for what they touch
  (`blood test -k <text>`); the coordinator runs `./scripts/check` once at the end. One heavy
  process at a time.
- **Change size:** aim for 5–15 files per change. Split anything larger.
- **Blind review by risk:** any change touching permissions, execution, deletion, migrations or
  recovery gets an independent review of the diff and contracts before it is committed, whatever
  its phase. Low-risk changes (docs, copy, styling) do not.
- Always close every process started by a test or a check. Never touch the installed app or
  `~/.forjar-bots/`.
