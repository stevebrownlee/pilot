# Rationale: 0001 — User Authentication

> Produced for spec implementation in review mode.
> Calibrated to developer profile at 2026-05-12T18:34:00Z.

<!--
This is the canonical template for specs/<ID>-<name>.rationale.md,
produced by spec-narrator at Gate 2 in --review and --paired modes.

The example below is a worked sample. The structure must match:
- Overview (always present)
- One section per phase (always present, with optional layer subsections)
- Across-phases section (optional)

See protocols/rationale-format.md for the full format specification.
-->

## Overview

This spec adds session-based authentication to the existing user model.
The decomposition follows the data-layer-first pattern: the Session
model and migration land in phase 1 so types are available for phases
2-5; the server actions for login/logout land in phase 2; middleware
for protected routes in phase 3; the login UI in phase 4; integration
tests in phase 5.

The phases are mostly sequential — each builds on the previous — except
that phase 4 (login UI) could in principle run in parallel with phase 3
(middleware). The current array order is sequential because the
verification commands cross-reference, and parallelism doesn't pay off
for a 5-phase spec.

Worth watching: the iron-session library is in your Currently learning
list, so the architecture-layer rationale below covers the choice in
detail. The Prisma migration ordering appears in your Notes; phase 1's
rationale flags this explicitly.

## Phase 1: Add Session model and migration

### What this phase does

Adds a new Session model to the Prisma schema with fields for userId,
expiresAt, and createdAt. Runs the generator to update the TypeScript
types. No code outside the schema and generated types is touched in
this phase.

### Why this ordering

The Session model must exist before any code can reference it. Subsequent
phases (server actions, middleware) import the Session type; running them
first would produce a typecheck failure. The migration also needs to land
before tests can run against a database with the new shape.

### At the architecture layer

The choice to model sessions as a separate table (rather than a JWT in
the cookie) is driven by the spec's requirement that sessions be
revocable — JWTs are stateless and can only be invalidated by
expiration, while a session row in the database can be deleted to
revoke access instantly. The trade-off is one extra database lookup per
authenticated request, but the project's read latency budget
accommodates this.

### At the data-flow layer

After this phase, the data flow from request to authenticated context
becomes: cookie → session ID → DB lookup → user. The session lookup is
the new piece; before this phase the flow stopped at the cookie. Phase
2's server actions will populate the cookie; phase 3's middleware will
do the lookup.

### At the function layer

The schema changes are mechanical. The Prisma generator produces the
Session type at `node_modules/.prisma/client`, and the existing
`db.session` accessor in `lib/db/` becomes available for phases 2-5.

### What this phase satisfies

- AC-4 (Sessions expire after the configured duration): the
  `expiresAt` field added in this phase is what subsequent phases will
  check against.

## Phase 2: Add login and logout server actions

### What this phase does

Adds `login(email, password)` and `logout()` server actions in
`app/(auth)/actions.ts`. The login action verifies credentials against
the existing User model, creates a Session row, and sets the
iron-session cookie. The logout action clears the cookie and deletes
the session row.

### Why this ordering

The server actions are the highest-leverage piece — they're the
write side of the session lifecycle, and the middleware (phase 3) and
UI (phase 4) both depend on the cookie being set correctly. Doing the
write side before the read side means phase 3's middleware can be
tested with real sessions rather than fixtures.

### At the architecture layer

The choice between server actions and a traditional API route is mostly
about progressive enhancement: server actions degrade to standard form
posts when JS is off, which matters for the login flow because that's
the first page a new visitor sees. The cost is that server actions
can't be called from non-form contexts as cleanly, so if we later add a
mobile app that hits this auth flow, we'll need to surface an API
endpoint anyway — at that point it may be worth refactoring to the
endpoint and having the server action wrap it.

iron-session is in your Currently learning list, so worth noting: it
encrypts the cookie payload with a server-side secret, so the cookie
itself isn't a leak even if intercepted, but you cannot revoke an
issued cookie before its expiration without server-side state. That's
why this spec uses both iron-session for cookie transport *and* a
session row in the database for revocation — they're complementary,
not redundant.

### At the data-flow layer

The login action does three writes: a credential check (read against
User), a Session insert, and a cookie write. The ordering matters —
the cookie is written last, after the session row exists, so a
mid-flight failure doesn't leave a cookie pointing at a nonexistent
session.

### At the function layer

`login` is structured as: validate input → look up user → check
password → create session → set cookie → return redirect target. Each
step has its own error case, returned as `{ ok: false, error: <code> }`
without leaking which step failed (to prevent email enumeration via
timing).

### What this phase satisfies

- AC-2 (Successful login redirects to original destination): the
  redirect target is computed by the login action.
- AC-3 (Invalid password preserves the email field): the action's
  error response leaves the email in the response payload for the UI
  to redisplay.

## (Phases 3-5 follow the same structure...)

## Across phases

A note that spans the spec: session secrecy depends on
`SESSION_SECRET` being set in the environment. The dependencies
section lists it, but be careful that the production deployment
process sets this — a missing or default value silently degrades
session security. The middleware in phase 3 will refuse to run if
the secret is unset, which is the intended fail-closed behavior.
