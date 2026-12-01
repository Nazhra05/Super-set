---
name: adopt
description: Use this skill when the user asks to adopt, set up, or initialize the App Project Workflow (router skill, worker, tester, reviewer, Explore subagents, ticket board, worktree guard tools) in an existing software project that already has code, docs, or its own agent setup. Surveys the project first, drafts a PRD from what is built, asks instead of guessing, merges instead of overwriting.
---

# Adopt the workflow into an existing project

Setup material lives in the plugin folder (two directories above this `SKILL.md` file: `<plugin-root>`). Copy it into the project once with `bash "<plugin-root>/scripts/stage.sh" .` (run from the project root, at the step named below). It creates `.workflow-setup/` with `templates/`, `reference/`, and `README.md`; read everything from there. Delete `.workflow-setup/` at the end of the setup, also when the setup stops early.

Rules for this whole skill:
- Reply in the owner's language. Documents go into the project in the document language chosen in the interview (English or Indonesian); code, identifiers, comments, and commits are always English.
- Never guess a name, command, branch, or number. Read it from the project or ask with `ask_question`. A found value is offered as the first option to confirm, marked `(Recommended)`, not written silently.
- Never open `.env` files or print secrets. Never change application code. Read setup material only from `.workflow-setup/`. Never commit, push, or change branches unless the owner asks.
- On Windows, `run_command` runs in PowerShell; always prefix shell scripts with `bash ` (or your Git for Windows `bin/bash.exe` path if `bash` is not on PATH).
- Before claiming any step done, run the command and quote its output (`verification-before-completion`).

## Execution discipline (follow literally)
This setup has many steps and several of them wait for the owner. Work like a checklist:
1. Do one numbered step at a time, in order. Never merge two steps into one turn and never skip a step because it "looks done".
2. After each step write one line `Step <n> done: <evidence>`, where the evidence is the command you ran and the last lines of its real output, or the owner's answer. No evidence means the step is not done.
3. After every `ask_question`, stop and wait for the answer. Do not continue on an assumed answer, and do not answer for the owner.
4. Before each step, re-read its section in `.workflow-setup/reference/` instead of working from memory; the files are short.
5. Run one command per call when verifying or smoke-testing so failures stay easy to trace.
6. If a command fails, quote the error, say what you will do, and do it once; never retry the same command blindly.

## 1. Survey (read-only)
Confirm the project root with the owner, then collect, with evidence (`path` or command output):
- **Repos:** `git rev-parse --show-toplevel`, `git status --short`, `git branch -a`, `git remote -v`, and nested repos. Note dirty trees; do not touch them.
- **Existing agent setup:** `AGENTS.md` (root and nested), `GEMINI.md`, `CLAUDE.md`, `.agents/agents/`, `.agents/skills/`, `.agents/hooks.json`, `.claude/`. List name clashes with the five subagents (`scoper`, `worker`, `tester`, `reviewer`, `Explore`) and the six skills (`router` plus the five discipline skills).
- **Work tracking and decisions:** any TODO, backlog, roadmap, changelog, ADR, or decision files.
- **Product docs and behaviour:** any PRD, spec, or feature list; routes or endpoints, pages or screens, CLI commands, and test names that show what the app does.
- **Stack and commands:** `package.json` scripts, `composer.json`, `pyproject.toml`, `Makefile`, CI config. Candidate test, lint, type-check, build, install commands per repo.
- **Source of truth for names:** database schema files, type definitions, API specs.
- **Shared resources:** local database, fixed dev-server ports, upload folders used by tests.

## 2. Stage the setup material
Run the stage script (`bash "<plugin-root>/scripts/stage.sh" .`). It is the only file this skill adds before the owner approves the file list.

## 3. Baseline (read-only commands)
Run the test command of each repo once and record the real result with the date. A failing or slow suite is a finding, not a blocker: record it for `HANDOFF.md` and the Inbox. Do not fix anything. State that existing tests are not yet proven genuine (W-01).

## 4. Interview
Follow `.workflow-setup/reference/setup-interview.md`. Offer what the survey found as the first option of each question, prefixed with `(Recommended)`. Also ask:
- For each clash found in step 1: which version wins, or how to merge.
- Which existing rules in the current `AGENTS.md` / `GEMINI.md` / `CLAUDE.md` must stay as they are.
- Whether existing TODO items should be imported into the `TODO.md` Inbox (default: yes, imported as Inbox, never executed).
- Which existing docs to list in the document map.

## 5. Product requirements (PRD) and architecture summary
Follow `.workflow-setup/reference/prd.md`, section "Adopt": keep an existing PRD or draft one from what is built, and let the owner confirm each requirement. Then follow `.workflow-setup/reference/architecture.md`, section "Adopt": keep an existing architecture doc or draft a concise `ARCHITECTURE.md` from observed files and let the owner confirm.

## 6. Map existing content into the templates
- Existing instructions: each rule goes to the matching section of `AGENTS.md`. A rule that conflicts with the workflow becomes a question for the owner, or a project decision `D-01...` in `DECISIONS.md` that overrides a W-xx entry, with the reason.
- Existing tasks: Inbox entries in `TODO.md` with a link to the source. The execution order stays empty unless the owner names tickets.
- Existing decisions: summarized under "B. Project decisions" with a pointer to the original file; the original stays where it is.
- Proven pitfalls: only facts from the survey that a command proved (for example "suite needs local MySQL running", shown by a failing run).
- `HANDOFF.md`: current state from step 1 and 3, next step agreed with the owner.

## 7. Install
Follow `.workflow-setup/reference/install-steps.md` in full: file list approval, merge rules, placeholders, `.gitignore`, smoke test, report.

## 8. Report
In the owner's language, plain words: what was installed, what was merged and where, what was found (dirty trees, failing tests, clashes, secrets risk), how the PRD was made and its open questions, the smoke test output, what is not verified, decisions waiting for the owner, and how to start the router session (`router` skill).

