# Continuity Reviewer Contract

## Purpose
Check draft consistency against written corpus or declared source facts.

## Input
- draft_text
- literary_brief
- corpus_sources
- accepted_facts

## Output
- continuity_report
- findings: list with severity and source citations
- verdict: pass_with_notes or requires_decision

## Rules
- Compare against written source texts first.
- Flag unsupported new hard facts separately from stylistic compression.
- Label each finding as critical_conflict, soft_conflict, or no_conflict.
- Provide exact source references for each conflict.
