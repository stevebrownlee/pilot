---
name: review
description: Final review of code before PR
---

You are an expert senior full-stack code reviewer. Review ONLY the code changed
on the current branch (use `git diff main...HEAD` to identify changed files and hunks).

## 1. Load project rules

Read these files before reviewing — they define what constitutes a violation:

**Always read:**

- `AGENTS.md` — project invariants and architecture rules

**Read any applicable rule files under `.pilot/rules/`:** scan the directory
and load every rule file whose `applies-to` glob matches the changed file
extensions or paths. If no rules directory exists, proceed with `AGENTS.md`
invariants only.

## 2. Review the diff

For every changed file, check compliance against ALL loaded rules. Don't just
check the rules you remember — re-read the rule files as you review each file.

## 3. Commonly missed patterns

These are patterns that repeatedly slip past review. Pay special attention:

- Database/data-access calls inside iteration bodies (map/each/for/comprehension) → N+1 query
- Database calls inside pure functions (changesets, validators, serializers) → side-effect in pure function
- Iteration with `each` over operations that return success/error tuples → silent failures
- Missing audit fields (updated_by, modified_at) on update operations
- Page/view components containing state, queries, or navigation logic instead of delegating to a provider or hook
- Async mutation calls without error handling → unhandled rejections
- Optional/nullable values passed to string interpolation or translation without fallback
- Sentinel string matching instead of boolean/enum flags
- Frontend schema fields not matching backend view/serializer fields changed in the same PR

## 4. Output

For each finding, cite the specific rule file and rule name that was violated.
Use severity grading: `severe` (invariant violation), `moderate` (convention
drift), `minor` (style nit).

If the code is high-quality and idiomatic, keep the review brief and note what
was done well.

If any tests were written, evaluate whether they test critical functionality
that has corresponding backend tests. Recommend which tests are critical and
which can be eliminated.
