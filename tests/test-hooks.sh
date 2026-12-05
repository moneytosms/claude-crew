#!/usr/bin/env bash
# test-hooks.sh: worker-stop outcome parsing and crew-stop-check events + turn-end guard, on fixtures.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
PROJ="$TMP/proj"; WT="$TMP/wt"; mkdir -p "$PROJ" "$WT"
export CREW_STATE_DIR="$PROJ/.crew/state" CLAUDE_PLUGIN_ROOT="$CREW_ROOT"
source "$CREW_ROOT/lib/state.sh"
crew_backlog_append '{"id":"1-demo","slug":"demo","status":"in-flight","attempt":1,"label":"bug","size":"s"}'
jq -n --arg s "$CREW_STATE_DIR" '{id:"1-demo",slug:"demo",state_dir:$s,model:"haiku"}' >"$WT/.crew-task"
printf '%s\n' '{"message":{"usage":{"input_tokens":10,"cache_read_input_tokens":5,"output_tokens":7}}}' >"$TMP/tr.jsonl"

stop() { jq -n --arg m "$1" --arg tp "$TMP/tr.jsonl" '{last_assistant_message:$m, transcript_path:$tp}' | CLAUDE_PROJECT_DIR=$WT bash "$CREW_ROOT/hooks/worker-stop.sh"; }

stop "Tests pass.
CREW_BLOCKED: which table?"
[ "$(crew_backlog_get 1-demo | jq -r .status)" = blocked ] || fail "BLOCKED status"
[ "$(tail -1 "$CREW_STATE_DIR/log.jsonl" | jq -r '"\(.outcome) \(.reason) \(.tokens_in) \(.tokens_out)"')" = "BLOCKED which table? 15 7" ] || fail "log line"
echo "ok: worker-stop BLOCKED + tokens"

stop 'All done.
`CREW_DONE`'
[ "$(crew_backlog_get 1-demo | jq -r .status)" = review ] || fail "DONE status"
echo "ok: worker-stop DONE (backticked)"

rm -f "$CREW_STATE_DIR"/wake-queue/*
stop "Should I use postgres?"
[ "$(jq -r .class "$CREW_STATE_DIR/wake-queue/1-demo.json")" = idle ] || fail "idle event"
echo "ok: worker-stop no outcome -> idle"

OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh")
[ "$(jq -r .decision <<<"$OUT")" = block ] && grep -q 'demo (idle)' <<<"$OUT" || fail "stop-check event: $OUT"
[ -z "$(ls "$CREW_STATE_DIR/wake-queue")" ] || fail "event not consumed"
echo "ok: stop-check surfaces and consumes event"

crew_backlog_set_status 1-demo in-flight
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh")
grep -q 'crew-watch is not running' <<<"$OUT" || fail "turn-end guard: $OUT"
echo "ok: turn-end guard fires with no watcher"

OUT=$(echo '{"stop_hook_active":true}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh")
[ -z "$OUT" ] || fail "loop guard"
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$WT bash "$CREW_ROOT/hooks/crew-stop-check.sh")
[ -z "$OUT" ] || fail "worker session must be skipped"
echo "ok: loop guard and worker skip"
echo "all hook checks passed"
