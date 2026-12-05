# Optional external Agent Vault

An **Agent Vault** is an optional, personal knowledge base stored outside your project repository (shared across all your projects on your machine). It holds short, proven rules learned from recurring agent mistakes, organized for **two-tier retrieval** so agents never load the entire vault into context.

This feature is completely optional (W-11). Projects without a vault run with zero extra files and zero token overhead.

## Setup options (offered in `adopt` and `bootstrap`)

1. **Skip for now (Recommended for first-time users):** leave the vault unconfigured. `tools/vault.sh sync` exits `0` quietly. You can connect or initialize a vault later whenever you notice recurring mistakes across projects.
2. **Connect an existing external vault:** save its path locally (never committed to git) via:
   - `bash tools/vault.sh link "<path-to-your-vault>"` (writes `VAULT_PATH` to gitignored `tools/workflow.local.conf`), or
   - environment variable `AGENT_VAULT_PATH` (takes precedence over `tools/workflow.local.conf`).
3. **Initialize a minimal starter vault externally (opt-in):** after the owner confirms an external folder path outside the project repo (for example `~/agent-vault`), run:
   - `bash tools/vault.sh init "<path>" --link`
   - This creates only **three empty scaffold files** (`index.md`, `_TEMPLATE.md`, `_INBOX.md`), never overwriting existing files and never pre-filling untested rules.

## How it works in the ticket flow (anti-bloat)

1. **Read-only sync at session start:** the `router` runs `bash tools/vault.sh sync` once per session. When configured, it mirrors only `*.md` files (skipping hidden dot-folders like `.git` or `.obsidian` and `node_modules`) into gitignored `.vault-cache/`. It never modifies the external vault.
2. **Two-tier lookup in `scoper` (exact file paths, no summarizing):** when `.vault-cache/index.md` exists, `scoper` reads `.vault-cache/index.md` -> opens ONLY the matching `<domain>/index.md` -> matches the task against the `Trigger` column and records **at most 2 to 3 exact `<repo-root>/.vault-cache/<domain>/<rule>.md` file paths** in the ticket's `## Context` without summarizing them (short 20 to 50 line rules lose their concrete checklists when distilled).
3. **Direct full-file reading and self-trigger in `worker` and `reviewer`:** `worker` and `reviewer` read the listed full rule files directly before coding or reviewing. If a new concern arises mid-task that was not listed, they may check the `Trigger` table in `<repo-root>/.vault-cache/<domain>/index.md` and open only the matching rule file (never the entire vault).
4. **Project docs always win:** rules in `ARCHITECTURE.md`, `DECISIONS.md`, and `CLAUDE.md`/`AGENTS.md` always override general vault rules.

## Failure-Driven Vaulting (growing a vault without stalling shipping)

- Never pause shipping to write speculative rules for domains you have not hit yet.
- **Active vault rules stay 100% read-only from the project** (agents never edit `index.md` or `<domain>/*.md` from inside a project).
- **Approval-gated inbox capture:** when `reviewer`, `worker`, or `router` hits a recurring cross-project mistake worth remembering, it proposes at most one line under `Vault inbox candidate` in its report. The `router` asks the owner under **Needs your decision** (*"Add this candidate to `_INBOX.md`?"*) and runs:
  - `bash tools/vault.sh inbox "<domain>" "<what went wrong>" "<project or screen>" "<candidate rule>"`
  - **only after the owner says yes**. This command is strictly append-only to `<vault>/_INBOX.md` (never touches `index.md` or active rule files). Subagents never run it.
- After the ticket or session ends, the owner reviews `<vault>/_INBOX.md` and promotes only genuinely recurring lessons into a `<domain>/<rule>.md` file (using `_TEMPLATE.md`) plus one row in `<domain>/index.md`.

## Security and hygiene rules

- `tools/workflow.local.conf` and `.vault-cache/` are always gitignored (never committed to team or public repos).
- `tools/vault.sh sync` copies `*.md` files only, ignoring hidden directories and non-markdown files (such as `.env` or keys).
- `tools/vault.sh inbox` writes exclusively to `<vault>/_INBOX.md` (append-only, one sanitized line per call) and is only executed on explicit owner approval.
