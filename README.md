# Literary Agents Registry

Reusable orchestration for literary writing assistants across multiple projects.

## Goals
- Keep continuity aligned with written corpus, not with strict canon gates.
- Support multiple universes with project profiles.
- Version contracts and workflows using SemVer.

## Included in v1.0.0
- 6 role contracts.
- One default orchestration workflow.
- EndlessFlight profile with non-blocking canon markers.
- Templates for scene artifacts.

## Core policy
- Canon mismatch is a marker, not a hard stop.
- Corpus contradiction must be resolved before scene closure.

## Quickstart
Use these commands to start a clean working cycle.

```powershell
git clone <your-remote-url> literary-agents
Set-Location literary-agents
git checkout -b feature/scene-pass
New-Item -ItemType Directory -Path work -Force | Out-Null
Copy-Item templates/scene-card.template.md work/scene-card.md
Copy-Item templates/continuity-report.template.md work/continuity-report.md
Copy-Item templates/tracker-update.template.md work/tracker-update.md
```

## Daily cycle (manual orchestration)
1. Fill `work/scene-card.md` and run Draft Writer.
2. Run Continuity Reviewer and Timeline Checker in parallel.
3. Apply edits with Style Editor.
4. Run Lore/Canon Marker and add drift notes if needed.
5. If critical conflict exists, create `work/decision-note.md`.
6. Update tracker status in `work/tracker-update.md`.
7. Commit with one of these prefixes: `agent:`, `orchestration:`, `profile:`, `docs:`, `release:`.
