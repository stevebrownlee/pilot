#!/usr/bin/env bash
# PILOT installer — Antigravity IDE target.
#
# Compiles the source files under $PILOT_ROOT/ to the layout Antigravity IDE
# expects:
#   .agents/workflows/<slug>.md       - agents (frontmatter + body) and workflows
#   protocols/                        - copied from .pilot/protocols/ at project root
#   AGENTS.md                         - copied to project root (if not present)
#
# Antigravity agent format: YAML frontmatter (name, description, tools, model,
# optional mcpServers) followed by the agent body.
#
# Antigravity workflow format: plain markdown, NO frontmatter. The filename
# becomes the slash command name (e.g. spec-compose.md → /spec-compose).
# Claude-specific frontmatter (description:, argument-hint:) is stripped.
#
# Idempotent. Re-running this script after PILOT updates updates the
# compiled output without disturbing user-added agents or workflows.

set -euo pipefail

# This script is invoked by install.sh, which exports PILOT_ROOT,
# PROJECT_ROOT, DRY_RUN, FORCE, WITH_ENGRAMS, PILOT_HOME, and the COLOR_* variables.
: "${PILOT_ROOT:?must be invoked from install.sh}"
: "${PROJECT_ROOT:?must be invoked from install.sh}"
: "${DRY_RUN:?must be invoked from install.sh}"
: "${FORCE:?must be invoked from install.sh}"
: "${REBUILD:?must be invoked from install.sh}"
: "${WITH_ENGRAMS:?must be invoked from install.sh}"

log()  { echo "${COLOR_DIM}[antigravity]${COLOR_RESET} $*" >&2; }
ok()   { echo "${COLOR_GREEN}[antigravity]${COLOR_RESET} $*" >&2; }
warn() { echo "${COLOR_YELLOW}[antigravity]${COLOR_RESET} $*" >&2; }
die()  { echo "${COLOR_RED}[antigravity]${COLOR_RESET} ${COLOR_BOLD}error:${COLOR_RESET} $*" >&2; exit 1; }

# ----- Output paths -------------------------------------------------------

WORKFLOWS_OUT="$PROJECT_ROOT/.agents/workflows"
AGENTS_MD_OUT="$PROJECT_ROOT/AGENTS.md"

# ----- Helpers ------------------------------------------------------------

# write_file <path> <content>
# Honors DRY_RUN and FORCE. Only writes if content actually differs.
write_file() {
  local path="$1"
  local content="$2"

  if [[ -f "$path" ]]; then
    if [[ "$(cat "$path")" == "$content" ]]; then
      log "  unchanged: ${path#"$PROJECT_ROOT"/}"
      return 0
    fi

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
yaml_get() {
  local file="$1"
  local key="$2"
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

# Map PILOT model_tier to Gemini model strings.
map_model_tier() {
  case "$1" in
    fast)     echo "gemini-flash" ;;
    standard) echo "gemini-pro" ;;
    high)     echo "gemini-ultra" ;;
    *)        echo "gemini-pro" ;;  # safe default
  esac
}

# strip_frontmatter <file>
# Prints the file content with the leading YAML frontmatter block removed.
# If no frontmatter is present, prints the file unchanged.
strip_frontmatter() {
  local file="$1"
  awk '
    NR == 1 && $0 == "---" { in_fm = 1; next }
    in_fm && $0 == "---"   { in_fm = 0; skip_blank = 1; next }
    in_fm                  { next }
    skip_blank && /^[[:space:]]*$/ { next }
    { skip_blank = 0; print }
  ' "$file"
}

# ----- Compile agents -----------------------------------------------------

log "compiling agents -> .agents/workflows/"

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

  # Tools list: collapse to comma-separated for Antigravity's frontmatter.
  tools_csv="$(yaml_get_list "$meta" "tools" | paste -sd, -)"

  # First-line description (single line preferred).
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
  out_file="$WORKFLOWS_OUT/$slug.md"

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
<!-- to customize, edit the source under .pilot/agents/$slug/ and re-run install -->

$(cat "$body")"

  write_file "$out_file" "$out_content"
  agent_count=$((agent_count + 1))
done
shopt -u nullglob
log "  compiled $agent_count agent(s)"

# ----- Compile workflows --------------------------------------------------
#
# Antigravity commands require YAML frontmatter (name, description) just like
# agents. The filename becomes the slash command name: spec-compose.md → /spec-compose.
# We extract the description from the source frontmatter and emit proper
# Antigravity frontmatter in the output file.

log "compiling workflows -> .agents/workflows/"

shopt -s nullglob
workflow_count=0
for cmd_file in "$PILOT_ROOT"/commands/*.md; do
  slug="$(basename "$cmd_file" .md)"
  # Skip the directory README.
  [[ "$slug" == "README" ]] && continue

  out_file="$WORKFLOWS_OUT/$slug.md"

  # Extract description from source frontmatter (strip surrounding quotes if present).
  description_raw="$(yaml_get "$cmd_file" "description")"
  description_line="$(printf '%s' "$description_raw" | tr '\n' ' ' | sed 's/[[:space:]]\+$//')"

  # Fall back to slug-derived description if none found.
  if [[ -z "$description_line" ]]; then
    description_line="$(printf '%s' "$slug" | tr '-' ' ')"
  fi

  # Build Antigravity frontmatter for the command.
  frontmatter="---
name: $slug
description: $description_line
---"

  # Split managed-by markers into two variables to avoid passing a newline via
  # awk -v (not portable — gawk rejects it, macOS awk silently misbehaves).
  marker1="<!-- managed by PILOT — generated from commands/$slug.md, do not edit by hand -->"
  marker2="<!-- to customize, edit the source under .pilot/commands/$slug.md and re-run install -->"

  # Strip source frontmatter, then assemble: Antigravity frontmatter + markers + body.
  body_content="$(strip_frontmatter "$cmd_file")"

  out_content="$frontmatter

$marker1
$marker2

$body_content"

  write_file "$out_file" "$out_content"
  workflow_count=$((workflow_count + 1))
done
shopt -u nullglob
log "  compiled $workflow_count workflow(s)"

# ----- Copy protocols/ to project root ------------------------------------
#
# Agent and workflow source files reference protocols/ with bare paths like
# `protocols/spec-format.md`. We copy the files so the path resolves from
# the project root.

log "copying protocols/ from .pilot/protocols/"

PROTOCOLS_OUT="$PROJECT_ROOT/protocols"

if [[ "$DRY_RUN" == "true" ]]; then
  log "  would copy: .pilot/protocols/ -> protocols/"
else
  # Clean up legacy symlink if present.
  [[ -L "$PROTOCOLS_OUT" ]] && rm "$PROTOCOLS_OUT"
  mkdir -p "$PROTOCOLS_OUT"
  rsync -a --delete "$PILOT_ROOT/protocols/" "$PROTOCOLS_OUT/"
  log "  copied: .pilot/protocols/ -> protocols/"
fi

# ----- Place AGENTS.md at project root (skip on --rebuild) ----------------

if [[ "$REBUILD" != "true" ]]; then
  log "placing AGENTS.md -> project root"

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

ok "Antigravity IDE compilation complete"
log "  output:     $WORKFLOWS_OUT/"
log "  protocols:  $PROTOCOLS_OUT/ (copied from .pilot/protocols/)"
log "  agents.md:  $AGENTS_MD_OUT"
