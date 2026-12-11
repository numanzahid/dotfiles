#!/usr/bin/env bash
# Reload ~/.tmux.conf in every tmux server this user is running, so a config
# refresh shows up without restarting tmux.
# Sourced by devbox.sh, desktop.sh and server/install.sh (so by dotfiles update).
# Touches no files, so nothing is journaled; a failed reload only warns.
# Requires: log, DRY_RUN, TARGET_HOME (optional, defaults to $HOME).

# Every tmux server keeps a socket in ${TMUX_TMPDIR:-/tmp}/tmux-UID/ (the default
# one and any started with -L), so reloading by socket also covers those.
df_tmux_reload_all() {
  local conf dir sock name out
  local -a socks=()
  local reloaded=0 failed=0

  conf="${TARGET_HOME:-$HOME}/.tmux.conf"
  type -P tmux >/dev/null 2>&1 || return 0
  [[ -f "$conf" ]] || return 0
  dir="${TMUX_TMPDIR:-/tmp}/tmux-$(id -u)"
  [[ -d "$dir" ]] || return 0

  shopt -s nullglob
  for sock in "$dir"/*; do
    [[ -S "$sock" ]] && socks+=("$sock")
  done
  shopt -u nullglob

  for sock in "${socks[@]}"; do
    name="$(basename "$sock")"
    # A leftover socket with no server behind it is skipped.
    tmux -S "$sock" list-sessions >/dev/null 2>&1 || continue
    if [[ "${DRY_RUN:-0}" -eq 1 ]]; then
      log "would reload tmux server '$name' from $conf"
      continue
    fi
    if out="$(tmux -S "$sock" source-file "$conf" 2>&1)"; then
      reloaded=$((reloaded + 1))
    else
      failed=$((failed + 1))
      log "WARN: tmux server '$name' did not reload cleanly: $(printf '%s' "$out" | head -n 1)"
    fi
  done

  if ((reloaded > 0)); then
    log "reloaded $conf in $reloaded running tmux server(s)"
  fi
  if ((failed > 0)); then
    log "reload it by hand if needed: tmux source-file $conf"
  fi
  return 0
}
