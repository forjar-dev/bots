# Glossary — Forjar Bots

The canonical business language for the product and the code.
Retired terms: `session`, `thread`, `delegate`, `goal`, `task` (`session` survives only as an
engine's own session id).

## Places and actors
- **Machine**: a computer running `forjar-botsd` (this Mac, or a Linux/macOS machine over SSH).
  Sole owner of its bots, files, processes and database.
- **Bot**: a stable AI identity on one Machine: name, role, instructions, anvil color, engine,
  model, effort, permission (`Full` | `Ask`), projects and folders, with a home folder
  (`SOUL.md`, `MEMORY.md`, `memory/`, `skills/`).
- **Engine**: the coding CLI that runs a Bot or Worker (`claude`, `codex`, or an ACP CLI:
  `opencode`, `cursor-agent`, `agy`, `copilot`).
- **Permission**: `Full` (default) blocks no tool; `Ask` waits for the owner before acting.
- **Owner**: the human who runs the Machine.

## Conversation
- **Chat**: a conversation with a Bot. Each Bot has one **Home Chat** and any number of others.
- **New chat**: the Home screen (`⌘N`) where you pick a Bot and write the first message.
- **Block**: one immutable unit of a Chat (user text, bot text, thinking, tool call, diff,
  permission, question, worker summary, ticket card, helper reply, ticket event, system notice),
  ordered by `seq`.
- **Delivery**: a durable message waiting to reach an engine.
- **Approval**: one pending permission request or question, shown in Inbox, Chat and Ticket and
  answered at most once.

## Work
- **Ticket**: a deliverable or owner decision on the Board. Five statuses: `ToDo`, `Working`,
  `Waiting`, `NeedsYou`, `Closed` (reopenable with a note). Has priority, project, Workers and PRs.
- **Ticket Stage** (`TicketStage`): an optional ordered step of a Ticket (`Pending`, `Active`,
  `NeedsYou`, `Passed`, `Failed`, `Skipped`). Never changes the Ticket status; only the owner skips.
- **Worker**: a sub-agent a Bot launches in its own Git worktree (`Starting`, `Working`,
  `NeedsYou`, `Done`, `Failed`, `Stopped`, `Sleeping`, `Archived`).
- **Batch**: the Workers launched in one turn; the Bot is woken once when all finish.
- **Worker Profile** (`WorkerProfile`): a reusable role a Bot launches Workers with (prompt,
  engine, model, effort, skills, permission). Never exceeds the Bot's permission.
- **Blind Review**: a Worker with fresh context that reviews a fixed commit range of another
  Worker.
- **Team Template** (`TeamTemplate`): an embedded preset that creates a new Bot with Worker
  Profiles, skills and, only if the owner opts in, Automations. Never modifies an existing Bot.

## Learning
- **Knowledge Change** (`KnowledgeChange`): one proposed edit to a Bot's memory or skill, with diff
  and evidence; written only once authorized, and revertible.
- **Reflect**: proposes one learning from a closed Ticket for `MEMORY.md`.
- **Meditate**: proposes tidying `MEMORY.md` without touching decisions or protected lines.
- **Ruminate**: proposes hardening one approved skill after a repeated failure. Always needs the
  owner.

## Time
- **Wake** (shown as **Automation**): a scheduled trigger (`OnceAt`, `Cron`) or pull request watch
  (`PrWatch`) that wakes a Bot.
- **Wake Run** (`WakeRun`): the record of one firing (`Running`, `Succeeded`, `Failed`,
  `Uncertain`, `Skipped`). `Succeeded` means the Bot got the prompt, not that its work succeeded.

## Other
- **Terminal**: an interactive shell of the owner on any Machine. Workers never appear there.

## Intentionally excluded
`Close on merge`, a GitHub App bot identity, an embedded browser, a relay transport, and a Linux or
Windows desktop.
