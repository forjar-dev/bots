# References

Facts and pointers that the code itself does not explain.

## Blood `0.0.30`
- Pinned in `workspace.blood`; `./scripts/install-blood.sh` installs it. Blood is pre-alpha:
  upgrade deliberately (`blood rewrite --to X.Y.Z`, `blood guide upgrading`).
- Agent skill and guides: `~/.blood/default/share/skill/SKILL.md`, `blood guide list`,
  `blood pkg search <keyword>`, `blood map --sig 'std.*'`.
- Toolchain platforms: macOS 15+ on Apple silicon with Apple Clang 17+ (Command Line Tools 16.3+);
  Linux with glibc 2.27+, Clang 16+ on x86-64 (AVX2) and Clang 18+ on arm64. The released Linux
  binaries are built on Ubuntu 24.04 and need glibc 2.38+.

### Quirks the code works around
1. `std.sys.IoChild` exposes no `stdout` descriptor for `std.sys.Poll`. CLI spawning is isolated in
   `daemon/engines/process.blood` (FIFO plus `try_wait` heartbeat, 100 ms during an active turn),
   which also handles macOS `kqueue` going silent on FIFOs above 8 KiB.
2. Markdown, selection and the multiline composer live in `desktop/text/` because `ui.TextField` is
   single-line and `v.editor` had no turnkey keyboard handling in `0.0.28`. `0.0.29` reworked
   `View.editor` input routing; whether it can replace `desktop/text/` has not been evaluated.
3. There is no WebView package and `objc` is workspace-only: no embedded browser.
4. `std.crypto`, `tls`, `http.tls` and `jwt` are unaudited: remote machines go through SSH, with no
   custom TLS. `std.crypto.sha256` is used only for content hashes.

## Lessons behind the invariants
- Persist intent before spawning a process or answering an approval.
- Identify a process by `(pid, proc_started_at, cmdline)`, never a bare PID.
- Wake the parent bot once per worker batch, not once per worker.
- Stop idle CLIs: each one holds 130–150 MB of memory.
- Inspect worktrees before closing a ticket and require a matching `seen` hash to discard.
- `PrWatch` keeps separate cursors so that sharing your `gh` account does not loop on itself.
- Status updates never wake a bot; questions, approvals and finished batches do.
