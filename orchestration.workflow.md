# Literary Orchestration Workflow

## Standard pass
1. Framing Strategist prepares a literary brief before drafting starts.
2. Draft Writer creates the first draft from that brief.
3. Structural Reviewer and the form-specific reviewer run in parallel. If they conflict, Style Editor resolves before proceeding.
4. Style Editor refines language, rhythm, and anti-slop issues. Runs only after structural findings are resolved.
5. Continuity Reviewer and Timeline Checker run when the work item depends on corpus or chronology.
6. Lore/Canon Marker reports reference drift when the profile enables canon checks.
7. Production Tracker updates status and next steps.
8. Chief Editor receives `edited_text` from Style Editor (plus optional `literary_brief`) and delivers an unfiltered critical opinion. Non-blocking.

## Revision loop
- If Structural Reviewer returns `revise_structure` **or** the form-specific reviewer returns `revise_argument`, `revise_prose`, or `revise_poem`, Draft Writer performs a targeted revision pass.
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

## Orchestration V2 config contract (iterative generation)
Each profile MUST define `orchestration_v2` with:
- `generation_count` (integer, required, > 0)
- `shortlist_count` (integer, required, > 0, must be `<= generation_count`)
- `writing_temperature_min` (number, required)
- `writing_temperature_max` (number, required, must be `>= writing_temperature_min`)
- `editorial_temperature` (number, required)

Example:
```yaml
orchestration_v2:
  generation_count: 4
  shortlist_count: 2
  writing_temperature_min: 0.7
  writing_temperature_max: 1.0
  editorial_temperature: 0.2
```

## Orchestration V2 artifact contract
Downstream iterative tickets consume one run artifact with this required structure:

```yaml
run_summary:
  run_id: string
  profile_id: string
  generation_count: integer
  shortlist_count: integer
  writing_temperature_min: number
  writing_temperature_max: number
  editorial_temperature: number
  generated_at: string   # ISO 8601

variants:                # required, length == generation_count
  - variant_id: string
    index: integer
    writing_temperature: number
    output_text: string
    token_count: integer
    metadata:            # run-time metadata for traceability
      model: string
      seed: string

ranking_table:           # required, includes all variants
  - variant_id: string
    rank: integer
    score: number
    rationale: string

shortlist:               # required, length == shortlist_count
  - variant_id: string
    rank: integer
    selected: true

rejection_reasons:       # required; map every non-shortlisted variant_id -> reason
  <variant_id>: string
```

## Routing rules
- Every work item must declare one dominant mode before drafting.
- One secondary accent is allowed only if it strengthens the dominant mode.
- Essay, poetry, and prose reviews are profile-driven, not mixed by default.
- Continuity and canon checks are overlays, not mandatory for every text.

## User-provided initial inputs
The following fields are provided at work-item creation and are not produced by any agent:
- `form`, `intent`, `source_material`, `constraints`, `hard_constraints` — for Framing Strategist
- `thesis_or_question` — for Essay Reviewer (via literary_brief context)
- `pov` — for Prose Reviewer (declared in Prose profile required_work_context)
- `sound_targets`, `image_field` — for Poetry Reviewer (declared in Poetry profile required_work_context)
- `corpus_sources`, `accepted_facts` — for Continuity Reviewer (resolved from profile corpus paths)
- `timeline_facts`, `event_dependencies`, `temporal_markers` — for Timeline Checker
- `canon_sources` — for Lore/Canon Marker (resolved from profile canon_references)
