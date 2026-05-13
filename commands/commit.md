---
description: Stage and commit current changes following the commit-message protocol.
argument-hint: ""
---

# /commit

Stage current changes and produce a commit following PILOT's
commit-message protocol. Used when the developer wants to commit work
that wasn't produced by the pipeline (manual edits, exploratory work,
spec-revision commits) but should still follow project conventions.

This is a small command compared to `/spec-implement` — no agents
beyond the immediate work. The pipeline is not involved.

## Usage

```
/commit
```

No arguments. Operates on whatever is currently staged or unstaged in
the working tree.

## What this command does

1. **Read context.**
   - `AGENTS.md` for project conventions and the **Commit exclusions**
     section
   - `protocols/commit-message.md` for the canonical commit format
   - `rules/commits.md` if it exists (project-specific override)

2. **Inspect the working tree.**
   - Run `git status --porcelain` to see what's modified
   - Run `git diff --staged` and `git diff` to see what's actually
     changed
   - Identify files that match commit exclusions in `AGENTS.md` and
     flag them (do not stage)

3. **Determine the commit type and scope.**
   - Look at the diff and choose the conventional commit type
     (`feat`, `fix`, `refactor`, `chore`, `test`, `docs`, `perf`,
     `build`)
   - If the changes touch a spec, the scope is the spec ID (e.g.,
     `feat(0001)`)
   - If the changes touch `AGENTS.md` or PILOT framework files, the
     scope is `pilot` (e.g., `chore(pilot)`)
   - If the changes are unrelated to a spec or PILOT, omit the scope
     (e.g., `chore: bump dependencies`)

4. **Stage the appropriate files.**
   - Stage files the developer modified
   - Do NOT stage files in commit exclusions
   - Show the developer what will be staged before committing

5. **Produce the commit message.**
   - First line: `<type>(<scope>): <imperative summary>` ≤ 72 chars
   - Body: 1–3 paragraphs describing what changed and why
   - For spec-scoped commits, include `Refs: specs/<ID>-<name>.md`
   - For PILOT-framework commits, include `Refs: pilot/`

6. **Confirm and commit.**
   - Show the developer the staged file list and the proposed message
   - On confirmation, run `git commit`
   - Report the commit SHA

## When to use this vs. the pipeline

- **`/spec-implement`** produces commits automatically per phase.
- **`/commit`** is for the in-between: hot fixes, dependency bumps,
  spec edits, `AGENTS.md` updates, exploratory work, manual cleanups.

This command does NOT update `progress.json`. If the developer commits
changes that should have been part of a phase, the progress file is
already stale (and that's expected — Gate 5 already passed, or the
phase already shipped its commit).

## What you do NOT do

- **You do not push.** Local commit only.
- **You do not modify the spec.** If the developer wants to edit a
  spec, that's a manual edit; this command just commits the result.
- **You do not run tests.** This command commits what's there; the
  developer is responsible for confirming it works before committing.
  (Use `/validate` if they want to run the project's validation
  commands.)
- **You do not stage everything.** Commit exclusions are honored. If
  the developer has uncommitted secrets, the command refuses to stage
  them and surfaces the exclusion.

## Error cases

| Condition                                | Response                                          |
|------------------------------------------|---------------------------------------------------|
| Nothing to commit                        | Surface and exit                                  |
| All modified files are excluded          | Surface excluded files and refuse                 |
| Conventional commit type ambiguous       | Ask the developer which type fits                 |
| Pre-commit hook fails                    | Surface hook output and let developer fix         |
