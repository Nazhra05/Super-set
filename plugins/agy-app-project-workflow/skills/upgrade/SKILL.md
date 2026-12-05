---
name: upgrade
description: Use this skill when the user asks to upgrade, update, or sync an existing App Project Workflow installation in this project to the latest plugin version. Updates tools, subagents, bundled skills, and workflow rules (W-xx) safely after showing a clear plan, without overwriting PRD.md, ARCHITECTURE.md, TODO.md, HANDOFF.md, or project decisions.
---

# Upgrade the App Project Workflow in an existing project

Setup material lives in the plugin folder (two directories above this `SKILL.md` file: `<plugin-root>`). Copy it into the project once with `bash "<plugin-root>/scripts/stage.sh" .` (run from the project root, at step 2 below). It creates `.workflow-setup/` with `templates/`, `reference/`, `README.md`, and `plugin.json`; read everything from there. Always delete `.workflow-setup/` at the end, also when the upgrade stops early.

Rules for this whole skill:
- Reply in the owner's language. Keep the project's existing document language (English or Bahasa Indonesia); code, identifiers, comments, and commits stay English.
- Never overwrite project-owned content (`PRD.md`, `ARCHITECTURE.md`, `TODO.md`, `HANDOFF.md`, `DECISIONS.md` sections B and C, custom rules/pitfalls/commands in `AGENTS.md`, or `REPOS`/`COPY_FILES`/custom patterns in `tools/workflow.conf`).
- Never open `.env` files or print secrets. Never change application code. Never commit, push, or change branches unless the owner asks.
- On Windows, `run_command` runs in PowerShell; always prefix shell scripts with `bash ` (or your Git for Windows `bin/bash.exe` path if `bash` is not on PATH).
- Before claiming any step done, run the command and quote its output (`verification-before-completion`).

## Execution discipline (follow literally)
Work like a checklist:
1. Do one numbered step at a time, in order. Never merge two steps into one turn and never skip a step.
2. After each step write one line `Step <n> done: <evidence>` quoting real command output or the owner's answer.
3. After every `ask_question`, stop and wait for the answer.
4. Run one command per call when verifying or smoke-testing.
5. If a command fails, quote the error, diagnose once, and never retry blindly.

## 1. Detect current installation (read-only)
Confirm the project root with the owner, then inspect:
- `tools/workflow.conf`: read `WORKFLOW_VERSION` and `WORKFLOW_HARNESS` (if missing, record `pre-0.4 / unknown`).
- Existing workflow files: `AGENTS.md`, `WORKFLOW.md`, `DECISIONS.md`, `ARCHITECTURE.md`, `tickets/_TEMPLATE.md`, `tools/*`, `.agents/agents/*`, `.agents/skills/*`, `.agents/hooks.json`.
- Document language: detect whether the existing core docs are English or Indonesian.
- Git status: `git status --short`. If workflow files have uncommitted changes, report them and ask before touching them.

If this project does not have the workflow installed yet (no `WORKFLOW.md` and no `tools/workflow.conf`), stop and suggest the `adopt` or `bootstrap` skill instead.

## 2. Stage the new plugin material
Run `bash "<plugin-root>/scripts/stage.sh" .`. Read the target version from `.workflow-setup/plugin.json`. If `WORKFLOW_VERSION` already matches the target version, tell the owner and ask whether to force a re-check or stop and delete `.workflow-setup/`.

## 3. Build the upgrade plan (read-only)
Compare the project's current files against `.workflow-setup/templates/` (or `templates/id/` for Indonesian core docs) and classify every file into four clear groups:
1. **Replace after approval (workflow engine files):**
   - `tools/guard.sh`, `tools/verify.sh`, `tools/wt.sh`, `tools/vault.sh`, `tools/env-guard.js`
   - Bundled discipline skills in `.agents/skills/` (`verification-before-completion`, `systematic-debugging`, `test-driven-development`, `receiving-code-review`, `writing-plans`, `NOTICE`, `LICENSE-superpowers`)
2. **Smart merge (preserve project values and overrides):**
   - `tools/workflow.conf`: keep existing `REPOS`, `COPY_FILES`, `INSTALL_CMD`, `WORKTREE_LINK_DIRS`, `RESIDUAL_CACHE_DIRS`, `LAND_MODE`, custom regex patterns; add any missing keys (`WORKTREE_LINK_DIRS`, `RESIDUAL_CACHE_DIRS`, `VERIFY_TIMEOUT`, `LAND_MODE`, framework preset comments) and set `WORKFLOW_VERSION` and `WORKFLOW_HARNESS='antigravity'`.
   - `.agents/agents/*.md` and `.agents/skills/router/SKILL.md`: preserve the project's `{{PROJECT_NAME}}`, `{{PROJECT_ROOT}}`, and chosen model tiers; update instructions and tools, and add any missing subagents (such as `scoper.md`).
   - `.agents/hooks.json`, `tickets/_TEMPLATE.md`, `WORKFLOW.md`, `DECISIONS.md` section A (`W-xx` only; never modify sections B or C), and `.gitignore` (append missing lines such as `.vault-cache/`, `tools/workflow.local.conf`, `!.env.example`, `!.env.template`).
3. **Optional new features and core docs (ask the owner):**
   - Any new core template missing in the project (for example `ARCHITECTURE.md`), offered as optional rather than forced.
   - Optional external Agent Vault (W-11, `.workflow-setup/reference/vault.md`): if not yet configured, ask whether to skip, link an existing vault (`bash tools/vault.sh link "<path>"`), or initialize a minimal external starter vault (`bash tools/vault.sh init "<path>" --link`).
   - Optional `first-time-user-review` skill (web UI projects only): if the project has a web UI and `.agents/skills/first-time-user-review/` is not installed yet, offer to install it (stays dormant until a completed UI user-journey milestone and owner approval; if already installed with custom `personas/05+` files, update protocol files without overwriting project-added personas).
4. **Untouched (never overwritten):**
   - `PRD.md`, `TODO.md`, `HANDOFF.md`, `DECISIONS.md` sections B and C, project-specific sections of `AGENTS.md`, `tools/workflow.local.conf` (local machine overrides), and all application code.

Present the plan in plain language (old version -> new version, file counts, and summary of behaviour changes) and wait for the owner's yes with `ask_question`.

## 4. Apply the approved changes
1. Apply approved replacements and merges. Preserve LF line endings on `tools/*.sh` and `tools/workflow.conf`, and run `chmod +x tools/*.sh` (remind the owner about `git update-index --chmod=+x tools/*.sh` on Windows before committing).
2. Confirm no unreplaced `{{PLACEHOLDER}}` remains in any updated file.
3. If the owner opted into a new optional doc (such as `ARCHITECTURE.md`), follow its guide in `.workflow-setup/reference/` and add it to the `AGENTS.md` document map.

## 5. Smoke test and clean up
1. Run the throwaway smoke test from `.workflow-setup/reference/install-steps.md` section 4 (`wt.sh add`, `guard.sh` OK and OUT-OF-SCOPE, `verify.sh`, `wt.sh rm` refuse + `WT_DISCARD=1`, delete `tickets/SMOKE.md`).
2. Delete `.workflow-setup/` and confirm it is gone.
3. Report in the owner's language: version change (`old -> new`), files updated/merged/skipped, smoke test output, any manual follow-ups, and confirm nothing was committed.
