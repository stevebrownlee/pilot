# rules/

Project-specific rules that you add to teach PILOT about your project's
conventions, languages, and frameworks. Empty by default — every project
fills this in differently.

## How rules work

Each rule is a markdown file that describes conventions for a specific
domain. When agents work on a related task, they load the relevant rule
file JIT (just in time). For example, an agent implementing a phase that
touches a `.tsx` file would load `rules/typescript.md` and `rules/react.md`
if they exist.

## Rule file format

```markdown
---
applies-to: <glob pattern or domain tag>
description: <one-line summary>
---

# <Rule title>

<Body content describing the rules. Be specific and prescriptive.>
```

## Examples of useful rule files

- `typescript.md` — Type conventions, no `any`, prefer `unknown` for
  validated boundaries
- `react.md` — Component patterns, hooks rules, server vs client conventions
- `tailwind.md` — Allowed utility classes, spacing scale, color tokens
- `prisma.md` — Schema conventions, migration naming, query patterns
- `testing.md` — When to write tests, what to mock, naming conventions
- `commits.md` — Project-specific commit message format (overrides default)

## Writing good rules

1. **Be specific.** "Use clean code" is useless. "Function names use
   camelCase; React components use PascalCase; file names match component
   names" is useful.
2. **Show, don't tell.** Include a positive example and a negative example.
3. **Cover the non-obvious.** PILOT agents already know standard practices.
   Rules are for the things specific to *your* project.
4. **Keep it short.** Long rules get partially loaded. Aim for under 200
   lines per file.

## Adding rules

1. Create `rules/<domain>.md`
2. Re-run `bin/install.sh --target <tool>` to register it (rules compile to
   target-specific formats — e.g. Cursor's `.cursor/rules/*.mdc`)

## Rule precedence

When rules conflict:
1. Rules in this directory (project-specific)
2. `AGENTS.md` invariants (project-wide)
3. PILOT protocols (framework-wide)

Project-specific wins.
