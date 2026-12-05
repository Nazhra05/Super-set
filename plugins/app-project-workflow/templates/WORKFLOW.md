# WORKFLOW.md: ticket flow for {{PROJECT_NAME}}

In force since setup ({{SETUP_DATE}}, W-04). Project rules in `CLAUDE.md` still apply in full; this file only adds how work is split. The board is `TODO.md`, one file per ticket in `tickets/`.

## Starting a router session
The router profile is `.claude/agents/router.md`. The flow is the same on every surface; only the way to start the router differs.
- **Terminal (macOS, Linux, Windows):** from the project root, `claude --agent router --model {{ROUTER_MODEL}} --effort medium` for routine Tier 1 queue runs (use `--effort high` for planning, Tier 2 security/migrations, or hard debugging). An ordinary `claude` session keeps working as before.
- **Desktop app** (or any surface that cannot pass `--agent`): Turn router mode on by putting these keys in `.claude/settings.local.json` (personal, not committed), then open a new session in the project folder:
  ```json
  {
    "agent": "router",
    "model": "{{ROUTER_MODEL}}",
    "effortLevel": "medium",
    "env": { "WORKFLOW_SURFACE": "desktop" }
  }
  ```
  Switch `effortLevel` to `"high"` for planning, Tier 2 security/migrations, or hard debugging. While the keys are there, every new session in this project on this machine starts as the router. Remove the four keys to go back to ordinary sessions. Ask Claude in an ordinary session to switch it on or off; it is a one-file change.

## Roles
| Role | Model / effort | Task | Limits |
|---|---|---|---|
| router (main session) | {{ROUTER_MODEL}} / medium (high for planning/Tier 2) | plan, brief, dispatch, verify, merge, write `TODO.md` | only writer of `TODO.md`, `HANDOFF.md`, `DECISIONS.md`, `tickets/`; in `PRD.md` only the Status and Evidence of a requirement; does not read raw source files |
| scoper | {{EXPLORE_MODEL}} / low | locate `path:line` and return a ready ticket draft | read-only, max 35-line report |
| worker | {{WORKER_MODEL}} / low | implement one ticket in the assigned workspace (main checkout for direct execution, or worktree for isolated execution) | only files in Allow, no commit |
| tester | {{TESTER_MODEL}} / medium | red-green tests, mutation checks in the assigned workspace | only test files |
| reviewer | opus or sonnet / high, by risk tier (below) | read-only review of ticket + diff in the assigned workspace | no writes, no test runs |
| Explore | {{EXPLORE_MODEL}} / low | locate (`path:line`) | not for judging logic or security |

## Ticket lifecycle
`Ready` → `In progress` (direct snapshot taken or worktree created) → `Review` (worker/tester done) → `Verified` (guard, verify, reviewer clean) → `Merged` (or committed on working branch in direct execution) → `Done`. When `tester` runs before `worker` to write a red test, the router runs `guard.sh` and confirms the new test fails (red) before dispatching `worker` to make verify green. Two failures: the router takes over, splits the ticket, or diagnoses and writes a new fix brief (raising the model if needed); no third identical attempt without a diagnosis, and the router does not stop to wait for the owner (W-06).

### Queue, merge, and push (W-06)
- The router runs the "Execution order" in `TODO.md` until it is empty, without `Ready` per ticket. Inbox or `Proposed` items may be promoted to the next ticket when they need no owner decision and are not irreversible; the reason goes in one line in the queue.
- Merge `--no-ff` into the working branch (or commit only `Allow` files in direct execution) without approval after guard, verify, and reviewer are clean. A merge counts as successful when the suite after the merge is green, the worktree is removed, and test data is cleaned; only then is another ticket in the same repo merged or started.
- Push automatically after a ticket when the repo has a remote. Small tickets may share a push with the next one; no unpushed working-branch commits at session end. Docs are committed at the end of each ticket.
- Report to the owner: one concise summary (max 8 to 10 lines) per ticket pair and one when the queue is empty, always writing `<ID> (<short title>)` instead of a bare ID, with 3 bullets: (1) **Done**, (2) **Next** (plus `/compact` reminder only at 50% context or more, or `/clear` when switching to an unrelated task), and (3) **Needs your decision**. When a complete end-to-end web UI user journey/milestone finishes (not per isolated page) and `first-time-user-review` is installed, offer it once under **Needs your decision** (never auto-run).

### Reviewer risk tier (W-05)
| Ticket type | Reviewer |
|---|---|
| Auth, session, authorization, security | opus |
| E2E, tests, ordinary logic | sonnet |
| Text or docs only | none |

One round of fixes for reviewer findings may be verified by the router without a second review, as long as each finding gets evidence (command output or code line). Exception: auth, session, authorization, and security tickets are always reviewed again.

### Execution tiers by risk (W-10)
Risk tier controls **verification and review rigor**; execution isolation (`direct` vs `isolated`) is chosen separately per the adaptive strategy below.
| Tier | Scope | Verification and review flow |
|---|---|---|
| Tier 0 (Trivial) | Text, docs, small config, one-file copy without logic | `Executor: router` directly, no scoper/reviewer; run relevant verify/suite |
| Tier 1 (Standard) | Routine features, UI/visual iterations, ordinary bugs, bounded refactors | `scoper` (when paths are unknown) + `worker` (direct workspace or worktree) + `guard.sh` + `verify.sh` + `sonnet` reviewer + commit or `wt.sh land` |
| Tier 2 (High-risk) | Auth, session, authorization, security, database migrations, critical business logic | `scoper` + `tester` (red + `guard.sh`) + `worker` (green) + `tester` (mutation check for security) + `guard.sh` + `verify.sh` + `opus` reviewer (always re-reviewed after fixes) + commit or `wt.sh land` |

### Adaptive execution strategy: Direct vs Isolated (W-10)
Execution isolation must be justified by task requirements and risks, not imposed universally. Choose the simplest strategy that safely satisfies the ticket, and record a 1-line reason in `tickets/<ID>.md` (`Execution: direct | isolated (...)`).
- **Direct Execution (primary checkout, no extra worktree/branch):** preferred for sequential or iterative work (UI/visual iterations, prototypes, localized fixes, or heavy build stacks such as Rust where cold worktree rebuilds waste minutes) when the working tree has no overlapping dirty code. Keeps full Tier verification (`guard.sh --baseline`, `verify.sh`, `reviewer`).
- **Isolated Execution (`git worktree` via `tools/wt.sh`):** selected for genuine parallel tickets, dirty source code on the working branch that could cause false greens or overlap `Allow`, risky refactors, or tasks needing separate dependencies (`--fresh-deps`).
- **Mandatory Direct Execution guardrails:**
  1. Inspect `git status` and current branch first; never run destructive git operations (`reset --hard`, `clean -fd`) without owner approval.
  2. Allow **at most one writer** on the primary checkout at a time; never mix concurrent writers on the main working tree.
  3. Always run `tools/guard.sh --snapshot . _wt/.baseline-<ID>` before dispatching (even on a clean tree) to lock the pre-dispatch `HEAD` SHA and record any pre-existing dirty-file hashes. If pre-existing dirty source files overlap `Allow` or could taint `verify.sh`, switch to `isolated` instead.
  4. Verify with `tools/guard.sh --baseline _wt/.baseline-<ID> . <base> tickets/<ID>.md` (fails on `COMMITTED`, `BASELINE-ALLOW-OVERLAP`, `BASELINE-MODIFIED`, `OUT-OF-SCOPE`, or test weakening) and `tools/verify.sh . tickets/<ID>.md`, then stage ONLY the ticket's `Allow` files (`git add -- <files>`, never `git add -A`) before committing and removing `_wt/.baseline-<ID>`.

### Database migrations and schema changes
- Keep the test database strictly separate from local dev or production databases.
- Every migration/schema ticket (Tier 2) must prove migration up and rollback/down (when supported by the stack) inside `Verify`, and update the canonical schema / source-of-truth file (plus `ARCHITECTURE.md` when core entities change) in the same ticket.
- Destructive schema changes on existing or production data (dropping tables/columns, lossy alters) always wait under "Still needs owner approval".

### Test evidence
- The router weighs test depth per ticket (W-06): text, docs, or config with no logic need no new test, only the relevant suite; new tests only where behaviour can be wrong. The reason goes in one line in the ticket.
- Auth/security logic: red-green and a mutation check (rule 5 in `CLAUDE.md`).
- E2E: every new assertion is proven red by briefly breaking the flow; the test must fail. Green alone is not evidence (vacuous assertions pass).

## Tools (`tools/`)
- `workflow.conf`: repos (`alias|path|working branch[|install_cmd]`), `COPY_FILES`, default `INSTALL_CMD`, optional `WORKTREE_LINK_DIRS` (`dir|lockfile` read-only link pairs), `RESIDUAL_CACHE_DIRS`, `LAND_MODE` (`merge` or `pr`), guard patterns, and `VERIFY_TIMEOUT`.
- `wt.sh add|rm|check|land|status <repo-alias> [ID] [args...]`:
  - `add [--fresh-deps]`: creates worktree in `_wt/<ID>-<alias>`, branch `t/<ID>` from the working branch, copies `COPY_FILES` without reading them, links matching `WORKTREE_LINK_DIRS` entries via NTFS junction (Windows) or symlink (POSIX) when `--fresh-deps` is not set and lockfiles match, or runs the repo-specific/default `INSTALL_CMD`. Always pass `--fresh-deps` when a ticket modifies dependencies or lockfiles.
  - `check`: runs `guard.sh`, `verify.sh`, and `git diff --stat` in one command before any commit.
  - `land "<commit-msg>"`: in `merge` mode (default), verifies the main checkout is on the working branch and has zero file-level overlap with uncommitted dirty files (preserving unrelated dirty files), runs `guard.sh`, commits on `t/<ID>`, merges `--no-ff`, refreshes main dependencies if a configured lockfile changed, reruns `verify.sh` on the working branch **before** removing the worktree (rolling back the merge and keeping the worktree if post-merge verify fails); in `pr` mode, runs `guard.sh` and `verify.sh`, commits, pushes `t/<ID>`, opens a PR via `gh` when available, and removes the worktree.
  - `rm`: refuses a worktree with uncommitted changes (`WT_DISCARD=1` to discard on purpose), safely unlinks any `WORKTREE_LINK_DIRS` junctions/symlinks first so main directories are never touched, removes the worktree and any residual `RESIDUAL_CACHE_DIRS` reparse-point shells, and runs `branch -d` (refuses if unmerged).
  - `status`: read-only inventory of registered worktrees (`dirty`, `ahead`, link counts) and unregistered leftover folders in `_wt/`.
- `guard.sh [--baseline <file>] <workspace> <base> <ticket>` and `guard.sh --snapshot <workspace> <out-file>`: fails on a file outside Allow (`*` stays inside one directory; `**` crosses directories), an empty Allow list, a deleted test, an added skip/only/todo marker (in modified or new untracked test files), fewer assertion lines in test files, or any commit above base (subagents must not commit). In Direct Execution, `--snapshot` locks the pre-dispatch `HEAD` SHA plus dirty-file hashes, and `--baseline` fails on `COMMITTED` (even on the working branch), `BASELINE-ALLOW-OVERLAP`, or `BASELINE-MODIFIED` while ignoring untouched unrelated dirty files.
- `verify.sh <wt> <ticket>`: runs each non-comment line of the ticket's `verify` block, prints only the last 3 non-empty lines and exit code on pass (set `VERIFY_VERBOSE=1` for full tail) or the last 30 lines on failure, and fails if the block is missing or empty (supports optional `VERIFY_TIMEOUT` from `workflow.conf`).
- `vault.sh sync|status|link <dir>|init <dir> [--link]|inbox <domain> <issue> [context] [idea]`: optional external Agent Vault helper (W-11). Reads `AGENT_VAULT_PATH` or gitignored `tools/workflow.local.conf` (`VAULT_PATH`); `sync` mirrors `*.md` files read-only into gitignored `.vault-cache/` and exits `0` quietly when unconfigured; `init <dir> [--link]` creates a minimal 3-file starter vault (`index.md`, `_TEMPLATE.md`, `_INBOX.md`) outside the repo without overwriting existing files; `inbox` appends one formatted note to `<vault>/_INBOX.md` (never touches active rules; run only after explicit owner approval).
- `statusline.js`: status line that saves Claude Code's status JSON to `.claude/usage.json` for the usage checks below. Runs in the terminal only.

## Parallel limits and shared resources
- Max 2 subagents at once, only for truly independent tickets. Small tickets (text, one line) are done by the router directly (`Executor: router`).
- Shared resources (only one ticket at a time may use each): {{SHARED_RESOURCES}}
- The final verification (full suite before merge) runs only when no other ticket is running.
- A failure that disappears on rerun goes to the Inbox in `TODO.md`; it is not ignored.

## Checks before starting
Add a line here for every pre-condition proven by a failed run; delete it once the cause is fixed.
- Do not `cd` into a worktree in the main shell; use a subshell `( cd ... && ... )` or `git -C`. A shell still inside the folder makes `wt.sh rm` fail (folder locked on Windows).
- Commit the ticket and run `wt.sh rm` as separate commands; check `git log` in the worktree first.

## Context and tokens
- The router reads `TODO.md`, the active ticket, and subagent reports (max 40 lines). It does not read transcripts or full diffs.
- Live state is in the ticket files, so `/compact` at a ticket boundary (or `/clear` when switching to an unrelated task) loses nothing. Keep always-read docs lean: cap `TODO.md` `## Done log` to the latest 10 to 15 entries (archive older entries to `docs/DONE_ARCHIVE.md` or rely on `git log`), keep `HANDOFF.md` under 40 lines (current state only), and batch closely related small Tier 1 tweaks into one ticket rather than paying separate spawn costs for each.
- Subagents do not see the conversation; all context is in the ticket. Keep router briefs lean: state the owner's cleaned-up goal, narrow `path:line` targets, and exact visual/reference file paths (when applicable) so `worker` and `reviewer` inspect references directly instead of relying on router prose.
- **Optional Agent Vault (W-11):** at session start the router runs `tools/vault.sh sync` once (exits 0 quietly if no vault is configured). When `.vault-cache/index.md` exists, `scoper` performs a two-tier lookup (`index.md` -> matching `<domain>/index.md` by `Trigger`) and lists exact `<repo-root>/.vault-cache/<domain>/<rule>.md` file paths (at most 2 to 3) in the ticket's `## Context` without summarizing them. `worker` and `reviewer` read those full rule files directly and may self-trigger mid-task by checking `<repo-root>/.vault-cache/<domain>/index.md` (opening only the matching rule file, never the entire vault). Project docs always override vault rules; active vault rules stay 100% read-only from the project, and the router appends a 1-line candidate via `tools/vault.sh inbox` only after explicit owner approval.
- Budget per ticket is in the ticket (`maxTurns`, retry max 2). Ticket size follows W-07: fits in about 60% of the agent's turn limit (tester max 6 to 8 mutations, worker about 8 files, reviewer 5 explicit check items); the brief names the tool-call limit for the report.
- **Usage and context (W-06):** in the terminal, read `.claude/usage.json` (written by `tools/statusline.js`) before starting a ticket and before dispatch, for example `node -e "const u=require('./.claude/usage.json');console.log(u.savedAt,u.context_window?.used_percentage,u.rate_limits)"`.
  - 5-hour or 7-day usage above 90%: only work that will surely finish cleanly, no new dispatches and no long runs. If none: stop, prepare the handoff, report the reset time. File missing or older than 10 minutes = unknown, treat it as above 90%.
  - Context at 50% or more: prepare compact at the ticket boundary (ticket, `TODO.md`, `HANDOFF.md` current; docs committed; no subagent running), then ask the owner to `/compact` (do not prompt `/compact` unconditionally after every ticket pair when context is still low).
  - **The desktop app does not run the status line** (checked 2026-11-11: a desktop session left `usage.json` untouched), so the file is not updated there (`WORKFLOW_SURFACE=desktop`). The router then does not treat the stale file as "above 90%". Instead: it keeps every ticket boundary compact-ready (the files above current, docs committed), and when the app shows a usage-limit notice it finishes only the piece in hand, updates the ticket, `TODO.md`, and `HANDOFF.md`, commits docs, and stops with a report of what is left.
- **Session report:** at session end the router writes `{{SESSION_REPORT_DIR}}/Session_<date>_<topic>.md`: tickets finished, decisions, Inbox findings, and cost details (tokens per agent from completion notices, USD cost from `.claude/usage.json` or `/cost`), including tokens of cut-off runs and the number of spawns per ticket (W-07).

## Still needs owner approval
{{IRREVERSIBLE_ACTIONS}}, `reset --hard`, force-push, bulk deletes beyond your own test data, deleting or weakening tests, global installs, costs, and any item with status `Waiting decision`. Merging into the working branch and pushing are done by the router. Subagents never commit, push, or merge.

## Known limits
- `.claude/settings.json` denies the Read tool on `.env`, `.env.local`, `.env.production`. This does not cover `cat` through Bash; that still prompts. Commits by subagents are caught by `guard.sh`, not by a global deny, because a global deny would also block commits the owner orders in the main session.
- The router's Edit/Write tools cannot be limited per path; the discipline lives in the prompt.
- `effort` in agent frontmatter is not documented to apply to the main session, so `--effort medium` (or `--effort high` for planning, Tier 2 security/migrations, or hard debugging) is part of the launch command.
