# Changelog

Notable changes to Forjar Bots. The top release heading matches `VERSION`
(checked by `./scripts/check`).

## [0.1.0]

First release: a macOS desktop app plus a headless daemon for macOS and Linux.

### Apps and machines
- Native macOS app (`Forjar Bots.app`, Apple silicon, macOS 15+) with the daemon bundled inside.
- `forjar-botsd`: headless daemon and CLI for macOS and Linux. It owns its bots, processes and
  SQLite database, and keeps working when the app is closed.
- Several machines in one window over SSH Unix-socket forwarding, with deploy of the Linux daemon
  from the app.
- Engines: Claude Code, Codex, and OpenCode, Cursor, Antigravity and Copilot over ACP.

### Bots, tickets and workers
- Bots with Home and secondary chats, a 5-column Board, Workers in their own Git worktrees,
  pull request proof and merge, and owner terminals.
- Permissions `Full` (default) and `Ask`, with approvals that only accept what the owner read.
- Worker profiles, and blind review verified against a base and subject commit.
- Optional ticket stages and team templates.

### Learning and automations
- Reviewable, reversible knowledge changes: Reflect, Meditate and Ruminate, plus bot memory writes.
- Automations (`OnceAt`, `Cron`, `PrWatch`) with run history and `Failed · 7 days`.

### Safety
- Intent persisted before side effects, durable deliveries, startup recovery, stop-then-recheck
  worktree deletion, daily and pre-migration database backups.
- Component Storybook for the desktop UI.

### Install notes
- The macOS build is ad-hoc signed and not notarized: macOS blocks it on first launch until you
  allow it in System Settings → Privacy & Security.
- The released Linux daemon needs glibc 2.38+ (Ubuntu 24.04+, Debian 13+), on x86-64 with AVX2 or on
  arm64. There is no Linux desktop app.
- `Full` bots run commands with your user account. The local socket does not authenticate callers.
  See `docs/architecture.md` (Trust model).
