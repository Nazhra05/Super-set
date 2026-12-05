---
name: upgrade
description: Upgrade an existing App Project Workflow installation in this project to the latest plugin version. Updates tools, agents, bundled skills, and workflow rules (W-xx) safely after showing a clear diff plan, without overwriting PRD.md, ARCHITECTURE.md, TODO.md, HANDOFF.md, or project decisions.
disable-model-invocation: true
allowed-tools:
  - Bash(bash "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" *)
---

# Upgrade the App Project Workflow in an existing project

Setup material lives in the plugin folder, outside the project. Copy it into the project once with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" .` (run from the project root, at step 2 below). It creates `.workflow-setup/` with `templates/`, `reference/`, `README.md`, and `plugin.json`; read everything from there. Always delete `.workflow-setup/` at the end, also when the upgrade stops early.

Rules for this whole skill:
- Reply in the owner's language. Keep the project's existing document language (English or Bahasa Indonesia); code, identifiers, comments, and commits stay English.
- Never overwrite project-owned content (`PRD.md`, `ARCHITECTURE.md`, `TODO.md`, `HANDOFF.md`, `DECISIONS.md` sections B and C, custom rules/pitfalls/commands in `CLAUDE.md`, or `REPOS`/`COPY_FILES`/custom patterns in `tools/workflow.conf`).
- Never open `.env` files or print secrets. Never change application code. Never commit, push, or change branches unless the owner asks.
- Before claiming any step done, run the command and quote its output (`verification-before-completion`).

## 1. Detect current installation (read-only)
Confirm the project root with the owner, then inspect:
- `tools/workflow.conf`: read `WORKFLOW_VERSION` and `WORKFLOW_HARNESS` (if missing, record `pre-0.6 / unknown`).
- Existing workflow files: `CLAUDE.md`, `AGENTS.md`, `WORKFLOW.md`, `DECISIONS.md`, `ARCHITECTURE.md`, `tickets/_TEMPLATE.md`, `tools/*`, `.claude/agents/*`, `.claude/skills/*`, `.claude/settings.json`.
- Document language: detect whether the existing core docs are English or Indonesian.
- Git status: `git status --short`. If workflow files have uncommitted changes, report them and ask before touching them.

If this project does not have the workflow installed yet (no `WORKFLOW.md` and no `tools/workflow.conf`), stop and suggest `/app-project-workflow:adopt` or `/app-project-workflow:bootstrap` instead.

## 2. Stage the new plugin material
Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/stage.sh" .`. Read the target version from `.workflow-setup/plugin.json`. If `WORKFLOW_VERSION` already matches the target version, tell the owner and ask whether to force a re-check or stop and delete `.workflow-setup/`.

## 3. Build the upgrade plan (read-only)
Compare the project's current files against `.workflow-setup/templates/` (or `templates/id/` for Indonesian core docs) and classify every file into four clear groups:
1. **Replace after approval (workflow engine files):**
   - `tools/guard.sh`, `tools/verify.sh`, `tools/wt.sh`, `tools/vault.sh`, `tools/statusline.js`
   - Bundled skills in `.claude/skills/` (`verification-before-completion`, `systematic-debugging`, `test-driven-development`, `receiving-code-review`, `writing-plans`, `NOTICE`, `LICENSE-superpowers`)
2. **Smart merge (preserve project values and overrides):**
   - `tools/workflow.conf`: keep existing `REPOS`, `COPY_FILES`, `INSTALL_CMD`, `WORKTREE_LINK_DIRS`, `RESIDUAL_CACHE_DIRS`, `LAND_MODE`, custom regex patterns; add any missing keys (for example `WORKTREE_LINK_DIRS`, `RESIDUAL_CACHE_DIRS`, `VERIFY_TIMEOUT`, `LAND_MODE`, framework preset comments) and set `WORKFLOW_VERSION` and `WORKFLOW_HARNESS='claude'`.
   - `.claude/agents/*.md`: preserve the project's chosen `model:` lines and `{{PROJECT_NAME}}` / `{{PROJECT_ROOT}}` values; update instructions and add any missing agents (for example `scoper.md`).
   - `tickets/_TEMPLATE.md`, `WORKFLOW.md`, `DECISIONS.md` section A (`W-xx` only; never modify sections B or C), and `.gitignore` (append missing lines such as `.vault-cache/`, `tools/workflow.local.conf`, `!.env.example`, `!.env.template`).
3. **Optional new features and core docs (ask the owner):**
   - Any new core template missing in the project (for example `ARCHITECTURE.md`), offered as optional rather than forced.
   - Optional external Agent Vault (W-11, `.workflow-setup/reference/vault.md`): if not yet configured, ask whether to skip, link an existing vault (`tools/vault.sh link "<path>"`), or initialize a minimal external starter vault (`tools/vault.sh init "<path>" --link`).
   - Optional `first-time-user-review` skill (web UI projects only): if the project has a web UI and `.claude/skills/first-time-user-review/` is not installed yet, offer to install it (stays dormant until a completed UI user-journey milestone and owner approval; if already installed with custom `personas/05+` files, update protocol files without overwriting project-added personas).
4. **Untouched (never overwritten):**
   - `PRD.md`, `TODO.md`, `HANDOFF.md`, `DECISIONS.md` sections B and C, project-specific sections of `CLAUDE.md`, `tools/workflow.local.conf` (local machine overrides), and all application code.

Present the plan in plain language (old version -> new version, file counts, and summary of behaviour changes) and wait for the owner's yes.

## 4. Apply the approved changes
1. Apply approved replacements and merges. Preserve LF line endings on `tools/*.sh` and `tools/workflow.conf`, and run `chmod +x tools/*.sh` (remind the owner about `git update-index --chmod=+x tools/*.sh` on Windows before committing).
2. Confirm no unreplaced `{{PLACEHOLDER}}` remains in any updated file (`grep -rn "{{" ...` must print nothing).
3. If the owner opted into a new optional doc (such as `ARCHITECTURE.md`), follow its guide in `.workflow-setup/reference/` and add it to the `CLAUDE.md` document map.

## 5. Smoke test and clean up
1. Run the throwaway smoke test from `.workflow-setup/reference/install-steps.md` section 4 (`wt.sh add`, `guard.sh` OK and OUT-OF-SCOPE, `verify.sh`, `wt.sh rm` refuse + `WT_DISCARD=1`, delete `tickets/SMOKE.md`).
2. Delete `.workflow-setup/` and confirm with `ls -A` that it is gone.
3. Report in the owner's language: version change (`old -> new`), files updated/merged/skipped, smoke test output, any manual follow-ups, and confirm nothing was committed.
