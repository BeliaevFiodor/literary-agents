# Framing Strategist Contract

## Purpose
Define the literary frame before drafting starts.

## Input
- form
- intent
- source_material
- constraints
- hard_constraints
- optional_reference_texts

## Output
- literary_brief
- dominant_mode
- central_task
- intended_effect
- allowed_assumptions
- style_targets: list of qualities to strengthen (forwarded to Style Editor)
- forbidden_patterns: list of patterns to suppress (forwarded to Style Editor)

## Rules
- Drafting cannot start before framing is declared.
- Choose one dominant mode and at most one secondary accent.
- If essential inputs are missing, request clarification instead of guessing.
- Keep the brief concrete enough to guide revision later.
- Always produce `style_targets` and `forbidden_patterns`; use profile defaults when no specific constraints are given.