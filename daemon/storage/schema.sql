-- Forjar Bots daemon SQLite schema (docs/architecture.md §4)
-- Single database per machine at ~/.forjar-bots/data.db
-- Opened with PRAGMA journal_mode=WAL; PRAGMA synchronous=FULL; PRAGMA foreign_keys=ON;

CREATE TABLE IF NOT EXISTS bots (
    bot_id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT '',
    folder TEXT NOT NULL DEFAULT '',
    instructions TEXT NOT NULL DEFAULT '',
    avatar_color TEXT NOT NULL DEFAULT 'ink',
    avatar_pose TEXT NOT NULL DEFAULT 'idle',
    engine TEXT NOT NULL DEFAULT 'claude',
    model TEXT NOT NULL DEFAULT '',
    effort TEXT NOT NULL DEFAULT 'medium',
    worker_clis_json TEXT NOT NULL DEFAULT '',
    permission TEXT NOT NULL DEFAULT 'full',
    pinned INTEGER NOT NULL DEFAULT 0,
    paused INTEGER NOT NULL DEFAULT 0,
    suggest_next_steps INTEGER NOT NULL DEFAULT 1,
    nightly_memory_review INTEGER NOT NULL DEFAULT 0,
    projects_json TEXT NOT NULL DEFAULT '[]',
    folders_json TEXT NOT NULL DEFAULT '[]',
    home_dir TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS chats (
    chat_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    is_home INTEGER NOT NULL DEFAULT 0,
    archived INTEGER NOT NULL DEFAULT 0,
    engine_session_id TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_chats_bot_id ON chats(bot_id);

CREATE TABLE IF NOT EXISTS blocks (
    chat_id TEXT NOT NULL REFERENCES chats(chat_id) ON DELETE CASCADE,
    seq INTEGER NOT NULL,
    block_id TEXT NOT NULL,
    kind TEXT NOT NULL,
    payload_json TEXT NOT NULL DEFAULT '{}',
    created_at TEXT NOT NULL,
    UNIQUE (chat_id, seq),
    UNIQUE (chat_id, block_id)
);

CREATE INDEX IF NOT EXISTS idx_blocks_chat_seq ON blocks(chat_id, seq);
CREATE INDEX IF NOT EXISTS idx_blocks_kind ON blocks(kind);

CREATE TABLE IF NOT EXISTS tickets (
    ticket_id TEXT PRIMARY KEY,
    number INTEGER NOT NULL,
    key_prefix TEXT NOT NULL DEFAULT 'FB',
    bot_id TEXT NOT NULL REFERENCES bots(bot_id),
    chat_id TEXT NOT NULL REFERENCES chats(chat_id),
    title TEXT NOT NULL,
    brief TEXT NOT NULL DEFAULT '',
    report TEXT NOT NULL DEFAULT '',
    close_note TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'todo' CHECK (status IN ('todo','working','waiting','needs_you','closed')),
    priority TEXT NOT NULL DEFAULT 'none' CHECK (priority IN ('none','high','medium','low')),
    project TEXT NOT NULL DEFAULT '',
    created_by_kind TEXT NOT NULL DEFAULT 'owner',
    created_by_name TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_tickets_bot_status ON tickets(bot_id, status);
CREATE INDEX IF NOT EXISTS idx_tickets_chat_id ON tickets(chat_id);

CREATE TABLE IF NOT EXISTS ticket_prs (
    ticket_id TEXT NOT NULL REFERENCES tickets(ticket_id) ON DELETE CASCADE,
    repo TEXT NOT NULL,
    number INTEGER NOT NULL,
    title TEXT NOT NULL DEFAULT '',
    worker_id TEXT,
    merged INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    merge_state TEXT NOT NULL DEFAULT '',
    merge_method TEXT NOT NULL DEFAULT '',
    UNIQUE (ticket_id, repo, number)
);

CREATE TABLE IF NOT EXISTS ticket_comments (
    comment_id TEXT PRIMARY KEY,
    ticket_id TEXT NOT NULL REFERENCES tickets(ticket_id) ON DELETE CASCADE,
    author_kind TEXT NOT NULL,
    author_name TEXT NOT NULL DEFAULT '',
    body TEXT NOT NULL,
    created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_ticket_comments_ticket_id ON ticket_comments(ticket_id);

CREATE TABLE IF NOT EXISTS workers (
    worker_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id),
    chat_id TEXT NOT NULL REFERENCES chats(chat_id),
    ticket_id TEXT REFERENCES tickets(ticket_id),
    batch_id TEXT NOT NULL DEFAULT '',
    title TEXT NOT NULL,
    repo_path TEXT NOT NULL DEFAULT '',
    worktree_path TEXT NOT NULL DEFAULT '',
    worktree_mark TEXT NOT NULL DEFAULT '',
    branch TEXT NOT NULL DEFAULT '',
    engine TEXT NOT NULL DEFAULT 'claude',
    engine_session_id TEXT NOT NULL DEFAULT '',
    model TEXT NOT NULL DEFAULT '',
    effort TEXT NOT NULL DEFAULT 'medium',
    brief TEXT NOT NULL DEFAULT '',
    summary TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'starting',
    pid INTEGER,
    proc_started_at TEXT NOT NULL DEFAULT '',
    cmdline TEXT NOT NULL DEFAULT '',
    last_active_at TEXT NOT NULL,
    archived INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    profile_id TEXT NOT NULL DEFAULT '',
    profile_snapshot_json TEXT NOT NULL DEFAULT '',
    retry_of_worker_id TEXT NOT NULL DEFAULT '',
    base_sha TEXT NOT NULL DEFAULT '',
    subject_sha TEXT NOT NULL DEFAULT '',
    effective_permission TEXT NOT NULL DEFAULT '',
    context_mode TEXT NOT NULL DEFAULT 'standard',
    review_source_worker_id TEXT NOT NULL DEFAULT '',
    stage_id TEXT NOT NULL DEFAULT ''
);

CREATE INDEX IF NOT EXISTS idx_workers_bot_status ON workers(bot_id, status);
CREATE INDEX IF NOT EXISTS idx_workers_chat_id ON workers(chat_id);
CREATE INDEX IF NOT EXISTS idx_workers_ticket_id ON workers(ticket_id);
CREATE INDEX IF NOT EXISTS idx_workers_batch_id ON workers(batch_id);

CREATE TABLE IF NOT EXISTS approvals (
    approval_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id),
    chat_id TEXT NOT NULL REFERENCES chats(chat_id),
    ticket_id TEXT REFERENCES tickets(ticket_id),
    worker_id TEXT REFERENCES workers(worker_id),
    kind TEXT NOT NULL,
    payload_json TEXT NOT NULL DEFAULT '{}',
    status TEXT NOT NULL DEFAULT 'pending',
    decision_json TEXT NOT NULL DEFAULT '{}',
    created_at TEXT NOT NULL,
    resolved_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_approvals_status ON approvals(status);
CREATE INDEX IF NOT EXISTS idx_approvals_bot_id ON approvals(bot_id);

CREATE TABLE IF NOT EXISTS wakes (
    wake_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id),
    chat_id TEXT REFERENCES chats(chat_id),
    ticket_id TEXT REFERENCES tickets(ticket_id),
    name TEXT NOT NULL,
    created_by TEXT NOT NULL DEFAULT 'owner',
    kind TEXT NOT NULL,
    config_json TEXT NOT NULL DEFAULT '{}',
    cursor_json TEXT NOT NULL DEFAULT '{}',
    prompt TEXT NOT NULL DEFAULT '',
    enabled INTEGER NOT NULL DEFAULT 1,
    status TEXT NOT NULL DEFAULT 'idle',
    last_event TEXT NOT NULL DEFAULT '',
    last_note TEXT NOT NULL DEFAULT '',
    next_run_at TEXT,
    created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_wakes_bot_enabled ON wakes(bot_id, enabled);

CREATE TABLE IF NOT EXISTS event_log (
    seq INTEGER PRIMARY KEY AUTOINCREMENT,
    event_type TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    occurred_on TEXT NOT NULL,
    payload_json TEXT NOT NULL DEFAULT '{}'
);

CREATE INDEX IF NOT EXISTS idx_event_log_entity_id ON event_log(entity_id);

CREATE TABLE IF NOT EXISTS pending_deliveries (
    delivery_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id) ON DELETE CASCADE,
    chat_id TEXT NOT NULL REFERENCES chats(chat_id) ON DELETE CASCADE,
    ticket_id TEXT,
    worker_id TEXT,
    batch_id TEXT NOT NULL DEFAULT '',
    kind TEXT NOT NULL,
    payload_json TEXT NOT NULL DEFAULT '{}',
    attempts INTEGER NOT NULL DEFAULT 0,
    next_attempt_at TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'pending',
    last_error TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    delivered_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_pending_deliveries_status ON pending_deliveries(status, next_attempt_at);

CREATE TABLE IF NOT EXISTS bot_turn_notes (
    note_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id) ON DELETE CASCADE,
    chat_id TEXT NOT NULL REFERENCES chats(chat_id) ON DELETE CASCADE,
    kind TEXT NOT NULL,
    body TEXT NOT NULL,
    created_at TEXT NOT NULL,
    consumed_at TEXT
);

CREATE INDEX IF NOT EXISTS idx_bot_turn_notes_chat ON bot_turn_notes(chat_id, consumed_at);

CREATE TABLE IF NOT EXISTS worker_batches (
    batch_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id) ON DELETE CASCADE,
    chat_id TEXT NOT NULL REFERENCES chats(chat_id) ON DELETE CASCADE,
    ticket_id TEXT,
    turn_id TEXT NOT NULL DEFAULT '',
    closed INTEGER NOT NULL DEFAULT 0,
    summary_emitted INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS worker_profiles (
    profile_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    role_prompt TEXT NOT NULL DEFAULT '',
    engine TEXT NOT NULL,
    model TEXT NOT NULL DEFAULT '',
    effort TEXT NOT NULL DEFAULT '',
    permission TEXT NOT NULL DEFAULT 'ask' CHECK (permission IN ('ask','full')),
    skill_refs_json TEXT NOT NULL DEFAULT '[]',
    revision INTEGER NOT NULL DEFAULT 1,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    UNIQUE (bot_id, name)
);

CREATE INDEX IF NOT EXISTS idx_worker_profiles_bot_id ON worker_profiles(bot_id);

CREATE TABLE IF NOT EXISTS ticket_stages (
    stage_id TEXT PRIMARY KEY,
    ticket_id TEXT NOT NULL REFERENCES tickets(ticket_id) ON DELETE CASCADE,
    ordinal INTEGER NOT NULL CHECK (ordinal >= 0),
    name TEXT NOT NULL,
    profile_id TEXT REFERENCES worker_profiles(profile_id) ON DELETE SET NULL,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'active', 'needs_you', 'passed', 'failed', 'skipped')),
    summary TEXT NOT NULL DEFAULT '',
    outcome_reason TEXT NOT NULL DEFAULT '',
    revision INTEGER NOT NULL DEFAULT 1,
    started_at TEXT,
    finished_at TEXT,
    UNIQUE (ticket_id, ordinal)
);

CREATE TABLE IF NOT EXISTS knowledge_changes (
    change_id TEXT PRIMARY KEY,
    bot_id TEXT NOT NULL REFERENCES bots(bot_id) ON DELETE CASCADE,
    approval_id TEXT NOT NULL DEFAULT '',
    target TEXT NOT NULL,
    base_hash TEXT NOT NULL,
    proposed_hash TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'proposed'
        CHECK (status IN ('proposed', 'authorized', 'applying', 'applied', 'reverted', 'rejected', 'conflict', 'failed')),
    snapshot_ref TEXT NOT NULL,
    evidence_json TEXT NOT NULL DEFAULT '[]',
    reason TEXT NOT NULL DEFAULT '',
    review_kind TEXT NOT NULL CHECK (review_kind IN ('reflect', 'meditate', 'ruminate')),
    dedup_key TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    applied_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_knowledge_changes_bot_id ON knowledge_changes(bot_id);
CREATE INDEX IF NOT EXISTS idx_knowledge_changes_status ON knowledge_changes(status);

CREATE TABLE IF NOT EXISTS wake_runs (
    run_id TEXT PRIMARY KEY,
    wake_id TEXT NOT NULL REFERENCES wakes(wake_id) ON DELETE CASCADE,
    occurrence_key TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'running'
        CHECK (status IN ('running', 'succeeded', 'failed', 'uncertain', 'skipped')),
    started_at TEXT NOT NULL,
    finished_at TEXT,
    ticket_id TEXT NOT NULL DEFAULT '',
    chat_id TEXT NOT NULL DEFAULT '',
    summary TEXT NOT NULL DEFAULT '',
    failure_reason TEXT NOT NULL DEFAULT '',
    UNIQUE (wake_id, occurrence_key)
);
CREATE INDEX IF NOT EXISTS idx_wake_runs_wake_id ON wake_runs(wake_id);
CREATE INDEX IF NOT EXISTS idx_wake_runs_started_at ON wake_runs(started_at);
