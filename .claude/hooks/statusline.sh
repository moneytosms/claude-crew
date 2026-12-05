#!/bin/bash
# Claude Code statusLine command. Receives session JSON on stdin.
# Line 1: [model] repo dirname  git-branch(dirty)  [worktree:name]  [agent:name]
# Line 2: mode(output-style) [effort] [fast]  |  context%  |  5h%  |  7d%
#
# Full statusline JSON schema: https://code.claude.com/docs/en/statusline

input=$(cat)

MODEL=$(echo "$input" | jq -r '.model.display_name')
DIR=$(echo "$input" | jq -r '.workspace.current_dir')
REPO=$(echo "$input" | jq -r '.workspace.repo.name // empty')
CC_WORKTREE=$(echo "$input" | jq -r '.workspace.git_worktree // empty')
STYLE=$(echo "$input" | jq -r '.output_style.name // empty')
EFFORT=$(echo "$input" | jq -r '.effort.level // empty')
FAST=$(echo "$input" | jq -r '.fast_mode // false')
AGENT=$(echo "$input" | jq -r '.agent.name // empty')
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
FIVE_H=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
WEEK=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')

# Hand usage to the Stop hook (usage-checkpoint.sh): hooks don't receive rate_limits, the statusline does.
PROJ=$(echo "$input" | jq -r '.workspace.project_dir // .workspace.current_dir')
if [ -n "$FIVE_H$WEEK" ] && mkdir -p "$PROJ/.claude/state" 2>/dev/null; then
  echo "$input" | jq -c '.rate_limits' >"$PROJ/.claude/state/usage.json" 2>/dev/null
fi

DIRNAME="${DIR##*[/\\]}"
[ -n "$REPO" ] || REPO="$DIRNAME"

BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
DIRTY=""
if [ -n "$BRANCH" ] && [ -n "$(git -C "$DIR" status --porcelain 2>/dev/null)" ]; then
  DIRTY="*"
fi

RESET=$'\033[0m'
DIM=$'\033[2m'
CYAN=$'\033[36m'
MAGENTA=$'\033[35m'
YLW=$'\033[33m'
BLUE=$'\033[34m'

if [ "$PCT" -ge 80 ]; then CTX_COLOR=$'\033[31m'
elif [ "$PCT" -ge 50 ]; then CTX_COLOR=$'\033[33m'
else CTX_COLOR=$'\033[32m'
fi

LINE1="${CYAN}[$MODEL]${RESET} ${REPO}"
if [ -n "$BRANCH" ]; then
  LINE1="$LINE1 ${MAGENTA}${BRANCH}${DIRTY}${RESET}"
fi
[ -n "$CC_WORKTREE" ] && LINE1="$LINE1 ${DIM}wt:${CC_WORKTREE}${RESET}"
[ -n "$AGENT" ] && LINE1="$LINE1 ${BLUE}agent:${AGENT}${RESET}"

MODE="${STYLE:-default}"
[ -n "$EFFORT" ] && MODE="$MODE/${EFFORT}"
[ "$FAST" = "true" ] && MODE="⚡$MODE"

LINE2="${YLW}${MODE}${RESET} ${DIM}|${RESET} ${CTX_COLOR}${PCT}% ctx${RESET}"
[ -n "$FIVE_H" ] && LINE2="$LINE2 ${DIM}|${RESET} 5h:$(printf '%.0f' "$FIVE_H")%"
[ -n "$WEEK" ] && LINE2="$LINE2 ${DIM}|${RESET} 7d:$(printf '%.0f' "$WEEK")%"

printf '%s\n' "$LINE1"
printf '%s\n' "$LINE2"
