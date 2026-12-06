#!/usr/bin/env bash
# worker-stop.sh: Stop hook, active only inside a crew worktree (has .crew-task).
# Reads the worker's outcome line (CREW_DONE / CREW_BLOCKED: x / CREW_FAILED: x), logs it with token
# totals to .crew/state/log.jsonl, sets the task status and drops a wake event for the orchestrator.
# A stop without an outcome line = the worker is idle waiting on someone; reported once as "idle".
# CREW_DONE first runs crew-check (600s cap, CREW_NO_AUTOCHECK=1 skips): CHECKS FAIL blocks the stop once with the
# output so the worker fixes it; if stop_hook_active says that retry already happened, the outcome becomes FAILED.
# Infrastructure trouble (crew-check missing, exit 2) never blocks the worker.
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

if [ "$OUTCOME" = DONE ] && [ -z "${CREW_NO_AUTOCHECK:-}" ]; then
  CHECK="${CLAUDE_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}/bin/crew-check"
  if [ -x "$CHECK" ]; then
    if command -v timeout >/dev/null 2>&1; then TO=(timeout 600); else TO=(perl -e 'alarm 600; exec @ARGV'); fi
    CHK=$(cd "${CLAUDE_PROJECT_DIR:-$PWD}" && "${TO[@]}" "$CHECK" . 2>&1); RC=$?
    # 124 = timeout(1), 142 = killed by SIGALRM (perl)
    if [ "$RC" = 124 ] || [ "$RC" = 142 ]; then CHK="crew-check timed out after 600s"; FAILWHY="crew-check timed out"
    elif [ "$RC" = 1 ]; then FAILWHY=$(sed -n 's/^CHECKS: FAIL: *//p' <<<"$CHK" | tail -1)
    fi
    if [ "$RC" = 1 ] || [ "$RC" = 124 ] || [ "$RC" = 142 ]; then
      if [ "$(jq -r '.stop_hook_active // false' <<<"$INPUT")" = true ]; then
        OUTCOME=FAILED; STATUS=failed
        if [ "$RC" = 1 ]; then REASON="claimed CREW_DONE but crew-check still fails after one retry: $FAILWHY"; else REASON="$FAILWHY"; fi
      else
        N=$(printf '%s\n' "$CHK" | wc -l | tr -d ' ')
        TRIM=$(printf '%s\n' "$CHK" | head -n 40)
        [ "$N" -le 40 ] || TRIM="$TRIM
(showing 40/$N lines of crew-check output; run crew-check for the rest)"
        jq -n --arg out "$TRIM" '{decision:"block", reason:("crew-check failed. Fix everything listed below in one pass, commit, run crew-check once more, then finish with CREW_DONE.\n" + $out)}'
        exit 0
      fi
    fi
  fi
fi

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
