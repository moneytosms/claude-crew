#!/usr/bin/env bash
# state.sh: backlog.json + per-task meta in <project>/.crew/state.
# Sourced by bin/crew-spawn, crew-status, crew-send, crew-teardown, crew-watch.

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

# crew_backlog_with_lock <jq-filter-that-consumes-old-array-as-$in-and-emits-new-array>
crew_backlog_with_lock() {
  crew_state_init
  local filter=$1 tmp
  tmp=$(mktemp)
  (
    flock -x 200
    jq "$filter" "$CREW_BACKLOG" >"$tmp" && mv "$tmp" "$CREW_BACKLOG"
  ) 200>"$CREW_BACKLOG.lock"
}

crew_backlog_append() {
  local entry_json=$1
  crew_backlog_with_lock ". + [$entry_json]"
}

crew_backlog_set_status() {
  local id=$1 status=$2
  crew_backlog_with_lock "map(if .id == \"$id\" then .status = \"$status\" | .updated_at = \"$(date -u +%FT%TZ)\" else . end)"
}

crew_backlog_get() {
  crew_state_init
  jq -c ".[] | select(.id == \"$1\")" "$CREW_BACKLOG"
}

crew_backlog_get_by_slug() {
  crew_state_init
  jq -c ".[] | select(.slug == \"$1\")" "$CREW_BACKLOG"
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
}
