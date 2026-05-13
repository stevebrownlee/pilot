# PILOT

**Plan, Implement, Learn, Operate, Teach.**

A drop-in framework for AI coding tools that pairs an autonomous
spec-to-PR pipeline with an opt-in pedagogical layer calibrated to the
developer's experience.

PILOT runs the work; the developer chooses how much explanation comes
with it. Junior developer learning a new stack? PILOT walks every
architectural choice. Staff engineer shipping a routine feature? PILOT
gets out of the way.

---

## Setup

### 1. Clone PILOT

Clone the PILOT repository anywhere on your machine — it does **not**
need to live inside your project.

```bash
git clone https://github.com/YOUR-ORG/pilot.git ~/tools/pilot
```

### 2. Run the installer

Point the installer at your project with `--project`:

```bash
~/tools/pilot/bin/install.sh --target claude --project ~/Code/your-project
```

In v1, only `--target claude` (Claude Code) is fully wired. Other
targets are planned (`roo`, `cursor`, `codex`, `antigravity`).

The installer:

- Compiles the agent and command source files into the layout your AI
  tool expects (`.claude/agents/`, `.claude/commands/`, `AGENTS.md`)
- Creates `~/.pilot/` for per-developer state (skip log, profile)
- Is **idempotent** — safe to re-run after PILOT updates

Installer flags:

| Flag          | Purpose                                                              |
|---------------|----------------------------------------------------------------------|
| `--target`    | Required. One of `claude`, `roo`, `cursor`, `codex`, `antigravity`  |
| `--project`   | Required. Path to the project directory where PILOT will be installed|
| `--dry-run`   | Show what would be written; don't write                              |
| `--force`     | Overwrite files even if they look user-modified                      |
| `--help`      | Show usage                                                           |

### 3. Customize `AGENTS.md`

The installer copies a default `AGENTS.md` to your project root. Edit
it to reflect your project:

```markdown
## Project overview
<one paragraph about what you're building and your stack>

## Architecture invariants
<rules the agents must never violate>

## Code validation commands
<commands the agents run at gate checks>

## Commit exclusions
<paths that should never be staged>
```

PILOT's agents read this file first on every invocation. **Bad
`AGENTS.md` = bad output.** Take 10 minutes to write it well.

### 4. (Optional) Initialize your developer profile

```
/profile-init
```

The profile lives at `~/.pilot/profile.md` and drives PILOT's
pedagogical calibration. It's optional — without it, PILOT operates in
neutral default mode. With it, explanations are tuned to your level.

PILOT has three operating modes for running the pipeline:

- **`--autonomous`** *(default)* — PILOT runs end-to-end without
  pausing. No explanations, no questions. Pure throughput.
- **`--review`** — PILOT still runs the full pipeline, but pauses
  between phases to present a rationale document and answer questions
  about the decisions it made. Good for developers who want visibility
  without slowing the work down.
- **`--paired`** — Adds comprehension checks on top of `--review`.
  PILOT asks targeted questions to confirm you understood the key
  concepts in each phase. Good for developers actively learning a new
  stack or pattern.

You only need a profile if you plan to use `--review` or `--paired` mode.
For pure `--autonomous` use, skip it.

---

## Usage

PILOT exposes its work through slash commands in your AI tool. The
workflow is:

```
write a spec → run the pipeline → review the PR
```

### The everyday loop

```
/spec-compose               (write a new spec interactively)
/spec-implement <id>        (run the pipeline; ships a PR-ready commit)
```

That's the whole framework in two commands.

### Commands

| Command            | What it does                                                    |
|--------------------|-----------------------------------------------------------------|
| `/spec-compose`    | Interactive spec authoring; walks you through the nine sections |
| `/spec-implement`  | Run the full pipeline for a spec, Gate 0 through Gate 5         |
| `/spec-resume`     | Resume an in-progress or interrupted pipeline                   |
| `/commit`          | Manual commit following PILOT's commit-message protocol         |
| `/pr-annotate`     | Review an external PR with inline annotations                   |
| `/validate`        | Run all validation commands from `AGENTS.md`                    |
| `/profile-init`    | Initialize your developer profile at `~/.pilot/profile.md`      |
| `/profile-review`  | Process suggested profile updates from the calibration loop     |

### Modes

`/spec-implement` and `/spec-resume` support three modes:

```
/spec-implement 0001              (autonomous — default)
/spec-implement 0001 --autonomous (explicit autonomous)
/spec-implement 0001 --review     (autonomous + Q&A between phases)
/spec-implement 0001 --paired     (review + comprehension checks)
```

| Mode             | Pipeline runs | Rationale doc | Pauses between phases | Comprehension checks |
|------------------|---------------|---------------|-----------------------|----------------------|
| `--autonomous`   | yes           | no            | no                    | no                   |
| `--review`       | yes           | yes           | yes (Q&A)             | no                   |
| `--paired`       | yes           | yes           | yes                   | yes                  |

**Switching modes mid-spec:** `/spec-resume <id> --review` switches an
already-running spec into review mode (e.g., when you hit unfamiliar
code and want to slow down). The reverse works too.

### Spec IDs

Specs use 4-digit uppercase hex IDs: `0001` through `FFFF`. They're
the canonical reference everywhere — commits, PR descriptions, the
rationale doc, the progress file.

```
specs/
  0001-user-authentication.md            (the spec)
  0001-user-authentication.progress.json (pipeline state)
  0001-user-authentication.rationale.md  (--review and --paired only)
  0001-user-authentication.review.md     (Gate 1 review report)
```

### Acceptance criteria format

Specs use bare Given/When/Then with `AC-N` identifiers:

```markdown
### AC-1: Unauthenticated dashboard access redirects to login

**Given** a user with no active session
**When** they visit `/dashboard`
**Then** they are redirected to `/login?next=/dashboard`
**And** no dashboard content is rendered before the redirect
```

See `protocols/spec-format.md` for the full format. `/spec-compose`
walks you through producing these correctly.

---

## What happens when you run `/spec-implement`

Six gates run in sequence. Most are invisible to you; you only see
the gates that pause or halt.

```
Gate 0  Orchestrator boot         (validates environment, AGENTS.md)
Gate 1  Spec review               (grades the spec; can block here)
Gate 2  Spec build                (decomposes into phases)
Gate 3  Phase implementation      (per phase: code + tests + verify)
Gate 4  Self-review               (per phase: catches drift)
Gate 5  Full-suite verification   (runs the whole test suite)
```

Phases within Gate 3 can retry up to three times. On the fourth
failure, a debugger agent diagnoses and either gives the implementer
one more attempt with new context, or halts the pipeline so you can
fix the spec or the environment.

At Gate 4, findings are graded `severe` / `moderate` / `minor`. Severe
sends the phase back; moderate and minor surface in the final PR
description without blocking.

When the pipeline completes, you get a PR description with each
acceptance criterion labeled `[verified]` (automated tests passed),
`[verification needed]` (manual verification required), or `[partial]`
(some Then clauses unverified).

---

## The pedagogical layer (--review and --paired)

Optional, opt-in, drives off your `~/.pilot/profile.md`.

### Your profile

Six sections:

- **Strong skills** — topics PILOT skips explaining entirely
- **Deepening** — brief explanations (the why, not the how)
- **Currently learning** — full explanations with examples and trade-offs
- **Granularity vector** — depth per architectural layer (see below)
- **Notes** — free-form prose PILOT reads holistically
- **Updated** — timestamp of last change

### The granularity vector

Five layers × five levels:

```
- idiom: skim
- function: moderate
- data-flow: deep
- system: deep
- architecture: peer-level
```

| Layer          | Covers                                                  |
|----------------|---------------------------------------------------------|
| `idiom`        | Language constructs (closures, async, generics)         |
| `function`     | How functions and modules are decomposed                |
| `data-flow`    | How data moves between functions/modules                |
| `system`       | How components interact at the system boundary          |
| `architecture` | Why the overall shape was chosen                        |

| Level         | At this depth, content is...                                          |
|---------------|-----------------------------------------------------------------------|
| `skip`        | omitted entirely                                                      |
| `skim`        | one line                                                              |
| `moderate`    | a paragraph, the why not the how                                      |
| `deep`        | full explanation with examples and trade-offs                         |
| `peer-level`  | discussion as between senior engineers                                |

A junior developer might set everything to `deep` or `peer-level`. A
staff engineer might set `idiom: skip` and `function: skim` and only
engage at `system` and `architecture`.

### The calibration loop

PILOT logs when you skip explanations or comprehension checks. When a
topic accumulates 6 weighted points within 60 days (comprehension
skips weight 3; inline skips weight 1), the loop surfaces a prompt:

```
Topic "react-hooks" has accumulated 6 weighted skip points across
the last 18 days. Has your understanding of this topic strengthened?

Move "react-hooks": Currently Learning → Deepening

   [A]ccept   [D]ecline   [M]odify
```

- **`[A]ccept`** — promotes the topic, less explanation going forward
- **`[D]ecline`** — keeps the profile unchanged (you were skipping
  for expediency, not mastery)
- **`[M]odify`** — opens `~/.pilot/profile.md` in `$EDITOR` for you
  to decide

All three options clear the skip log for that topic. Your profile is
yours; PILOT only suggests.

---

## Examples

### Ship a feature autonomously

```
/spec-compose                       (write spec interactively)
                                    → specs/0001-user-auth.md

/spec-implement 0001                (runs end-to-end, no pauses)
                                    → 6 commits, 1 PR description, done
```

### Ship a feature with explanation

```
/profile-init                       (first time only)

/spec-implement 0001 --review       (runs with rationale doc + Q&A)
                                    → reads specs/0001-user-auth.rationale.md
                                    → pauses between phases for Q&A
                                    → 6 commits, 1 PR description, done
```

### Learn while you ship

```
/spec-implement 0001 --paired       (runs with comprehension checks)
                                    → rationale doc + Q&A + checks
                                    → calibration loop watches for skip patterns
```

### Switch modes mid-spec

```
/spec-implement 0001                (start autonomous)
                                    → ships phases 1-3
                                    → phase 4 touches unfamiliar code
                                    → Ctrl-C to pause

/spec-resume 0001 --review          (continue with rationale + Q&A)
                                    → reads remaining rationale
                                    → finishes phases 4-6 with pauses
```

### Review someone else's PR

```
/pr-annotate 137                    (run the same six checks code-reviewer
                                     uses; post inline annotations to GitHub)
```

### Validate without running the pipeline

```
/validate                           (runs all commands from AGENTS.md's
                                     Code validation commands section)
```

---

## File layout

```
~/tools/pilot/               (the cloned PILOT repo — outside your project)
  agents/                    (agent definitions)
  commands/                  (slash commands)
  protocols/                 (shared contracts)
  templates/                 (example specs, profiles, etc.)
  bin/install.sh             (the installer)
  AGENTS.md                  (default that gets copied to project root)

your-project/
  AGENTS.md                  (your project's contract with PILOT — edit this)
  .claude/                   (generated by installer; don't edit)
    agents/
    commands/
  specs/                     (your specs live here, at project root)
    0001-feature.md
    0001-feature.progress.json
  rules/                     (project-specific rules — you add these)

~/.pilot/                    (per-developer state; outside the project)
  profile.md
  skip-log.md
```

---

## Troubleshooting

**`/spec-implement` says "spec not found".** The spec file must be at
`specs/<ID>-<name>.md` at your project root (not inside `pilot/`).
Check the path the installer reports.

**Pipeline halts with `[blocked]`.** Read the `blocked_reason` in
`progress.json` and the recommendation from the debugger. Three
common causes: spec needs revision (edit the spec, then
`/spec-resume`), environment issue (fix the env, then resume), or
recoverable misunderstanding (just resume — the orchestrator re-feeds
the diagnosis to the implementer).

**Re-running the installer skips files.** That's the user-modification
guard: PILOT won't overwrite files that look hand-edited. Use
`--force` if you do want to overwrite.

**No rationale doc appears in `--review` mode.** Check that you ran
`/spec-implement` with the `--review` flag (or `/spec-resume
--review`). In autonomous mode, the narrator agent doesn't run.

**The profile prompt fires every session.** Check your skip log:
`cat ~/.pilot/skip-log.md`. If a topic keeps crossing the threshold,
either your understanding has genuinely grown (accept the suggestion)
or you're speed-skipping (decline; the wipe resets the counter).

**Working tree must be clean.** The orchestrator refuses to start when
there are uncommitted changes from outside the pipeline. Commit or
stash, then re-run.

---

## Framework conventions

These apply throughout PILOT's output. Contributors and extenders
should follow them.

- **No emojis.** Status as bracketed text: `[verified]`, `[blocked]`,
  `[in progress]`.
- **Gate numbers are integers** (0 through 5). No fractional gates.
- **Acceptance criteria are Given/When/Then.** Bare keywords, no
  Gherkin ceremony. IDed as `AC-N`.
- **Topic tags are lowercase-kebab-case.** `react-hooks`, not
  "React hooks".
- **Local-only state.** The skip log and developer profile live at
  `~/.pilot/` and are never transmitted.

---

## Targets supported

| Target       | v1 status   | Notes                                    |
|--------------|-------------|------------------------------------------|
| Claude Code  | working     | Reference target; full fidelity          |
| Roo Code     | planned     | Compiles to custom modes                 |
| Cursor       | planned     | Compiles to rules + documented prompts   |
| Codex CLI    | planned     | Compiles to subagents + custom prompts   |
| Antigravity  | planned     | Compiles to skills + workflows           |

---

## Acknowledgements

PILOT draws structurally from two prior frameworks:

- **RAID** (stevebrownlee/RAID) — the gated, autonomous pipeline pattern
- **Tandem** (Valerie-Freeman/tandem) — pair-programming with developer
  profiles and comprehension checks

PILOT composes both: autonomy and pedagogy as orthogonal axes rather
than opposing philosophies.

---

## License

MIT (TBD)
