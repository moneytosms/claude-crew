#!/usr/bin/env bash
# backend-herdr.sh — herdr.dev adapter. Requires `herdr` (protocol >= 14) + jq.
# Target format: "<workspace_id>:<pane_id>".
#
# ponytail: no husk-detection / presentation-lock serialization like
# upstream firstmate — a personal single-operator tool doesn't need
# multi-writer session-restore safety. If a stale tab from a prior crash
# blocks create_task, rerun with a fresh slug.

CREW_HERDR_SESSION="${CREW_HERDR_SESSION:-crew}"
CREW_HERDR_MIN_PROTOCOL="${CREW_HERDR_MIN_PROTOCOL:-14}"
CREW_HERDR_WORKSPACE_LABEL="${CREW_HERDR_WORKSPACE_LABEL:-crew}"

crew_herdr_cli() {
  HERDR_SESSION="$CREW_HERDR_SESSION" herdr "$@" --session "$CREW_HERDR_SESSION"
}

crew_herdr_tool_check() {
  command -v herdr >/dev/null 2>&1 || { echo "error: herdr CLI not found (https://herdr.dev)" >&2; return 1; }
  command -v jq >/dev/null 2>&1 || { echo "error: jq not found (required for herdr backend)" >&2; return 1; }
}

crew_herdr_version_check() {
  crew_herdr_tool_check || return 1
  local herdr_status protocol
  herdr_status=$(herdr status --json 2>/dev/null) || { echo "error: 'herdr status --json' failed" >&2; return 1; }
  protocol=$(printf '%s' "$herdr_status" | jq -r '.client.protocol // empty' 2>/dev/null)
  case "$protocol" in ''|*[!0-9]*) echo "error: could not read herdr protocol version" >&2; return 1 ;; esac
  [ "$protocol" -ge "$CREW_HERDR_MIN_PROTOCOL" ] || { echo "error: herdr protocol $protocol < required $CREW_HERDR_MIN_PROTOCOL" >&2; return 1; }
}

crew_herdr_workspace_id() {
  local list wsid
  list=$(crew_herdr_cli workspace list 2>/dev/null) || return 1
  wsid=$(printf '%s' "$list" | jq -r --arg l "$CREW_HERDR_WORKSPACE_LABEL" \
    '.result.workspaces[]? | select(.label == $l) | .workspace_id' 2>/dev/null | head -1)
  printf '%s' "$wsid"
}

crew_backend_container_ensure() {
  crew_herdr_version_check || return 1
  local running out wsid
  running=$(herdr status --json 2>/dev/null | jq -r '.server.running // false' 2>/dev/null)
  if [ "$running" != "true" ]; then
    ( crew_herdr_cli server >/dev/null 2>&1 & )
    local attempt=0
    while [ "$attempt" -lt 30 ]; do
      running=$(herdr status --json 2>/dev/null | jq -r '.server.running // false' 2>/dev/null)
      [ "$running" = "true" ] && break
      sleep 0.2
      attempt=$((attempt + 1))
    done
  fi
  wsid=$(crew_herdr_workspace_id)
  if [ -z "$wsid" ]; then
    out=$(crew_herdr_cli workspace create --cwd "$PWD" --label "$CREW_HERDR_WORKSPACE_LABEL" --no-focus 2>/dev/null) || return 1
    wsid=$(printf '%s' "$out" | jq -r '.result.workspace.workspace_id // empty' 2>/dev/null)
  fi
  [ -n "$wsid" ] || { echo "error: could not ensure herdr workspace '$CREW_HERDR_WORKSPACE_LABEL'" >&2; return 1; }
  printf '%s' "$wsid"
}

# crew_backend_create_task <label> <cwd> -> prints "<workspace_id>:<pane_id>"
crew_backend_create_task() {
  local label=$1 cwd=$2 wsid out tab_id pane_id
  wsid=$(crew_backend_container_ensure) || return 1
  out=$(crew_herdr_cli tab create --workspace "$wsid" --cwd "$cwd" --label "$label" --no-focus 2>/dev/null) || return 1
  tab_id=$(printf '%s' "$out" | jq -r '.result.tab.tab_id // empty' 2>/dev/null)
  pane_id=$(printf '%s' "$out" | jq -r '.result.root_pane.pane_id // empty' 2>/dev/null)
  if [ -z "$tab_id" ] || [ -z "$pane_id" ]; then
    echo "error: could not parse tab/pane id from herdr tab create output for '$label'" >&2
    return 1
  fi
  printf '%s:%s' "$wsid" "$pane_id"
}

crew_herdr_pane_of() { printf '%s' "${1#*:}"; }

crew_backend_send_text_line() {
  local pane; pane=$(crew_herdr_pane_of "$1")
  crew_herdr_cli pane run "$pane" "$2" >/dev/null 2>&1
}

crew_backend_send_literal() {
  local pane; pane=$(crew_herdr_pane_of "$1")
  crew_herdr_cli pane send-text "$pane" "$2" >/dev/null 2>&1
}

crew_backend_send_key() {
  local pane key; pane=$(crew_herdr_pane_of "$1")
  case "$2" in
    Enter|enter) key=enter ;;
    Escape|escape|Esc|esc) key=escape ;;
    C-c|c-c|ctrl+c|Ctrl+C) key=ctrl+c ;;
    *) key=$2 ;;
  esac
  crew_herdr_cli pane send-keys "$pane" "$key" >/dev/null 2>&1
}

# herdr `pane run` types + submits atomically (verified by upstream recon) —
# no retry-loop needed the way tmux's literal-send-then-Enter does.
crew_backend_send_text_submit() {
  local pane; pane=$(crew_herdr_pane_of "$1")
  crew_herdr_cli pane run "$pane" "$2" >/dev/null 2>&1
}

# Bug workaround (verified against herdr 0.7.x): `pane read --lines N`
# returns EMPTY, not clamped, when N is below the pane's viewport height
# (~23 rows). Always fetch a generous amount, trim with `tail` ourselves.
crew_backend_capture() {
  local pane lines fetch out
  pane=$(crew_herdr_pane_of "$1")
  lines=${2:-200}
  case "$lines" in ''|*[!0-9]*) lines=200 ;; esac
  fetch=$lines; [ "$fetch" -ge 200 ] || fetch=200
  out=$(crew_herdr_cli pane read "$pane" --source recent --lines "$fetch" 2>/dev/null) || return 1
  printf '%s' "$out" | tail -n "$lines"
}

crew_backend_current_path() {
  local pane; pane=$(crew_herdr_pane_of "$1")
  crew_herdr_cli pane get "$pane" 2>/dev/null | jq -r '.result.pane.foreground_cwd // empty' 2>/dev/null
}

crew_backend_current_command() {
  local pane; pane=$(crew_herdr_pane_of "$1")
  crew_herdr_cli pane process-info --pane "$pane" 2>/dev/null | jq -r '.result.command // empty' 2>/dev/null
}

# Verified against a live herdr 0.7.1 install: `agent get <pane>` returns
# {"result":{"agent":{"agent_status":"idle|working|blocked|unknown", ...}}}
# on success, or {"error":{"code":"agent_not_found"|"pane_not_found",...}}
# when the pane has no self-reporting agent in it (a bare shell) or the
# pane itself is gone.
crew_backend_agent_state() {
  local pane out err_code agent_status
  pane=$(crew_herdr_pane_of "$1")
  out=$(crew_herdr_cli agent get "$pane" 2>&1)  # herdr writes error JSON to stderr on failure
  err_code=$(printf '%s' "$out" | jq -r '.error.code // empty' 2>/dev/null)
  case "$err_code" in
    pane_not_found) printf 'missing'; return 0 ;;
    agent_not_found) printf 'dead'; return 0 ;;
  esac
  agent_status=$(printf '%s' "$out" | jq -r '.result.agent.agent_status // empty' 2>/dev/null)
  case "$agent_status" in
    idle|working|blocked) printf 'alive' ;;
    *) printf 'unreadable' ;;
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
  local pane; pane=$(crew_herdr_pane_of "$1")
  crew_herdr_cli pane close "$pane" >/dev/null 2>&1
}

# ponytail: pane-list field name for the owning tab's label is unverified
# against a live herdr install — resolve_bare_selector is a convenience
# path (typing a raw slug instead of reading it from backlog.json), not
# load-bearing; crew-send/crew-status always resolve targets from
# backlog.json instead of calling this.
crew_backend_resolve_bare_selector() {
  local wsid panes pane_id
  wsid=$(crew_herdr_workspace_id) || return 1
  panes=$(crew_herdr_cli pane list --workspace "$wsid" 2>/dev/null) || return 1
  pane_id=$(printf '%s' "$panes" | jq -r --arg l "$1" '.result.panes[]? | select(.tab_label == $l) | .pane_id' 2>/dev/null | head -1)
  [ -n "$pane_id" ] || return 1
  printf '%s:%s' "$wsid" "$pane_id"
}
