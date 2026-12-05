#!/usr/bin/env bash
# wake.sh — classify a poll observation into signal|stale|check|heartbeat.
# Sourced by bin/crew-watch.

CREW_STALE_TIMEOUT="${CREW_STALE_TIMEOUT:-900}"   # seconds without change while alive
CREW_CHECK_INTERVAL="${CREW_CHECK_INTERVAL:-1800}" # seconds between routine checks

# crew_wake_classify <task-dir> <agent_state> <capture-text> <worktree-path> <branch>
# Prints one of: signal <reason> | stale <reason> | check | heartbeat
crew_wake_classify() {
  local task_dir=$1 state=$2 capture=$3 wt=$4 branch=$5
  local prev_hash cur_hash last_change_file now last_change elapsed

  cur_hash=$(printf '%s' "$capture" | md5sum | cut -d' ' -f1)
  prev_hash=$(cat "$task_dir/.capture_hash" 2>/dev/null || echo "")
  last_change_file="$task_dir/.last_change"
  now=$(date +%s)

  if [ -n "$(git -C "$wt" log --oneline -1 2>/dev/null)" ] && \
     [ ! -f "$task_dir/.last_commit" -o "$(git -C "$wt" rev-parse HEAD 2>/dev/null)" != "$(cat "$task_dir/.last_commit" 2>/dev/null)" ]; then
    git -C "$wt" rev-parse HEAD 2>/dev/null >"$task_dir/.last_commit"
    printf '%s' "$cur_hash" >"$task_dir/.capture_hash"
    echo "$now" >"$last_change_file"
    echo "signal new commit on $branch"
    return 0
  fi

  if printf '%s' "$capture" | grep -qiE 'pull/[0-9]+|CREW_TASK_DONE|CREW_TASK_BLOCKED'; then
    printf '%s' "$cur_hash" >"$task_dir/.capture_hash"
    echo "$now" >"$last_change_file"
    if printf '%s' "$capture" | grep -qi 'CREW_TASK_BLOCKED'; then
      echo "signal worker reported blocked"
    else
      echo "signal worker reported done / PR link seen"
    fi
    return 0
  fi

  if [ "$state" != "alive" ]; then
    printf '%s' "$cur_hash" >"$task_dir/.capture_hash"
    echo "signal worker no longer alive (state=$state)"
    return 0
  fi

  if [ "$cur_hash" = "$prev_hash" ]; then
    last_change=$(cat "$last_change_file" 2>/dev/null || echo "$now")
    elapsed=$((now - last_change))
    if [ "$elapsed" -ge "$CREW_STALE_TIMEOUT" ]; then
      echo "stale no output change for ${elapsed}s"
      return 0
    fi
    echo "check"
    return 0
  fi

  printf '%s' "$cur_hash" >"$task_dir/.capture_hash"
  echo "$now" >"$last_change_file"
  echo "heartbeat"
}
