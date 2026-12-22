# Beads Workflow

## Beads = single source of truth. Nothing lives only in your head.

Context gets compacted. Sessions restart. Beads persist.

### When to create a bead — ALWAYS if:
- User asks to implement, fix, refactor, or change anything
- You discover a bug, tech debt, or improvement during work
- A task needs follow-up that won't happen right now
- You start investigating something non-trivial

### After planning — size check then create beads:
When a plan is finalized and user confirms, BEFORE implementation:

**Step 1: Size check (one sentence decision):**
- >3 files OR >1 domain (DB + API, backend + frontend) → epic with children
- Description has "and then", "after that", multiple steps → multiple beads
- >50 lines estimated → consider splitting
- Otherwise → single bead

Rule of thumb: 1 bead = 1 PR = 1 reviewable diff.

**Step 2: Create beads:**
- Single task: `bd create "Task" -d "..."`
- Epic: `bd create "Feature" -d "..." --type epic`, then children with `--parent` and `--deps`
- Full list of `--type` values (built-in: `bug`, `feature`, `task`, `epic`, `chore`, `decision`; aliases: `enhancement`/`feat`→`feature`, `dec`/`adr`→`decision`; custom types require `types.custom` config): `bd create --help`
- Verify: `bd list` — the plan now lives in beads, not just in context

**Step 3: Only then start work** with `bd ready` → dispatch

### When NOT to create a bead:
- Quick fix approved by user (<10 lines, feature branch)
- Pure research/discussion with no code changes planned

### Status discipline:
- Created → `open` (default)
- Starting work → `bd update {ID} --claim` (atomic: assigns to you + sets `in_progress`)
- Submitted for review → `bd comments add {ID} "AWAITING REVIEW"` then leave bead at `in_progress` until user merges
- Merged → `bd close {ID} --reason "merged in PR #N"` (the status becomes `closed`; `done` is a category, not a status). Other built-in statuses: `open`, `in_progress`, `blocked`, `deferred`.
- **Epic status:** When starting work on the first child → `bd update {EPIC_ID} --status in_progress`. Epic stays `in_progress` until all children are done.
- **Never leave a bead in `in_progress` across sessions without reason**

### Discovered during work:
When you find tech debt, bugs, or improvements while working on something else:
```bash
bd create "Fix: [what]" -d "Discovered while working on {CURRENT_BEAD}: [details]"
```
Don't try to fix it now (unless trivial). Create the bead so it's not forgotten.

## Task Start

1. Parse BEAD_ID from dispatch prompt
2. Create worktree (MUST use bd, not raw git — see Banned):
   ```bash
   bd worktree create .worktrees/bd-{BEAD_ID} --branch bd-{BEAD_ID}
   cd .worktrees/bd-{BEAD_ID}
   ```
   In bd 1.0.2+ the worktree auto-detects the shared database via the common git directory (`git-common-dir`) — no `.beads/redirect` file is needed (it is obsolete). All bd commands from inside the worktree operate on the single shared database from the main repo.

   **Status labels `local` / `none` are normal.** `bd worktree list` shows `local` when `.beads/` is tracked in git and `none` when it is not; `bd worktree info` shows `local (no redirect)`. These are cosmetic. The database is still shared (`bd list` from inside a fresh worktree sees the shared tasks). Do NOT treat `none`/`local` as a sign of breakage.

   **Protection against a stray `.beads/issues.jsonl` in the worktree** is `export.git-add false` plus `/issues.jsonl` in `.gitignore` (set up by bootstrap) — NOT a check of the worktree's shared status.
3. Mark in progress: `bd update {BEAD_ID} --status in_progress`
4. If this is a child of an epic — check epic status. If epic is still `open`, mark it too: `bd update {EPIC_ID} --status in_progress`
5. Read bead context: `bd show {BEAD_ID}` and `bd comments {BEAD_ID}`

## During Implementation

- Work ONLY in your worktree: `.worktrees/bd-{BEAD_ID}/`
- Commit frequently with descriptive messages
- Log progress: `bd comments add {BEAD_ID} "Completed X, working on Y"`

## Task Completion

Execute ALL steps in order:

1. **Self-verify against requirements:**
   - Run `bd show {BEAD_ID}` — re-read the description
   - Check every item/requirement from the description
   - If anything is missing — implement it now, don't skip
2. `git add -A && git commit -m "..."`
3. Push your branch **and** the bead database to origin:
   ```bash
   git push origin bd-{BEAD_ID}
   bd dolt push   # sync the shared bead DB to origin — REQUIRED so reviewers/teammates and fresh clones see your beads (auto-push alone is only eventual). If rejected, run `bd dolt pull` then `bd dolt push`.
   ```
4. Leave completion comment: `bd comments add {BEAD_ID} "Completed: [summary]"`
5. Signal review: `bd comments add {BEAD_ID} "AWAITING REVIEW"` — leave the bead at `in_progress`; the user closes it after merging the PR.
6. Return completion report (checklist is MANDATORY — hook will block without it):
   ```
   BEAD {BEAD_ID} COMPLETE
   Worktree: .worktrees/bd-{BEAD_ID}
   Checklist:
   - [x] requirement 1 from description
   - [x] requirement 2 from description
   Files: [names only]
   Tests: pass
   Summary: [1 sentence]
   ```

CLI: `bd prime` for the full workflow + command reference (auto-injected at session start), `bd <cmd> --help` for details. Prefer `--json` when parsing bd output programmatically.

## Beads v1.4.2 — behavior the workflow relies on

Checked against bd 1.4.2. On an older bd, treat these as soft guidance and
let `bd <cmd> --help` decide.

- **`bd init --init-if-missing`** (idempotent, since v1.1.0) — bootstrap calls
  this when the installed `bd` supports it, so re-running bootstrap on an
  already-initialized project is safe.
- **Schema migration needs the user's consent** — bd 1.4.x refuses a store
  created by 1.3.x or older until it is migrated, and the migration is
  **one-way**: older `bd` versions cannot open the store afterwards. Never run
  `bd migrate schema` or set `BD_ALLOW_MIGRATE` / `BD_ALLOW_REMOTE_MIGRATE` on
  your own. Tell the user, and have every machine that shares the database
  upgrade together.
- **`bd prime` two-files reminder** — when `AGENTS.md` and `CLAUDE.md` are
  separate files that both carry the bd section, `bd prime` adds a note. It
  does not compare their content: mirror substantive edits across both.
- **`bd metrics` is anonymous usage telemetry**, not project statistics. It
  shows and switches what bd sends upstream (`bd metrics on|off`). Whether it
  is on is the user's choice, so do not change it unasked. For project numbers
  use `bd status`.
- **`bd compact` squashes old Dolt history**; it does not summarize issues.
  That is `bd admin compact`, which archives the original text first:
  `bd restore {ID}` shows it, `--apply` writes it back. Run neither unasked.
- **`bd doctor` needs server mode** — in the default embedded mode only
  `--check=artifacts`, `--check=conventions` and `--check=pollution` work. When
  a sync or an open fails there, follow the recovery steps in bd's own error
  message.

## Banned

- Working directly on main branch
- Implementing without BEAD_ID
- Merging your own branch (user merges via PR)
- Editing files outside your worktree
- Raw `git worktree add` — MUST use `bd worktree create`. Raw `git worktree add` creates a shadow `.beads/` copy, spawns orphan dolt-server processes, blocks file deletion, and loses bead data.
- For REMOVING a worktree, raw `git worktree remove --force` followed by `git worktree prune` IS allowed — `bd worktree remove` is broken on Windows (bug u51). (`bd worktree create` for creation still stands, because creation is what wires up the shared database.)
