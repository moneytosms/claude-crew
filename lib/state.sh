#!/usr/bin/env bash
# state.sh: backlog.json + per-task meta in <project>/.crew/state.
# Sourced by bin/crew-run, crew-status, crew-send, crew-land, crew-watch and hooks/worker-stop.sh.

CREW_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Project = main checkout of the repo you run crew in (git common dir's parent), so a worktree shares it.
crew_project_root() {
  local common; common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 1
  dirname "$common"
}
CREW_STATE_DIR="${CREW_STATE_DIR:-$(crew_project_root 2>/dev/null || pwd)/.crew/state}"
CREW_BACKLOG="$CREW_STATE_DIR/backlog.json"
CREW_WAKE_DIR="$CREW_STATE_DIR/wake-queue"
CREW_TASKS_DIR="$CREW_STATE_DIR/tasks"

crew_state_init() {
  mkdir -p "$CREW_STATE_DIR" "$CREW_WAKE_DIR" "$CREW_TASKS_DIR"
  [ -f "$CREW_BACKLOG" ] || printf '[]' >"$CREW_BACKLOG"
}

# mkdir is atomic everywhere (flock is missing on macOS). ~5s wait, then fail loudly.
crew_lock() {
  local i=0
  until mkdir "$CREW_BACKLOG.lock.d" 2>/dev/null; do
    i=$((i + 1))
    [ "$i" -le 100 ] || { echo "error: crew state lock held >5s; if no crew command is running: rmdir '$CREW_BACKLOG.lock.d'" >&2; return 1; }
    sleep 0.05
  done
}
crew_unlock() { rmdir "$CREW_BACKLOG.lock.d" 2>/dev/null; }

# crew_backlog_update <jq-filter> [jq args...]: rewrite backlog.json under the lock.
crew_backlog_update() {
  crew_state_init
  local filter=$1 tmp rc; shift
  crew_lock || return 1
  tmp=$(mktemp)
  jq "$@" "$filter" "$CREW_BACKLOG" >"$tmp" && mv "$tmp" "$CREW_BACKLOG"; rc=$?
  rm -f "$tmp"
  crew_unlock
  return "$rc"
}

crew_backlog_append() {
  crew_backlog_update '. + [$e]' --argjson e "$1"
}

crew_backlog_set_status() {
  crew_backlog_update 'map(if .id == $id then .status = $s | .updated_at = $t else . end)' \
    --arg id "$1" --arg s "$2" --arg t "$(date -u +%FT%TZ)"
}

# crew_backlog_patch <id> <json-object>: merge fields into one entry
crew_backlog_patch() {
  crew_backlog_update 'map(if .id == $id then . + $p + {updated_at: $t} else . end)' \
    --arg id "$1" --argjson p "$2" --arg t "$(date -u +%FT%TZ)"
}

crew_backlog_get() {
  crew_state_init
  jq -c --arg id "$1" '.[] | select(.id == $id)' "$CREW_BACKLOG"
}

# newest entry for a slug (a slug can be reused after landing)
crew_backlog_get_by_slug() {
  crew_state_init
  jq -c --arg s "$1" '[.[] | select(.slug == $s)] | last // empty' "$CREW_BACKLOG"
}

crew_log_event() {  # crew_log_event <json-object>: append one line to log.jsonl
  crew_state_init
  printf '%s\n' "$(jq -c --arg t "$(date -u +%FT%TZ)" '{t: $t} + .' <<<"$1")" >>"$CREW_STATE_DIR/log.jsonl"
}

crew_backlog_list() {
  crew_state_init
  cat "$CREW_BACKLOG"
}

crew_task_dir() {
  printf '%s/%s' "$CREW_TASKS_DIR" "$1"
}

crew_wake_write() {
  local id=$1 class=$2 reason=$3
  mkdir -p "$CREW_WAKE_DIR"
  jq -n --arg id "$id" --arg class "$class" --arg reason "$reason" \
    --arg t "$(date -u +%FT%TZ)" \
    '{task_id:$id, class:$class, reason:$reason, detected_at:$t}' \
    >"$CREW_WAKE_DIR/$id.json.tmp" && mv "$CREW_WAKE_DIR/$id.json.tmp" "$CREW_WAKE_DIR/$id.json"
  crew_log_event "$(jq -n --arg id "$id" --arg slug "${id#*-}" --arg c "$class" --arg r "$reason" '{id:$id, slug:$slug, event:"wake", class:$c, reason:$r}')"
  crew_notify "${id#*-}: $reason"
}

# crew_notify <text>: desktop alert, in the background. CREW_NO_NOTIFY=1 silences it (tests).
crew_notify() {
  [ -z "${CREW_NO_NOTIFY:-}" ] || return 0
  jq -n --arg m "$1" '{title:"crew", message:$m}' | bash "$CREW_LIB_DIR/../hooks/notify.sh" >/dev/null 2>&1 &
}
