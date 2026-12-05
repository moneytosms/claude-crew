#!/usr/bin/env bash
# wake.sh: classify one poll of a running worker into signal|stale|heartbeat|check.
# Outcomes (DONE/BLOCKED/FAILED) come from the worker's own Stop hook (hooks/worker-stop.sh), not from here;
# this only catches what a hook cannot: permission prompts, crashes and hangs. Sourced by bin/crew-watch.

CREW_STALE_TIMEOUT="${CREW_STALE_TIMEOUT:-900}"  # seconds without screen or commit change while alive

# crew_wake_classify <task-dir> <agent_state> <capture-text> <worktree-path>
crew_wake_classify() {
  local task_dir=$1 state=$2 capture=$3 wt=$4 now head cur prev last
  now=$(date +%s)
  case "$state" in
    blocked) echo "signal waiting on a permission prompt or question; open its tab"; return 0 ;;
    dead|missing)
      # two polls in a row: a just-launched terminal briefly shows its shell before claude starts
      if [ -f "$task_dir/.dead_seen" ]; then echo "signal worker exited (state=$state) without an outcome"
      else touch "$task_dir/.dead_seen"; echo check; fi
      return 0 ;;
  esac
  rm -f "$task_dir/.dead_seen"

  # Progress = new commit, or screen change above the bottom 12 rows (spinner and input box live there).
  # shortcut: the 12-row cut is a heuristic for Claude's TUI; tune CREW_STALE_TIMEOUT if it misfires.
  head=$(git -C "$wt" rev-parse HEAD 2>/dev/null)
  cur="$head $(printf '%s\n' "$capture" | sed -e :a -e '$d;N;2,12ba' -e 'P;D' | cksum)"
  prev=$(cat "$task_dir/.progress" 2>/dev/null)
  if [ "$cur" != "$prev" ]; then
    printf '%s' "$cur" >"$task_dir/.progress"
    echo "$now" >"$task_dir/.last_change"
    echo heartbeat
    return 0
  fi
  last=$(cat "$task_dir/.last_change" 2>/dev/null || echo "$now")
  if [ $((now - last)) -ge "$CREW_STALE_TIMEOUT" ]; then
    echo "stale no progress for $((now - last))s"
  else
    echo check
  fi
}
