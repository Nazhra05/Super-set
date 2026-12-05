# Changelog

## 0.8.0 (2026-12-05)
- **Adaptive execution strategy (`W-10`) and hardened deterministic tools:**
  - Decoupled risk tier (`Tier 0/1/2`, verification and review rigor) from execution isolation (`direct` vs `isolated`). Sequential/iterative work on a clean working tree can run via Direct Execution on the primary checkout without redundant worktrees, while parallel, conflicting, risky, or separate-dependency tickets use Isolated Execution (`tools/wt.sh`).
  - Upgraded `tools/guard.sh` (Bash 3.2+ compatible across macOS, Linux, Windows) with `--snapshot <ws> <out>` (locks pre-dispatch `HEAD` SHA and batch-hashes dirty files in one `git hash-object --stdin-paths` call) and `--baseline <file>`: catches rogue subagent commits directly on the working branch (`COMMITTED`) plus out-of-scope/test regressions across those commits, rejects `BASELINE-ALLOW-OVERLAP` when pre-existing dirty files overlap `## Allow`, and fails on `BASELINE-MODIFIED` if unrelated dirty files are altered.
  - Upgraded `tools/wt.sh` and `tools/workflow.conf`: added stack-agnostic optional `WORKTREE_LINK_DIRS` (`dir|lockfile` NTFS junction / POSIX symlink reuse with `--fresh-deps` override, safe unlinking, and lockfile-change refresh on `land`; explicitly advises against linking Rust `target/`, Python `.venv/`, or PHP `vendor/`), generic `RESIDUAL_CACHE_DIRS` Windows reparse-point cleanup, file-level overlap checks on `wt.sh land` (preserving unrelated dirty files), and read-only `wt.sh status`.
- **Lean router briefs, full-file Agent Vault triggers (`W-11`), and context-driven `/compact` (`W-06`):**
  - `scoper` now lists exact `<repo-root>/.vault-cache/<domain>/<rule>.md` paths (at most 2 to 3, without summarizing) and direct visual/reference file paths; `worker` and `reviewer` read the full files directly and may self-trigger mid-task via `<domain>/index.md`.
  - Updated `/compact` cadence to trigger at 50% context or more (rather than unconditionally after every ticket pair), keeping every ticket boundary compact-ready.
- **Opt-in `first-time-user-review` skill (web UI projects, `W-08`):**
  - Added generic black-box multi-persona browser review skill (`SKILL.md`, `browser-protocol.md`, `report-structure.md`, 4 built-in personas `01-first-time-user` through `04-domain-expert`, plus automatic discovery of project-added `personas/05-*.md` files) via Vercel `agent-browser` CLI.
  - Installed opt-in for web UI projects only (dormant until a complete end-to-end UI user journey milestone finishes and the router offers it once under **Needs your decision**; never auto-run).
- **Tests:** expanded `tests/test-tools.sh` (82/82 PASS) and `tests/test-parity.sh` to cover Direct Execution snapshot/baseline, rogue commits on `main`, `WORKTREE_LINK_DIRS`, file-level overlap, `wt.sh status`, and cross-harness `first-time-user-review` parity.

## 0.7.1 (2026-12-01)
- Token and context hygiene optimizations (`W-07`):
  - Made `tools/verify.sh` quiet on pass: prints only the last 3 non-empty lines plus `exit=0` (with a hidden-line count and `VERIFY_VERBOSE=1` override), while keeping the full 30-line tail on failures so green test logs do not bloat agent context.
  - Added always-read doc limits in `TODO.md` (`## Done log` capped at the latest 10 to 15 entries; archive older lines to `docs/DONE_ARCHIVE.md` or rely on `git log`), `HANDOFF.md` (target under 40 lines, current state only), `WORKFLOW.md`, and `router.md` (plus `/clear` reminder when switching to an unrelated task).
  - Added guidance to batch closely related small Tier 1 tweaks into one ticket (while keeping worktree and `guard.sh` isolation for application logic) and switched routine router sessions in Claude Code to `--effort medium` (`--effort high` reserved for planning, Tier 2 security/migrations, or hard debugging).
  - Added automated tests for quiet-on-pass, `VERIFY_VERBOSE=1`, and full-tail-on-failure in `tests/test-tools.sh`.

## 0.7.0 (2026-12-01)
- Added optional external Agent Vault integration (`W-11`) with two-tier anti-bloat retrieval and Failure-Driven Vaulting:
  - Added `tools/vault.sh` (`sync`, `status`, `link <dir>`, `init <dir> [--link]`, `inbox <domain> <issue> [context] [idea]`) reading `AGENT_VAULT_PATH` or gitignored `tools/workflow.local.conf` (`VAULT_PATH`). Exits `0` quietly when unconfigured; `sync` mirrors only `*.md` files read-only into gitignored `.vault-cache/` (excluding hidden dot-dirs, `node_modules`, `_wt`, and `.env`); `init` creates only three empty scaffold files (`index.md`, `_TEMPLATE.md`, `_INBOX.md`) outside the repo without overwriting existing files; `inbox` appends one formatted note exclusively to `<vault>/_INBOX.md` after explicit owner approval while keeping active vault rules 100% read-only.
  - Added `reference/vault.md` and three opt-in setup choices in `setup-interview.md` and `upgrade` (Skip for now [Recommended for first-time users], Connect an existing external vault, or Initialize a minimal external starter vault).
  - Updated `router.md`, `scoper.md`, `reviewer.md`, `WORKFLOW.md` (EN/ID), `DECISIONS.md` (EN/ID), `tickets/_TEMPLATE.md` (EN/ID), and `.gitignore` templates: router syncs once at session start, `scoper` distills at most 2 to 3 matching rules into `tickets/<ID>.md` `## Context` (project docs always override vault rules), and agents never write silently to the external vault (proposing at most a 1-line `_INBOX.md` candidate instead).
  - Added cross-OS automated tests for `vault.sh` in `tests/test-tools.sh` and parity/staging checks in `tests/test-parity.sh`.

## 0.6.0 (2026-12-01)
- Temporarily removed the UI design flow (`DESIGN.md`, `designer` agent, `ui-design` skill, `reference/design.md`, and `taste-skill`/`agent-browser` integration from 0.5.0) so UI design can be replanned separately with stronger upfront architecture.
- Hardened `tools/guard.sh`, `tools/verify.sh`, and `tools/workflow.conf`: accurate POSIX glob matching (`*` vs `**` and literal bracket paths), empty Allow rejection, skip-marker checks on newly created untracked test files, test-only assertion diff counting, fail on missing/empty `verify` blocks with optional `VERIFY_TIMEOUT`, 5 proven framework presets (`node:test`, `pytest`, PHPUnit/Pest, Go, Rust), and `.gitignore` exceptions for `!.env.example` / `!.env.template`.
- Hardened `tools/wt.sh`: `land` now checks the main checkout branch and refuses uncommitted non-doc changes (while still allowing uncommitted workflow docs in single-repo setups), verifies on the working branch before removing the worktree with automatic rollback (`reset --merge HEAD~1` + soft-reset in the worktree) on failure, supports per-repo 4th-column `INSTALL_CMD` and nested `COPY_FILES`, and adds `LAND_MODE=pr` for team or protected-branch repos.
- Added concise `ARCHITECTURE.md` (`templates/` and `templates/id/`, plus `reference/architecture.md`) and a Database migrations and schema changes checklist (separate test DB, up/down verification, canonical schema updates).
- Added risk-based execution tiers (new `W-10`: Tier 0 trivial/router, Tier 1 standard, Tier 2 high-risk) and a `Quick defaults` vs `Customize` setup interview preset.
- Added `WORKFLOW_VERSION` / `WORKFLOW_HARNESS` tracking in `tools/workflow.conf`, manifest staging in `scripts/stage.sh`, and the `/app-project-workflow:upgrade` skill for updating existing projects without overwriting project docs.
- Clarified `tester.md` mutation-check backup/restore rules, red-phase handoff in `router.md`, and updated `adopt` clash lists to include all six agents (`scoper` included). Added cross-OS automated test suite (`tests/`) and GitHub Actions CI matrix (Ubuntu, macOS, Windows).

## 0.5.0 (2026-11-14)
- UI design flow and 3-mockup gate (W-10): added `DESIGN.md` (`templates/DESIGN.md` and `templates/id/DESIGN.md`), automatic `references/{brand,inspiration,mockups}/` directory setup, `reference/design.md`, the `designer` subagent, and the `ui-design` skill.
- Adapted numerical art-direction and layout discipline from [Leonxlnx/taste-skill](https://github.com/Leonxlnx/taste-skill) (99.99% proportional fidelity bar, 92% to 95% neutral / <=3% accent color ratio, strict spacing scale, floor and ceiling screen anatomy, unhurried studio craftsmanship mindset) and integrated browser discovery and verification workflows for [vercel-labs/agent-browser](https://github.com/vercel-labs/agent-browser).
- Compact visual briefing: the router briefs `designer` in 6 to 8 lines pointing to `PRD.md` and `references/` rather than writing long prose descriptions; `designer` inspects reference images directly and builds 3 contrasting HTML mockups (`references/mockups/option-1..3.html`) verified at `1440x900` and `390x844` before locking `DESIGN.md`.

## 0.4.0 (2026-11-14)
- Token efficiency for the router: added lightweight `scoper` subagent (`haiku` default) so the router prepares ticket drafts without reading raw source files into its own context; added composite `tools/wt.sh check` (`guard.sh` + `verify.sh` + `git diff --stat`) and `tools/wt.sh land` (`guard.sh` + commit + `merge --no-ff` + `wt.sh rm` + `verify.sh` on the working branch); earlier `/compact` cadence after every completed ticket pair.
- Owner replies and Terms: concise 8-to-10-line summary format (Done, Next, Needs your decision) that always writes `<ID> (<short title>)` instead of bare IDs; expanded `## Terms` in `CLAUDE.md` so standard software engineering terms stay in English when replying in another language.

## 0.3.3 (2026-11-11)
- README: what it looks like (example output from a test setup), when not to use it, cost, and status. No change in behaviour.

## 0.3.2 (2026-11-11)
- README and plugin description rewritten for new users: who it is for, the problems it solves, and how a job runs. No change in behaviour.

## 0.3.1 (2026-11-11)
- The plugin moved to `plugins/app-project-workflow/` in the Super-set repository, so the marketplace can hold more plugins. No change in behaviour. Update with `claude plugin marketplace update super-set`, then `claude plugin update app-project-workflow@super-set`.

## 0.3.0 (2026-11-11)
- New core doc `PRD.md` (what and why): requirements with IDs, status, and evidence. One template, two ways to fill it, in `reference/prd.md`: `bootstrap` writes what will be built from the interview; `adopt` keeps an existing PRD or drafts one from what is built, and the owner confirms each requirement.
- Document language chosen at setup: English or Bahasa Indonesia (`templates/id/`). Agent prompts, skills, and tools stay English; code, identifiers, comments, and commits always English. New "Terms" section in `CLAUDE.md`: workflow terms and the project's own terms stay in one form in replies, reports, and documents.
- Setup asks which router model to use (`opus` recommended) instead of assuming it.
- Fix: `guard.sh` missed deleted tests in a `tests/`, `test/`, or `e2e/` folder at the repo root (for example Laravel `tests/Feature/`), because `TEST_PATH_RE` required a `/` before the folder name. Now `(^|/)(tests?|e2e)/`.
- YAGNI (rule 3, W-02) now points to the requirements in `PRD.md`. Tickets name the requirement they serve. The router updates only Status and Evidence in `PRD.md`; requirement changes need the owner.

## 0.2.1 (2026-11-11)
- Fix: the setup skills could not read the templates, because the installed plugin lives outside the project folder. `scripts/stage.sh` (pre-approved in the skills' `allowed-tools`) now copies the setup material into `.workflow-setup/` inside the project; the setup deletes it at the end.
- Router reads the surface with `printenv WORKFLOW_SURFACE` (a `$VAR` in a command is blocked by permission checks).

## 0.2.0 (2026-11-11)
- MIT license; author and repository metadata in the manifests; marketplace `super-set`.
- Desktop app support: router mode through `.claude/settings.local.json`, and a usage rule for surfaces without a status line.
- Skills made self-contained: references to skills outside this workflow replaced with the ticket flow; attribution in `templates/.claude/skills/NOTICE`.
- Guard patterns limited to proven ones and written in portable POSIX regex (macOS, Linux, Windows Git Bash).
- README explains the opinionated defaults and where to change them.

## 0.1.0 (2026-11-11)
- First version: adopt and bootstrap skills, templates, agents, and tools.
