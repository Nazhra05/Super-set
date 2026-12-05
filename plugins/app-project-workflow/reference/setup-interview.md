# Setup interview

Shared by the `adopt` and `bootstrap` skills. Ask with the AskUserQuestion tool, at most 4 questions per call. Never guess an answer: when the owner has not given it and it cannot be read from the project, ask. In `adopt`, propose answers found in the project as the first option ("(found in project)") so the owner only confirms.

Reply to the owner in the language they write in. Documents are written in the document language chosen below; code, identifiers, comments, and commits are always English.

Start by explaining the defaults in `.workflow-setup/README.md`, section "Opinionated defaults (and how to change them)", in the owner's language and in plain words, then offer two interview modes:
1. **Quick defaults (Recommended):** keep all standard workflow defaults (W-01 to W-11, recommended model defaults, `LAND_MODE=merge`, `docs/sessions` for session reports, external Agent Vault skipped unless you already have one to connect) and ask only the project-specific facts (name, summary, repos/branch, document language, verified commands, source of truth, PRD, and concise architecture summary). Record each chosen default transparently in the install summary.
2. **Customize all options:** walk through every table row below, including custom models per role, `LAND_MODE=pr`, custom report folder, optional external Agent Vault setup, and any overrides to W-xx rules (recorded as project decisions D-xx in `DECISIONS.md`).

## Answers to collect, and the placeholder each one fills

| Placeholder | Question | Notes |
|---|---|---|
| `{{PROJECT_NAME}}` | Project name | Short name used in docs and agent prompts. |
| `{{PROJECT_ROOT}}`, `{{PROJECT_ROOT_FWD}}` | Project root | Absolute path; `_FWD` is the same path with forward slashes (for `settings.json`). Never assume; confirm the current directory with the owner. |
| `{{PROJECT_SUMMARY}}` | What the project is, for whom, and why | Two to four sentences. |
| `{{OWNER_ROLE}}` | Who the owner is | For example "single developer", "small team lead". |
| `{{OWNER_LANGUAGE}}` | Language for replies to the owner | Default: the language the owner writes in. |
| (no placeholder) | Document language: English or Bahasa Indonesia | Recommended default: Bahasa Indonesia when the owner writes in Indonesian, otherwise English. Decides the source of the core docs in `install-steps.md` step 1. Agent prompts, skills, and tools stay English in both. |
| `{{PROJECT_TERMS}}` | Project terms: words of the app's domain or UI that stay in one form (for example "link", not "tautan") | Asked when replies or documents are not in English; rows `\| use \| do not mix with \|`. Offer terms seen in the project or the interview as options. None: one row `\| None yet. \| \|`. |
| `{{REPOS}}`, `{{REPO_TABLE}}` | Repos: alias, path from root, working branch, stack | Single repo: one line `app|.|main`. Multi-repo (docs root plus app repos): one line per app repo. `REPOS` lines go to `tools/workflow.conf` as `alias|path|branch` (or `alias|path|branch|install_cmd` when repos use different install commands); `REPO_TABLE` rows go to `CLAUDE.md`. |
| `{{INSTALL_CMD}}` | Default dependency install inside a fresh worktree | For example `npm ci --no-audit --no-fund`, `composer install`, `pip install -r requirements.txt`. Empty if none. For multi-repo projects with different stacks, put the repo-specific command in the optional 4th column of `REPOS`. For standard non-workspace Node.js repos (npm/yarn/pnpm), you may also activate `WORKTREE_LINK_DIRS` in `tools/workflow.conf` (for example `node_modules|package-lock.json`); leave `WORKTREE_LINK_DIRS` empty for Rust (`target/`), Python (`.venv/`), PHP (`vendor/`), and Go. |
| `{{LAND_MODE}}` | How `wt.sh land` finishes verified tickets | `merge` (Recommended for solo dev: `merge --no-ff` into the working branch and verify before removing the worktree) or `pr` (Recommended for teams or protected branches: push `t/<ID>` and open a Pull Request via `gh`). |
| `{{COMMANDS}}` | Test, lint, type-check, build, dev commands per repo | Run each once before writing it down (rule 5); write only the ones that ran, with the date. |
| `{{DEFAULT_VERIFY}}` | Default `verify` block for tickets | Usually the fast test and type-check commands. |
| `{{TEST_LOCATIONS}}`, `{{TEST_RULES}}` | Where business-logic tests live; project test rules | For example import style inside tests, test files that must not come back. Also check which test framework preset in `tools/workflow.conf` matches the stack (JS/TS Jest/Vitest/Playwright, `node:test`, `pytest`, PHPUnit/Pest, Go, Rust) and activate it. |
| `{{SOURCE_OF_TRUTH}}` | Files that define names (schema, types, routes) | Agents must verify names there. |
| `{{SHARED_RESOURCES}}` | Resources two tickets must not use at once | For example a local database, a dev-server port, an upload folder. "None" is a valid answer. |
| `{{IRREVERSIBLE_ACTIONS}}` | Project-specific actions that always need approval | For example deploy, production data, merge into the release branch. |
| `{{SESSION_REPORT_DIR}}` | Folder for router session reports | Default `docs/sessions` inside the project (committed). May be a folder outside the repo, such as a notes vault. |
| (no placeholder) | Optional external Agent Vault (W-11, see `reference/vault.md`) | Three choices: (1) **Skip for now (Recommended for first-time users)**, leaving `tools/vault.sh` dormant with zero overhead; (2) **Connect an existing external vault** (`tools/vault.sh link "<path>"` into gitignored `tools/workflow.local.conf`, or `AGENT_VAULT_PATH`); (3) **Initialize a minimal starter vault outside the repo** (`tools/vault.sh init "<path>" --link`, creating only `index.md`, `_TEMPLATE.md`, `_INBOX.md` after explicit owner confirmation of the external path). |
| (no placeholder) | Optional `first-time-user-review` skill (W-08, web UI projects only) | Offer only when the project has a web UI (skip for pure CLI/API/library repos). Installs `.claude/skills/first-time-user-review/` dormant; `router` proposes running it only when a complete end-to-end UI user journey finishes (never per isolated page, never auto-run). |
| `{{ROUTER_MODEL}}`, `{{WORKER_MODEL}}`, `{{TESTER_MODEL}}`, `{{EXPLORE_MODEL}}` | Model per role | Offer the defaults below with the recommendation, then ask whether to change any. |
| `{{EXTRA_DOCS}}` | Other project documents to list in the document map | `adopt`: existing docs found. `bootstrap`: usually none at first. |
| `{{PITFALLS}}` | Proven pitfalls | Only facts proven by command output. Empty list is fine: write "None yet." |
| `{{SETUP_DATE}}` | Today's date | ISO format. |
| (no placeholder) | Where the owner works: terminal, desktop app, IDE extension, or several | Decides the surface check in `install-steps.md` step 5. All surfaces use the same files and the same flow. |

The remaining placeholders (`{{CURRENT_STATE}}`, `{{NEXT_STEP}}`, `{{WAITING_OWNER}}`, `{{EXECUTION_ORDER}}`, `{{TASKS}}`, `{{INBOX}}`, `{{PROJECT_DECISIONS}}`, `{{WAITING_DECISIONS}}`) are filled by the skill from what it found and agreed with the owner. When there is nothing, write "None yet." rather than inventing content. Fill `{{WORKFLOW_VERSION}}` from `.workflow-setup/plugin.json` (`version` field) and set `{{WORKFLOW_HARNESS}}` to `claude`. The `{{PRD_*}}` placeholders in `PRD.md` are filled as described in `prd.md`, and the `{{ARCH_*}}` placeholders in `ARCHITECTURE.md` are filled as described in `architecture.md`.

## Model defaults and recommendation

Show this table, explain it in one or two sentences, then ask "Keep the defaults or change a role?".

| Role | Default | Why |
|---|---|---|
| router | `opus`, effort `medium` for routine queue runs (`high` for planning, Tier 2 security/migrations, or hard debugging; ask, never assume, which model the owner's plan offers) | Plans, writes briefs, judges security findings, merges. A weak router costs more in retries than it saves; lowering effort to `medium` on routine queues cuts token use safely. |
| worker | `sonnet`, effort low | Works inside a strict Allow list with a detailed brief. Raise to `opus` for a ticket that failed twice. |
| tester | `sonnet`, effort medium | Red-green and mutation checks need care but follow a fixed procedure. |
| reviewer | `opus` for auth, session, authorization, security; `sonnet` for tests and ordinary logic; none for text-only | Matches W-05. The router passes `model: sonnet` for the lower tier. |
| Explore, scoper | `haiku`, effort low | Only locates `path:line` and prepares read-only ticket drafts (`scoper`); never judges. |

Adjust the recommendation to what the owner says about their plan: on a plan with tight usage limits, a `sonnet` router with `opus` kept for security reviews is the cheaper option; say so as a trade-off, not as the default. When a model changes, edit the `model:` line in that agent file and the Roles table in `WORKFLOW.md`.
