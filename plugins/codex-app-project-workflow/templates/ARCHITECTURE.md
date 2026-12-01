# ARCHITECTURE.md: technical boundaries for {{PROJECT_NAME}}

Last updated: {{SETUP_DATE}}. Short on purpose (W-09). This document locks **how parts fit together** between `PRD.md` (what and why) and `tickets/` (per-task implementation). No status numbers here.

Architectural contracts change only with the owner's agreement, and each change gets a line in History (and a `D-xx` entry in `DECISIONS.md` when a trade-off was made). Anything undecided is written as `TBD (see DECISIONS.md)` and never invented by agents.

## 1. Module and layer map
Folder layout and responsibility boundaries (which layer may depend on which).
{{ARCH_MODULES}}

## 2. Core data model and canonical schema
Main entities, ownership, and the canonical schema / migration location (`SOURCE_OF_TRUTH`).
{{ARCH_DATA_MODEL}}

## 3. API contracts and error convention
Endpoint or command shape, response envelope, error format, and versioning rules (or `Not applicable`).
{{ARCH_API_CONTRACTS}}

## 4. Auth and RBAC boundaries
Authentication mechanism (session, token, API key) and the exact layer where authorization and tenancy checks are enforced.
{{ARCH_AUTH_RBAC}}

## 5. Non-negotiable constraints
Hard technical rules every ticket must respect (for example performance budgets, external API limits, forbidden imports, or database separation rules).
{{ARCH_CONSTRAINTS}}

## 6. History
{{ARCH_HISTORY}}
