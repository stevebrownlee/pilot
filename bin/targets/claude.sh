#!/usr/bin/env bash
# PILOT installer — Claude Code target.
#
# Compiles the source files under $PILOT_ROOT/ to the layout Claude Code
# expects:
#   .claude/agents/<slug>.md     - frontmatter + body, one per agent
#   .claude/commands/<slug>.md   - command files, copied through
#   AGENTS.md                    - copied (or symlinked) to project root
#
# Idempotent. Re-running this script after PILOT updates updates the
# compiled output without disturbing user-added agents or commands.

set -euo pipefail

# This script is invoked by install.sh, which exports PILOT_ROOT,
# PROJECT_ROOT, DRY_RUN, FORCE, PILOT_HOME, and the COLOR_* variables.
: "${PILOT_ROOT:?must be invoked from install.sh}"
: "${PROJECT_ROOT:?must be invoked from install.sh}"
: "${DRY_RUN:?must be invoked from install.sh}"
: "${FORCE:?must be invoked from install.sh}"
: "${REBUILD:?must be invoked from install.sh}"

log()  { echo "${COLOR_DIM}[claude]${COLOR_RESET} $*" >&2; }
ok()   { echo "${COLOR_GREEN}[claude]${COLOR_RESET} $*" >&2; }
warn() { echo "${COLOR_YELLOW}[claude]${COLOR_RESET} $*" >&2; }
die()  { echo "${COLOR_RED}[claude]${COLOR_RESET} ${COLOR_BOLD}error:${COLOR_RESET} $*" >&2; exit 1; }

# ----- Output paths -------------------------------------------------------

CLAUDE_DIR="$PROJECT_ROOT/.claude"
AGENTS_OUT="$CLAUDE_DIR/agents"
COMMANDS_OUT="$CLAUDE_DIR/commands"
AGENTS_MD_OUT="$PROJECT_ROOT/AGENTS.md"

# ----- Helpers ------------------------------------------------------------

# write_file <path> <content>
# Honors DRY_RUN and FORCE. Only writes if content actually differs (so
# re-runs are quiet and don't bump mtimes pointlessly).
write_file() {
  local path="$1"
  local content="$2"

  if [[ -f "$path" ]]; then
    # If the existing file matches what we'd write, do nothing.
    if [[ "$(cat "$path")" == "$content" ]]; then
      log "  unchanged: ${path#"$PROJECT_ROOT"/}"
      return 0
    fi

    # File differs. If FORCE is off and the file lacks the PILOT marker,
    # the user has likely edited it — warn and skip.
    if [[ "$FORCE" != "true" ]] && ! grep -q "managed by PILOT" "$path" 2>/dev/null; then
      warn "  skipped (user-modified, use --force to overwrite): ${path#"$PROJECT_ROOT"/}"
      return 0
    fi
  fi

  if [[ "$DRY_RUN" == "true" ]]; then
    log "  would write: ${path#"$PROJECT_ROOT"/}"
    return 0
  fi

  mkdir -p "$(dirname "$path")"
  printf '%s\n' "$content" > "$path"
  log "  wrote: ${path#"$PROJECT_ROOT"/}"
}

# yaml_get <file> <key>
# Tiny YAML reader for the very small subset PILOT uses (top-level scalars
# and simple lists). Avoids a Python/yq dependency. NOT a general parser.
yaml_get() {
  local file="$1"
  local key="$2"
  # Match: "key: value" with optional surrounding whitespace, value may be
  # double-quoted. Returns the value with quotes stripped.
  awk -v key="$key" '
    $0 ~ "^[[:space:]]*"key"[[:space:]]*:" {
      sub("^[[:space:]]*"key"[[:space:]]*:[[:space:]]*", "")
      gsub(/^"|"$/, "")
      print
      exit
    }
  ' "$file"
}

# yaml_get_list <file> <key>
# Reads a YAML list under <key>. Returns items, one per line, dash-stripped.
yaml_get_list() {
  local file="$1"
  local key="$2"
  awk -v key="$key" '
    $0 ~ "^[[:space:]]*"key"[[:space:]]*:[[:space:]]*$" { in_list=1; next }
    in_list && /^[[:space:]]*-[[:space:]]/ {
      sub(/^[[:space:]]*-[[:space:]]*/, "")
      print
      next
    }
    in_list && !/^[[:space:]]*-/ && !/^[[:space:]]*$/ { in_list=0 }
  ' "$file"
}

# yaml_get_block <file> <key>
# Reads a YAML block scalar (`key: |`) and returns the indented body
# stripped of its leading indentation.
yaml_get_block() {
  local file="$1"
  local key="$2"
  awk -v key="$key" '
    $0 ~ "^[[:space:]]*"key"[[:space:]]*:[[:space:]]*\\|[[:space:]]*$" { in_block=1; next }
    in_block && /^[[:space:]]+/ {
      sub(/^[[:space:]]+/, "")
      print
      next
    }
    in_block && !/^[[:space:]]+/ && !/^[[:space:]]*$/ { in_block=0 }
  ' "$file"
}

# Map PILOT model_tier to Claude Code model strings.
map_model_tier() {
  case "$1" in
    fast)     echo "haiku" ;;
    standard) echo "sonnet" ;;
    high)     echo "opus" ;;
    *)        echo "sonnet" ;;  # safe default
  esac
}

# ----- Compile agents -----------------------------------------------------

log "compiling agents -> .claude/agents/"

shopt -s nullglob
agent_count=0
for agent_dir in "$PILOT_ROOT"/agents/*/; do
  slug="$(basename "$agent_dir")"
  meta="$agent_dir/metadata.yaml"
  body="$agent_dir/body.md"

  [[ -f "$meta" ]] || { warn "  skipped (no metadata.yaml): $slug"; continue; }
  [[ -f "$body" ]] || { warn "  skipped (no body.md): $slug"; continue; }

  name="$(yaml_get "$meta" "name")"
  description="$(yaml_get_block "$meta" "description")"
  model_tier="$(yaml_get "$meta" "model_tier")"
  model="$(map_model_tier "$model_tier")"

  # Tools list: collapse to comma-separated for Claude Code's frontmatter.
  tools_csv="$(yaml_get_list "$meta" "tools" | paste -sd, -)"

  # First-line description for Claude Code (single line preferred).
  description_line="$(printf '%s' "$description" | tr '\n' ' ' | sed 's/[[:space:]]\+$//')"

  # Engrams MCP server line — only for agents that declare engrams_integration: true
  # AND only when the installer was run with --with-engrams.
  engrams_integration="$(yaml_get "$meta" "engrams_integration")"
  mcp_servers_block=""
  if [[ "$engrams_integration" == "true" && "$WITH_ENGRAMS" == "true" ]]; then
    mcp_servers_block="mcpServers:
  - engrams"
  fi

  # Assemble the file. The "managed by PILOT" marker is what tells re-runs
  # this file is safe to overwrite.
  out_file="$AGENTS_OUT/$slug.md"

  # Build frontmatter — only include mcpServers block when non-empty.
  if [[ -n "$mcp_servers_block" ]]; then
    frontmatter="---
name: $slug
description: $description_line
tools: $tools_csv
model: $model
$mcp_servers_block
---"
  else
    frontmatter="---
name: $slug
description: $description_line
tools: $tools_csv
model: $model
---"
  fi

  out_content="$frontmatter

<!-- managed by PILOT — generated from agents/$slug/, do not edit by hand -->
<!-- to customize, edit the source under pilot/agents/$slug/ and re-run install -->

$(cat "$body")"

  write_file "$out_file" "$out_content"
  agent_count=$((agent_count + 1))
done
shopt -u nullglob
log "  compiled $agent_count agent(s)"

# ----- Compile commands ---------------------------------------------------

log "compiling commands -> .claude/commands/"

shopt -s nullglob
command_count=0
for cmd_file in "$PILOT_ROOT"/commands/*.md; do
  slug="$(basename "$cmd_file" .md)"
  # Skip the directory README.
  [[ "$slug" == "README" ]] && continue

  out_file="$COMMANDS_OUT/$slug.md"

  # Inject the "managed by PILOT" marker after the frontmatter (if any), so
  # Claude Code can still parse the frontmatter as the first thing in the
  # file. If the file has no frontmatter, the marker goes at the very top.
  # Split into two variables to avoid passing a newline via awk -v (which is
  # not portable — gawk rejects it, macOS awk silently misbehaves).
  marker1="<!-- managed by PILOT — generated from commands/$slug.md, do not edit by hand -->"
  marker2="<!-- to customize, edit the source under .pilot/commands/$slug.md and re-run install -->"

  out_content="$(awk -v m1="$marker1" -v m2="$marker2" '
    BEGIN { in_fm = 0; fm_seen = 0; injected = 0 }
    NR == 1 && $0 == "---" { in_fm = 1; fm_seen = 1; print; next }
    in_fm && $0 == "---" { in_fm = 0; print; print ""; print m1; print m2; injected = 1; next }
    { print }
  ' "$cmd_file")"

  # If awk did not see frontmatter, prepend the marker manually.
  if ! head -n1 "$cmd_file" | grep -qx -- '---'; then
    out_content="$marker1
$marker2

$out_content"
  fi

  write_file "$out_file" "$out_content"
  command_count=$((command_count + 1))
done
shopt -u nullglob
log "  compiled $command_count command(s)"

# ----- Place AGENTS.md at project root (skip on --rebuild) ----------------

if [[ "$REBUILD" != "true" ]]; then
  log "placing AGENTS.md -> project root"

  # AGENTS.md is the canonical project orientation. We copy the PILOT default
  # only if the project doesn't already have one — this lets users keep their
  # own AGENTS.md without us clobbering it on re-install.
  if [[ -f "$AGENTS_MD_OUT" ]]; then
    log "  unchanged: AGENTS.md (project already has one; PILOT will not overwrite)"
  else
    if [[ "$DRY_RUN" == "true" ]]; then
      log "  would write: AGENTS.md"
    else
      cp "$PILOT_ROOT/AGENTS.md" "$AGENTS_MD_OUT"
      log "  wrote: AGENTS.md (from PILOT default; customize this for your project)"
    fi
  fi
fi

# ----- Done ---------------------------------------------------------------

ok "Claude Code compilation complete"
log "  agents:   $AGENTS_OUT/"
log "  commands: $COMMANDS_OUT/"
log "  agents.md: $AGENTS_MD_OUT"
