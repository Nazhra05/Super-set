# Changelog

## 0.5.1 (2026-12-01)
- Token and context hygiene optimizations (`W-07`):
  - Made `tools/verify.sh` quiet on pass: prints only the last 3 non-empty lines plus `exit=0` (with a hidden-line count and `VERIFY_VERBOSE=1` override), while keeping the full 30-line tail on failures so green test logs do not bloat agent context.
  - Added always-read doc limits in `TODO.md` (`## Done log` capped at the latest 10 to 15 entries; archive older lines to `docs/DONE_ARCHIVE.md` or rely on `git log`), `HANDOFF.md` (target under 40 lines, current state only), `WORKFLOW.md`, and `router/SKILL.md` (plus `/clear` reminder when switching to an unrelated task).
  - Added guidance to batch closely related small Tier 1 tweaks into one ticket while keeping worktree and `guard.sh` isolation for application logic.
  - Added automated tests for quiet-on-pass, `VERIFY_VERBOSE=1`, and full-tail-on-failure in `tests/test-tools.sh`.

## 0.5.0 (2026-12-01)
- Added optional external Agent Vault integration (`W-11`) with two-tier anti-bloat retrieval and Failure-Driven Vaulting:
  - Added `tools/vault.sh` (`sync`, `status`, `link <dir>`, `init <dir> [--link]`, `inbox <domain> <issue> [context] [idea]`) reading `AGENT_VAULT_PATH` or gitignored `tools/workflow.local.conf` (`VAULT_PATH`). Exits `0` quietly when unconfigured; `sync` mirrors only `*.md` files read-only into gitignored `.vault-cache/` (excluding hidden dot-dirs, `node_modules`, `_wt`, and `.env`); `init` creates only three empty scaffold files (`index.md`, `_TEMPLATE.md`, `_INBOX.md`) outside the repo without overwriting existing files; `inbox` appends one formatted note exclusively to `<vault>/_INBOX.md` after explicit owner approval while keeping active vault rules 100% read-only.
  - Added `reference/vault.md` and three opt-in setup choices in `setup-interview.md` and `codex-app-upgrade` (Skip for now [Recommended for first-time users], Connect an existing external vault, or Initialize a minimal external starter vault).
  - Updated `router/SKILL.md`, `scoper.md`, `reviewer.md`, `WORKFLOW.md` (EN/ID), `DECISIONS.md` (EN/ID), `tickets/_TEMPLATE.md` (EN/ID), and `.gitignore` templates: router syncs once at session start, `scoper` distills at most 2 to 3 matching rules into `tickets/<ID>.md` `## Context` (project docs always override vault rules), and agents never write silently to the external vault (proposing at most a 1-line `_INBOX.md` candidate instead).
  - Added cross-OS automated tests for `vault.sh` in `tests/test-tools.sh` and parity/staging checks in `tests/test-parity.sh`.

## 0.4.0 (2026-12-01)
- Temporarily removed the UI design flow (`DESIGN.md`, `designer` role prompt, `ui-design` skill, `reference/design.md`, and `taste-skill`/`agent-browser` integration from 0.3.0) so UI design can be replanned separately with stronger upfront architecture.
- Hardened `tools/guard.sh`, `tools/verify.sh`, `tools/wt.sh`, and `tools/workflow.conf`: accurate `*` vs `**` glob matching, untracked test `.skip` detection, test-only assertion diffs, empty `verify` block failure + `VERIFY_TIMEOUT`, 5 proven framework presets (`node:test`, `pytest`, PHPUnit/Pest, Go, Rust), safe post-merge verify with rollback before worktree cleanup, per-repo `INSTALL_CMD`, and `LAND_MODE=pr`.
- Added concise `ARCHITECTURE.md` (`en`/`id` + `reference/architecture.md`), Database migrations & rollback checklist, risk-based execution tiers (`W-10`: Tier 0/1/2), `Quick defaults` setup preset, `WORKFLOW_VERSION` tracking, and the `codex-app-upgrade` skill for updating existing projects safely.
- Clarified `tester.md` mutation-check backup/restore rules, red-phase handoff in `router`, updated `codex-app-adopt` clash lists to include `scoper`, and added cross-OS automated tests + GitHub Actions CI.

## 0.3.0 (2026-11-14)
- UI design flow and 3-mockup gate (W-10): added `DESIGN.md` (`templates/DESIGN.md` and `templates/id/DESIGN.md`), automatic `references/{brand,inspiration,mockups}/` directory setup, `reference/design.md`, the `designer` role prompt, and the `ui-design` skill.
- Adapted numerical art-direction and layout discipline from [Leonxlnx/taste-skill](https://github.com/Leonxlnx/taste-skill) (99.99% proportional fidelity bar, 92% to 95% neutral / <=3% accent color ratio, strict spacing scale, floor and ceiling screen anatomy, unhurried studio craftsmanship mindset) and integrated browser discovery and verification workflows for [vercel-labs/agent-browser](https://github.com/vercel-labs/agent-browser).
- Compact visual briefing: the router briefs `designer` in 6 to 8 lines pointing to `PRD.md` and `references/` rather than writing long prose descriptions; `designer` inspects reference images directly and builds 3 contrasting HTML mockups (`references/mockups/option-1..3.html`) verified at `1440x900` and `390x844` before locking `DESIGN.md`.

## 0.2.0 (2026-11-14)
- Token efficiency for the router: added lightweight `scoper` role prompt (`codex-mini-latest` default) so the router prepares ticket drafts without reading raw source files into its own context; added composite `tools/wt.sh check` and `tools/wt.sh land` subcommands; earlier `/compact` cadence after every completed ticket pair.
- Owner replies and Terms: concise 8-to-10-line summary format (Done, Next, Needs your decision) that always writes `<ID> (<short title>)` instead of bare IDs; expanded `## Terms` in `AGENTS.md` so standard software engineering terms stay in English when replying in another language.

## 0.1.0 (2026-11-14)
- First version for OpenAI Codex: `plugin.json` manifest, `codex-app-adopt` and `codex-app-bootstrap` setup skills, `.codex/agents/` role prompts (`worker.md`, `tester.md`, `reviewer.md`, `Explore.md`) dispatched via `codex exec` with OpenAI Codex models (`gpt-5-codex`, `codex-mini-latest`), `.codex/skills/router/` entry skill plus five discipline skills, consolidated `AGENTS.md` project rules (English and Bahasa Indonesia in `templates/id/`), and PowerShell-safe `bash tools/*.sh` invocations.

