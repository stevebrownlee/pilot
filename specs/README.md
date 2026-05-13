# specs/

Feature specs. Empty by default — you add specs here as you work, or use
`/spec-compose` to author them interactively.

## Spec file naming

```
specs/
  <id>-<kebab-case-name>.md            # the spec itself
  <id>-<kebab-case-name>.progress.json # written by spec-json-builder at Gate 2
  <id>-<kebab-case-name>.rationale.md  # written by spec-narrator (review/paired modes only)
  <id>-<kebab-case-name>.review.md     # written by spec-reviewer at Gate 1
```

## Spec IDs

PILOT uses 4-digit uppercase hexadecimal IDs:

```
0001, 0002, ..., 000A, 000B, ..., 000F, 0010, ..., 00FF, 0100, ..., FFFF
```

This gives 65,535 possible specs before rollover. The
`implementation-orchestrator` assigns the next available ID when you
create a new spec via `/spec-compose`. If writing a spec manually, use
the next free ID — never reuse IDs, even for specs that were abandoned.

## The artifacts of a spec

| File                          | Owner agent                     | Contents                                    |
|-------------------------------|---------------------------------|---------------------------------------------|
| `<id>-<name>.md`              | you / `spec-composer`           | What to build and why; G/W/T acceptance     |
| `<id>-<name>.review.md`       | `spec-reviewer` (Gate 1)        | Verdict and findings on the spec            |
| `<id>-<name>.progress.json`   | `spec-json-builder` (Gate 2)    | Phase decomposition + runtime state         |
| `<id>-<name>.rationale.md`    | `spec-narrator` (post-Gate 2)   | Pedagogical companion (review/paired only)  |

**Never edit a progress file manually while a pipeline is running.** It
is a state file. Editing it during execution corrupts the pipeline.

The spec itself you can edit any time — but if the pipeline is running
when you edit it, the changes won't take effect until the next run
(`/spec-resume` or a fresh `/spec-implement`).

## Spec format

See `protocols/spec-format.md` for the canonical format. The required
sections, in order:

```
# <Spec ID> — <Title>

## Summary
## Acceptance criteria   (Given/When/Then with AC-N IDs)
## Out of scope
## Open questions

## Architecture
## Data model
## API surface
## Dependencies
## Verification strategy
```

The first four sections are the **product layer** (what and why); the
last five are the **technical layer** (how). Both are required.

## Existing specs

> Add your specs here. The first spec you write should be `0001`.
