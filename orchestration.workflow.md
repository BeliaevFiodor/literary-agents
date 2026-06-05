# Orchestration Workflow (Core + Profiles)

## Core (domain-neutral)
Core orchestration defines semantic stages and contracts, independent of literary naming.

### Semantic stage vocabulary
1. Task framing
2. Candidate generation
3. Ranking
4. Top-K selection
5. Review and revision
6. Decision logging
7. Artifact and traceability output

### Semantic Orchestration V2 contract (version 2.0.0)
Each profile MUST define `orchestration_v2` with:
- `candidate_count` (integer, required, > 0)
- `selection_count` (integer, required, > 0, must be `<= candidate_count`)
- `generation_temperature_min` (number, required)
- `generation_temperature_max` (number, required, must be `>= generation_temperature_min`)
- `review_temperature` (number, required)

Example:
```yaml
orchestration_v2:
  candidate_count: 4
  selection_count: 2
  generation_temperature_min: 0.7
  generation_temperature_max: 1.0
  review_temperature: 0.2
```

### Backward-compatible aliases (legacy to semantic)
Legacy fields remain valid and map 1:1:
- `generation_count` -> `candidate_count`
- `shortlist_count` -> `selection_count`
- `writing_temperature_min` -> `generation_temperature_min`
- `writing_temperature_max` -> `generation_temperature_max`
- `editorial_temperature` -> `review_temperature`

### Optional model routing config
Profiles may define model routing per stage in profile config files.

```yaml
model_routing:
  default_model: GPT-4.1 mini
  stage_models:
    draft-writer: GPT-4.1 mini
    structural-reviewer: GPT-4.1 mini
```

Rules:
- `stage_models` keys are agent ids from `registry.yaml`.
- If `model_routing` is omitted, runtime falls back to `GPT-4.1 mini`.
- If `model_routing` exists, `default_model` is required.
- Any stage not listed in `stage_models` uses `default_model`.

### Semantic artifact contract
Downstream iterative tickets consume one run artifact with this required structure:

```yaml
run_summary:
  run_id: string
  profile_id: string
  candidate_count: integer
  selection_count: integer
  generation_temperature_min: number
  generation_temperature_max: number
  review_temperature: number
  generated_at: string   # ISO 8601

candidates:               # required, length == candidate_count
  - candidate_id: string
    index: integer
    generation_temperature: number
    output_text: string
    token_count: integer
    metadata:             # run-time metadata for traceability
      model: string
      seed: string

ranking_table:            # required, includes all candidates
  - candidate_id: string
    rank: integer
    score: number
    rationale: string

selection:                # required, length == selection_count
  - candidate_id: string
    rank: integer
    selected: true

rejection_reasons:        # required; map every non-selected candidate_id -> reason
  <candidate_id>: string
```

## Profiles (domain-specific overlays)
Profiles provide domain terms, role composition, and optional checks while reusing the same core contract.

### Literary profile overlay (current default)
1. Framing Strategist prepares a literary brief before drafting starts.
2. Draft Writer creates the first draft from that brief.
3. Structural Reviewer and the form-specific reviewer run in parallel. If they conflict, Style Editor resolves before proceeding.
4. Style Editor refines language, rhythm, and anti-slop issues. Runs only after structural findings are resolved.
5. Continuity Reviewer and Timeline Checker run when the work item depends on corpus or chronology.
6. Lore/Canon Marker reports reference drift when the profile enables canon checks.
7. Production Tracker updates status and next steps.
8. Chief Editor receives `edited_text` from Style Editor (plus optional `literary_brief`) and delivers an unfiltered critical opinion. Non-blocking.

### Revision loop
- If Structural Reviewer returns `revise_structure` **or** the form-specific reviewer returns `revise_argument`, `revise_prose`, or `revise_poem`, Draft Writer performs a targeted revision pass.
- After revision, Structural Reviewer and the form-specific reviewer re-run before Style Editor.
- Loop limit: 2 revision passes. On a third consecutive failure, Production Tracker sets status to `blocked`.

### Gate policy
- No strict canon gate.
- Hard stop only for unresolved critical source conflicts or framing breaks.

### Required literary artifacts per work item
1. Literary Brief
2. Review Note
3. Continuity Report when source-sensitive review is enabled
4. Decision Note (required if critical_conflict or framing_break exists)
5. Tracker Update

### Routing rules
- Every work item must declare one dominant mode before drafting.
- One secondary accent is allowed only if it strengthens the dominant mode.
- Essay, poetry, and prose reviews are profile-driven, not mixed by default.
- Continuity and canon checks are overlays, not mandatory for every text.

### User-provided initial inputs (literary profile)
The following fields are provided at work-item creation and are not produced by any agent:
- `form`, `intent`, `source_material`, `constraints`, `hard_constraints` — for Framing Strategist
- `thesis_or_question` — for Essay Reviewer (via literary_brief context)
- `pov` — for Prose Reviewer (declared in Prose profile required_work_context)
- `sound_targets`, `image_field` — for Poetry Reviewer (declared in Poetry profile required_work_context)
- `corpus_sources`, `accepted_facts` — for Continuity Reviewer (resolved from profile corpus paths)
- `timeline_facts`, `event_dependencies`, `temporal_markers` — for Timeline Checker
- `canon_sources` — for Lore/Canon Marker (resolved from profile canon_references)
