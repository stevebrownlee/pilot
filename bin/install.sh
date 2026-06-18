#!/usr/bin/env bash
# PILOT installer — main entry point.
#
# Reads the source files under pilot/ and compiles them to the layout each
# target tool expects. Idempotent: safe to re-run after updates.
#
# Usage:
#   pilot/bin/install.sh --target <claude|zoo|cursor|codex|antigravity>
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

# PROJECT_ROOT is where the user invoked the installer from. The compiled
# output lands here. We resolve it now so subsequent cd's don't confuse us.
PROJECT_ROOT="$(pwd)"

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
  pilot/bin/install.sh --target <name> [options]
  pilot/bin/install.sh --rebuild [--target <name>]

Targets:
  claude        Claude Code         (working in v1)
  antigravity   Google Antigravity  (working in v1)
  zoo           Zoo Code             (working in v1)
  cursor        Cursor               (planned)
  codex         Codex CLI            (planned)

Options:
  --target <name>   Required (unless --rebuild auto-detects). One of the targets above.
  --rebuild         Fast recompile: recompile workflows, agents, and rules
                    without re-running one-time setup (engrams, AGENTS.md,
                    ~/.pilot). Auto-detects target from existing output if
                    --target is not provided. Also runs `mix rules.sync` when
                    a backend/ directory exists.
  --dry-run         Show what would be written, don't write anything.
  --force           Overwrite files even if they look user-modified.
  --with-engrams    Enable Engrams MCP integration (optional; requires uv/uvx).
                    Writes .pilot/config.json with engrams_workspace_id.
                    Merges the engrams entry into the target's MCP config:
                      claude:       .mcp.json (project root)
                      antigravity:  ~/.gemini/config/mcp_config.json (global)
                      zoo:          .roo/mcp.json (project root)
                    Once enabled, Engrams stays until manually removed.
  --help, -h        Show this help and exit.

Examples:
  # From your project root, with .pilot/ already copied in:
  .pilot/bin/install.sh --target claude
  .pilot/bin/install.sh --target antigravity
  .pilot/bin/install.sh --target zoo

  # Quick rebuild after editing .pilot/commands/ or .pilot/rules/:
  .pilot/bin/install.sh --rebuild

  # Preview what the installer would do:
  .pilot/bin/install.sh --target claude --dry-run

The installer is idempotent — safe to re-run after PILOT updates.
EOF
}

# ----- Arg parsing --------------------------------------------------------

TARGET=""
DRY_RUN="false"
FORCE="false"
WITH_ENGRAMS="false"
REBUILD="false"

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
    --rebuild)
      REBUILD="true"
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
    --with-engrams)
      WITH_ENGRAMS="true"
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

# --rebuild can auto-detect target from existing output.
if [[ "$REBUILD" == "true" && -z "$TARGET" ]]; then
  if [[ -d "$PROJECT_ROOT/.agents/workflows" ]]; then
    TARGET="antigravity"
  elif [[ -d "$PROJECT_ROOT/.claude" ]]; then
    TARGET="claude"
  elif [[ -d "$PROJECT_ROOT/.roo" ]]; then
    TARGET="zoo"
  else
    die "--rebuild could not auto-detect target (no .antigravity/, .claude/, or .roo/ found). Use --target to specify."
  fi
  log "auto-detected target: $TARGET"
fi

[[ -z "$TARGET" ]] && { show_help; die "--target is required"; }

export DRY_RUN FORCE WITH_ENGRAMS REBUILD

# ----- Validate target ----------------------------------------------------

TARGET_SCRIPT="$TARGETS_DIR/$TARGET.sh"

if [[ ! -f "$TARGET_SCRIPT" ]]; then
  case "$TARGET" in
    cursor|codex)
      die "target '$TARGET' is planned for a future release; v1 supports --target claude, --target antigravity, and --target zoo"
      ;;
    *)
      die "unknown target: '$TARGET'. Valid: claude, antigravity, zoo, cursor, codex"
      ;;
  esac
fi

# ----- Sanity checks on PILOT_ROOT ---------------------------------------

[[ -d "$PILOT_ROOT/agents" ]]    || die "agents/ not found under PILOT_ROOT ($PILOT_ROOT). Is the pilot/ directory intact?"
[[ -d "$PILOT_ROOT/commands" ]]  || die "commands/ not found under PILOT_ROOT"
[[ -f "$PILOT_ROOT/AGENTS.md" ]] || die "AGENTS.md not found at PILOT_ROOT"

# ----- Banner -------------------------------------------------------------

if [[ "$REBUILD" == "true" ]]; then
  info "PILOT rebuild"
else
  info "PILOT installer"
fi
log  "  source:  $PILOT_ROOT"
log  "  project: $PROJECT_ROOT"
log  "  target:  $TARGET"
[[ "$REBUILD"        == "true" ]] && log "  mode:    REBUILD (fast recompile, skipping one-time setup)"
[[ "$DRY_RUN"       == "true" ]] && log "  mode:    DRY RUN (no files will be written)"
[[ "$FORCE"         == "true" ]] && log "  mode:    --force (will overwrite existing files)"
if [[ "$WITH_ENGRAMS" == "true" ]]; then
  case "$TARGET" in
    antigravity) log "  engrams: enabled (will write .pilot/config.json and merge ~/.gemini/config/mcp_config.json)" ;;
    zoo)         log "  engrams: enabled (will write .pilot/config.json and merge .roo/mcp.json)" ;;
    *)           log "  engrams: enabled (will write .pilot/config.json and merge .mcp.json)" ;;
  esac
fi

# ----- Per-developer state directory (skip on --rebuild) ------------------

if [[ "$REBUILD" != "true" ]]; then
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
else
  PILOT_HOME="${PILOT_HOME:-$HOME/.pilot}"
fi
export PILOT_HOME

# ----- Dispatch to target -------------------------------------------------

log "running target: $TARGET"
# shellcheck source=/dev/null
bash "$TARGET_SCRIPT"

# ----- Rules sync (--rebuild only) ----------------------------------------
#
# When --rebuild is active and a backend/ directory with mix exists, run
# mix rules.sync to recompile docs/rules/ -> .agents/rules/ + .cursor/rules/.
# This makes --rebuild a single command for all recompilation needs.

if [[ "$REBUILD" == "true" ]]; then
  if [[ -d "$PROJECT_ROOT/backend" ]] && command -v mix &>/dev/null; then
    log "running mix rules.sync ..."
    if [[ "$DRY_RUN" == "true" ]]; then
      log "  would run: cd backend && mix rules.sync"
    else
      (cd "$PROJECT_ROOT/backend" && mix rules.sync 2>&1 | while IFS= read -r line; do
        log "  $line"
      done)
      ok "  rules.sync complete"
    fi
  else
    log "[skip] mix rules.sync (no backend/ dir or mix not available)"
  fi
fi

# ----- Engrams opt-in (skip on --rebuild) ---------------------------------

if [[ "$WITH_ENGRAMS" == "true" && "$REBUILD" != "true" ]]; then
  info "Configuring Engrams integration ..."

  PILOT_CONFIG="$PROJECT_ROOT/.pilot/config.json"
  mkdir -p "$(dirname "$PILOT_CONFIG")"

  if [[ "$DRY_RUN" == "true" ]]; then
    log "  would write: .pilot/config.json"
  else
    cat > "$PILOT_CONFIG" <<EOF
{
  "engrams": true,
  "engrams_workspace_id": "$PROJECT_ROOT"
}
EOF
    ok "  wrote: .pilot/config.json (workspace_id=$PROJECT_ROOT)"
  fi

  # Merge engrams entry into the target's MCP config using Python (no jq dependency).
  # If engrams already exists in the file it is overwritten (idempotent).
  # All other servers are untouched.
  #
  # Target-specific MCP config paths:
  #   claude:       .mcp.json at project root (project-scoped)
  #   antigravity:  ~/.gemini/config/mcp_config.json (global user config)
  case "$TARGET" in
    antigravity)
      MCP_JSON="$HOME/.gemini/config/mcp_config.json"
      MCP_JSON_LABEL="~/.gemini/config/mcp_config.json"
      ;;
    zoo)
      MCP_JSON="$PROJECT_ROOT/.roo/mcp.json"
      MCP_JSON_LABEL=".roo/mcp.json"
      ;;
    *)
      MCP_JSON="$PROJECT_ROOT/.mcp.json"
      MCP_JSON_LABEL=".mcp.json"
      ;;
  esac

  # shellcheck disable=SC2016
  ENGRAMS_ENTRY='{
    "command": "uvx",
    "args": ["--reinstall", "--from", "engrams-mcp", "engrams-mcp", "--mode", "stdio", "--log-level", "INFO"],
    "alwaysAllow": [
      "get_product_context", "get_active_context", "get_system_patterns",
      "tool_check_planned_action", "log_decision", "log_system_pattern",
      "batch_log_items", "search_decisions_fts", "get_decisions",
      "get_custom_data", "get_relevant_context", "semantic_search_engrams",
      "get_project_briefing"
    ],
    "disabled": false
  }'

  if [[ "$DRY_RUN" == "true" ]]; then
    log "  would merge: $MCP_JSON_LABEL (engrams entry)"
  else
    mkdir -p "$(dirname "$MCP_JSON")"
    python3 - "$MCP_JSON" "$ENGRAMS_ENTRY" <<'PYEOF'
import json, sys
path, entry_json = sys.argv[1], sys.argv[2]
entry = json.loads(entry_json)
try:
    with open(path) as f:
        data = json.load(f)
except FileNotFoundError:
    data = {"mcpServers": {}}
data.setdefault("mcpServers", {})["engrams"] = entry
with open(path, "w") as f:
    json.dump(data, f, indent=2)
    f.write("\n")
PYEOF
    ok "  merged: $MCP_JSON_LABEL (engrams entry added/updated)"
  fi

  # Add .pilot/config.json to .git/info/exclude so it stays out of git.
  GIT_DIR="$(git -C "$PROJECT_ROOT" rev-parse --absolute-git-dir 2>/dev/null || true)"
  if [[ -n "$GIT_DIR" ]]; then
    EXCLUDE="$GIT_DIR/info/exclude"
    mkdir -p "$(dirname "$EXCLUDE")"
    touch "$EXCLUDE"
    if grep -qF ".pilot/config.json" "$EXCLUDE" 2>/dev/null; then
      log "  [skip] .git/info/exclude: .pilot/config.json already present"
    else
      echo ".pilot/config.json" >> "$EXCLUDE"
      log "  [excl] .pilot/config.json added to .git/info/exclude"
    fi
  fi
fi

ok "install complete for target: $TARGET"
