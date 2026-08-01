#!/usr/bin/env bash
# backend-tmux.sh — tmux adapter (fallback, no extra install needed).
# Target format: "<session>:<window-name>".

CREW_TMUX_SESSION="${CREW_TMUX_SESSION:-crew}"

crew_backend_container_ensure() {
  command -v tmux >/dev/null 2>&1 || { echo "error: tmux not found" >&2; return 1; }
  tmux has-session -t "$CREW_TMUX_SESSION" 2>/dev/null || tmux new-session -d -s "$CREW_TMUX_SESSION" -n _base
  printf '%s' "$CREW_TMUX_SESSION"
}

# crew_backend_create_task <label> <cwd> -> prints "<session>:<label>"
crew_backend_create_task() {
  local label=$1 cwd=$2
  crew_backend_container_ensure >/dev/null || return 1
  tmux list-windows -t "$CREW_TMUX_SESSION" -F '#{window_name}' 2>/dev/null | grep -qxF "$label" && {
    echo "error: tmux window '$label' already exists in session $CREW_TMUX_SESSION" >&2
    return 1
  }
  tmux new-window -t "$CREW_TMUX_SESSION" -n "$label" -c "$cwd" >/dev/null 2>&1 || return 1
  printf '%s:%s' "$CREW_TMUX_SESSION" "$label"
}

crew_tmux_target() { printf '%s' "$1"; }

crew_backend_send_text_line() {
  local t; t=$(crew_tmux_target "$1")
  tmux send-keys -t "$t" -l -- "$2" && tmux send-keys -t "$t" Enter
}

crew_backend_send_literal() {
  local t; t=$(crew_tmux_target "$1")
  tmux send-keys -t "$t" -l -- "$2"
}

crew_backend_send_key() {
  local t; t=$(crew_tmux_target "$1")
  tmux send-keys -t "$t" "$2"
}

# verified submit: literal text, sleep, Enter, retry Enter until the pane's
# bottom line looks idle (no trailing prompt-box glyph still showing input).
crew_backend_send_text_submit() {
  local t=$1 text=$2 retries="${3:-5}" enter_sleep="${4:-0.3}" settle="${5:-0.3}" i
  t=$(crew_tmux_target "$t")
  tmux send-keys -t "$t" -l -- "$text"
  sleep "$enter_sleep"
  tmux send-keys -t "$t" Enter
  i=0
  while [ "$i" -lt "$retries" ]; do
    sleep "$settle"
    tmux capture-pane -p -t "$t" -S -1 2>/dev/null | grep -qF "$text" || return 0
    tmux send-keys -t "$t" Enter
    i=$((i + 1))
  done
  return 0
}

crew_backend_capture() {
  local t; t=$(crew_tmux_target "$1")
  tmux capture-pane -p -t "$t" -S -"${2:-200}" 2>/dev/null
}

crew_backend_current_path() {
  local t; t=$(crew_tmux_target "$1")
  tmux display-message -p -t "$t" '#{pane_current_path}' 2>/dev/null
}

crew_backend_current_command() {
  local t; t=$(crew_tmux_target "$1")
  tmux display-message -p -t "$t" '#{pane_current_command}' 2>/dev/null
}

crew_backend_agent_state() {
  local t cmd; t=$(crew_tmux_target "$1")
  tmux list-windows -t "${t%%:*}" -F '#{window_name}' 2>/dev/null | grep -qxF "${t#*:}" || { printf 'missing'; return 0; }
  cmd=$(crew_backend_current_command "$t")
  case "$cmd" in
    ""|bash|zsh|sh) printf 'dead' ;;
    *) printf 'alive' ;;
  esac
}

crew_backend_agent_alive() {
  case "$(crew_backend_agent_state "$1")" in
    alive) printf 'alive' ;;
    dead|missing) printf 'dead' ;;
    *) printf 'unknown' ;;
  esac
}

crew_backend_kill() {
  local t; t=$(crew_tmux_target "$1")
  tmux kill-window -t "$t" 2>/dev/null
}

crew_backend_resolve_bare_selector() {
  tmux list-windows -t "$CREW_TMUX_SESSION" -F '#{window_name}' 2>/dev/null | grep -qxF "$1" && printf '%s:%s' "$CREW_TMUX_SESSION" "$1"
}
