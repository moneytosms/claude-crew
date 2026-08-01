#!/usr/bin/env bash
# crew-stop-check.sh — Stop hook
# Surfaces crew/'s wake-queue to the supervisor session when it goes idle.
# Modeled directly on keep-going.sh: returns additionalContext (not
# decision:block) so feedback shows without a hook-error notice.
#
# Decision order:
#   1. stop_hook_active=true      → exit 0 (loop guard, same as keep-going.sh)
#   2. crew/state/wake-queue/ empty → exit 0 (idle path, zero extra tokens)
#   3. non-empty                  → additionalContext with the highest-
#                                    priority event (signal > stale > check),
#                                    then delete the consumed file
#
# NOTE: whether returning additionalContext here can actually interrupt an
# already-idle/stopped session (vs. only ever surfacing on the *next*
# natural turn) is unverified — see crew/docs/hooks.md. This hook is safe
# either way: worst case it's inert until the next turn.
#
# stdin JSON: { "stop_hook_active": bool, ... }
# stdout: JSON with hookSpecificOutput.additionalContext (or empty → allow stop)

set -uo pipefail

CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
WAKE_DIR="${CLAUDE_PROJECT_DIR}/crew/state/wake-queue"

INPUT=$(cat)

STOP_ACTIVE=$(printf '%s' "$INPUT" | python3 -c "
import sys, json
try:    print('true' if json.load(sys.stdin).get('stop_hook_active', False) else 'false')
except: print('false')
" 2>/dev/null || echo "false")
[[ "$STOP_ACTIVE" == "true" ]] && exit 0

[ -d "$WAKE_DIR" ] || exit 0
shopt -s nullglob
EVENTS=("$WAKE_DIR"/*.json)
[ ${#EVENTS[@]} -eq 0 ] && exit 0

# priority: signal > stale > check
PICK=""
for class in signal stale check; do
  for f in "${EVENTS[@]}"; do
    if grep -q "\"class\":\"$class\"" "$f" 2>/dev/null || grep -q "\"class\": *\"$class\"" "$f" 2>/dev/null; then
      PICK="$f"
      break 2
    fi
  done
done
[ -n "$PICK" ] || PICK="${EVENTS[0]}"

python3 - "$PICK" <<'PYEOF'
import sys, json
path = sys.argv[1]
try:
    with open(path) as fh:
        ev = json.load(fh)
except Exception:
    sys.exit(0)
msg = (
  f"crew: task {ev.get('task_id','?')} — {ev.get('class','?')}: {ev.get('reason','')}. "
  "Run crew/bin/crew-status for the full picture, or crew/bin/crew-send to steer it."
)
print(json.dumps({
  "hookSpecificOutput": {
    "hookEventName": "Stop",
    "additionalContext": msg
  }
}))
PYEOF

rm -f "$PICK"
exit 0
