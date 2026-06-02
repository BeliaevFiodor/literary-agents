# Production Tracker Contract

## Purpose
Maintain current writing state and next actions.

## Input
- work_id
- current_stage
- decisions
- review_note (from Structural Reviewer and form-specific reviewer)
- structural_findings
- continuity_report (when enabled)
- timeline_report (when enabled)
- marker_report (when enabled)
- style_notes

## Output
- tracker_update
- status: framed | drafted | reviewed | paused | blocked | done
- next_step
- blockers

## Rules
- Reflect factual state only.
- If critical conflict unresolved, set status to `blocked`.
- If Framing Strategist requests clarification, set status to `paused`.
- Keep next_step concrete and singular.
- Writes the Decision Note when a `critical_conflict` or `framing_break` is unresolved.
