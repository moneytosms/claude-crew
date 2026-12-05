#!/usr/bin/env bash
# worker-stop.sh: Stop hook, active only inside a crew worktree (has .crew-task).
# Reads the worker's outcome line (CREW_DONE / CREW_BLOCKED: x / CREW_FAILED: x), logs it with token
# totals to .crew/state/log.jsonl, sets the task status and drops a wake event for the orchestrator.
# A stop without an outcome line = the worker is idle waiting on someone; reported once as "idle".
# Never blocks the worker.
set -uo pipefail
MARK="${CLAUDE_PROJECT_DIR:-$PWD}/.crew-task"
[ -f "$MARK" ] || exit 0
INPUT=$(cat)
CREW_STATE_DIR=$(jq -r .state_dir "$MARK"); export CREW_STATE_DIR
ID=$(jq -r .id "$MARK"); SLUG=$(jq -r .slug "$MARK"); MODEL=$(jq -r .model "$MARK")
source "${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}/lib/state.sh"

LINE=$(jq -r '.last_assistant_message // ""' <<<"$INPUT" | grep -E '^[`*]*CREW_(DONE|BLOCKED|FAILED)' | tail -1 | tr -d '`*')
case "$LINE" in
  CREW_DONE*)    OUTCOME=DONE;    STATUS=review ;;
  CREW_BLOCKED*) OUTCOME=BLOCKED; STATUS=blocked ;;
  CREW_FAILED*)  OUTCOME=FAILED;  STATUS=failed ;;
  *)
    LASTMSG=$(jq -r '.last_assistant_message // ""' <<<"$INPUT" | tail -c 300 | tr '\n' ' ')
    crew_wake_write "$ID" idle "stopped without an outcome line, last words: $LASTMSG"
    exit 0 ;;
esac
REASON=$(printf '%s' "$LINE" | sed -E 's/^CREW_[A-Z]+:? ?//')

# Token totals and API-equivalent cost for this session (input counts cached reads/writes too).
PLUGIN=${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
source "$PLUGIN/lib/dispatch.sh"
U=$(python3 "$PLUGIN/lib/usage.py" "$(jq -r '.transcript_path // ""' <<<"$INPUT")" "$MODEL" "$(crew_dispatch_file)")
TIN=$(jq '.in + .cache_read + .cache_write' <<<"$U"); TOUT=$(jq .out <<<"$U"); COST=$(jq .cost <<<"$U")

ENTRY=$(crew_backlog_get "$ID")
crew_backlog_set_status "$ID" "$STATUS"
crew_log_event "$(jq -n --arg id "$ID" --arg slug "$SLUG" --arg m "$MODEL" --arg o "$OUTCOME" --arg r "$REASON" \
  --arg label "$(jq -r '.label // ""' <<<"$ENTRY")" --arg size "$(jq -r '.size // ""' <<<"$ENTRY")" \
  --argjson a "$(jq -r '.attempt // 1' <<<"$ENTRY")" --argjson ti "${TIN:-0}" --argjson to "${TOUT:-0}" --argjson cost "${COST:-null}" \
  '{id:$id, slug:$slug, model:$m, attempt:$a, label:$label, size:$size, outcome:$o, reason:$r, tokens_in:$ti, tokens_out:$to, cost_usd:$cost}')"
crew_wake_write "$ID" signal "worker reported $OUTCOME${REASON:+: $REASON}"
exit 0
