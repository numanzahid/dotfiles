#!/usr/bin/env bash
# Install dotfiles AI agent rules.
# Cursor .mdc files are the master source (linked, or copied on a server). Claude gets one .md per rule.
# Codex and opencode each get one AGENTS.md (merged from all rules). Used by ai-rules-install.sh.
# ai-rules/codex/ and ai-rules/claude/ hold rules for that one agent only.
# Requires: SOURCE_DIR, log, run, and link.sh helpers.

# shellcheck source=ai-config.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ai-config.sh"

df_ai_rules_root() {
  printf '%s/.config/dotfiles/ai-rules' "$SOURCE_DIR"
}

df_ai_rules_cursor_src_dir() {
  printf '%s/cursor' "$(df_ai_rules_root)"
}

# Rules for one agent only (codex, claude), one path per line.
df_ai_rules_agent_sources() {
  local dir f
  dir="$(df_ai_rules_root)/$1"
  for f in "$dir"/*.mdc; do
    [[ -f "$f" ]] && printf '%s\n' "$f"
  done
  return 0
}

df_ai_rules_cursor_dest_dir() {
  local home="${TARGET_HOME:-$HOME}"
  printf '%s/.cursor/rules' "$home"
}

df_ai_rules_claude_rules_dir() {
  local home="${TARGET_HOME:-$HOME}"
  printf '%s/.claude/rules' "$home"
}

df_ai_rules_claude_dest() {
  local home="${TARGET_HOME:-$HOME}"
  printf '%s/.claude/CLAUDE.md' "$home"
}

df_ai_rules_codex_dest() {
  local home="${TARGET_HOME:-$HOME}"
  printf '%s/.codex/AGENTS.md' "$home"
}

df_ai_rules_opencode_dest() {
  local home="${TARGET_HOME:-$HOME}"
  printf '%s/.config/opencode/AGENTS.md' "$home"
}

df_ai_rules_basename_list() {
  local f names=""
  for f in "$@"; do
    names+="$(basename "$f") "
  done
  printf '%s' "${names% }"
}

df_ai_rules_markdown_name() {
  local mdc="$1"
  printf '%s.md' "$(basename "$mdc" .mdc)"
}

# Strip optional YAML frontmatter from a .mdc file; print body to stdout.
df_ai_rules_mdc_body() {
  awk '
    BEGIN { in_front = 0; seen = 0 }
    /^---[[:space:]]*$/ {
      if (!seen) {
        seen = 1
        in_front = 1
        next
      }
      if (in_front) {
        in_front = 0
        next
      }
    }
    !in_front { print }
  ' "$1"
}

# Print one frontmatter field of a .mdc file (surrounding quotes removed).
# Usage: df_ai_rules_mdc_field FILE KEY
df_ai_rules_mdc_field() {
  K="$2" awk '
    BEGIN { key = ENVIRON["K"]; in_front = 0; seen = 0 }
    /^---[[:space:]]*$/ {
      if (!seen) { seen = 1; in_front = 1; next }
      if (in_front) exit
    }
    in_front && $0 ~ ("^" key ":") {
      v = $0
      sub("^" key ":[ \t]*", "", v)
      sub(/[ \t]+$/, "", v)
      if (v ~ /^".*"$/ || v ~ /^'"'"'.*'"'"'$/) v = substr(v, 2, length(v) - 2)
      print v
      exit
    }
  ' "$1"
}

# Cursor `globs` value (`{a,b/{c,d}.sh,e}` or `a,b`) -> one pattern per line,
# split on top-level commas only. Claude Code `paths` expands braces itself.
df_ai_rules_globs_to_paths() {
  G="$1" awk '
    BEGIN {
      g = ENVIRON["G"]
      n = length(g)
      if (substr(g, 1, 1) == "{") {
        depth = 0
        for (i = 1; i <= n; i++) {
          c = substr(g, i, 1)
          if (c == "{") depth++
          else if (c == "}") { depth--; if (depth == 0) break }
        }
        if (i == n) g = substr(g, 2, n - 2)
      }
      n = length(g); depth = 0; cur = ""
      for (i = 1; i <= n; i++) {
        c = substr(g, i, 1)
        if (c == "{") depth++
        if (c == "}") depth--
        if (c == "," && depth == 0) { emit(cur); cur = ""; continue }
        cur = cur c
      }
      emit(cur)
    }
    function emit(p) {
      gsub(/^[ \t]+|[ \t]+$/, "", p)
      if (p != "") print p
    }
  ' </dev/null
}

df_ai_rules_is_dotfiles_managed_link() {
  local path="$1"
  local target root

  [[ -L "$path" ]] || return 1
  target="$(readlink -f "$path" 2>/dev/null || true)"
  root="$(readlink -f "$(df_ai_rules_cursor_src_dir)" 2>/dev/null || true)"
  [[ -n "$target" && -n "$root" ]] || return 1
  case "$target" in
    "$root"/*) return 0 ;;
  esac
  return 1
}

# Repo cursor/*.mdc first, then custom ~/.cursor/rules/*.mdc (non-dotfiles files).
df_ai_rules_collect_mdc_sources() {
  local src_dir dest_dir f base
  local -A repo_names=()

  src_dir="$(df_ai_rules_cursor_src_dir)"
  dest_dir="$(df_ai_rules_cursor_dest_dir)"

  shopt -s nullglob
  local -a repo_files=("$src_dir"/*.mdc)
  shopt -u nullglob

  for f in $(printf '%s\n' "${repo_files[@]}" | LC_ALL=C sort); do
    repo_names["$(basename "$f")"]=1
    printf '%s\n' "$f"
  done

  if [[ ! -d "$dest_dir" ]]; then
    return 0
  fi

  shopt -s nullglob
  local -a dest_files=("$dest_dir"/*.mdc)
  shopt -u nullglob

  for f in $(printf '%s\n' "${dest_files[@]}" | LC_ALL=C sort); do
    df_ai_rules_is_dotfiles_managed_link "$f" && continue
    base="$(basename "$f")"
    [[ -n "${repo_names[$base]:-}" ]] && continue
    printf '%s\n' "$f"
  done
}

df_ai_rules_link_cursor_file() {
  local src="$1"
  local dest="$2"

  if [[ ! -f "$src" ]]; then
    log "skip missing rule source: $src"
    return 0
  fi

  mkdir -p "$(dirname "$dest")"
  df_ai_place "$src" "$dest"
}

df_ai_rules_ensure_cursor_links() {
  local src_dir dest_dir src dest

  src_dir="$(df_ai_rules_cursor_src_dir)"
  dest_dir="$(df_ai_rules_cursor_dest_dir)"

  if [[ ! -d "$src_dir" ]]; then
    log "skip cursor rules (missing $src_dir)"
    return 0
  fi

  mkdir -p "$dest_dir"

  shopt -s nullglob
  local -a files=("$src_dir"/*.mdc)
  shopt -u nullglob

  if ((${#files[@]} == 0)); then
    log "skip cursor rules (no .mdc files in repo)"
    return 0
  fi

  for src in "${files[@]}"; do
    dest="$dest_dir/$(basename "$src")"
    df_ai_rules_link_cursor_file "$src" "$dest"
  done
}

df_ai_rules_write_generated_copy() {
  local src_mdc="$1"
  local dest="$2"
  local tmp

  if [[ ! -f "$src_mdc" ]]; then
    log "skip missing rule source: $src_mdc"
    return 0
  fi

  mkdir -p "$(dirname "$dest")"
  tmp="$(mktemp)"
  df_ai_rules_mdc_body "$src_mdc" >"$tmp"

  if [[ ! -s "$tmp" ]]; then
    log "skip empty rule body: $src_mdc"
    rm -f "$tmp"
    return 0
  fi

  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    log "would write: $dest"
    rm -f "$tmp"
    return 0
  fi

  if [[ -L "$dest" ]]; then
    log "replace symlink with file: $dest"
    run rm -f "$dest"
  else
    df_stash_original_if_needed "$src_mdc" "$dest"
  fi
  run cp -f "$tmp" "$dest"
  rm -f "$tmp"
  df_track_path "$dest"
  df_journal_once copy "$dest" "$src_mdc"
  log "wrote: $dest"
}

# Merge the shared rules into DEST, plus AGENT's own rules when given.
df_ai_rules_build_codex_file() {
  local dest="$1"
  local agent="${2:-}"
  local tmp first=1 f
  local -a sources=()

  while IFS= read -r f; do
    [[ -n "$f" ]] && sources+=("$f")
  done < <(
    df_ai_rules_collect_mdc_sources
    [[ -z "$agent" ]] || df_ai_rules_agent_sources "$agent"
  )

  if ((${#sources[@]} == 0)); then
    log "skip codex rules (no .mdc sources)"
    return 1
  fi

  tmp="$(mktemp)"
  for f in "${sources[@]}"; do
    if [[ "$first" -eq 0 ]]; then
      printf '\n' >>"$tmp"
    fi
    df_ai_rules_mdc_body "$f" >>"$tmp"
    first=0
  done

  mv "$tmp" "$dest"
  return 0
}

# Write the merged AGENTS.md (all rules in one file) to DEST. Usage: ... DEST LABEL
df_ai_rules_install_merged() {
  local dest="$1"
  local label="$2"
  local tmp

  df_ai_rules_migrate_legacy
  df_ai_rules_ensure_cursor_links
  mkdir -p "$(dirname "$dest")"
  tmp="$(mktemp)"

  if ! df_ai_rules_build_codex_file "$tmp" "$label"; then
    rm -f "$tmp"
    return 0
  fi

  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    log "would write $label rules to $dest"
    rm -f "$tmp"
    return 0
  fi

  if [[ -L "$dest" ]]; then
    log "replace symlink with file: $dest"
    run rm -f "$dest"
  else
    df_stash_original_if_needed "$tmp" "$dest"
  fi
  run cp -f "$tmp" "$dest"
  rm -f "$tmp"
  df_track_path "$dest"
  df_journal_once copy "$dest" "generated-from-cursor-mdc"
  log "wrote: $dest"
}

df_ai_rules_install_codex() {
  df_ai_rules_install_merged "$(df_ai_rules_codex_dest)" codex
}

# opencode reads ~/.config/opencode/AGENTS.md (it does not read ~/.claude/rules/).
df_ai_rules_install_opencode() {
  df_ai_rules_install_merged "$(df_ai_rules_opencode_dest)" opencode
}

df_ai_rules_install_claude() {
  local rules_dir mdc dest

  df_ai_rules_migrate_legacy
  df_ai_rules_ensure_cursor_links
  df_ai_rules_remove_managed_claude_monolith
  rules_dir="$(df_ai_rules_claude_rules_dir)"
  mkdir -p "$rules_dir"

  while IFS= read -r mdc; do
    [[ -n "$mdc" ]] || continue
    dest="$rules_dir/$(df_ai_rules_markdown_name "$mdc")"
    df_ai_rules_write_generated_copy "$mdc" "$dest"
  done < <(
    df_ai_rules_collect_mdc_sources
    df_ai_rules_agent_sources claude
  )
}

df_ai_rules_cursor_cli_config() {
  local home="${TARGET_HOME:-$HOME}"
  printf '%s/.cursor/cli-config.json' "$home"
}

# git.mdc tells agents not to add Co-Authored-By, but Cursor's CLI/background
# agents stamp "Co-authored-by: Cursor <cursoragent@cursor.com>" onto commits
# itself, after the model's own commit tool call returns -- a client-side
# setting, not something a rule can reach. Patch just the two attribution
# keys in place; everything else in this file (auth, model prefs, UI state)
# is live machine state we never want to own or template, so no symlink/copy
# of the whole file, and nothing here if the file doesn't exist yet (do not
# fabricate a config Cursor hasn't created).
df_ai_rules_cursor_disable_attribution() {
  local dest
  dest="$(df_ai_rules_cursor_cli_config)"

  if [[ ! -f "$dest" ]] || ! command -v jq >/dev/null 2>&1; then
    log "skip Cursor CLI attribution (no $dest yet)"
    return 0
  fi

  if jq -e '.attribution.attributeCommitsToAgent == false and .attribution.attributePRsToAgent == false' "$dest" >/dev/null 2>&1; then
    log "Cursor CLI attribution already disabled: $dest"
    return 0
  fi

  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    log "would disable Cursor CLI commit/PR attribution: $dest"
    return 0
  fi

  local tmp
  tmp="$(mktemp)"
  if jq '.attribution.attributeCommitsToAgent = false | .attribution.attributePRsToAgent = false' "$dest" >"$tmp" 2>/dev/null \
    && [[ -s "$tmp" ]]; then
    cat "$tmp" >"$dest"
    log "disabled Cursor CLI commit/PR attribution: $dest"
  else
    log "skip Cursor CLI attribution patch: $dest (invalid JSON?)"
  fi
  rm -f "$tmp"
}

df_ai_rules_install_cursor() {
  df_ai_rules_migrate_legacy
  df_ai_rules_ensure_cursor_links
  df_ai_rules_cursor_disable_attribution
}

df_ai_rules_install_all() {
  df_ai_rules_install_cursor
  df_ai_rules_install_codex
  df_ai_rules_install_opencode
  df_ai_rules_install_claude
  df_ai_config_install_all
}

df_ai_rules_install_tool() {
  case "$1" in
    cursor) df_ai_rules_install_cursor ;;
    codex) df_ai_rules_install_codex ;;
    opencode) df_ai_rules_install_opencode ;;
    claude) df_ai_rules_install_claude ;;
    *)
      log "unknown AI rules tool: $1"
      return 1
      ;;
  esac
}

df_ai_rules_list_repo() {
  local root="$1"
  local src_dir

  if [[ ! -d "$root" ]]; then
    printf '  (missing %s)\n' "$root"
    return 0
  fi

  src_dir="$root/cursor"
  shopt -s nullglob
  local -a files=("$src_dir"/*.mdc)
  shopt -u nullglob

  if ((${#files[@]} == 0)); then
    printf '  cursor  no .mdc master files\n'
  else
    printf '  cursor  master: %s\n' "$(df_ai_rules_basename_list "${files[@]}")"
  fi
  printf '  codex   one file: ~/.codex/AGENTS.md (shared .mdc plus codex/)\n'
  printf '  opencode one file: ~/.config/opencode/AGENTS.md (merged from all .mdc)\n'
  printf '  claude  one file per rule: ~/.claude/rules/*.md (shared plus claude/)\n'
}

df_ai_rules_dest_status() {
  local home="${TARGET_HOME:-$HOME}"
  local dest_dir rules_dir dest f

  dest_dir="$(df_ai_rules_cursor_dest_dir)"
  if [[ -d "$dest_dir" ]]; then
    shopt -s nullglob
    local -a files=("$dest_dir"/*.mdc)
    shopt -u nullglob
    if ((${#files[@]} == 0)); then
      printf '  %-7s empty %s\n' "cursor" "$dest_dir"
    else
      local listed="" kind
      for f in "${files[@]}"; do
        if df_ai_rules_is_dotfiles_managed_link "$f"; then
          kind="link"
        else
          kind="custom"
        fi
        listed+="$(basename "$f")($kind) "
      done
      printf '  %-7s %s\n' "cursor" "${listed% }"
    fi
  else
    printf '  %-7s missing %s\n' "cursor" "$dest_dir"
  fi

  dest="$(df_ai_rules_codex_dest)"
  if [[ -f "$dest" ]]; then
    printf '  %-7s %s\n' "codex" "$dest"
  else
    printf '  %-7s missing %s\n' "codex" "$dest"
  fi

  dest="$(df_ai_rules_opencode_dest)"
  if [[ -f "$dest" ]]; then
    printf '  %-7s %s\n' "opencode" "$dest"
  else
    printf '  %-7s missing %s\n' "opencode" "$dest"
  fi

  rules_dir="$(df_ai_rules_claude_rules_dir)"
  if [[ -d "$rules_dir" ]]; then
    shopt -s nullglob
    local -a files=("$rules_dir"/*.md)
    shopt -u nullglob
    if ((${#files[@]} == 0)); then
      printf '  %-7s empty %s\n' "claude" "$rules_dir"
    else
      printf '  %-7s %s\n' "claude" "$(df_ai_rules_basename_list "${files[@]}")"
    fi
  else
    printf '  %-7s missing %s\n' "claude" "$rules_dir"
  fi

  dest="$(df_ai_rules_claude_dest)"
  if [[ -f "$dest" ]]; then
    printf '  %-7s legacy monolith still present: %s\n' "claude" "$dest"
  fi
}

# Legacy installs patched blocks into agent files; strip on migrate/uninstall.
df_ai_rule_strip_block() {
  local dest="$1"
  local marker="$2"
  local start="<!-- dotfiles-${marker} -->"
  local end="<!-- /dotfiles-${marker} -->"
  local tmp

  if [[ ! -f "$dest" || -L "$dest" ]]; then
    return 0
  fi
  if ! grep -Fq "$start" "$dest"; then
    return 0
  fi

  log "strip legacy ${marker} block: $dest"
  if [[ "${APPLY:-1}" -eq 0 ]]; then
    return 0
  fi
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    return 0
  fi

  tmp="$(mktemp)"
  awk -v start="$start" -v end="$end" '
    $0 == start { skip = 1; next }
    $0 == end { skip = 0; next }
    !skip { print }
  ' "$dest" >"$tmp"
  if grep -q '[^[:space:]]' "$tmp"; then
    mv "$tmp" "$dest"
  else
    rm -f "$tmp" "$dest"
    log "removed empty file after strip: $dest"
  fi
}

df_ai_rules_remove_managed_claude_monolith() {
  local dest

  dest="$(df_ai_rules_claude_dest)"
  [[ -f "$dest" || -L "$dest" ]] || return 0
  if ! df_path_is_tracked "$dest"; then
    return 0
  fi

  log "remove dotfiles-managed CLAUDE.md (rules now in ~/.claude/rules/): $dest"
  if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
    return 0
  fi
  run rm -f "$dest"
}

df_ai_rules_migrate_legacy() {
  local dest_dir dest f base src_dir
  local -A repo_names=()

  for dest in \
    "$(df_ai_rules_codex_dest)" \
    "$(df_ai_rules_claude_dest)"; do
    df_ai_rule_strip_block "$dest" "trash-cli"
    df_ai_rule_strip_block "$dest" "git"
  done

  src_dir="$(df_ai_rules_cursor_src_dir)"
  dest_dir="$(df_ai_rules_cursor_dest_dir)"
  [[ -d "$src_dir" && -d "$dest_dir" ]] || return 0

  shopt -s nullglob
  local -a repo_files=("$src_dir"/*.mdc)
  shopt -u nullglob

  for src in "${repo_files[@]}"; do
    repo_names["$(basename "$src")"]=1
  done

  # Copy mode (server) keeps real files on purpose.
  if df_ai_copy_mode; then
    return 0
  fi

  for f in "${repo_files[@]}"; do
    base="$(basename "$f")"
    dest="$dest_dir/$base"
    [[ -f "$dest" && ! -L "$dest" ]] || continue
    log "replace copied cursor rule with symlink: $dest"
    if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
      continue
    fi
    df_stash_original_if_needed "$f" "$dest"
    run rm -f "$dest"
    df_link_path "$f" "$dest"
  done
}

df_strip_ai_rules() {
  local dest
  for dest in \
    "$TARGET_HOME/.codex/AGENTS.md" \
    "$TARGET_HOME/.claude/CLAUDE.md"; do
    df_ai_rule_strip_block "$dest" "trash-cli"
    df_ai_rule_strip_block "$dest" "git"
  done
  df_ai_config_unmerge_all
  if df_journal_has patch agent-sudo; then
    df_agent_sudo_unmerge
  fi
}
