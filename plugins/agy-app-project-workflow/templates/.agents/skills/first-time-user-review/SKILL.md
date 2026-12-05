---
name: first-time-user-review
description: >-
  Run an independent, multi-persona, black-box first-time user experience review
  of a live web application via Vercel agent-browser, producing isolated
  Markdown reports per persona plus an execution summary. Run only when the
  owner requests or approves it (typically at a completed end-to-end UI milestone).
---

# First-Time User Review

Orchestrate an independent, multi-perspective, black-box product experience review of a live web application from the standpoint of a first-time user.

This is a product experience review, not a source code audit, security review, or DOM/implementation inspection. Never run this skill automatically without owner approval.

## Required and Configurable Inputs

Collect or confirm these parameters before running the review (propose defaults from the workspace when available):

| Parameter | Description | Example |
|---|---|---|
| `TARGET_URL` | Live URL of the application entry screen | `http://localhost:3000` |
| `REVIEW_SCOPE` | End-to-end user journey and exact stages to complete in sequence | `Landing screen, onboarding, core workflow steps 1-4, completion/exit state` |
| `PRODUCT_CONTEXT` | Plain-language summary of what the product is, who it is for, and its intended user/domain goals (no source code or implementation details) | `Personal expense tracker web app for freelance designers` |
| `OUTPUT_DIR` | Directory where individual reports and execution summary are saved | `reports/first-time-user-review` |
| `VIEWPORTS` | Desktop (required) and mobile viewport dimensions | Desktop `1440x900` (primary), Mobile `390x844` (mandatory for Persona 3) |
| `BROWSER_EXECUTABLE` | Optional browser executable path if Chrome is not installed (for example Microsoft Edge or Chromium) | `<path-to-browser-executable>` |
| `KNOWN_WIP_CONSTRAINTS` | Optional list of intentionally unbuilt routes, demo-auth shortcuts, or temporary preview flags so reviewers focus on the active scope | `Only landing and core flow are in scope; /settings and /billing are not built yet` |
| `RESET_STATE_CMD` | Optional orchestrator-only command to restore a clean first-time user state between reviewers if progress persists server-side | None, or DB seed/reset command |

## Skill Layout and Extensible Personas

Read only the companion files needed for each phase:

1. **Orchestration (this file):** inputs, pre-flight check, sequential isolated dispatch, post-run validation, and execution summary.
2. **Browser Protocol:** [browser-protocol.md](./browser-protocol.md) (Vercel `agent-browser` CLI workflow, strict black-box rules, session isolation, and evidence capture).
3. **Report Structure & Severity:** [report-structure.md](./report-structure.md) (Sections A through I, finding fields, severity definitions, and execution summary format).
4. **Independent Reviewer Personas (`personas/NN-*.md`):** discover and execute all `NN-*.md` files in `personas/` in strict numerical order. Default built-in personas:
   1. [01-first-time-user.md](./personas/01-first-time-user.md): Real Time-Constrained First-Time User
   2. [02-task-skeptic.md](./personas/02-task-skeptic.md): Task-Completion & Edge-Case Skeptic
   3. [03-ui-ux-expert.md](./personas/03-ui-ux-expert.md): UI/UX and Visual Design Expert (desktop + mobile)
   4. [04-domain-expert.md](./personas/04-domain-expert.md): Domain Accuracy & Credibility Reviewer
   - **Project-specific extension:** projects may add `05-<slug>.md`, `06-<slug>.md`, and so on to `personas/` (for example pedagogy, accessibility, or compliance personas). They are discovered and executed automatically in numerical order.

## Pre-Execution Validation

Verify all of the following before launching Persona 1:

1. **Browser CLI ready:** confirm `agent-browser --version` succeeds. If `agent-browser` is not installed, stop cleanly, tell the owner it is missing (for example `npm install -g agent-browser`), and do not claim any review occurred. If Chrome is not installed, verify `BROWSER_EXECUTABLE` works with `--executable-path`.
2. **Application reachable:** confirm `TARGET_URL` responds and loads the expected entry screen in a clean browser session. Close the check session afterward.
3. **Output directory clean:** ensure `{OUTPUT_DIR}` and `{OUTPUT_DIR}/screenshots` exist. Add `{OUTPUT_DIR}/screenshots/` to `.gitignore` (or confirm it is ignored) so large PNG dumps are not accidentally committed.
4. **Isolation verified:** confirm no shared findings document exists and each persona will run in a fresh isolated subagent with a unique `agent-browser --session <persona-slug>` name.

If `TARGET_URL` is unreachable or a required browser dependency fails, stop execution, record the exact blocker in `{OUTPUT_DIR}/execution-summary.md`, and do not claim any review occurred.

## Sequential Execution Protocol (Google Antigravity)

Execute the discovered personas **strictly one at a time** in numerical order. Wait for each subagent notification (reactive wakeup) and verify its report file exists before invoking the next persona.

1. Call `define_subagent` once to register a dedicated black-box subagent type named `first-time-user-reviewer` (`EnableWriteTools: true`, needed solely for running `agent-browser`, viewing its own screenshots via `read_file`, and writing its own Markdown report).
2. Its `SystemPrompt` MUST enforce the black-box rules in [browser-protocol.md](./browser-protocol.md): never read application source code, repository files, config files, docs outside this skill's folder, or any other persona's report or screenshots; never run DOM inspection (`eval`, `get html`, `get attr`, `get styles`, `console`, `errors`, `cookies`, `storage`, `network`, or DevTools).
3. Call `invoke_subagent` (`TypeName: "first-time-user-reviewer"`) once per persona with a distinct `Role`, passing ONLY:
   - `TARGET_URL`, `REVIEW_SCOPE`, neutral `PRODUCT_CONTEXT`, and `KNOWN_WIP_CONSTRAINTS` (if any)
   - Paths to its own persona file (`personas/<NN>-<slug>.md`), `browser-protocol.md`, and `report-structure.md`
   - Its unique `agent-browser` session ID (e.g., `ftur-01-user`, `ftur-02-skeptic`, `ftur-03-uiux`, `ftur-04-domain`)
   - Its own screenshot folder (`{OUTPUT_DIR}/screenshots/<NN>-<slug>/`) and output report path (`{OUTPUT_DIR}/<NN>-<slug>.md`)
   - `BROWSER_EXECUTABLE` (if needed) and `VIEWPORTS`
4. NEVER pass any other persona's report, summary, findings, consolidated issue list, source file paths, component names, or internal architecture notes.
5. **State reset between personas:** if the app persists user progress across browser sessions (for example in a shared dev database), run `RESET_STATE_CMD` between personas so each reviewer starts from a genuine first-time state, and document the reset in `execution-summary.md`.

## Post-Execution Validation

After all personas complete (or stop on a documented blocker), verify:

1. Every expected `<NN>-<slug>.md` report file exists in `{OUTPUT_DIR}`.
2. Each report contains Sections A through I, grounded observable evidence, honest severity labels, and coverage of every stage in `REVIEW_SCOPE` (or documented access blockers).
3. Each persona closed its `agent-browser` session cleanly and did not inspect source code or reference another persona's report.
4. Every report preserves its own distinct voice and independent judgment (no merged or flattened viewpoints).
5. Write `{OUTPUT_DIR}/execution-summary.md` using the Execution Summary format in [report-structure.md](./report-structure.md). Do not overwrite individual reports.
