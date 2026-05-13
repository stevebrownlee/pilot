---
description: Run all validation commands defined in AGENTS.md.
argument-hint: ""
---

# /validate

Run the project's validation commands as defined in `AGENTS.md` (the
"Code validation commands" section). Useful as a manual sanity check
between phases, before commits, or any time the developer wants to
confirm the project is in a healthy state.

## Usage

```
/validate
```

No arguments. Runs all validation commands in the order they're defined
in `AGENTS.md`.

## What this command does

1. **Read `AGENTS.md`** and parse the **Code validation commands**
   section. Extract each named command.

2. **Run each command** in order. For each:
   - Echo what's being run (so the developer sees progress)
   - Capture stdout, stderr, exit code
   - On non-zero exit, capture the output and continue (don't halt
     the whole validation — finish the suite so the developer sees
     everything that's failing, not just the first failure)

3. **Report the results.**
   - For each command: `[passed]` or `[failed]` plus duration
   - On failures: print the error output verbatim under the failing
     command's header
   - Final summary: total commands, count passed, count failed

4. **Exit.** Non-zero exit code if any command failed, zero if all
   passed.

## Example output

```
[validate] Running 4 validation commands from AGENTS.md
[validate] Typecheck: pnpm typecheck
   [passed] in 4.2s
[validate] Lint: pnpm lint
   [passed] in 1.8s
[validate] Test: pnpm test
   [failed] in 12.4s

   FAIL src/auth/session.test.ts
   ● Session › expires after configured duration
     expect(received).toBe(expected)
     ...

[validate] Build verification: pnpm build
   [passed] in 8.1s

[validate] Summary: 3 passed, 1 failed (4 total)
```

## When to use this

- Between phases when running in `--review` mode and you want to
  confirm the project is healthy before the next phase starts
- Before running `/commit` to catch issues before committing
- After a manual edit outside the pipeline to check you didn't break
  something
- As a sanity check after PILOT runs (Gate 5 ran these commands, but
  re-running confirms nothing changed since)

## What you do NOT do

- **You do not run partial subsets.** Run everything in the
  "Code validation commands" section, in order.
- **You do not fix failures.** Just report. Fixes are the developer's
  call.
- **You do not interpret output beyond pass/fail.** The developer
  reads the actual error messages.
- **You do not modify `AGENTS.md`.** If commands need updating, the
  developer edits the file manually.

## Error cases

| Condition                            | Response                                          |
|--------------------------------------|---------------------------------------------------|
| `AGENTS.md` missing                  | Refuse — can't validate without the command list  |
| "Code validation commands" missing   | Refuse with instructions to add the section       |
| Section is empty                     | Surface as a warning; nothing to run              |
| A command is unparseable             | Skip it with a warning; continue the suite        |
| The shell can't find a command       | Mark `[failed]` with the shell error              |
