#!/usr/bin/env bash
# PILOT installer — Zoo Code target.
#
# Compiles the source files under $PILOT_ROOT/ to the layout Zoo Code
# (formerly Roo Code) expects:
#   .roomodes                          - custom mode registry (PILOT entries replace RADP entries)
#   .roo/system-prompt-<slug>          - one per agent, plain markdown, no frontmatter
#   .roo/commands/<slug>.md            - slash-command files (frontmatter kept)
#   .roo/rules/                         - copied from .pilot/rules
#   protocols/                          - copied from .pilot/protocols/ at project root
#   AGENTS.md                          - copied if missing (same as antigravity)
#
# Zoo Code custom mode format: .roomodes YAML with slug, name, roleDefinition,
# source, and groups. System prompts are plain markdown files at
# .roo/system-prompt-<slug> (no frontmatter).
#
# Idempotent. Re-running this script after PILOT updates updates the
# compiled output without disturbing user-added modes.

set -euo pipefail

# This script is invoked by install.sh, which exports PILOT_ROOT,
# PROJECT_ROOT, DRY_RUN, FORCE, WITH_ENGRAMS, PILOT_HOME, and the COLOR_* variables.
: "${PILOT_ROOT:?must be invoked from install.sh}"
: "${PROJECT_ROOT:?must be invoked from install.sh}"
: "${DRY_RUN:?must be invoked from install.sh}"
: "${FORCE:?must be invoked from install.sh}"
: "${REBUILD:?must be invoked from install.sh}"
: "${WITH_ENGRAMS:?must be invoked from install.sh}"

log()  { echo "${COLOR_DIM}[zoo]${COLOR_RESET} $*" >&2; }
ok()   { echo "${COLOR_GREEN}[zoo]${COLOR_RESET} $*" >&2; }
warn() { echo "${COLOR_YELLOW}[zoo]${COLOR_RESET} $*" >&2; }
die()  { echo "${COLOR_RED}[zoo]${COLOR_RESET} ${COLOR_BOLD}error:${COLOR_RESET} $*" >&2; exit 1; }

# ----- Output paths -------------------------------------------------------

ROO_DIR="$PROJECT_ROOT/.roo"
SYSTEM_PROMPTS_OUT="$ROO_DIR"
COMMANDS_OUT="$ROO_DIR/commands"
ROOMODES_OUT="$PROJECT_ROOT/.roomodes"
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

# Map PILOT model_tier to Zoo Code model tier comment strings.
map_model_tier_zoo() {
  case "$1" in
    fast)     echo "haiku-equivalent" ;;
    standard) echo "sonnet-equivalent" ;;
    high)     echo "opus-equivalent" ;;
    *)        echo "sonnet-equivalent" ;;  # safe default
  esac
}

# derive_roo_groups <meta_file> <engrams_integration>
# Derives Zoo Code tool groups from the flat tools list + engrams_integration flag.
# Prints one group per line.
derive_roo_groups() {
  local meta="$1"
  local engrams_integration="$2"

  local has_read=false has_edit=false has_command=false has_mcp=false

  while IFS= read -r tool; do
    case "$tool" in
      Read|Glob|Grep)   has_read=true ;;
      Edit|Write)       has_edit=true ;;
      Bash)             has_command=true ;;
    esac
  done < <(yaml_get_list "$meta" "tools")

  [[ "$engrams_integration" == "true" && "$WITH_ENGRAMS" == "true" ]] && has_mcp=true

  [[ "$has_read"    == "true" ]] && echo "read"
  [[ "$has_edit"    == "true" ]] && echo "edit"
  [[ "$has_command" == "true" ]] && echo "command"
  [[ "$has_mcp"     == "true" ]] && echo "mcp"
}

# replace_invocations_zoo <content>
# Replaces {{INVOKE:slug context}} markers with Zoo Code task delegation syntax.
replace_invocations_zoo() {
  perl -pe 's/\{\{INVOKE:(\S+)\s+(.+?)\}\}/Create a new task in $1 mode with this message: "$2"/g'
}

# ----- PILOT slugs to manage in .roomodes ---------------------------------
#
# These slugs are stripped from any existing .roomodes (both PILOT and legacy
# RADP versions) and then re-added with fresh PILOT definitions.

PILOT_SLUGS=(
  implementation-orchestrator
  phase-implementer
  phase-debugger
  phase-scaffold
  code-reviewer
  spec-composer
  spec-json-builder
  spec-narrator
  spec-reviewer
)

LEGACY_RADP_SLUGS=(
  radp-agent
  radp-code-review
  radp-spec-builder
  radp-spec-composer
  radp-spec-reviewer
  phase-debugger
  phase-implementer
  phase-scaffold
)

# ----- Compile .roomodes --------------------------------------------------
#
# Strategy:
#   1. Read existing .roomodes (if any) and extract preserved entries
#      (everything that is NOT a PILOT or legacy RADP slug).
#   2. Build fresh PILOT mode entries from agent metadata.
#   3. Write the merged file: preserved entries first, then PILOT entries.

log "compiling .roomodes"

# Write the strip-slug list to a temp file so awk can read it without the
# newline-in-variable limitation of awk -v (bash 3.2 / macOS awk compatible).
_STRIP_TMP="$(mktemp /tmp/pilot_strip_slugs.XXXXXX)"
trap 'rm -f "$_STRIP_TMP"' EXIT
for s in "${PILOT_SLUGS[@]}" "${LEGACY_RADP_SLUGS[@]}"; do
  printf '%s\n' "$s" >> "$_STRIP_TMP"
done

# Extract preserved entries from existing .roomodes using awk only.
# Pass the strip-slug list as the first file argument; .roomodes as the second.
# awk uses NR==FNR to distinguish the two input files.
preserved_entries=""
if [[ -f "$ROOMODES_OUT" ]]; then
  preserved_entries="$(awk '
    NR == FNR {
      # First file: build the strip lookup table.
      if ($0 != "") strip[$0] = 1
      next
    }
    # Second file: .roomodes
    /^- slug:/ {
      # Flush the previous block if it should be preserved.
      if (block != "" && !(current_slug in strip)) {
        printf "%s\n", block
      }
      # Start a new block.
      block = $0
      # Extract slug from "- slug: <value>"
      current_slug = $0
      sub(/^- slug:[[:space:]]*/, "", current_slug)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", current_slug)
      next
    }
    block != "" {
      block = block "\n" $0
      next
    }
    END {
      if (block != "" && !(current_slug in strip)) {
        printf "%s\n", block
      }
    }
  ' "$_STRIP_TMP" "$ROOMODES_OUT")"
fi

# Build PILOT mode entries from agent metadata.
pilot_entries=""
shopt -s nullglob
agent_count=0
for agent_dir in "$PILOT_ROOT"/agents/*/; do
  slug="$(basename "$agent_dir")"
  meta="$agent_dir/metadata.yaml"

  [[ -f "$meta" ]] || { warn "  skipped (no metadata.yaml): $slug"; continue; }

  name="$(yaml_get "$meta" "name")"
  description="$(yaml_get_block "$meta" "description")"
  engrams_integration="$(yaml_get "$meta" "engrams_integration")"

  # Collapse description to a single line for roleDefinition.
  role_def="$(printf '%s' "$description" | tr '\n' ' ' | sed 's/[[:space:]]\+/ /g; s/[[:space:]]*$//')"

  # Derive groups.
  groups="$(derive_roo_groups "$meta" "$engrams_integration")"

  # Build the groups YAML block.
  groups_yaml=""
  while IFS= read -r grp; do
    groups_yaml="${groups_yaml}  - ${grp}"$'\n'
  done <<< "$groups"
  # Trim trailing newline from groups_yaml.
  groups_yaml="${groups_yaml%$'\n'}"

  entry="- slug: $slug
  name: $name
  roleDefinition: >-
    $role_def
  source: project
  groups:
$groups_yaml"

  if [[ -z "$pilot_entries" ]]; then
    pilot_entries="$entry"
  else
    pilot_entries="$pilot_entries
$entry"
  fi

  agent_count=$((agent_count + 1))
done
shopt -u nullglob

# Assemble the final .roomodes content.
if [[ -n "$preserved_entries" ]]; then
  roomodes_content="customModes:
$preserved_entries
$pilot_entries"
else
  roomodes_content="customModes:
$pilot_entries"
fi

# .roomodes is always managed by PILOT — write unconditionally (respecting DRY_RUN).
if [[ "$DRY_RUN" == "true" ]]; then
  log "  would write: .roomodes ($agent_count PILOT agents)"
else
  mkdir -p "$(dirname "$ROOMODES_OUT")"
  printf '%s\n' "$roomodes_content" > "$ROOMODES_OUT"
  log "  wrote: .roomodes ($agent_count PILOT agents)"
fi

# ----- Compile system prompts ---------------------------------------------
#
# One file per agent: .roo/system-prompt-<slug>
# Plain markdown, no frontmatter. Includes managed-by-PILOT header and
# model tier comment. {{INVOKE:...}} markers are replaced with Zoo Code
# task delegation syntax.

log "compiling system prompts -> .roo/system-prompt-<slug>"

shopt -s nullglob
prompt_count=0
for agent_dir in "$PILOT_ROOT"/agents/*/; do
  slug="$(basename "$agent_dir")"
  meta="$agent_dir/metadata.yaml"
  body="$agent_dir/body.md"

  [[ -f "$meta" ]] || { warn "  skipped (no metadata.yaml): $slug"; continue; }
  [[ -f "$body" ]] || { warn "  skipped (no body.md): $slug"; continue; }

  model_tier="$(yaml_get "$meta" "model_tier")"
  tier_label="$(map_model_tier_zoo "$model_tier")"

  # Apply {{INVOKE:...}} replacement to body content.
  body_content="$(replace_invocations_zoo < "$body")"

  out_file="$SYSTEM_PROMPTS_OUT/system-prompt-$slug"

  out_content="<!-- managed by PILOT — generated from agents/$slug/, do not edit by hand -->
<!-- to customize, edit the source under .pilot/agents/$slug/ and re-run install -->
<!-- Recommended model tier: $model_tier ($tier_label) -->

$body_content"

  write_file "$out_file" "$out_content"
  prompt_count=$((prompt_count + 1))
done
shopt -u nullglob
log "  compiled $prompt_count system prompt(s)"

# ----- Compile commands ---------------------------------------------------
#
# Zoo Code commands: .roo/commands/<slug>.md
# Frontmatter is kept (per strategy §2d answer — it won't be harmful).
# Managed-by-PILOT marker is injected after the frontmatter (or at top
# if no frontmatter).

log "compiling commands -> .roo/commands/"

shopt -s nullglob
command_count=0
for cmd_file in "$PILOT_ROOT"/commands/*.md; do
  slug="$(basename "$cmd_file" .md)"
  # Skip the directory README.
  [[ "$slug" == "README" ]] && continue

  out_file="$COMMANDS_OUT/$slug.md"

  marker1="<!-- managed by PILOT — generated from commands/$slug.md, do not edit by hand -->"
  marker2="<!-- to customize, edit the source under .pilot/commands/$slug.md and re-run install -->"

  # Read the raw file content.
  raw_content="$(cat "$cmd_file")"

  # Check if the file has frontmatter (starts with ---).
  if [[ "$(head -1 "$cmd_file")" == "---" ]]; then
    # Extract frontmatter block and body separately.
    frontmatter="$(awk 'NR==1{next} /^---$/{exit} {print}' "$cmd_file")"
    body_content="$(strip_frontmatter "$cmd_file")"
    out_content="---
$frontmatter
---
$marker1
$marker2

$body_content"
  else
    out_content="$marker1
$marker2

$raw_content"
  fi

  write_file "$out_file" "$out_content"
  command_count=$((command_count + 1))
done
shopt -u nullglob
log "  compiled $command_count command(s)"

# ----- Copy .roo/rules from .pilot/rules ---------------------------------
#
# Zoo Code reads rules from .roo/rules/. We copy from .pilot/rules so
# PILOT's rules are available.

log "copying .roo/rules/ from .pilot/rules/"

RULES_OUT="$ROO_DIR/rules"

if [[ "$DRY_RUN" == "true" ]]; then
  log "  would copy: .pilot/rules/ -> .roo/rules/"
else
  mkdir -p "$ROO_DIR"
  # Clean up legacy symlink if present.
  [[ -L "$RULES_OUT" ]] && rm "$RULES_OUT"
  mkdir -p "$RULES_OUT"
  rsync -a --delete "$PILOT_ROOT/rules/" "$RULES_OUT/"
  log "  copied: .pilot/rules/ -> .roo/rules/"
fi

# ----- Copy protocols/ to project root ------------------------------------
#
# Agent and system prompt source files reference protocols/ with bare paths
# like `protocols/spec-format.md`. We copy the files so the path resolves
# from the project root.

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

ok "Zoo Code compilation complete"
log "  .roomodes:      $ROOMODES_OUT"
log "  system prompts: $SYSTEM_PROMPTS_OUT/system-prompt-<slug>"
log "  commands:       $COMMANDS_OUT/"
log "  rules:          $RULES_OUT/ (copied from .pilot/rules/)"
log "  protocols:      $PROTOCOLS_OUT/ (copied from .pilot/protocols/)"
log "  agents.md:      $AGENTS_MD_OUT"
