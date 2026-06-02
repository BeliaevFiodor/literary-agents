# Literary Orchestration Workflow

## Standard pass
1. Framing Strategist prepares a literary brief before drafting starts.
2. Draft Writer creates the first draft from that brief.
3. Structural Reviewer and the form-specific reviewer run in parallel. If they conflict, Style Editor resolves before proceeding.
4. Style Editor refines language, rhythm, and anti-slop issues. Runs only after structural findings are resolved.
5. Continuity Reviewer and Timeline Checker run when the work item depends on corpus or chronology.
6. Lore/Canon Marker reports reference drift when the profile enables canon checks.
7. Production Tracker updates status and next steps.

## Revision loop
- If Structural Reviewer returns `revise_structure`, Draft Writer performs a targeted revision pass.
- After revision, Structural Reviewer and the form-specific reviewer re-run before Style Editor.
- Loop limit: 2 revision passes. On a third consecutive failure, Production Tracker sets status to `blocked`.

## Gate policy
- No strict canon gate.
- Hard stop only for unresolved critical source conflicts or framing breaks.

## Required artifacts per work item
1. Literary Brief
2. Review Note
3. Continuity Report when source-sensitive review is enabled
4. Decision Note (required if critical_conflict or framing_break exists)
5. Tracker Update

## Routing rules
- Every work item must declare one dominant mode before drafting.
- One secondary accent is allowed only if it strengthens the dominant mode.
- Essay, poetry, and prose reviews are profile-driven, not mixed by default.
- Continuity and canon checks are overlays, not mandatory for every text.
