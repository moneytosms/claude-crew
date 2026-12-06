#!/usr/bin/env bash
# test-hooks.sh: worker-stop outcome parsing and crew-stop-check events + turn-end guard, on fixtures.
set -euo pipefail
export CREW_NO_NOTIFY=1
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
[ "$(jq -rs "[.[] | select(.outcome)][-1]" "$CREW_STATE_DIR/log.jsonl" | jq -r '"\(.outcome) \(.reason) \(.tokens_in) \(.tokens_out)"')" = "BLOCKED which table? 15 7" ] || fail "log line"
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

crew_wake_write 1-demo idle "waiting"
crew_backlog_append '{"id":"2-api","slug":"api","status":"in-flight"}'
crew_wake_write 2-api signal "worker reported DONE"
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh")
R=$(jq -r .reason <<<"$OUT")
[ "$(sed -n 2p <<<"$R")" = "- api (signal): worker reported DONE. Next: /crew:land api" ] || fail "batch order/next: $R"
grep -q '^- demo (idle)' <<<"$R" && grep -q '2 event' <<<"$R" || fail "batch: $R"
[ "$(jq -s '[.[] | select(.event == "wake")] | length' "$CREW_STATE_DIR/log.jsonl")" -ge 3 ] || fail "wake events not logged"
crew_backlog_set_status 2-api landed
echo "ok: stop-check batches all events, most urgent first, and wakes are logged"
echo 'not json' >"$CREW_STATE_DIR/wake-queue/9-bad.json"
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh" 2>/dev/null)
grep -q 'could not read' <<<"$OUT" && [ -f "$CREW_STATE_DIR/wake-queue/9-bad.json" ] || fail "bad event: $OUT"
rm -f "$CREW_STATE_DIR/wake-queue/9-bad.json"
echo "ok: unreadable event reported, not dropped"

# usage.py: last action + recent from a transcript with tool calls
cat >"$TMP/tools.jsonl" <<'J'
{"type":"assistant","timestamp":"2026-12-05T10:00:00Z","message":{"usage":{"output_tokens":3},"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"/x/src/auth.ts"}}]}}
{"type":"assistant","timestamp":"2026-12-05T10:01:00Z","message":{"content":[{"type":"text","text":"hm"},{"type":"tool_use","name":"Bash","input":{"command":"npm test\nmore","description":""}}]}}
J
U=$(python3 "$CREW_ROOT/lib/usage.py" "$TMP/tools.jsonl" haiku "$CREW_ROOT/templates/dispatch.json")
[ "$(jq -r '"\(.now)|\(.recent | length)|\(.recent[0].a)|\(.out)"' <<<"$U")" = "run: npm test|2|edit auth.ts|3" ] || fail "usage actions: $U"
echo "ok: usage.py reads the last action"
# one response split over several lines repeats its usage; count it once
printf '%s\n' '{"message":{"id":"m1","usage":{"output_tokens":5}}}' '{"message":{"id":"m1","usage":{"output_tokens":5}}}' '{"message":{"id":"m2","usage":{"output_tokens":2}}}' >"$TMP/dup.jsonl"
[ "$(python3 "$CREW_ROOT/lib/usage.py" "$TMP/dup.jsonl" haiku "$CREW_ROOT/templates/dispatch.json" | jq .out)" = 7 ] || fail "usage dedup by message id"
echo "ok: usage.py counts a split response once"

crew_backlog_set_status 1-demo in-flight
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh")
grep -q 'crew-watch is not running' <<<"$OUT" || fail "turn-end guard: $OUT"
echo "ok: turn-end guard fires with no watcher"

OUT=$(echo '{"stop_hook_active":true}' | CLAUDE_PROJECT_DIR=$PROJ bash "$CREW_ROOT/hooks/crew-stop-check.sh")
[ -z "$OUT" ] || fail "loop guard"
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$WT bash "$CREW_ROOT/hooks/crew-stop-check.sh")
[ -z "$OUT" ] || fail "worker session must be skipped"
echo "ok: loop guard and worker skip"
mkdir -p "$WT/.claude/state"; echo '{"five_hour":{"used_percentage":99,"resets_at":1}}' >"$WT/.claude/state/usage.json"
OUT=$(echo '{}' | CLAUDE_PROJECT_DIR=$WT bash "$CREW_ROOT/hooks/usage-checkpoint.sh")
[ -z "$OUT" ] || fail "usage-checkpoint must skip workers"
echo "ok: no forced checkpoint in workers"
UP=$(mktemp -d); mkdir -p "$UP/.claude/state"
echo '{"seven_day":{"used_percentage":90,"resets_at":1}}' >"$UP/.claude/state/usage.json"
[ -z "$(echo '{}' | CLAUDE_PROJECT_DIR=$UP bash "$CREW_ROOT/hooks/usage-checkpoint.sh")" ] || fail "7d at 90% must not checkpoint"
echo '{"seven_day":{"used_percentage":95,"resets_at":1},"five_hour":{"used_percentage":85,"resets_at":2}}' >"$UP/.claude/state/usage.json"
echo '{}' | CLAUDE_PROJECT_DIR=$UP bash "$CREW_ROOT/hooks/usage-checkpoint.sh" | grep -q 'seven_day window at 95%' || fail "7d at 95% must checkpoint"
echo '{}' | CLAUDE_PROJECT_DIR=$UP bash "$CREW_ROOT/hooks/usage-checkpoint.sh" | grep -q 'five_hour window at 85%' || fail "5h at 85% must checkpoint"
echo "ok: checkpoint thresholds 5h 85, 7d 95"
guard() { jq -n --arg c "$1" '{tool_input:{command:$c}}' | bash "$CREW_ROOT/hooks/git-guard.sh" >/dev/null 2>&1; }
guard 'git -C "/a b" push --force' && fail "git-guard missed git -C push --force"
guard 'git -C /tmp reset --hard' && fail "git-guard missed git -C reset --hard"
guard 'git -C /tmp status' || fail "git-guard blocked git -C status"
echo "ok: git-guard sees through git -C"
# blast radius without timeout(1), as on stock macOS: PATH holds only the tools the hook needs
mkdir -p "$TMP/notimeout" "$TMP/blast"; touch "$TMP/blast/a" "$TMP/blast/b"
for c in jq git sed grep find du wc head cut tr perl cat; do ln -s "$(command -v $c)" "$TMP/notimeout/$c"; done
OUT=$(jq -n --arg c "rm -rf $TMP/blast" '{tool_input:{command:$c}}' | PATH="$TMP/notimeout" "$BASH" "$CREW_ROOT/hooks/git-guard.sh" 2>&1 || true)
grep -qE 'blast: +2 file' <<<"$OUT" || fail "git-guard blast radius empty without timeout: $OUT"
echo "ok: git-guard blast radius works without timeout"
echo "all hook checks passed"
