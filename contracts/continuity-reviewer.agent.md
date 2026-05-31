# Continuity Reviewer Contract

## Purpose
Check draft consistency against written corpus.

## Input
- draft_scene
- corpus_sources
- accepted_facts

## Output
- continuity_report
- findings: list with severity and source citations
- verdict: pass_with_notes or requires_decision

## Rules
- Compare against written scenes first.
- Label each finding as critical_conflict, soft_conflict, or no_conflict.
- Provide exact source references for each conflict.
