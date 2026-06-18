---
applies-to: "ui-verification"
description: "Standard operating procedure for UI verification during Pilot pipeline gates"
---

# UI Verification SOP

This rule governs when and how Pilot agents verify user-facing behavior
during the pipeline. It applies at Gate 3 (per-phase verification), Gate 4
(code review), and Gate 5 (full-suite verification).

## Decision: when to verify in the browser

Verify in `agent-browser` when the AC's `Then` clause describes:

- Rendered content (text, labels, counts, empty states)
- Navigation or URL changes after user action
- Form state (fields populated, disabled, validation messages)
- Visibility (element appears, disappears, modal opens)
- Interactive flow (multi-step wizard, tab switching, drawer behavior)

Do NOT use `agent-browser` when:

- The behavior is fully covered by Vitest/ExUnit tests that already pass
- The AC is about API response shape (use curl)
- The AC is about data persistence (query the database)

## Gate 3: per-phase verification

When a phase touches frontend files and its ACs include user-visible behavior:

1. Ensure the dev servers are running (`localhost:5173` frontend,
   `localhost:4000` backend)
2. Open a session: `agent-browser open http://localhost:5173`
3. Navigate to the relevant route via `pushstate` (SPA, avoid full reload)
4. Take a snapshot and verify the AC's `Then` clauses by inspecting text,
   visibility, or element state
5. If the AC involves interaction (click, fill, submit), perform the
   interaction sequence and re-snapshot to verify the outcome
6. Screenshot the final state as evidence
7. Close the session

If verification fails, this counts as a Gate 3 failure and enters the
retry ladder (see `protocols/gate-checks.md`).

## Gate 4: code review

The code-reviewer agent should flag when:

- A phase touches `.tsx` files but has no browser verification in its
  Gate 3 commands
- An AC describes visual behavior but is marked `[verified]` based only
  on unit tests
- The phase introduces conditional rendering or dynamic UI that could
  regress silently

The reviewer does NOT run browser checks itself — it flags the gap for
the implementer or orchestrator.

## Gate 5: full-suite verification

For ACs that were verified via browser at Gate 3, re-verify at Gate 5
after all phases are complete. Multi-phase interactions may have changed
the page state.

- Use `agent-browser diff snapshot` to compare current state against
  the Gate 3 baseline if a snapshot was saved
- Mark the AC `[verified]` only if the browser check passes at Gate 5
- Mark the AC `[verification needed]` if browser verification was not
  possible (e.g., requires auth state you can't reproduce, third-party
  integration)

## Evidence

When browser verification passes, record it in the phase's completion
report:

```
Browser verification:
- AC-3: Verified — patient name renders in header (@e12 text: "Jane Doe")
- AC-4: Verified — form submits and redirects to /patients/123/overview
- AC-5: Verification needed — PDF download (requires manual check)
```

Screenshots saved to `./evidence/` are referenced in the PR description.
