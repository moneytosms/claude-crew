#!/usr/bin/env bash
# crew-stop-check.sh: orchestrator Stop hook. Zero cost when the project has no crew state.
#  1. Pending wake events (worker done/blocked/failed/idle, permission prompt, crash, stall): continue the
#     turn once with all of them, most urgent first, each with its next command. Consumed events are deleted
#     (they are already in log.jsonl: crew_wake_write logs every event).
#  2. Turn-end guard: workers in flight but no live crew-watch means nobody would notice them finish
#     or hang, so block once and say how to re-arm it.
set -uo pipefail
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
[ -f "$DIR/.crew-task" ] && exit 0  # worker session: worker-stop.sh handles it
STATE="$DIR/.crew/state"
[ -d "$STATE" ] || exit 0
INPUT=$(cat)
[ "$(jq -r '.stop_hook_active // false' <<<"$INPUT" 2>/dev/null)" = "true" ] && exit 0

shopt -s nullglob
# Take the events out of the queue before reading them: a new event written meanwhile stays queued, not deleted unseen.
TAKE="$STATE/wake-taken"
QUEUED=("$STATE"/wake-queue/*.json)
[ ${#QUEUED[@]} -eq 0 ] || { mkdir -p "$TAKE" && mv -f "${QUEUED[@]}" "$TAKE"/; }
EVENTS=("$TAKE"/*.json)
if [ ${#EVENTS[@]} -gt 0 ]; then
  # All pending events in one continuation, most urgent first, each with its next command.
  MSG=$(jq -rs '
    def next: if .class == "signal" and (.reason | test("reported DONE")) then "/crew:land \(.slug)"
      elif .class == "signal" and (.reason | test("reported BLOCKED")) then "crew-send \(.slug) \"<answer>\""
      elif .class == "idle" then "crew-ask \(.slug) \"what is it waiting for?\" or crew-send \(.slug) \"<answer>\""
      elif .class == "signal" and (.reason | test("permission prompt")) then "answer the prompt in its tab"
      else "crew-run --escalate \(.slug) \"<what went wrong>\"" end;
    map(. + {slug: (.task_id | sub("^[0-9]+-"; "")), r: ({signal: 0, stale: 1}[.class] // 2)}) | sort_by(.r)
    | "crew: \(length) event(s)\n" + (map("- \(.slug) (\(.class)): \(.reason). Next: \(next)") | join("\n"))' "${EVENTS[@]}")
  # consume events only once surfaced; an unreadable event file is reported, not silently dropped
  [ -n "$MSG" ] || { mv -n "${EVENTS[@]}" "$STATE/wake-queue/"; jq -n --arg d "$STATE/wake-queue" '{decision:"block", reason:"crew: could not read the pending events in \($d). Look at the files there (one JSON object each), fix or delete the bad one."}'; exit 0; }
  jq -n --arg r "$MSG" '{decision:"block", reason:$r}' && rm -f "${EVENTS[@]}"
  exit 0
fi

INFLIGHT=$(jq '[.[] | select(.status == "in-flight")] | length' "$STATE/backlog.json" 2>/dev/null || echo 0)
if [ "${INFLIGHT:-0}" -gt 0 ] && ! { [ -f "$STATE/watch.pid" ] && kill -0 "$(cat "$STATE/watch.pid")" 2>/dev/null; }; then
  jq -n --arg n "$INFLIGHT" '{decision:"block", reason:"crew: \($n) worker(s) in flight and crew-watch is not running, so nothing will notice them finish or hang. Run: crew-watch --bg"}'
fi
exit 0
