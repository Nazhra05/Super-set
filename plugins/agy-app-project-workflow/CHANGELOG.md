# Changelog

## 0.6.0 (2026-12-05)
- **Adaptive execution strategy (`W-10`) and hardened deterministic tools:**
  - Decoupled risk tier (`Tier 0/1/2`, verification and review rigor) from execution isolation (`direct` vs `isolated`). Sequential/iterative work on a clean working tree can run via Direct Execution on the primary checkout without redundant worktrees, while parallel, conflicting, risky, or separate-dependency tickets use Isolated Execution (`tools/wt.sh`).
  - Upgraded `tools/guard.sh` (Bash 3.2+ compatible across macOS, Linux, Windows) with `--snapshot <ws> <out>` (locks pre-dispatch `HEAD` SHA and batch-hashes dirty files) and `--baseline <file>`: catches rogue subagent commits directly on the working branch (`COMMITTED`) plus out-of-scope/test regressions across those commits, rejects `BASELINE-ALLOW-OVERLAP`, and fails on `BASELINE-MODIFIED`.
  - Upgraded `tools/wt.sh` and `tools/workflow.conf`: added stack-agnostic optional `WORKTREE_LINK_DIRS` (`dir|lockfile` NTFS junction / POSIX symlink reuse with `--fresh-deps`, safe unlinking, and lockfile-change refresh on `land`), generic `RESIDUAL_CACHE_DIRS` cleanup, file-level overlap checks on `wt.sh land`, and read-only `wt.sh status`.
- **Lean router briefs, full-file Agent Vault triggers (`W-11`), and context-driven `/compact` (`W-06`):**
  - `scoper` now lists exact `<repo-root>/.vault-cache/<domain>/<rule>.md` paths (at most 2 to 3, without summarizing) and direct visual/reference file paths; `worker` and `reviewer` read the full files directly via `read_file` and may self-trigger mid-task via `<domain>/index.md`.
  - Updated `/compact` cadence to trigger at 50% context or more (rather than unconditionally after every ticket pair), keeping every ticket boundary compact-ready.
- **Opt-in `first-time-user-review` skill (web UI projects, `W-08`):**
  - Added generic black-box multi-persona browser review skill (`SKILL.md` with Antigravity `define_subagent` + `invoke_subagent` protocol, `browser-protocol.md`, `report-structure.md`, 4 built-in personas `01-first-time-user` through `04-domain-expert`, plus automatic discovery of project-added `personas/05-*.md` files) via Vercel `agent-browser` CLI.
  - Installed opt-in for web UI projects only (dormant until a complete end-to-end UI user journey milestone finishes and the router offers it once under **Needs your decision**; never auto-run).
- **Tests:** expanded `tests/test-tools.sh` (82/82 PASS) and `tests/test-parity.sh` to cover Direct Execution snapshot/baseline, rogue commits on `main`, `WORKTREE_LINK_DIRS`, file-level overlap, `wt.sh status`, and cross-harness `first-time-user-review` parity.

## 0.5.1 (2026-12-01)
- Token and context hygiene optimizations (`W-07`):
  - Made `tools/verify.sh` quiet on pass: prints only the last 3 non-empty lines plus `exit=0` (with a hidden-line count and `VERIFY_VERBOSE=1` override), while keeping the full 30-line tail on failures so green test logs do not bloat agent context.
  - Added always-read doc limits in `TODO.md` (`## Done log` capped at the latest 10 to 15 entries; archive older lines to `docs/DONE_ARCHIVE.md` or rely on `git log`), `HANDOFF.md` (target under 40 lines, current state only), `WORKFLOW.md`, and `router/SKILL.md` (plus `/clear` reminder when switching to an unrelated task).
  - Added guidance to batch closely related small Tier 1 tweaks into one ticket while keeping worktree and `guard.sh` isolation for application logic.
  - Added automated tests for quiet-on-pass, `VERIFY_VERBOSE=1`, and full-tail-on-failure in `tests/test-tools.sh`.

## 0.5.0 (2026-12-01)
- Added optional external Agent Vault integration (`W-11`) with two-tier anti-bloat retrieval and Failure-Driven Vaulting:
  - Added `tools/vault.sh` (`sync`, `status`, `link <dir>`, `init <dir> [--link]`, `inbox <domain> <issue> [context] [idea]`) reading `AGENT_VAULT_PATH` or gitignored `tools/workflow.local.conf` (`VAULT_PATH`). Exits `0` quietly when unconfigured; `sync` mirrors only `*.md` files read-only into gitignored `.vault-cache/` (excluding hidden dot-dirs, `node_modules`, `_wt`, and `.env`); `init` creates only three empty scaffold files (`index.md`, `_TEMPLATE.md`, `_INBOX.md`) outside the repo without overwriting existing files; `inbox` appends one formatted note exclusively to `<vault>/_INBOX.md` after explicit owner approval while keeping active vault rules 100% read-only.
  - Added `reference/vault.md` and three opt-in setup choices in `setup-interview.md` and `upgrade` (Skip for now [Recommended for first-time users], Connect an existing external vault, or Initialize a minimal external starter vault).
  - Updated `router/SKILL.md`, `scoper.md`, `reviewer.md`, `WORKFLOW.md` (EN/ID), `DECISIONS.md` (EN/ID), `tickets/_TEMPLATE.md` (EN/ID), and `.gitignore` templates: router syncs once at session start, `scoper` distills at most 2 to 3 matching rules into `tickets/<ID>.md` `## Context` (project docs always override vault rules), and agents never write silently to the external vault (proposing at most a 1-line `_INBOX.md` candidate instead).
  - Added cross-OS automated tests for `vault.sh` in `tests/test-tools.sh` and parity/staging checks in `tests/test-parity.sh`.

## 0.4.1 (2026-12-01)
- Fixed `.agents/hooks.json` and `tools/env-guard.js` stability in Antigravity: narrowed `PreToolUse` `matcher` from `read_file|edit_file|write_file|run_command` to `read_file` (matching Claude Code's `Read(**/.env)` model so `env-guard` never overrides Antigravity's Tool Execution Policy on `run_command`/write tools or causes false blocks on shell commands), switched `command` to the portable relative path `node ../tools/env-guard.js` (hooks run with cwd `.agents/`), and raised `timeout` from `5` to `15` seconds for parallel reads on Windows.

## 0.4.0 (2026-12-01)
- Temporarily removed the UI design flow (`DESIGN.md`, `designer` subagent, `ui-design` skill, `reference/design.md`, and `taste-skill`/`agent-browser` integration from 0.3.0) so UI design can be replanned separately with stronger upfront architecture.
- Updated Gemini model recommendations: **Gemini 4 Neon** for the main router and heavy subagent work (`inherit` for security/auth `reviewer` and escalated `worker` retries), **Gemini 4 Hydrogen** (`flash`) for routine `worker`, `tester`, and ordinary-logic `reviewer`, and **Gemini 3.1 Flash Lite** (`flash_lite`) for `Explore` and `scoper` (with an option to raise `scoper` to `flash` on large codebases).
- Fixed Antigravity subagent and hook bugs: granted read-only search `run_command` access to `scoper` and `Explore`, excluded `.env.example`/`.env.sample`/`.env.template` in `tools/env-guard.js` with fail-safe `ask` on malformed hook payloads, and ported explicit Gemini execution discipline (`S-30`) to `adopt`, `bootstrap`, `upgrade`, and `router`.
- Hardened `tools/guard.sh`, `tools/verify.sh`, `tools/wt.sh`, and `tools/workflow.conf`: accurate `*` vs `**` glob matching, untracked test `.skip` detection, test-only assertion diffs, empty `verify` block failure + `VERIFY_TIMEOUT`, 5 proven framework presets, safe post-merge verify with rollback before worktree cleanup, per-repo `INSTALL_CMD`, and `LAND_MODE=pr`.
- Added concise `ARCHITECTURE.md` (`en`/`id` + `reference/architecture.md`), Database migrations & rollback checklist, risk-based execution tiers (`W-10`: Tier 0/1/2), `Quick defaults` setup preset, `WORKFLOW_VERSION` tracking, the `upgrade` skill, and cross-OS automated tests + GitHub Actions CI.

## 0.3.0 (2026-11-14)
- UI design flow and 3-mockup gate (W-10): added `DESIGN.md` (`templates/DESIGN.md` and `templates/id/DESIGN.md`), automatic `references/{brand,inspiration,mockups}/` directory setup, `reference/design.md`, the `designer` subagent, and the `ui-design` skill.
- Adapted numerical art-direction and layout discipline from [Leonxlnx/taste-skill](https://github.com/Leonxlnx/taste-skill) (99.99% proportional fidelity bar, 92% to 95% neutral / <=3% accent color ratio, strict spacing scale, floor and ceiling screen anatomy, unhurried studio craftsmanship mindset) and integrated browser discovery and verification workflows for [vercel-labs/agent-browser](https://github.com/vercel-labs/agent-browser).
- Compact visual briefing: the router briefs `designer` in 6 to 8 lines pointing to `PRD.md` and `references/` rather than writing long prose descriptions; `designer` inspects reference images directly and builds 3 contrasting HTML mockups (`references/mockups/option-1..3.html`) verified at `1440x900` and `390x844` before locking `DESIGN.md`.

## 0.2.0 (2026-11-14)
- Token efficiency for the router: added lightweight `scoper` subagent (`flash_lite` default) so the router prepares ticket drafts without reading raw source files into its own context; added composite `tools/wt.sh check` and `tools/wt.sh land` subcommands; earlier `/compact` cadence after every completed ticket pair.
- Owner replies and Terms: concise 8-to-10-line summary format (Done, Next, Needs your decision) that always writes `<ID> (<short title>)` instead of bare IDs; expanded `## Terms` in `AGENTS.md` so standard software engineering terms stay in English when replying in another language.

## 0.1.0 (2026-11-13)
- First version for Google Antigravity (Gemini): native `plugin.json` manifest, `adopt` and `bootstrap` skills using `ask_question`, `.agents/agents/` (`worker`, `tester`, `reviewer`, `Explore`) mapped to Antigravity tools and Gemini model tiers (`pro`, `flash`, `flash_lite`), `.agents/skills/router/` entry skill, `.agents/hooks.json` with `tools/env-guard.js` `PreToolUse` `.env` protection, consolidated `AGENTS.md` project rules (English and Bahasa Indonesia in `templates/id/`), and PowerShell-safe `bash tools/*.sh` invocations.

