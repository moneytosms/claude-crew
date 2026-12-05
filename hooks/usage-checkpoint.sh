#!/usr/bin/env bash
# usage-checkpoint.sh: Stop hook. When the 5h or 7d usage window crosses CREW_CHECKPOINT_AT
# (default 85%), make Claude write /checkpoint once per window before the limit cuts it off.
# Usage comes from .claude/state/usage.json, written by statusline.sh (hooks don't get rate_limits).
set -uo pipefail
[ -f "${CLAUDE_PROJECT_DIR:-.}/.crew-task" ] && exit 0  # crew worker: the orchestrator checkpoints, workers just stop
STATE="${CLAUDE_PROJECT_DIR:-.}/.claude/state"
INPUT=$(cat)
[ "$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false' 2>/dev/null)" = "true" ] && exit 0
[ -f "$STATE/usage.json" ] || exit 0

# first window at or over threshold: "<name> <pct> <resets_at>"
HIT=$(jq -r --argjson at "${CREW_CHECKPOINT_AT:-85}" '
  to_entries[] | select(.value.used_percentage != null and .value.used_percentage >= $at)
  | "\(.key) \(.value.used_percentage | floor) \(.value.resets_at // 0)"' "$STATE/usage.json" 2>/dev/null | head -1)
[ -n "$HIT" ] || exit 0
set -- $HIT
MARK="$STATE/checkpointed-$1-$3"
[ -f "$MARK" ] && exit 0
touch "$MARK"

jq -n --arg r "Usage: $1 window at $2%. Run /checkpoint now so work survives the limit, then stop or continue lightly." \
  '{decision:"block", reason:$r}'
