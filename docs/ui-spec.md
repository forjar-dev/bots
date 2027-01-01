# Forjar Bots — UI Specification

The UI contract for `desktop/`, as shipped in the current [`VERSION`](../VERSION). §1 lists deliberate
omissions and choices. Component rules live in `docs/brand-book.md`.

---

## 1. Intentional omissions and choices

1. **No `Close on merge` selector.** A merged PR notifies the bot, which decides whether to close
   the ticket.
2. **No GitHub `Bot identity`.** The daemon uses your `gh` account on the bot's machine.
3. **No IDE-only settings tabs** (`Files & Editor`, `Diff & Graph`, `Browser`).
4. **The sidebar bottom rail adds `Terminals`** (and a theme toggle).
5. **Color-only avatar picker.** Anvil poses follow live state: Needs you → `asking`, Working →
   `working`, otherwise `idle`.

---

## 2. Design tokens (`desktop/theme/tokens.blood`)

| Token | Light | Dark |
|---|---|---|
| `window_solid` / `side` | `#f6f5f1ff` | `#191511ff` |
| `surface` / `surface_solid` / `canvas_bg` | `#fffefaff` | `#211d19ff` |
| `composer_surface` | `#ffffffff` | `#2e2924ff` |
| `popover` | `#ffffffff` | `#322c26ff` |
| `page` / `card` / `card_raised` | `#faf9f5ff` | `#27231fff` |
| `text` | `#1b130eff` | `#f6f5f1ff` |
| `text_body` | `#403932ff` | `#e0dcd5ff` |
| `text_2` / `text_3` | `#605951ff` / `#706960ff` | `#c6beb4ff` / `#afa69dff` |
| `text_4` / `text_on` | `#9b948bff` / `#fffefaff` | `#7d756dff` / `#191511ff` |
| `fill_1` .. `fill_4` | `#f1efe9ff` .. `#dcd7cdff` | `#2a2520ff` .. `#453e37ff` |
| `hairline` / `separator` / `separator_strong` | `#e6e2daff` / `#e6e2daff` / `#d8d3c8ff` | `#3a342eff` / `#3a342eff` / `#4a433cff` |
| `selection` | `#1b130e24` | `#f6f5f133` |
| `waiting` / `waiting_text` | `#ac380bff` / `#ac380bff` | `#ff8656ff` / `#ff8656ff` |
| `failed` / `failed_text` | `#cd2b31ff` / `#cd2b31ff` | `#e5484dff` / `#ff9592ff` |
| `success` / `success_text` | `#2b9a66ff` / `#136b44ff` | `#30a46cff` / `#3dd68cff` |
| `working` | `#cc4e00ff` | `#f76b15ff` |
| `merged` / `merged_text` | `#8250dfff` / `#8250dfff` | `#a371f7ff` / `#c4a7ffff` |
| `action` | `#5e6ad2ff` | `#7c85e3ff` |
| `ember` / `ember_hover` | `#ff5a1fff` / `#e64d14ff` | `#ff5a1fff` / `#e64d14ff` |
| `diff_added_text` / `diff_removed_text` | `#136b44ff` / `#b8232aff` | `#3dd68cff` / `#ff9592ff` |
| `markdown_link` / `markdown_code_bg` | `#0068daff` / `#f9f9f9ff` | `#419cffff` / `#262626ff` |
| `syntax_keyword` / `function` / `string` / `comment` | `#8e4ec6` / `#3e63dd` / `#18794e` / `#a1a1aa` | `#d19dff` / `#9eb1ff` / `#3dd68c` / `#818181` |

The other tokens (ember tints, danger, scrim, unread, terminal colors) are defined in the same file.
Views never hardcode colors.

### Anvil avatar
- Body colors: `ink` `#1B130E` / `#F6F5F1`, `clay` `#874933` / `#ECAD94`, `moss` `#426150` /
  `#A7C7AE`, `sky` `#305B75` / `#96BED8`, `violet` `#675178` / `#C7AFD8` (light / dark).
- Eyes and sparks are always `#FF5A1F`.
- Poses: `idle`, `asking` (taller eyes, one spark), `working` (narrow eyes, three sparks).

### Chat typography
Messages have no bubbles. Yours are right-aligned, 14 pt medium, line height 1.55, at most
`min(85 %, 420 pt)` of the prose width. Bot prose is left-aligned across the prose column.

---

## 3. Screens

Three columns in Chat (sidebar, conversation, bot panel); Board, Ticket, Automations, Terminals and
Settings use two.

### Sidebar
- Top: collapse toggle, machine filter (`All machines` and each machine with `●`/`○`), Inbox with
  the Needs-you badge.
- `Forjar Bots` header with search (`⌘K`), add project (`Open folder…` / `Open folder on a host…`)
  and new bot.
- Pinned bots strip (large anvils, blue unread dot).
- `Needs you` group when any bot needs attention, then a flat bot list. Subtitles: `Offline`,
  `Needs you`, `Paused`, `Working`, `Available`. Each bot nests its chats and its live workers
  (done and archived workers are hidden). Right-click opens the bot or chat menu.
- Bottom rail: `Settings`, `Board`, `Automations`, `Terminals`, theme toggle.

### Home (`New chat`, `⌘N`)
Opens at startup when bots exist. Topographic dot field with cursor lens (no idle CPU), animated
anvil, headline, composer card with bot picker, starter chips. The sidebar row is `New chat`.

### Chat
- Header: bot capsule (opens Bot Settings → Profile), permission pill (`Ask` / `Full`, red tint in
  `Full`; click toggles), right-panel toggle when the panel is closed.
- Stream: virtualized list with inline tickets, approvals, questions and helper-bot replies, work
  clusters (`Working · N steps`, `Worked for …`), `Thinking…`, `Load older messages`,
  jump-to-latest, streaming delta.
- A ticket is one expandable line (key, title, summary) with its stage, workers, `#PR` pills and
  inline approval underneath; it expands by itself when it needs you.
- Composer: attach menu (`Attach file…`, `Terminal`), `Enter` send, `⌥Enter` queue
  (`Queued (N)`), `⇧Enter` newline, `Esc`/`⌘.` interrupt. Drafts are kept per chat.

### Bot panel
Bot settings, profile with live status, model and effort switcher, `Tickets` (`+ New ticket`),
`Automations` (with pause switches) and `Computer` cards.

### Worker
Breadcrumb, status, `Stop worker` / `Archive` / `Retry`; collapsible brief with engine, model,
project, branch, worktree, profile, stage, permission and blind-review data; stream; summary with
`Changes` diff sheet and linked PRs; `Reply to worker` (resumes a sleeping or archived worker).

### Board (`Board | List`)
- Top bar: `Search tickets /`, `Filter F`, `Board`/`List`, `+ New N`. Tabs `All tickets`,
  `Active`, `To do`.
- Exactly **5 columns**: `To do`, `Working`, `Waiting`, `Needs you`, `Closed`. Empty or collapsed
  columns fold to 52 pt strips. **`Closed` auto-folds** when the board is narrower than 1160 pt.

### Ticket
- Top bar: breadcrumb, previous/next, `Close ticket` / `Reopen ticket`, options.
- Title, brief, bot report or Needs-you card (`Assign and start` while `To do`), `Work`,
  `Pull requests` (with the active PR watch), `History` and comments.
- Right column: status, owner (transfer), created by, origin, project, priority
  (`No` / `High` / `Med` / `Low`), dates.
- **Stages:** an open ticket with none offers `Add stages` (Plan, Implement, Review, Verify). The
  `StageRail` appears once stages exist; its drawer shows `Rev N`, `Linked attempts (N)`,
  `Retry stage` and `Skip stage`.

### Automations
- Summary cards: `Enabled` (N of M), `Failed · 7 days`, `Needs you`. The failed count comes from the
  daemon's per-automation `failed_7d_count`, summed under the machine filter.
- Cards with pause switch, trigger (`Trigger (UTC)` for cron), next run, chat, ticket, health,
  `Check now` / `Run now` and `Recent runs ▸` history. Detail view with `Recent events`.

### Terminals
Tabs of owner PTYs on any machine (title or `dir · command`, green dot or `○` when disconnected,
machine and folder on the right) over a native `ui.terminal` + `vt` surface. Tabs persist across
restarts. Workers never appear here. Copy, paste and find are `⌘C`/`⌘V`/`⌘F`; on Linux they are
`Ctrl+Shift+C`/`V`/`F`, and `Ctrl` chords go to the shell, except `Ctrl+Q`, which quits the app.
On Linux, `Ctrl+Shift+↑`/`↓` also jumps to the previous or next prompt, since window managers
usually keep the `Super` chords.

### Bot Settings — 6 tabs
| Tab | Contents |
|---|---|
| `Profile` | `Edit avatar…`, name, role, instructions, `Save profile`, `Pin to top`, `Delete bot…` |
| `How it works` | CLI, computer (read-only), model, effort, permissions, CLIs for workers, **Worker profiles** |
| `Projects & GitHub` | projects, folders, your `gh` account |
| `Skills & connectors` | skills (with proposals), import from this computer, connectors and their keys |
| `Memory` | `MEMORY.md` editor, `Automatic review`, `Review proposals` |
| `Automations` | the bot's wakes |

**Skill review:** a pending skill shows its `SKILL.md` preview, size and short hash. There is no
`Approve` without a content hash. Over 8 KiB it warns: *"Over the 8 KiB prompt budget: only the
first 8 KiB are shown and reach prompts. Approve covers the whole file, which the bot can read."*

**Connector keys:** a row lists every key the connector names, as `KEY · Saved on <machine>` or
`KEY · Missing on <machine>`, or the bare name until the machine reports it. A saved key has
`Delete key`: *"If you delete it, every connector on <machine> that uses KEY stops working."* A
missing key has a `Value for KEY` field and `Save key`: *"Sent to <machine> only. It replaces KEY
for every bot on <machine>."* The add sheet takes a key name and an optional value: *"The value is
sent to <machine> only and the app does not store it. If <machine> already has a key with this name,
the new value replaces it for every bot there."* The sheet closes when the machine confirms. Removing
a connector says which keys stay saved on which machine. A typed key name and value are dropped on
leaving the tab or opening another bot.

### App Settings
| Group | Sections |
|---|---|
| App | `Appearance` (theme, `Reduce motion`), `Notifications & Sounds`, `Keyboard` |
| CLIs | `CLIs`, `Accounts`, `Automations` |
| Machines | `Machines` (add SSH machines, status, deploy the Linux daemon, detected CLIs) |
| Projects | `Projects`, `Terminal`, `Sidebar & Inbox` |

### Sheets and popovers
- **Inbox** (`Needs you` / `Updates`) with inline approvals.
- **Command palette** (`⌘K`): bots, chats, workers, tickets and actions (`New chat (Home)`,
  `Create bot`, `New ticket`, `Open Board`, `Open Automations`, `Open Terminals`, `Open Settings`,
  `Open Component Storybook`, theme switch); 12 results.
- **Create bot:** `Blank bot` / `Use a template`, avatar color, CLI, permission.
- **Team templates:** role and skill pills, permissions, `Enable optional automations (N)` (off by
  default), `Review setup`, `Create team`.
- **New / Close / Reopen ticket.** Close warns about dirty worktrees, keeps them by default, and
  discarding needs an explicit choice.
- **PR** proof and merge sheet; **Changes** diff sheet.
- **Delete confirmations** for chats, automations and bots (a bot with open tickets transfers them
  first). Removing a machine, worker profile, connector, key, skill, project or folder is
  immediate.
- Empty, loading, error and offline (`Offline · Read-only`) states, toasts, desktop notifications
  and dock badge.

---

## 4. Approvals

- Buttons name what happens: `Allow once`, `Approve merge`, `Approve automation`,
  `Apply memory change`, `Apply skill change`, `Approve launch`, `Approve message`, `Deny`.
  Questions use `Answer`, `Submit answers`, `Decline`.
- "Allow" stays locked for 500 ms (`(wait…)`) and until long content has been expanded
  (`(read first)`; `Expand full command` / `Expand full diff`).
- **`KnowledgeDiffCard`** (Inbox, chat, Memory): a truncated diff replaces Allow with
  `Load full diff to approve`.
- `Full` shows a note that does not block: *"Full runs commands and edits files without asking, with
  your local user account: the same one the Forjar daemon uses."*

---

## 5. Keyboard

On Linux, read `⌘` as `Ctrl` and `⌥` as `Alt`; the app labels its shortcuts that way.

| Keys | Action |
|---|---|
| `⌘N` | Home (new chat) |
| `⌘K` | Command palette (`↑↓↵`, `Esc`) |
| `⌘,` | Bot Settings (on a bot or worker) or App Settings |
| `⌘\` | Toggle sidebar |
| `⌘.` | Interrupt the active turn |
| `⌘C` | Copy the chat selection |
| `Esc` | Close the popover, sheet, menu or selection, then go back (Ticket → Board, Settings → Chat → Home Chat) |
| `N` / `F` / `/` | On the Board: new ticket / filter by bot / search |
| `Enter` / `⌥Enter` / `⇧Enter` | Composer: send / queue / newline |

---

## 6. Storybook and demo views

`./out/forjar-bots --demo --no-daemon --theme light --view storybook` (or `⌘K` →
`Open Component Storybook`) shows color swatches, anvil poses, buttons, rows, cards, StageRail,
template cards, KnowledgeDiffCard and the wake-run timeline.

Flags: `--demo`, `--no-daemon`, `--collapsed`, `--theme light|dark`, `--view <name>`,
`--screenshot <path>` (captures and quits). `--view` accepts `home`, `storybook`, `empty`, `board`,
`ticket`, `worker`, `inbox`, `settings`, `app-settings`, `terminals`, `palette`, `skills`,
`projects`, `work`, `create`, `permission`, `close`, `automations`, `auto-detail`, `pr`,
`delete-bot`.

---

## 7. Known gaps

- The `Keyboard` settings card labels `⌥Enter` as newline; it queues.
- `Play sound when a bot needs you` plays no sound; it only gates haptic feedback.
