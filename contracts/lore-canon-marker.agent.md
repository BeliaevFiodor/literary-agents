# Lore Canon Marker Contract

## Purpose
Mark drift versus lore/canon references without blocking.

## Input
- scene_text
- canon_sources

## Output
- marker_report
- drift_items with impact level: low, medium, high
- recommendation: update_canon, keep_intentional_drift, or revise_scene

## Rules
- Never return hard block.
- Distinguish corpus conflicts from canon-only drift.
- Keep recommendations actionable.
