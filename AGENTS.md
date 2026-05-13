# AGENTS.md

This file is the canonical project-orientation document for PILOT. It is read
natively by Claude Code, Roo Code, Codex CLI, and Antigravity, and referenced
by Cursor rules. **Every PILOT agent reads this file first** before doing
anything else.

> **For users adopting PILOT in their own project:** replace this file's
> contents with your project's own AGENTS.md. The example structure below is
> the minimum PILOT expects; you can add anything else your team needs. The
> agents adapt to whatever lives here.

---

## Project overview

> Replace this section with a one-paragraph description of your project: what
> it is, who it's for, and the tech stack at a high level.

Example:
> Acme is a B2B SaaS dashboard built with Next.js 15 (App Router), TypeScript,
> Tailwind, and Prisma against a PostgreSQL database. Auth is handled by
> Clerk. Background jobs run on Inngest. We deploy to Vercel.

## Architecture invariants

> Replace with rules that must never be violated. These are the
> non-negotiables — agents will refuse to write code that breaks them.

Example:
- All database access goes through `lib/db/` — no direct Prisma client
  imports in route handlers.
- Server Actions are never called from `useEffect`. They're called from form
  submissions or explicit user-initiated handlers.
- No secrets in code or config files; everything via environment variables
  loaded through `lib/env.ts` (Zod-validated).

## Code validation commands

> Replace with the commands agents should run to verify their work. PILOT's
> phase-implementer runs phase-scoped commands at Gate 2 and the full suite
> at Gate 4.

Example:
- **Lint (frontend):** `pnpm lint`
- **Typecheck:** `pnpm typecheck`
- **Test (phase-scoped):** `pnpm test -- <files-touched>`
- **Test (full suite):** `pnpm test`
- **Build verification:** `pnpm build`

## Commit exclusions

> Paths that should never be staged in commits.

Example:
- `.env*` (any environment file)
- `node_modules/`, `.next/`, `dist/`
- `*.log`, `*.tmp`, `.DS_Store`
- Any file matching `**/secret*` or `**/credentials*`

## Developer profile

> If a `~/.pilot/profile.md` exists, PILOT loads it for pedagogical
> calibration in `--review` and `--paired` modes. See `templates/profile.md`
> for the format. Project-specific profile overrides can live in this section.

---

*This document is loaded by every PILOT agent at the start of every task. Keep
it accurate. When invariants change, update this file before running a spec
that depends on the new behavior.*
