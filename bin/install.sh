#!/usr/bin/env bash
# PILOT installer — main entry point.
#
# Reads the source files under pilot/ and compiles them to the layout each
# target tool expects. Idempotent: safe to re-run after updates.
#
# Usage:
#   pilot/bin/install.sh --target <claude|roo|cursor|codex|antigravity> --project <path>
#   pilot/bin/install.sh --help
#
# Exits non-zero on any error so it composes safely with CI.

set -euo pipefail

# ----- Paths --------------------------------------------------------------

# Resolve PILOT_ROOT to the parent of bin/ (i.e. the pilot/ directory itself).
# This works whether the script is invoked from the project root, from inside
# pilot/, or via a symlink.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PILOT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGETS_DIR="$SCRIPT_DIR/targets"

# PROJECT_ROOT is set via --project and is the directory where PILOT will be
# installed. Resolved to an absolute path at parse time.
PROJECT_ROOT=""

# ----- Logging ------------------------------------------------------------

# All output goes to stderr so a caller can pipe stdout to a log without
# losing progress messages. Color is auto-detected (off in CI / non-tty).
if [[ -t 2 ]]; then
  COLOR_RESET=$'\033[0m'
  COLOR_DIM=$'\033[2m'
  COLOR_BOLD=$'\033[1m'
  COLOR_GREEN=$'\033[32m'
  COLOR_YELLOW=$'\033[33m'
  COLOR_RED=$'\033[31m'
  COLOR_CYAN=$'\033[36m'
else
  COLOR_RESET=""
  COLOR_DIM=""
  COLOR_BOLD=""
  COLOR_GREEN=""
  COLOR_YELLOW=""
  COLOR_RED=""
  COLOR_CYAN=""
fi

log()  { echo "${COLOR_DIM}[pilot]${COLOR_RESET} $*" >&2; }
info() { echo "${COLOR_CYAN}[pilot]${COLOR_RESET} $*" >&2; }
ok()   { echo "${COLOR_GREEN}[pilot]${COLOR_RESET} $*" >&2; }
warn() { echo "${COLOR_YELLOW}[pilot]${COLOR_RESET} $*" >&2; }
die()  { echo "${COLOR_RED}[pilot]${COLOR_RESET} ${COLOR_BOLD}error:${COLOR_RESET} $*" >&2; exit 1; }

# Export for child scripts.
export PILOT_ROOT PROJECT_ROOT
export COLOR_RESET COLOR_DIM COLOR_BOLD COLOR_GREEN COLOR_YELLOW COLOR_RED COLOR_CYAN

# ----- Help ---------------------------------------------------------------

show_help() {
  cat <<'EOF' >&2
PILOT installer

Usage:
  pilot/bin/install.sh --target <name> --project <path> [options]

Targets:
  claude        Claude Code         (working in v1)
  roo           Roo Code             (planned)
  cursor        Cursor               (planned)
  codex         Codex CLI            (planned)
  antigravity   Google Antigravity   (planned)

Options:
  --target <name>    Required. One of the targets above.
  --project <path>   Required. Path to the project where PILOT will be installed.
  --dry-run          Show what would be written, don't write anything.
  --force            Overwrite files even if they look user-modified.
  --help, -h         Show this help and exit.

Examples:
  # Install into ~/Code/myapp from the cloned pilot repo:
  ~/Code/pilot/bin/install.sh --target claude --project ~/Code/myapp

  # Preview what the installer would do:
  ~/Code/pilot/bin/install.sh --target claude --project ~/Code/myapp --dry-run

The installer is idempotent — safe to re-run after PILOT updates.
EOF
}

# ----- Arg parsing --------------------------------------------------------

TARGET=""
PROJECT_ARG=""
DRY_RUN="false"
FORCE="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target)
      TARGET="${2:-}"
      [[ -z "$TARGET" ]] && die "--target requires a value"
      shift 2
      ;;
    --target=*)
      TARGET="${1#*=}"
      shift
      ;;
    --project)
      PROJECT_ARG="${2:-}"
      [[ -z "$PROJECT_ARG" ]] && die "--project requires a value"
      shift 2
      ;;
    --project=*)
      PROJECT_ARG="${1#*=}"
      shift
      ;;
    --dry-run)
      DRY_RUN="true"
      shift
      ;;
    --force)
      FORCE="true"
      shift
      ;;
    --help|-h)
      show_help
      exit 0
      ;;
    *)
      die "unknown argument: $1 (try --help)"
      ;;
  esac
done

[[ -z "$TARGET" ]]      && { show_help; die "--target is required"; }
[[ -z "$PROJECT_ARG" ]] && { show_help; die "--project is required"; }

# Resolve --project to an absolute path and verify it exists.
PROJECT_ROOT="$(cd "$PROJECT_ARG" 2>/dev/null && pwd)" \
  || die "--project path does not exist or is not a directory: $PROJECT_ARG"

export DRY_RUN FORCE

# ----- Validate target ----------------------------------------------------

TARGET_SCRIPT="$TARGETS_DIR/$TARGET.sh"

if [[ ! -f "$TARGET_SCRIPT" ]]; then
  case "$TARGET" in
    roo|cursor|codex|antigravity)
      die "target '$TARGET' is planned for a future release; v1 supports only --target claude"
      ;;
    *)
      die "unknown target: '$TARGET'. Valid: claude, roo, cursor, codex, antigravity"
      ;;
  esac
fi

# ----- Sanity checks on PILOT_ROOT ---------------------------------------

[[ -d "$PILOT_ROOT/agents" ]]    || die "agents/ not found under PILOT_ROOT ($PILOT_ROOT). Is the pilot/ directory intact?"
[[ -d "$PILOT_ROOT/commands" ]]  || die "commands/ not found under PILOT_ROOT"
[[ -f "$PILOT_ROOT/AGENTS.md" ]] || die "AGENTS.md not found at PILOT_ROOT"

# ----- Banner -------------------------------------------------------------

info "PILOT installer"
log  "  source:  $PILOT_ROOT"
log  "  project: $PROJECT_ROOT"
log  "  target:  $TARGET"
[[ "$DRY_RUN" == "true" ]] && log "  mode:    DRY RUN (no files will be written)"
[[ "$FORCE"   == "true" ]] && log "  mode:    --force (will overwrite existing files)"

# ----- Per-developer state directory --------------------------------------

# ~/.pilot/ is target-neutral; create it on first install regardless of target.
PILOT_HOME="${PILOT_HOME:-$HOME/.pilot}"
if [[ ! -d "$PILOT_HOME" ]]; then
  if [[ "$DRY_RUN" == "true" ]]; then
    log "would create: $PILOT_HOME"
  else
    mkdir -p "$PILOT_HOME"
    log "created: $PILOT_HOME"
  fi
fi
export PILOT_HOME

# ----- Dispatch to target -------------------------------------------------

log "running target: $TARGET"
# shellcheck source=/dev/null
bash "$TARGET_SCRIPT"

ok "install complete for target: $TARGET"
