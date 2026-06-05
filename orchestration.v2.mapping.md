# Orchestration V2 Compatibility Mapping

## Purpose
This document defines backward-compatible mapping between legacy Orchestration V2 field names and the semantic core contract.

## Field mapping
| Legacy field | Semantic field | Notes |
| --- | --- | --- |
| `generation_count` | `candidate_count` | Number of generated candidates. |
| `shortlist_count` | `selection_count` | Top-K selection size. |
| `writing_temperature_min` | `generation_temperature_min` | Lower bound for generation sweep. |
| `writing_temperature_max` | `generation_temperature_max` | Upper bound for generation sweep. |
| `editorial_temperature` | `review_temperature` | Review/ranking temperature control. |

## Terminology mapping
| Legacy literary term | Semantic core term |
| --- | --- |
| literary brief | task brief |
| draft / variant | candidate artifact |
| ranking table | ranking table |
| shortlist | selection set |
| form/structural/style review | review stage |
| decision note | decision record |
| tracker update | traceability update |

## Behavior guarantees
- Iterative generation count behavior is unchanged.
- Top-K selection behavior is unchanged.
- Rejection reasons remain required and unchanged.
- Cloud execution and artifact outputs remain structurally valid.

## Migration notes
1. Existing literary profiles may keep legacy field names; compatibility aliases are validated and supported.
2. New profiles should use semantic field names from the Core contract in `orchestration.workflow.md`.
3. Migrate incrementally by renaming fields in `orchestration_v2`; no algorithmic behavior changes are required.
4. Keep literary terms in profile-level prompts/artifacts when desired; only core orchestration terms need migration.
