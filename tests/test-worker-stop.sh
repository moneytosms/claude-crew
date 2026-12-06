#!/usr/bin/env bash
# test-worker-stop.sh: CREW_DONE runs crew-check first; fail blocks once, then FAILED; BLOCKED and CREW_NO_AUTOCHECK skip it.
set -euo pipefail
export CREW_NO_NOTIFY=1
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
WT="$TMP/wt"; mkdir -p "$WT"
export CREW_STATE_DIR="$TMP/state" CLAUDE_PLUGIN_ROOT="$CREW_ROOT"
unset CREW_NO_AUTOCHECK
source "$CREW_ROOT/lib/state.sh"
crew_backlog_append '{"id":"1-demo","slug":"demo","status":"in-flight","attempt":1}'
jq -n --arg s "$CREW_STATE_DIR" '{id:"1-demo",slug:"demo",state_dir:$s,model:"haiku"}' >"$WT/.crew-task"
printf '{}\n' >"$TMP/tr.jsonl"
cd "$WT" && git init -q -b main && git config user.email t@t && git config user.name t
printf '*\n!CLAUDE.md\n' >.gitignore
cmd() { printf '## Stack\n- **Test:** `%s`\n' "$1" >CLAUDE.md; git add -A; git commit -qm "t $1" --allow-empty; }

# stop MSG [active]: prints hook stdout
stop() { jq -n --arg m "$1" --arg tp "$TMP/tr.jsonl" --argjson a "${2:-false}" '{last_assistant_message:$m, transcript_path:$tp, stop_hook_active:$a}' | CLAUDE_PROJECT_DIR=$WT bash "$CREW_ROOT/hooks/worker-stop.sh"; }
status() { crew_backlog_get 1-demo | jq -r .status; }
last() { jq -rs '[.[] | select(.outcome)][-1] | "\(.outcome) \(.reason)"' "$CREW_STATE_DIR/log.jsonl"; }
nlog() { jq -s '[.[] | select(.outcome)] | length' "$CREW_STATE_DIR/log.jsonl" 2>/dev/null || echo 0; }

cmd true
OUT=$(stop 'CREW_DONE')
[ -z "$OUT" ] && [ "$(status)" = review ] && [ "$(last)" = "DONE " ] || fail "pass: $OUT $(status) $(last)"
echo "ok: check passes -> DONE, status review"

crew_backlog_set_status 1-demo in-flight; N=$(nlog)
cmd 'echo boom; exit 1'
OUT=$(stop 'CREW_DONE')
[ "$(jq -r .decision <<<"$OUT")" = block ] && jq -r .reason <<<"$OUT" | grep -q 'crew-check failed' && jq -r .reason <<<"$OUT" | grep -q boom || fail "block json: $OUT"
[ "$(status)" = in-flight ] && [ "$(nlog)" = "$N" ] || fail "block must not log or set status"
echo "ok: check fails first time -> block JSON, nothing logged"

OUT=$(stop 'CREW_DONE' true)
[ -z "$OUT" ] && [ "$(status)" = failed ] || fail "retry: $OUT $(status)"
[ "$(last)" = "FAILED claimed CREW_DONE but crew-check still fails after one retry: test" ] || fail "retry log: $(last)"
echo "ok: still failing with stop_hook_active -> FAILED"

crew_backlog_set_status 1-demo in-flight; N=$(nlog)
OUT=$(CREW_NO_AUTOCHECK=1 stop 'CREW_DONE')
[ -z "$OUT" ] && [ "$(status)" = review ] && [ "$(nlog)" = $((N + 1)) ] || fail "skip: $OUT $(status)"
echo "ok: CREW_NO_AUTOCHECK=1 skips the check"

crew_backlog_set_status 1-demo in-flight
OUT=$(stop 'CREW_BLOCKED: which table?')
[ -z "$OUT" ] && [ "$(status)" = blocked ] || fail "blocked: $OUT $(status)"
echo "ok: BLOCKED runs no check"
