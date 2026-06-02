# Agent Set

Version: 1.1.0

## Roles
1. Framing Strategist
2. Draft Writer
3. Structural Reviewer
4. Essay Reviewer
5. Poetry Reviewer
6. Prose Reviewer
7. Continuity Reviewer
8. Timeline Checker
9. Style Editor
10. Lore/Canon Marker
11. Production Tracker
12. Chief Editor

## Decision Classes
1. critical_conflict: contradicts established written facts or hard constraints.
2. framing_break: draft drifts from the declared form, dominant mode, or central task.
3. soft_conflict: tension explainable by POV, compression, or missing context.
4. canon_drift: mismatch only with canon/reference docs.

## Non-blocking rule
- canon_drift never blocks publication by itself.
- soft_conflict can pass with notes.
- critical_conflict and framing_break require a Decision Note.

## Decision Note ownership
- Decision Note is written by Production Tracker.
- It must be resolved before status advances past `blocked`.

## Chief Editor rule
- Chief Editor runs last, on the bare final text only.
- Its output is always non-blocking.
- It does not produce a Decision Note and does not set status.
