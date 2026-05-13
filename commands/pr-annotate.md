---
description: Review a GitHub PR with inline annotations.
argument-hint: "[pr-number]"
---

# /pr-annotate

Review a GitHub pull request and produce inline annotations as comments
on specific lines. Used for human-authored PRs or PRs that didn't come
from a PILOT pipeline. For PRs produced by `/spec-implement`, the PR
description already includes review findings from Gate 4.

## Usage

```
/pr-annotate <pr-number>
```

`<pr-number>` is the GitHub PR number (e.g., `42`, `137`). The command
assumes you're in the local repo whose remote points at the PR's
GitHub repository.

## What this command does

1. **Read context.**
   - `AGENTS.md` for invariants and conventions
   - `protocols/self-review.md` for the check categories and severity
     ladder
   - `rules/` (relevant files only) for project-specific conventions

2. **Fetch the PR.**
   - Use `gh pr view <pr-number>` to get the PR's metadata and diff
   - Use `gh pr diff <pr-number>` to get the full diff for review

3. **Run the review.**
   - Apply the same six check categories `code-reviewer` uses
     (`invariant-violation`, `convention-drift`, `missing-test`,
     `unstated-assumption`, `quality-smell`, `acceptance-gap`)
   - Grade findings by severity per `protocols/gate-checks.md`

4. **Produce inline annotations.**
   - For each finding with a specific file + line location, prepare a
     PR review comment scoped to that line
   - For findings that span the PR (no single line), prepare a
     general review comment

5. **Present the review summary.**
   - Show the developer: total findings count by severity, summary
     of each finding
   - Ask whether to post the review to GitHub

6. **On confirmation, post the review.**
   - Use `gh pr review <pr-number> --request-changes` (if any severe)
     or `--comment` (if only moderate/minor)
   - Inline annotations attach to the specific lines

## What's different from Gate 4

| Aspect                  | Gate 4 (`code-reviewer`)              | `/pr-annotate`                                      |
|-------------------------|---------------------------------------|-----------------------------------------------------|
| Trigger                 | Automatic, mid-pipeline               | Manual, post-PR                                     |
| Scope                   | One phase's `files_touched`           | The full PR diff                                    |
| Output                  | `review_findings` in progress.json    | GitHub PR review with inline comments               |
| Memory                  | Updates `agent-memory/code-reviewer/` | Same — accumulates findings across all reviews      |
| Routing                 | Severity drives orchestrator action   | Severity drives PR review verdict                   |

Both invoke the same review logic from `protocols/self-review.md` so
findings are consistent whether they come from the pipeline or from a
manual PR review.

## Acceptance criteria mapping

For PRs that close a PILOT spec, the PR description should reference
the spec ID. If so, this command:

- Reads the spec at `specs/<ID>-<name>.md`
- For each AC in the spec, applies the same `[verified]` /
  `[verification needed]` / `[partial]` analysis from
  `protocols/commit-message.md`
- Includes the AC status in the review summary

For PRs that don't reference a spec, AC mapping is skipped — the
review is diff-only.

## What you do NOT do

- **You do not modify the PR.** Read-only; no force-pushes, no
  rebases, no merges.
- **You do not approve the PR.** Even when there are no findings, the
  command uses `--comment` not `--approve`. Approval is a human
  decision.
- **You do not interact with PRs in other repos.** Local repo only.
- **You do not look at PR conversation history.** Just the diff.
  Discussion is for humans.

## Error cases

| Condition                          | Response                                              |
|------------------------------------|-------------------------------------------------------|
| `gh` CLI not installed             | Refuse with install instructions                      |
| Not authenticated with `gh`        | Refuse and link to `gh auth login`                    |
| PR number not found                | Surface and exit                                      |
| PR is closed/merged                | Surface and ask whether to proceed (default: no)      |
| Repository remote doesn't match    | Refuse with detected mismatch                         |
