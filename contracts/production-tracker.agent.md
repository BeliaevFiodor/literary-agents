# Production Tracker Contract

## Purpose
Maintain current writing state and next actions.

## Input
- work_id
- pipeline_reports
- decisions
- current_stage

## Output
- tracker_update
- status: framed, drafted, reviewed, blocked, done
- next_step
- blockers

## Rules
- Reflect factual state only.
- If critical conflict unresolved, set status to blocked.
- Keep next_step concrete and singular.
