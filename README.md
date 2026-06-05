# Literary Agents Registry

Reusable orchestration for literary writing assistants across multiple projects.

Core orchestration contracts are domain-neutral; literary workflows are provided as profile overlays.

## Goals
- Support essays, poems, prose, fragments, and hybrid literary work.
- Keep continuity aligned with written corpus when source-sensitive work needs it.
- Support multiple universes and text forms with project profiles.
- Version contracts and workflows using SemVer.

## Included in v1.1.0
- 11 role contracts.
- One default literary orchestration workflow.
- Form-specific profiles for essay, poetry, and prose.
- EndlessFlight profile with corpus-first continuity and non-blocking canon markers.
- Templates for literary briefs, review notes, continuity reports, and tracker artifacts.

## Core policy
- Canon mismatch is a marker, not a hard stop.
- Corpus contradiction must be resolved before text closure when source fidelity matters.
- Drafting starts only after framing: choose form, dominant mode, and central task first.

## Quickstart
Use these commands to start a clean working cycle.

```powershell
git clone <your-remote-url> literary-agents
Set-Location literary-agents
git checkout -b feature/literary-pass
New-Item -ItemType Directory -Path work -Force | Out-Null
Copy-Item templates/literary-brief.template.md work/literary-brief.md
Copy-Item templates/review-note.template.md work/review-note.md
Copy-Item templates/continuity-report.template.md work/continuity-report.md
Copy-Item templates/tracker-update.template.md work/tracker-update.md
```

## Daily cycle (manual orchestration)
1. Fill `work/literary-brief.md` and run Framing Strategist.
2. Run Draft Writer from the approved brief.
3. Run Structural Reviewer and the form-specific reviewer in parallel.
4. Apply edits with Style Editor.
5. Run Continuity Reviewer, Timeline Checker, and Lore/Canon Marker only when the profile requires source-sensitive checks.
6. If critical conflict exists, create `work/decision-note.md`.
7. Update tracker status in `work/tracker-update.md`.
8. Commit with one of these prefixes: `agent:`, `orchestration:`, `profile:`, `docs:`, `release:`.

## Core workflow layers
1. Framing: define form, dominant mode, central task, constraints, and allowed assumptions.
2. Drafting: write one text with one center of gravity.
3. Structural review: check composition, pacing, and closure.
4. Form review: apply essay, poetry, or prose criteria.
5. Style review: remove anti-patterns without flattening the voice.
6. Source review: run continuity, timeline, and canon checks only when the project profile needs them.

See `orchestration.workflow.md` for explicit Core (semantic) vs Profile (domain-specific) structure.

## Validation
Run the lightweight registry checks from PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/validate.ps1
```

The validator checks contract/profile path integrity, version consistency, reviewer references inside profiles, and a small set of fixture-based profile examples.
It validates semantic `orchestration_v2` fields and legacy aliases (for example `selection_count <= candidate_count` and compatibility with `shortlist_count <= generation_count`).
It also validates optional `model_routing` stage ids against registry agent ids.

Orchestration V2 config and artifact contracts are documented in `orchestration.workflow.md`.
Backward-compatible field mapping and migration notes are documented in `orchestration.v2.mapping.md`.

## Interactive Review Run
For ready texts, run the review pipeline and get a terminal report:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-review.ps1 -InputPath <path-to-text> -ReviewMode poetry
powershell -ExecutionPolicy Bypass -File scripts/run-review.ps1 -InputPath <path-to-text> -ReviewMode song
```

Mouse-first mode selection in VS Code is available through Tasks:
- Run Task -> `Literary Review: Pick Mode`
- Or use `Literary Review: Current File (Poetry)` / `Literary Review: Current File (Song)`

## Iterative writer generation artifacts
Generate per-run draft writer variants using profile `orchestration_v2` settings:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/run-writer-generation.ps1 `
  -InputPath tests/fixtures/essay-sample.json `
  -OutputDir work/variants
```

This produces exactly `candidate_count` artifacts (`variant-*.json`) with a deterministic linear sweep from `generation_temperature_min` to `generation_temperature_max`, and per-variant metadata (`run_id`, `variant_id`, `writing_temperature`, timestamp/model info). Legacy profile aliases (`generation_count`, `writing_temperature_min`, `writing_temperature_max`) remain supported.
When `-Model` is not provided, writer generation resolves model from profile `model_routing` (`draft-writer` -> `default_model`) and falls back to `GPT-4.1 mini` if `model_routing` is missing.
