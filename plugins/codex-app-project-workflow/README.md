# App Project Workflow (OpenAI Codex)

**Make OpenAI Codex a careful teammate on your software project.** This plugin sets up a project so Codex plans before it builds, proves its work with real test runs, stays inside the task you gave it, and leaves notes for the next session.

Part of the [Super-set](../../README.md) repository.

## Is it for you?
Use it if you build an app, website, API, or any code project with OpenAI Codex (`codex` CLI or Codex desktop/IDE), alone or in a small team, and you have seen things like:
- The agent changing files when you only asked a question.
- "All tests pass" when they did not, or tests quietly weakened or deleted.
- Edits far outside what you asked for, or code nobody needed.
- Every new session starting from zero.

**When not to use it:** a one-off script or a quick experiment (the setup and the ticket flow are more process than you need), or a folder that is not a git repository and will not become one (the worktrees and the guard need git). For videos, animation, or motion graphics, use `codex-content-project-workflow` instead.

## What it does for you
| Problem | What the plugin sets up |
|---|---|
| Unclear what to build | `PRD.md`: what and why, each requirement with an ID, a status, and evidence. Setup writes it with you. |
| Lost context between sessions | `HANDOFF.md` (where things stand), `TODO.md` (one work board), `DECISIONS.md` (why) |
| Claims without proof | Rules in `AGENTS.md` that "done" needs command output just run; new tests must fail first; security logic gets a mutation check |
| Scope creep and weakened tests | Each job is a ticket with an Allow list; `tools/guard.sh` fails on files outside it, deleted tests, skip markers, or fewer assertions |
| Big jobs in one long run | The `router` skill plans tickets; `worker`, `tester`, and `reviewer` role prompts in `.codex/agents/` each do one ticket in its own git worktree via `codex exec`; the router re-checks before merging |

## How a job runs
1. You put work on the board (`TODO.md`), or ask the router to plan it.
2. The router writes a ticket: goal, files allowed, checks to run.
3. A `worker` (and a `tester` for risky logic) does the ticket in a separate worktree via `codex exec --full-auto -m <model> -C <worktree>`.
4. The router runs `bash tools/guard.sh` and `bash tools/verify.sh` itself; a `reviewer` looks at risky changes via `codex exec --sandbox read-only`.
5. Only then is it merged, and the board and notes are updated.

You can also skip the router and talk to Codex as usual; the rules in `AGENTS.md` still apply automatically.

## Setup
| Skill | Use when | What it does |
|---|---|---|
| `codex-app-adopt` | The project already has code, docs, or its own agent setup | Reads the project first, records a test baseline, keeps an existing PRD or drafts one from what is built, asks in concise numbered multiple-choice questions instead of guessing, merges existing rules and tasks, never overwrites |
| `codex-app-bootstrap` | New or empty folder | Interviews you, writes a first PRD and concise `ARCHITECTURE.md`, sets up the repo layout and the docs, no app scaffolding |
| `codex-app-upgrade` | A project already using an older version of this workflow | Detects `WORKFLOW_VERSION`, shows a diff plan, and updates tools, role prompts, bundled skills, and `W-xx` rules without overwriting your `PRD.md`, `ARCHITECTURE.md`, `TODO.md`, `HANDOFF.md`, or project decisions |

Both explain the defaults below and ask which to change, show the list of files before writing, smoke-test the tools, and end with a plain-language report. Nothing is committed unless you ask.

### Installing the setup skills in Codex
Copy the two setup skill folders (`skills/codex-app-adopt` and `skills/codex-app-bootstrap`) into `~/.codex/skills/`, and set `CODEX_APP_WORKFLOW_ROOT` to the absolute path of `Super-set/plugins/codex-app-project-workflow` (or run `bash "<path-to>/Super-set/plugins/codex-app-project-workflow/scripts/stage.sh" .` in your project folder before invoking the skill). After setup the project is self-contained, so removing the setup skills later does not break the project.

## Daily use
The flow is identical in the OpenAI Codex CLI (`codex`) and the Codex desktop/IDE experience:
- Invoke the **`router`** skill (`$router` or ask Codex to "start the router session and work through `TODO.md`").
- Every ticket boundary is kept compact-ready (`TODO.md`, the ticket, and `HANDOFF.md` current; docs committed; no subagent running).

## Cost and model tiers
- During work: the router runs in your main session (`gpt-5-codex` recommended); `scoper`, `worker`, `tester`, and `Explore` default to `codex-mini-latest`; `reviewer` uses `gpt-5-codex` for security/auth work and `codex-mini-latest` otherwise. Each `codex exec` subagent re-reads its ticket and files, so the router does small jobs itself and uses `scoper` to locate `path:line` ranges without reading raw source files into its own context. You can change every model tier at setup.

## Opinionated defaults (and how to change them)
Setup explains these and asks which to change; afterwards, change them in the files named. To override a decision (W-xx), add a project decision (D-xx) in `DECISIONS.md` with the reason.

| Default | Why | Where |
|---|---|---|
| A question gets an answer, not file changes | Prevents unasked edits | `AGENTS.md` rule 1 |
| Approval only for irreversible actions; `LAND_MODE=merge` (solo) or `pr` (team/protected branch) | Waiting for a yes on reversible steps adds friction, not safety; PR mode supports protected branches | `WORKFLOW.md`, `tools/workflow.conf`, W-06 |
| Claims need fresh command output; tests prove red before green; mutation checks for security logic | "Passing" was reported for work that was not | `AGENTS.md` rule 5, W-01 |
| YAGNI: every line needs a user today | Code nobody calls | `AGENTS.md` rule 3, W-02 |
| Subagents never commit; the guard enforces the ticket's Allow list (`*` vs `**`) and test integrity | Scope creep, silent test weakening | `tools/guard.sh` |
| Reviewer model by risk (`gpt-5-codex` vs `codex-mini-latest`); execution tiers (Tier 0, 1, 2) and adaptive isolation (`direct` vs `isolated`) | Balances speed, build/token cost, and strict checks on security and migrations | `WORKFLOW.md`, W-05, W-10 |
| Tickets sized to about 60% of the agent turn limit | Cut-off agents leave no report | `tickets/_TEMPLATE.md`, W-07 |
| Docs in English or Bahasa Indonesia; code and commits in English; common terms in one form | Readable docs, one language for code | `AGENTS.md` rule 8, "Terms" |
| Proven guard presets for Jest/Vitest/Playwright, `node:test`, `pytest`, PHPUnit/Pest, Go, Rust | Only patterns proven fail-first to catch weakened tests | `tools/workflow.conf` |
| Optional external Agent Vault with full-file two-tier retrieval and self-trigger (off by default) | Reuse proven cross-project lessons without bloating context or losing rule checklists | `tools/vault.sh`, `reference/vault.md`, W-11 |
| Opt-in `first-time-user-review` skill (web UI projects only) | Black-box multi-persona browser review offered once at completed end-to-end UI milestones (never auto-run) | `.codex/skills/first-time-user-review/`, W-08 |

## What lands in the project
- Docs: `PRD.md`, `ARCHITECTURE.md`, `AGENTS.md`, `WORKFLOW.md`, `TODO.md`, `HANDOFF.md`, `DECISIONS.md`, `tickets/_TEMPLATE.md`, in English or Indonesian.
- `.codex/agents/`: `scoper.md`, `worker.md`, `tester.md`, `reviewer.md`, `Explore.md`.
- `.codex/skills/`: `router`, `verification-before-completion`, `systematic-debugging`, `test-driven-development`, `receiving-code-review`, `writing-plans`, plus optional `first-time-user-review` (web UI projects only).
- `tools/`: `workflow.conf`, `wt.sh` (worktrees + optional read-only `WORKTREE_LINK_DIRS` + rollback + overlap check + `status` + PR mode), `guard.sh` (scope + test integrity + Direct Execution `--snapshot`/`--baseline`), `verify.sh`, `vault.sh` (optional external Agent Vault sync/init).

## Requirements
- Git and OpenAI Codex CLI (`codex`).
- Bash: built in on macOS and Linux; on Windows, Git for Windows (Git Bash). All `.sh` tools are invoked with `bash tools/<script>.sh` so they run cleanly from Windows PowerShell.

## Layout of this plugin
```
plugin.json       Plugin manifest
skills/           codex-app-adopt, codex-app-bootstrap, codex-app-upgrade
reference/        setup-interview.md, prd.md, architecture.md, vault.md, install-steps.md
scripts/          stage.sh (copies setup material and plugin.json into the project)
templates/        everything copied into a project (English docs)
templates/id/     the docs in Indonesian
```

## License
MIT, see `LICENSE`. The five discipline skills in `templates/.codex/skills/` are adapted from [obra/superpowers](https://github.com/obra/superpowers) (MIT); attribution and changes are in `templates/.codex/skills/NOTICE`.
