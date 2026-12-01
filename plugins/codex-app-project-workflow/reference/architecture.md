# Architecture summary: two ways to write it

Shared by the `codex-app-adopt` and `codex-app-bootstrap` skills. The template is `TEMPLATES/ARCHITECTURE.md` (`.workflow-setup/templates/ARCHITECTURE.md`). Keep it short (roughly one page, W-09): it prevents architectural drift across tickets without becoming a long design essay.

## Rules for both
- Write only what the owner confirmed or what the codebase proves (`path` evidence). Never invent tables, routes, middleware, or layer boundaries; write `TBD (see DECISIONS.md)` for anything still open.
- Ask at most 4 numbered questions per turn. Reply in the owner's language; `ARCHITECTURE.md` is in the chosen document language.
- If the project already has an architecture doc (found in `adopt`), offer "Keep the existing document as the architecture doc (Recommended)" first; point to it in `AGENTS.md` instead of duplicating it.
- Show the short draft to the owner alongside the PRD draft before installing files, and apply any edits first.
- Fill the placeholders: `{{ARCH_MODULES}}`, `{{ARCH_DATA_MODEL}}`, `{{ARCH_API_CONTRACTS}}`, `{{ARCH_AUTH_RBAC}}`, `{{ARCH_CONSTRAINTS}}`, `{{ARCH_HISTORY}}` (one line: date, first version, and how it was written).

## Bootstrap: keep it light and honest
Build on the stack and PRD answers, then ask only what is already known (at most 2 to 3 short questions):
1. Planned module/folder split and core entities (or `TBD` if stack is not decided yet).
2. API/error format convention and auth/RBAC boundary (or `Not applicable` for a pure CLI/library).
3. Any hard technical constraints (separate test DB, offline requirement, rate limits, hosting limits).

Anything undecided stays `TBD (see DECISIONS.md)` and becomes an early task or `Waiting decision` entry rather than a guess.

## Adopt: document what actually exists
1. Inspect the real directory tree, schema/migration files, route/controller/service layers, error handlers, and auth middleware found during step 1 (Survey).
2. Draft the 5 short sections from observed files only (cite real paths). Mark unclear boundaries or mixed patterns as `Partial` or `Open` notes for the owner instead of pretending the codebase is cleaner than it is.
3. Ask the owner to confirm the draft and flag any architectural constraints new tickets must follow (for example "controllers never query the DB directly; always go through services").
