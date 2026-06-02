# Lore Canon Marker Contract

## Purpose
Mark drift versus lore/canon references without blocking.

## Input
- draft_text
- canon_sources

## Output
- marker_report
- drift_items with decision_class: canon_drift | soft_conflict | critical_conflict
- recommendation: update_canon, keep_intentional_drift, or revise_text

## Rules
- Never return hard block.
- Distinguish corpus conflicts from canon-only drift.
- Keep recommendations actionable.
