# agents/

Agent definitions. Each agent is a directory containing `body.md` (the system
prompt that becomes the agent's behavior) and `metadata.yaml` (name, slug,
gate, tool access, model tier).

## Format

```
agents/
  <slug>/
    body.md         # System prompt content (target-neutral)
    metadata.yaml   # Schema below
```

### metadata.yaml schema

| Field          | Type     | Required | Notes                                          |
|----------------|----------|----------|------------------------------------------------|
| `slug`         | string   | yes      | URL-safe identifier; matches directory name    |
| `name`         | string   | yes      | Human-readable name                            |
| `gate`         | string   | yes      | Which pipeline gate this agent operates at     |
| `model_tier`   | enum     | yes      | `fast` \| `standard` \| `high`                 |
| `description`  | string   | yes      | One-paragraph summary; used in target metadata |
| `tools`        | list     | yes      | Tool names; mapped per-target by installer     |
| `memory`       | boolean  | no       | If true, agent has persistent memory directory |

The installer reads these fields and emits target-specific files. For Claude
Code, this becomes a markdown file in `.claude/agents/<slug>.md` with YAML
frontmatter assembled from `metadata.yaml` and the body taken from `body.md`.

## The roster

| Slug                          | Gate                  | Tier     |
|-------------------------------|-----------------------|----------|
| `implementation-orchestrator` | 0, coordination       | high     |
| `spec-composer`               | pre-pipeline          | standard |
| `spec-reviewer`               | 1                     | standard |
| `spec-json-builder`           | 2                     | high     |
| `spec-narrator`               | post-2, pre-3         | standard |
| `phase-implementer`           | 3 (standard), 5       | standard |
| `phase-scaffold`              | 3 (mechanical)        | fast     |
| `phase-debugger`              | 3 (blocked phases)    | standard |
| `code-reviewer`               | 4                     | standard |

The `spec-narrator` is the agent introduced by PILOT (not present in RAID).
It produces the rationale companion to `progress.json` for use in `--review`
and `--paired` modes. In `--autonomous` mode it doesn't run.

## Adding a new agent

1. Create `agents/<slug>/metadata.yaml` and `agents/<slug>/body.md`
2. Follow the metadata schema above
3. Re-run `bin/install.sh --target <tool>` to register it

## Adding optional skill bundles (Antigravity)

Agents may optionally include `scripts/` and `references/` subdirectories.
These are passed through verbatim when compiling to Antigravity (which
supports skill bundles). Other targets ignore them. v1 agents do not use
this; the structure is reserved for future use.

## Do not edit body.md to add project-specific content

Project-specific content goes in `AGENTS.md` (project orientation) or
`rules/` (per-domain rules). Editing agent bodies couples your project to
specific PILOT versions and makes upgrades painful.
