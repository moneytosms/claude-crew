#!/usr/bin/env bash
# session-start.sh: SessionStart hook
# Returns JSON with additionalContext (in-progress checkpoint, crew workers) and
# sessionTitle (current git branch, so the tab is always orientated).
#
# stdin: { "source": "startup"|"resume"|"clear"|"compact", ... }
# stdout: JSON — processed by Claude Code as hook output

set -uo pipefail

CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
CHECKPOINT="${CLAUDE_PROJECT_DIR}/.claude/checkpoint.md"

# Keep the statusline's pointer to the plugin current (plugin cache path changes on update).
[ -n "${CLAUDE_PLUGIN_ROOT:-}" ] && printf '%s' "$CLAUDE_PLUGIN_ROOT" >"${CLAUDE_CONFIG_DIR:-$HOME/.claude}/crew-root" 2>/dev/null

INPUT=$(cat)

SOURCE=$(jq -r '.source // "startup"' <<<"$INPUT" 2>/dev/null || echo startup)

# Build context into a temp file (safe: handles newlines and special chars)
TMPCTX=$(mktemp)
trap 'rm -f "$TMPCTX"' EXIT

# Surface in-progress checkpoint
if [[ -f "$CHECKPOINT" ]] && grep -q "^Status: in-progress" "$CHECKPOINT" 2>/dev/null; then
  printf '=== CHECKPOINT (in-progress) ===\n' >> "$TMPCTX"
  cat "$CHECKPOINT" >> "$TMPCTX"
  printf '\n=================================\n' >> "$TMPCTX"
fi

# Crew: open workers and pending events, one line (nothing when the project has no crew state)
STATE="${CLAUDE_PROJECT_DIR}/.crew/state"
if [[ -f "$STATE/backlog.json" ]] && [[ ! -f "${CLAUDE_PROJECT_DIR}/.crew-task" ]]; then
  LINE=$(jq -r '[.[] | select(.status != "landed" and .status != "abandoned")] | group_by(.status) | map("\(length) \(.[0].status)") | join(", ")' "$STATE/backlog.json" 2>/dev/null)
  EV=$(ls "$STATE/wake-queue" 2>/dev/null | wc -l | tr -d ' ')
  [[ -n "$LINE" ]] && printf 'crew: %s; %s pending event(s). crew-status for detail.\n' "$LINE" "$EV" >> "$TMPCTX"
fi

# Current branch for session title (skip main/master — not informative)
BRANCH=$(git -C "$CLAUDE_PROJECT_DIR" branch --show-current 2>/dev/null || echo "")

# Emit JSON so we can set both additionalContext and sessionTitle in one response.
# sessionTitle only on startup/resume (ignored on clear/compact per docs); main/master are not informative.
TITLE=""
case "$BRANCH" in main|master|'') ;; *) case "$SOURCE" in startup|resume) TITLE=$BRANCH ;; esac ;; esac
jq -n --rawfile ctx "$TMPCTX" --arg title "$TITLE" '{hookSpecificOutput: ({hookEventName: "SessionStart"}
  + (($ctx | sub("^\\s+"; "") | sub("\\s+$"; "")) as $c | if $c != "" then {additionalContext: $c} else {} end)
  + (if $title != "" then {sessionTitle: $title} else {} end))}'

exit 0
