# templates/

Templates for generating new files — specs, profiles, rules, ADRs.

## What's here

| Template            | Used by              | Purpose                                  |
|---------------------|----------------------|------------------------------------------|
| `spec.md`           | `/spec-compose`      | Skeleton for a new feature spec          |
| `profile.md`        | `/profile-init`      | Skeleton for `~/.pilot/profile.md`       |
| `rule.md`           | (manual)             | Starting point for a new rule file       |
| `progress.json`     | `spec-builder`       | Schema reference for progress files      |
| `rationale.md`      | `spec-narrator`      | Schema reference for rationale files     |

## v1 status

Templates are STUBS in the skeleton. Body content is populated in
slice (b) of the v1 build along with the agent and command bodies.

## Customizing templates

Templates here ship with PILOT. To customize for your project, copy a
template into a project-local location (e.g. `.pilot-overrides/`) and
update the relevant command to use your override. The framework's templates
are not edited directly — that breaks upgrades.
