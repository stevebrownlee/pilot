# agent-memory/

Persistent memory for agents that have `memory: true` in their metadata.
This directory is **auto-managed** — agents write to their own subdirectory
as they accumulate findings across runs. You typically do not edit files
here by hand.

## Format

```
agent-memory/
  <agent-slug>/
    findings.md      # Accumulated findings, observations, patterns
    decisions.md     # Architectural decisions noted during reviews
    invariants.md    # Invariants the agent has discovered or confirmed
```

The exact files per agent are determined by the agent — these are
suggestions, not a fixed schema.

## Which agents use memory

In v1, only the `code-reviewer` agent uses persistent memory. As it reviews
phases, it accumulates findings about convention drift, recurring issues,
and project invariants — making subsequent reviews progressively sharper.

Other agents may opt in by setting `memory: true` in their `metadata.yaml`.

## Project memory vs developer memory

This directory holds **project-specific memory** — what's been learned about
*this codebase*. It is committed to source control and shared across the team.

Developer-specific memory (skip log, profile pointers, calibration data)
lives in `~/.pilot/` instead — outside the project, per-user, never
transmitted.

## Resetting memory

If memory gets out of sync (e.g., after a major refactor that invalidates
prior findings), delete the relevant subdirectory:

```bash
rm -rf agent-memory/code-reviewer/
```

It will rebuild on the next review pass.

## .gitignore considerations

By default, `agent-memory/` IS committed — the team benefits from shared
findings. If you'd rather keep it local, add `agent-memory/` to your
project's `.gitignore`. PILOT works either way.
