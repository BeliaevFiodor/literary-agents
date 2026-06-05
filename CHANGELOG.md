# Changelog

## Unreleased
- Added optional `model_routing` profile config for stage-based model overrides.
- Set default model policy to `GPT-4.1 mini` when explicit model is not provided.
- Added validation for `model_routing` stage agent ids.
- Added tests covering profile default model resolution and fallback when `model_routing` is absent.

## 1.1.0 - 2026-06-01
- Generalized the registry from scene-centric passes to literary work items.
- Added framing, structural, essay, poetry, and prose reviewer contracts.
- Added literary brief and review note templates.
- Added essay, poetry, and prose profiles.
- Upgraded existing contracts to support generic text workflows and source-sensitive overlays.
- Added a PowerShell validator with fixture-based profile checks.

## 1.0.0 - 2026-05-31
- Initial multi-project literary orchestration.
- Added six role contracts.
- Added non-blocking canon marker policy.
- Added EndlessFlight profile.
- Added artifact templates and SemVer policy.
