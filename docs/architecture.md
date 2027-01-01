# Forjar Bots — Architecture

How the shipped code works (version in [`VERSION`](../VERSION), Blood `0.0.30`, protocol `1`). Terms are defined in
`GLOSSARY.md`; screens in `docs/ui-spec.md`. `./scripts/check` fails when the catalogs or the
table list here drift from `protocol/catalog.blood` or `daemon/storage/schema.sql`.

---

## 1. Topology

```text
┌──────────────────────────────────────────────────────────────┐
│ forjar-bots — macOS app (ui, ui.app, ui.desktop, ui.terminal)│
│ thin client: one connection per Machine, local read cache    │
└──────────────┬───────────────────────────────┬───────────────┘
               │ Unix socket                   │ Unix socket forwarded by ssh -N -L
               ▼                               ▼
┌───────────────────────────┐   ┌──────────────────────────────┐
│ forjar-botsd (this Mac)   │   │ forjar-botsd (Linux/macOS VM)│
│ bots · tickets · workers  │   │ same binary                  │
│ engines · PTYs · wakes    │   │                              │
│ SQLite (WAL)              │   │ SQLite (WAL)                 │
└──────────┬────────────────┘   └──────────────┬───────────────┘
           ▼                                   ▼
   claude · codex · ACP CLIs · git · gh  (child processes)
```

- **One authority per machine.** Each daemon owns its bots, home folders, worktrees, child
  processes and database. There is no distributed state; the app routes each command to the
  owning machine.
- **Closing the app does not stop work.** Engines, workers, terminals and wakes live in the daemon.
- **State directory:** `~/.forjar-bots/` (`FORJAR_HOME`), socket `daemon.sock` (`FORJAR_SOCK`).
  Worktrees live under `<home>/worktrees`; a worker without a repository gets a scratch directory.

### Targets

| Binary | macOS (Apple silicon, 15+) | Linux (x86-64, arm64) |
|---|---|---|
| `forjar-botsd` (daemon + CLI) | yes | yes |
| `forjar-bots` (desktop) | yes | **no** |

The released desktop is macOS-only: no Linux desktop build is tested in CI or shipped. It can
be built from source on Linux, where Blood's `ui.desktop` answers `Unsupported`, so the app uses
the system's programs instead: `xdg-open` for links and `zenity` for choosing folders and files
(polled every 100 ms while a dialog is open, and for up to 10 s after a link so a failing opener
is reported). There are no desktop notifications there. A new
terminal asks for the machine user's `$SHELL` (`/bin/zsh` on a Mac).

### Remote machines
The app opens `ssh -N -T` with `BatchMode=yes`, `ExitOnForwardFailure=yes`,
`ServerAliveInterval=15`, `ServerAliveCountMax=3` and `-L local.sock:remote.sock`. The remote path
is absolute (the remote `$HOME` is resolved over ssh first). No port is opened and no custom TLS is
used (Blood marks its TLS and crypto as unaudited). `desktop/hosts/` keeps the transport
(`HostTransport`: `Local` or `Ssh`) out of `state/` and `views/`.

Deploying the Linux daemon from the app copies `out/forjar-botsd-linux` with `scp` and runs
`systemctl --user restart forjar-botsd`. The unit is written by `forjar-botsd install-systemd`,
which does not enable it.

---

## 2. Modules and boundaries

```text
protocol/   pure wire types and catalog (caps: [], no dependencies)
daemon/     headless; no ui* dependency
  storage/    database, schema, event_log, backups, startup recovery
  bots/ chats/ tickets/ workers/ approvals/ wakes/ terminals/
  skills/     skills, connectors, secrets, knowledge changes and reviews
  engines/    claude, codex, acp drivers; process isolation
  server/     single-threaded socket loop and RPC dispatch
  cli/        CLI commands, stdio MCP bridge, systemd unit
desktop/    macOS app: hosts/ state/ views/ text/ theme/
```

`./scripts/check` enforces: `protocol/` stays pure; `daemon/` never references `ui*` or `desktop`;
feature modules do not query tables another module owns; `tickets` and `wakes` do not import each
other; RPC failures use named `protocol.ERR_*` codes; no macOS-only `stat -f`; capped UTF-8 slices
use `floor_char_boundary`; desktop views use theme tokens. `storage/` is the exception to table
ownership: startup recovery writes `blocks`, `workers` and `approvals` directly.

Cross-compiling is checked with `./scripts/package-linux.sh`.

---

## 3. Wire protocol

Shared by the desktop, the CLI and `forjar-botsd mcp` over the Unix socket.

```text
[kind: u8][len: u32 little-endian][payload]
```

| `kind` | Payload |
|---|---|
| `1` control | UTF-8 JSON: `RpcRequest`, `RpcResponse` or `EventEnvelope` |
| `2` terminal bytes | 16-byte terminal id + raw PTY bytes |
| `3` | reserved for a future browser view |

Frames are at most 16 MiB; an oversized or unknown frame fails closed. A client that falls more
than 64 MiB behind is dropped.

**Handshake.** `system.hello` (`protocol_version`, `client_id`, `since_seq`) returns a `Welcome`
(`protocol_version`, `daemon_version`, `machine_name`, `detected_clis`, `current_seq`). The daemon
then sends a `Snapshot` when `since_seq` is 0, ahead of the daemon, or older than the retained
`event_log`; otherwise it replays the missed events. A client that has not said hello gets no
broadcasts and cannot send terminal bytes.

DTOs live in `protocol/dto_system.blood`, `dto_bots.blood`, `dto_board.blood`,
`dto_wakes.blood` and `dto_factory.blood`.

### RPC methods

| Area | Methods |
|---|---|
| System | `system.hello` `system.ping` `system.shutdown` `system.snapshot` `machine.info` `engine.catalog` |
| Bots | `bot.create` `bot.list` `bot.get` `bot.update` `bot.pause` `bot.resume` `bot.delete` `bot.delete_check` `bot.memory.read` `bot.memory.write` `bot.message` |
| Chats | `chat.create` `chat.list` `chat.rename` `chat.delete` `chat.blocks` `chat.send` `chat.interrupt` |
| Approvals | `approval.list` `approval.resolve` `inbox.list` |
| Tickets | `ticket.create` `ticket.list` `ticket.get` `ticket.update` `ticket.comment` `ticket.link_pr` `ticket.pending` `ticket.close` `ticket.reopen` `ticket.start` `ticket.transfer` `ticket.pr_proof` `ticket.pr_merge` |
| Stages | `ticket.stages.set` `ticket.stage.update` `ticket.stage.retry` |
| Workers | `worker.launch` `worker.list` `worker.get` `worker.send` `worker.stop` `worker.archive` `worker.retry` `worker.changes` |
| Worker profiles | `worker_profile.list` `worker_profile.create` `worker_profile.update` `worker_profile.delete` |
| Team templates | `team_template.list` `team_template.preview` `team_template.apply` |
| Wakes | `wake.create` `wake.list` `wake.update` `wake.toggle` `wake.run_now` `wake.delete` `wake.runs.list` |
| Knowledge | `knowledge.review.run` `knowledge.change.list` `knowledge.change.get` `knowledge.change.revert` |
| Terminals | `terminal.open` `terminal.list` `terminal.resize` `terminal.close` `terminal.attach` |
| Skills, connectors, secrets | `skills.list` `skills.discover_mac` `skills.import` `skills.approve` `skills.reject` `skills.remove` `connectors.list` `connectors.discover_mac` `connectors.add` `connectors.remove` `secrets.set` `secrets.delete` |

### Events

Persisted in `event_log` except the two marked ephemeral. The `team_template` events also work as
idempotency markers, so they last as long as the log retention.

| Area | Events |
|---|---|
| Bots | `forjar.bots.bot.created` `forjar.bots.bot.updated` `forjar.bots.bot.deleted` `forjar.bots.team_template.applying` `forjar.bots.team_template.applied` |
| Chats | `forjar.chats.chat.created` `forjar.chats.chat.renamed` `forjar.chats.chat.deleted` `forjar.chats.block.appended` `forjar.chats.delta.emitted` (ephemeral) |
| Approvals | `forjar.approvals.approval.requested` `forjar.approvals.approval.resolved` |
| Tickets | `forjar.tickets.ticket.created` `forjar.tickets.ticket.updated` `forjar.tickets.ticket.commented` `forjar.tickets.ticket.pr_linked` `forjar.tickets.ticket.closed` `forjar.tickets.ticket.reopened` `forjar.tickets.ticket.transferred` `forjar.tickets.stages.configured` `forjar.tickets.stage.updated` |
| Workers | `forjar.workers.worker.started` `forjar.workers.worker.updated` `forjar.workers.worker.progressed` (ephemeral) `forjar.workers.worker.completed` `forjar.workers.worker.failed` `forjar.workers.worker.stopped` `forjar.workers.worker.slept` `forjar.workers.worker.archived` `forjar.workers.batch.completed` `forjar.workers.profile.created` `forjar.workers.profile.updated` `forjar.workers.profile.deleted` |
| Wakes | `forjar.wakes.wake.created` `forjar.wakes.wake.updated` `forjar.wakes.wake.fired` `forjar.wakes.wake.deleted` `forjar.wakes.run.updated` |
| Knowledge | `forjar.knowledge.diff.proposed` `forjar.knowledge.diff.applied` `forjar.knowledge.diff.reverted` `forjar.knowledge.diff.rejected` `forjar.knowledge.diff.conflicted` `forjar.knowledge.diff.failed` |
| Terminals | `forjar.terminals.terminal.opened` `forjar.terminals.terminal.exited` `forjar.terminals.terminal.closed` |

Two approval kinds are named in the catalog: `knowledge_diff` and `bot_message`.

### Named errors (`error_code`)

| Area | Errors |
|---|---|
| Protocol and storage | `InvalidFrameError` `ProtocolVersionMismatchError` `UnknownMethodError` `InvalidEncodingError` `IoError` `DatabaseError` |
| Bots and chats | `BotAlreadyExistsError` `BotNotFoundError` `BotHasOpenWorkError` `CannotDeleteLastBotWithOpenTicketsError` `InvalidBotInputError` `ChatAlreadyExistsError` `ChatNotFoundError` `CannotDeleteHomeChatError` `InvalidChatInputError` `InvalidMemoryPathError` `MemoryConflictError` |
| Approvals | `ApprovalNotFoundError` `ApprovalAlreadyResolvedError` `InvalidApprovalDecisionError` `LaunchScopeConflictError` |
| Tickets | `TicketAlreadyExistsError` `TicketNotFoundError` `TicketHasActiveWorkersError` `TicketDirtyWorktreeMismatchError` `PrMergeUncertainError` `InvalidTicketInputError` `TicketStageNotFoundError` `TicketStageConflictError` |
| Workers and profiles | `WorkerAlreadyExistsError` `WorkerNotFoundError` `WorkerLimitReachedError` `InvalidWorkerInputError` `WorkerProfileAlreadyExistsError` `WorkerProfileNotFoundError` `WorkerProfileConflictError` `WorkerProfileIncompatibleError` |
| Wakes | `WakeAlreadyExistsError` `WakeNotFoundError` `InvalidWakeInputError` |
| Terminals | `TerminalAlreadyExistsError` `TerminalNotFoundError` `TerminalLimitReachedError` `InvalidTerminalInputError` |
| Skills and secrets | `SkillNotFoundError` `InvalidSkillInputError` `SkillContentConflictError` `InvalidConnectorInputError` `InvalidSecretKeyError` `InvalidSecretValueError` `SecretSymlinkError` |
| Templates and knowledge | `TeamTemplateNotFoundError` `TeamTemplateConflictError` `KnowledgeChangeNotFoundError` `KnowledgeChangeConflictError` |

### CLI and MCP
`forjar-botsd`: `version`, `serve`, `ping`, `shutdown`, `bots`, `say`, `tickets`, `workers`,
`inbox`, `mcp`, `install-systemd`, `help`.

`mcp` is a stdio bridge. `FORJAR_ROLE=bot` exposes 21 tools; the default `worker` role exposes
`ticket.get`, `ticket.comment` and `ticket.link_pr`, limited to its own ticket. The bridge forces
the actor and authorship of each call.

---

## 4. Trust model

### The boundary is your user account
- The socket is mode `0600` in `0700` directories, and **it does not authenticate the caller**. Any
  process running as your user can resolve approvals, set a bot to `Full`, or write memory as the
  owner.
- "Owner only" methods (`knowledge.review.run`, `knowledge.change.revert`, …) are left out of the
  MCP tool list; the daemon does not reject them by caller.
- A `Full` engine has a shell with your account. It can read Git history, other worktrees and
  `~/.forjar-bots/`, edit files the gates below protect, and call the socket directly. Permissions,
  gates and blind review are not a sandbox.

### `Full` (default)
New bots are `Full`, and `Full` blocks no tool, file or `gh` command: engine permission requests are
allowed automatically, and worker launches, `pr_merge`, wakes and `bot.message` need no approval.
Engines get their widest mode (Codex `never` + `danger-full-access`, `agy
--dangerously-skip-permissions`, `copilot --allow-all`).

Through Forjar's own tools the owner is still asked for:
- engine questions;
- any `SOUL.md` write;
- every `Ruminate` change to a skill;
- approving an imported skill;
- skipping a ticket stage.

### `Ask`
The daemon holds these until the owner approves: worker launches, wakes, `pr_merge`, memory writes,
and `bot.message` `question`/`handoff` sent to a `Full` bot (`status` is never gated). What the
engine may do by itself depends on the engine:

| Engine | In `Ask` |
|---|---|
| Claude Code | permission prompts come through `--permission-prompt-tool stdio`; no `--permission-mode` is set, so your own Claude Code allow rules still apply |
| Codex | `untrusted` approvals, `workspace-write` sandbox |
| OpenCode | `OPENCODE_DISABLE_PROJECT_CONFIG=1` plus a permission policy that asks for side effects and pins the `build` agent |
| Other ACP CLIs | the CLI's own permission requests; no extra restriction is set |

Known gap: `worker.send` (an MCP tool of bots) and `worker.retry` have no approval gate.

On ACP, the owner's "Allow once" never selects an `allow_always` option. The automatic `Full`
answer prefers `allow_once` and falls back to `allow_always`. Moving a bot from `Full` to `Ask`
restarts its engines and drops those sessions.

A worker gets the stricter of its bot's permission and its profile's. Profiles default to `Ask`.

### Approvals
- One row per request, shown in Inbox, chat and ticket. The decision is stored before the engine
  is told, and only the update that changes the pending row delivers it.
- An approval accepts only what the owner read: a worker launch freezes the profile revision and
  digest, permission, engine, model, effort, stage and review commits (`LaunchScopeConflictError`
  if they changed); a truncated diff must be loaded in full; a pending `SKILL.md` is approved
  against its content hash (`SkillContentConflictError`).
- The desktop keeps "Allow" disabled for 500 ms and until long content has been expanded.

---

## 5. Execution and durability

Intent is committed to SQLite before every external side effect.

### Engines

| Id | Protocol |
|---|---|
| `claude` | `claude -p` with `stream-json` input and output |
| `codex` | `codex app-server` (JSON-RPC) |
| `opencode`, `cursor-agent`, `agy` | ACP (`acp`) |
| `copilot` | ACP (`--acp`) |

A missing CLI is an error; there is no silent fallback to another engine. The daemon resolves the
`PATH` of your login shell so CLIs installed there are found.

### Deliveries
Messages to engines are rows in `pending_deliveries`: `pending` → `in_flight` → `delivered`,
`uncertain` or `failed`.
- A turn refused by a rate limit returns to `pending` until the reset (10 minutes if unknown, at
  most 8 days).
- At startup `in_flight` becomes `uncertain`, which is never retried automatically.
- Retries back off 10 s, 20 s, 40 s… up to 10 minutes. A paused bot's deliveries wait for resume.

### Workers
- Each runs in its own Git worktree. Workers launched in one turn share a batch and wake the bot
  once, when all have finished.
- Limits: 6 running per chat, 12 per machine.
- The CLI child stops at the end of each turn; `done` workers become `sleeping` after 10 minutes,
  and messaging one resumes it. Idle chat engines are evicted after 10 minutes.
- A process is identified by `(pid, proc_started_at, cmdline)`, never by PID alone.

### Factory
- **Worker profiles** are per bot, revisioned, and copied onto each worker they launch.
- **Blind review:** `worker.launch` takes `review_target` (`source_worker_id`, `base_sha`,
  `subject_sha`). The daemon checks that the source worker shares bot, ticket and repository, that
  base is an ancestor of subject and differs from it, and that subject is reachable from the source
  branch or worktree. The reviewer gets a worktree at `subject_sha`, a fresh context
  (`context_mode = 'blind_review'`: rules, range and brief, plus its profile's prompt and skills)
  and a filtered `ticket.get`.
- **Ticket stages** are optional (at most 16), updated with an expected revision, never change the
  ticket status, and only the owner skips one.
- **Team templates** are embedded: `builder-reviewer`, `solo-builder`, `full-factory`. Applying one
  creates a new bot and is idempotent by `request_id`.

### Deleting worktrees (`ticket.close` with `delete_worktrees`)
1. Refused while an owner terminal is open inside a worktree.
2. Every worktree is checked against the `seen` hash the owner confirmed (`ticket.pending`); an
   unreadable one can never be discarded.
3. Workers are stopped and their process groups confirmed gone.
4. All worktrees are checked again before the first removal, and each once more before its own.
5. Submodules with commits, branches or stashes that are not on a remote abort the removal, even
   if confirmed. `--force` is passed only for confirmed uncommitted changes, or for clean,
   fully pushed submodules.

Each removal is recorded on the ticket. If one fails, the ticket stays open and close can be
retried.

### Merging a pull request
`ticket.pr_merge` commits `ticket_prs.merge_state = 'merging'` before running `gh` (found on the
effective `PATH`), with `--match-head-commit` when a SHA is given. A lost answer is checked with
`gh pr view` and ends as `merged`, `failed` or `uncertain` (`PrMergeUncertainError`). The next
attempt asks GitHub first and does not merge while it cannot. Merging never closes the ticket.

### Wakes
- Kinds: `OnceAt`, `Cron` (UTC), `PrWatch`. In `Ask`, creating one needs approval.
- `PrWatch` polls `gh` with separate cursors for head, checks, reviews, comments and merge state.
  The bot's own head commit is ignored; its reviews and comments are filtered only when the wake
  sets `bot_actor_marker`. A detected sleep of the machine forces a sweep.
- Each firing is one `wake_runs` row, unique by `(wake_id, occurrence_key)`. `succeeded` means the
  prompt was delivered or queued, not that the turn worked. Paused bot → `skipped`; unknown
  delivery, or `running` across a restart → `uncertain`. Missed cron windows run once.
- "Failed · 7 days" counts `failed` runs only, computed by the daemon.

### Knowledge changes
- Every change to a bot's memory or skills made through Forjar is a `knowledge_changes` row:
  `proposed → authorized → applying → applied`, guarded by the base content hash. A target edited
  in between ends in `conflict` and is not overwritten; `revert` restores the `.base` snapshot
  under the same guard.
- Reviews are deterministic (no LLM): **Reflect** adds one learning from a closed ticket to
  `MEMORY.md`; **Meditate** removes repeated bullets and flags contradictions, keeping lines marked
  `DECISION` or `protected`; **Ruminate** adds advice to one approved `SKILL.md` after at least two
  failures with the same reason.
- Triggers: with "Automatic review" on and the bot not paused, Reflect runs when a ticket closes
  and Meditate once per UTC day. Ruminate runs only on request.
- `Ask` waits for a `knowledge_diff` approval. `Full` applies Reflect and Meditate and
  `bot.memory.write` to `MEMORY.md` directly; `SOUL.md` and Ruminate wait for the owner. That
  decision is stored with the change, so a later permission change applies nothing unapproved.
- An owner save from the app writes directly, with `expected_base_hash` (`MemoryConflictError`).
- **No document or diff enters `event_log`.** Snapshots live in the bot home at
  `memory/.snapshots/<change_id>.base|.proposed` (`0600`); events and approvals carry ids, hashes,
  sizes and reason, and clients read the diff with `knowledge.change.get`.

---

## 6. Storage

One SQLite database per machine, `~/.forjar-bots/data.db` (`journal_mode=WAL`,
`synchronous=FULL`, `foreign_keys=ON`). The schema is `daemon/storage/schema.sql`, evolved in place
while `Stage: pre-users`.

17 tables:

| Table | Holds | Keys and constraints |
|---|---|---|
| `bots` | identity, engine, permission, projects, home | `permission` defaults to `full` |
| `chats` | chats and engine session ids | → `bots` |
| `blocks` | append-only conversation | unique `(chat_id, seq)`, `(chat_id, block_id)` |
| `tickets` | board items | status `todo\|working\|waiting\|needs_you\|closed`; priority `none\|high\|medium\|low` |
| `ticket_prs` | linked pull requests and merge intent | unique `(ticket_id, repo, number)` |
| `ticket_comments` | history comments | → `tickets` |
| `workers` | worktree, process identity, profile snapshot, review commits | → `bots`, `chats`, `tickets` |
| `approvals` | permission requests and questions | `status`, `decision_json` |
| `wakes` | automations and cursors | → `bots` |
| `event_log` | replayable events | `seq` autoincrement |
| `pending_deliveries` | durable messages to engines | see Deliveries |
| `bot_turn_notes` | notes for the bot's next turn | → `bots`, `chats` |
| `worker_batches` | one wake per batch | `closed`, `summary_emitted` |
| `worker_profiles` | reusable worker roles | unique `(bot_id, name)`; `permission` `ask\|full` |
| `ticket_stages` | ordered optional steps | unique `(ticket_id, ordinal)` |
| `knowledge_changes` | proposed and applied knowledge edits | `status`, `review_kind` `reflect\|meditate\|ruminate` |
| `wake_runs` | one row per wake firing | unique `(wake_id, occurrence_key)` |

`event_log` keeps 10,000 rows; it is pruned by the daily maintenance, so only after 24 h of uptime.
`daemon.log` rotates at 2 MiB.

### Backups
- `data.db.bak`: rewritten at each startup and every 24 h.
- `data.db.pre-migrate.bak` (`0600`): copy taken before the schema is applied, at each startup.
  The previous one rotates to `.1` when the schema changes. While `data.db.migrating` exists (a
  migration did not finish) it is left untouched and the current data goes to `.latest`.

### Startup recovery
1. Refuse to start if another daemon answers on the socket.
2. Open the database, take the pre-migration copy, apply the schema.
3. Terminate surviving worker processes (validated identity), stop interrupted workers and notify
   their bots.
4. `streaming` blocks → `interrupted`; `in_flight` deliveries → `uncertain`.
5. Withdraw pending engine approvals; `wake_activation`, `pr_merge`, `worker_launch`,
   `knowledge_diff` and `bot_message` approvals survive.
6. Reconcile `applying` knowledge changes and apply `authorized` ones; `merging` merges and
   `running` wake runs → `uncertain`.
7. Back up, listen, write the PID file.

A storage error inside one RPC or background step is logged to `daemon.log`; the daemon keeps
running.

### Secrets
Connector configuration names keys (`{{secret:KEY}}` in a URL or command, or an env var name). The
only copy of a value is `~/.forjar-bots/secrets` (`0600`) on the machine where the bot lives, and it
is never written to `data.db`, `MEMORY.md` or Git. One value per name and machine: every bot there
reads it, and writing it again replaces it.

The desktop stores no value and never uses the OS credential store, on macOS or Linux:

- A value typed when adding a connector travels in `connectors.add` to the bot's machine; a value
  typed for a missing key travels in `secrets.set`. It stays in memory only while its field is on
  screen and until that machine confirms it.
- `Saved on <machine>` and `Missing on <machine>` come only from that machine's `connectors.list`
  (`secret_refs`, `env_refs`, `missing_keys`, all bare names). After `secrets.set` or
  `secrets.delete` the status is blank until the machine answers; the app asks again on reconnect.
- Removing a connector deletes no key. `Delete key` sends `secrets.delete` to the bot's machine.
- A key action whose bot or machine is gone sends nothing; it never falls back to this computer.

---

## 7. Performance budgets

| Metric | Budget | Enforced by |
|---|---|---|
| Chat frame with 10,000 messages (p95, headless) | ≤ 8 ms | `desktop/perf_tests.blood` |
| Daemon `ping` round trip | < 300 ms | `./scripts/check` smoke |
| Daemon idle | ≤ 40 MB RSS, 0 % CPU | not automated |
| Desktop idle | ≤ 150 MB RSS | not automated |
| Polling in UI and terminals | none (event driven) | not automated |

---

## 8. Intentionally not included
Embedded browser and Take over; a GitHub App bot identity (the daemon uses your `gh` account);
`Close on merge`; a relay or TLS transport; a Linux or Windows desktop. UI-level omissions
are listed in `docs/ui-spec.md`.

---

## 9. Test Pyramid

**Test each behavior once, at the lowest level that can prove it.**

| Level | Proves | Real / replaced | Where |
|---|---|---|---|
| Unit | Wire codec and DTOs, UI state reducers, text and theme rules | Pure values, no daemon | `protocol/`, `desktop/state/`, `desktop/text/`, `desktop/theme/` |
| Module | A daemon module or a desktop view through its public interface | Temporary SQLite, files, git and child processes; headless UI | `daemon/<module>/`, `desktop/views/` |
| Integration | Wiring and adapters: RPC dispatch, app loop, sockets, processes | The real technology; engines replaced | `daemon/server/`, `desktop/hosts/`, `desktop/main_tests.blood` |
| Acceptance | The desktop-to-daemon contract, end to end | The built `forjar-botsd` on a temporary home | `desktop/hosts/live_contract_tests.blood` |
| Live & Perf | The shipped daemon starts and answers; frame budgets hold | A running daemon; headless frame timing | `./scripts/check` smoke, `desktop/perf_tests.blood` |

Suites are named after a domain, never after a delivery stage; `./scripts/check` enforces it.
