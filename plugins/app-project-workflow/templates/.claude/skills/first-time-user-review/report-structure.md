# Standardized Report Structure and Severity Definitions

Every reviewer persona must produce one independent Markdown report following this exact structure. Write in clear, direct English (quote exact on-screen UI text in quotes regardless of UI language). Do not use em dashes in the document.

## 1. Severity Classification

Assign severity honestly based on real user impact. Do not inflate severity to make a report look thorough. Zero Critical or zero Major issues is valid when the evidence supports it.

### Critical
A fundamental blocker that prevents a first-time user from starting, understanding, navigating, or completing the intended flow.
- Examples: cannot access the core flow; a required button or form is unusable; a required step cannot be completed; a misleading state causes the user to fail or lose work.

### Major
A substantial problem that meaningfully damages comprehension, trust, usability, effectiveness, or the likelihood of completing the flow.
- Examples: entry screen fails to communicate why the user should continue; user becomes confused about a core concept or action; an important interaction creates heavy friction; domain or business logic shown on screen is inaccurate.

### Minor
A smaller issue that creates friction, inconsistency, distraction, or unnecessary cognitive effort without blocking the core flow.
- Examples: unclear microcopy; small visual or alignment inconsistencies; slightly awkward transitions; non-critical feedback gaps; minor readability concerns.

### Observation / Enhancement
An opportunity for improvement, an alternative direction, or a noteworthy observation that is not necessarily a defect.

## 2. Finding Entry Template

Every finding in Sections D and E MUST include all 9 fields below (plus its ID and short title). Use a persona-scoped prefix for Finding IDs (for example `P1-01`, `P2-01`, `P3-01`, `P4-01`).

```markdown
### [ID] Short descriptive title

- **Severity:** Critical | Major | Minor | Observation / Enhancement
- **Location:** Exact page, screen, or stage (e.g., Entry screen, Checkout / Step 2)
- **Observed:** Concrete factual description of what appeared or happened in the browser (quote exact visible text and cite screenshot filename when captured).
- **Expected / Needed:** What this persona expected, needed, or looked for at that moment.
- **Why It Matters (Persona Perspective):** Why this specifically matters from this reviewer's viewpoint.
- **User Impact:** Concrete effect on comprehension, trust, navigation, time, or task completion.
- **Suggested Direction:** Specific, actionable improvement grounded in the problem (avoid generic advice and avoid dictating low-level implementation unless essential).
- **Confidence:** High | Medium | Low
- **Evidence Basis:** Directly Observed | Inferred (note if any part is a subjective reaction or requires external verification)
```

### Anti-Generic Recommendation Guardrails

Never write vague recommendations such as:
- "Make the UI more engaging"
- "Improve the UX"
- "Make the design more modern"
- "Simplify the application"
- "Improve the visual hierarchy"

Always specify: (1) the exact screen/interaction, (2) the specific problem observed, and (3) the concrete change in user experience desired.

## 3. Required Individual Report Template

```markdown
# First-Time User Review: <Persona Name>

## A. Review Metadata
- **Reviewer Persona:** <Persona Name>
- **Review Date:** <YYYY-MM-DD>
- **Application URL:** <TARGET_URL>
- **Review Scope:** <REVIEW_SCOPE>
- **Browser CLI Used:** Vercel `agent-browser` CLI (version <x.y.z>) via <browser engine>
- **Execution Status:** Completed | Partial (with blockers) | Blocked
- **Stages Successfully Reviewed:** <Explicit list matching REVIEW_SCOPE>
- **Limitations Encountered:** <Explicit list of any tool, viewport, state, or access limitations, or "None">

## B. Executive Summary
Concise synthesis from this persona's perspective covering:
- Initial impression
- Whether the entry screen works
- Whether this persona would realistically continue
- Whether the reviewed user journey delivers its intended value
- The most significant overall concern

## C. First-Time User Experience
Narrative account of the end-to-end journey from entry to completion, explicitly identifying:
- Moments of clarity or interest
- Moments of confusion
- Moments of friction
- Moments of hesitation or drop-off risk
- Moments where the experience succeeds
- Whether the user understands what to do and why throughout the flow

## D. Major Concerns
All **Critical** and **Major** findings using the Finding Entry Template above.
If none were observed, state explicitly: "No Critical or Major concerns were observed."

## E. Minor Concerns
All **Minor** findings (and notable **Observation / Enhancement** items if not folded into Recommendations) using the Finding Entry Template above. Avoid padding with trivial personal preferences.

## F. Stage-by-Stage Experience
Dedicated subsection for each stage in `REVIEW_SCOPE` (for example Entry screen, Core steps/screens, Completion/Exit state).
For each stage, summarize: (1) what was experienced and interacted with, (2) notable findings (referencing Finding IDs), and (3) positive observations.

## G. Positive Findings
Concrete things that worked well and why they worked from this persona's perspective. Do not omit genuine strengths.

## H. Recommendations
Prioritized list (Priority 1: Necessary Fixes, Priority 2: High-Value Improvements, Priority 3: Optional Enhancements).
Each item must:
- Reference the Finding ID(s) it addresses
- State the intended user outcome
- Distinguish necessary fixes from optional enhancements
- Stay focused on product/experience direction rather than dictating implementation

## I. Final Verdict
Direct, evidence-grounded answers to all five questions:
1. **Does the entry screen work for this persona?**
2. **Does the reviewed user journey deliver its intended value?**
3. **Would this persona realistically continue or complete the experience?**
4. **What is the strongest aspect of the product?**
5. **What is the most important unresolved concern?**
```

## 4. Execution Summary Template (`execution-summary.md`)

Created by the orchestrator after all personas complete:

```markdown
# First-Time User Review: Execution Summary

## Run Metadata
- **Date:** <YYYY-MM-DD>
- **Skill Location:** `<path>`
- **Target Application URL:** `<url>`
- **Review Scope:** `<scope>`
- **Known WIP Constraints:** `<KNOWN_WIP_CONSTRAINTS or None>`
- **Browser Integration:** Vercel `agent-browser` CLI (`<version>`)
- **Isolation Method:** Sequential independent black-box subagents with isolated browser sessions
- **State Reset Between Reviewers:** <How clean first-time state was maintained, or limitations>

## Pre- and Post-Execution Validation Checklist
- [x/ ] Browser CLI availability verified before starting
- [x/ ] All reviewer personas distinct and isolated
- [x/ ] Browser-only black-box restriction enforced
- [x/ ] All personas executed sequentially in numerical order
- [x/ ] All individual reports saved and verified
- [x/ ] Every stage in `REVIEW_SCOPE` covered (or blockers documented)
- [x/ ] No source code inspected by reviewers; no cross-reviewer contamination

## Reviewer Execution Table
| Order | Persona | Session ID | Status | Stages Covered | Critical | Major | Minor | Obs/Enh | Report Path |
|---|---|---|---|---|---|---|---|---|---|

## High-Level Snapshot (Preserving Independent Perspectives)
Brief 2 to 3 sentence summary per persona of their headline verdict and top concern (do not merge or flatten distinct viewpoints).

## Unresolved Blockers or Environment Limitations
Any genuine blockers, tool constraints, or caveats discovered during the run.
```
