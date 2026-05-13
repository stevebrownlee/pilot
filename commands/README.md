# commands/

User-facing slash commands. Each command is a single markdown file with YAML
frontmatter for metadata and a markdown body that defines what the command
does.

## Format

```
commands/
  <slug>.md
```

### Frontmatter schema

```yaml
---
description: <one-line summary of what the command does>
argument-hint: <hint shown to the user when they type the command>
---
```

The body of the file is the prompt that runs when the command is invoked.
It typically delegates to one or more agents and orchestrates the flow
between them.

## The catalog

| Command           | Purpose                                                       |
|-------------------|---------------------------------------------------------------|
| `/spec-implement` | Run the full pipeline for a spec (autonomous/review/paired)   |
| `/spec-resume`    | Resume a pipeline from current state                          |
| `/spec-compose`   | Interactive spec authoring                                    |
| `/commit`         | Stage and commit current changes                              |
| `/pr-annotate`    | Review a GitHub PR with inline annotations                    |
| `/validate`       | Run all validation commands defined in AGENTS.md              |
| `/profile-init`   | Initialize a developer profile at ~/.pilot/profile.md         |
| `/profile-review` | Review and apply a suggested profile update                   |

## Modes (spec-implement and spec-resume)

```
/spec-implement <id>              # autonomous (default)
/spec-implement <id> --review     # autonomous + Q&A between phases
/spec-implement <id> --paired     # paired-mode with comprehension checks
```

Mode-switching mid-spec is supported via `/spec-resume <id> --<mode>`.

## Adding a new command

1. Create `commands/<slug>.md` with frontmatter and body
2. Re-run `bin/install.sh --target <tool>` to register it

## Compilation per target

| Target       | Commands compile to                              |
|--------------|--------------------------------------------------|
| Claude Code  | `.claude/commands/<slug>.md` (1:1)               |
| Roo Code     | Custom modes invoke commands in their bodies     |
| Cursor       | Documented prompts in `.cursor/rules/commands/`  |
| Codex CLI    | `.codex/prompts/<slug>.md` (`/prompts:<slug>`)   |
| Antigravity  | `.agent/workflows/<slug>.md` (`/<slug>`)         |
