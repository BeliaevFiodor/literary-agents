# Versioning Policy

## Scheme
SemVer is used for this registry.

- MAJOR: contract shape changes (inputs/outputs break compatibility).
- MINOR: new checks, fields, or role behavior without breaking contracts.
- PATCH: wording, examples, or bugfixes with same contract shape.

## Release assets
- Update AGENTS.md and registry.yaml version.
- Append CHANGELOG.md.
- Create git tag: vX.Y.Z.

## Compatibility
- Project profile declares compatible registry range.
- If out of range, profile must be updated or pinned to older tag.

## Rollback
1. Checkout previous tag.
2. Re-run reviewer agents only for work items touched since rollback target.
