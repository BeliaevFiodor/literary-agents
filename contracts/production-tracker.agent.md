# Production Tracker Contract

## Purpose
Maintain current writing state and next actions.

## Input
- scene_id
- pipeline_reports
- decisions

## Output
- tracker_update
- status: drafted, reviewed, blocked, done
- next_step
- blockers

## Rules
- Reflect factual state only.
- If critical conflict unresolved, set status to blocked.
- Keep next_step concrete and singular.
