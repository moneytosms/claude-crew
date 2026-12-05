#!/usr/bin/env bash
# notify.sh — Notification hook (idle_prompt | permission_prompt)
# Sends a desktop alert so you know when Claude needs attention.
# Runs async — never blocks Claude.
#
# stdin: { "notification_type": "...", "message": "...", "title": "..." } (also called by lib/state.sh crew_notify)
# Supports: macOS (osascript), Linux (notify-send), WSL (powershell.exe)

set -uo pipefail

INPUT=$(cat)

MESSAGE=$(jq -r '.message // "Claude Code needs your attention"' <<<"$INPUT" 2>/dev/null || echo "Claude Code needs your attention")
TITLE=$(jq -r '.title // "Claude Code"' <<<"$INPUT" 2>/dev/null || echo "Claude Code")

# Crew worker: worker-stop.sh already alerts on idle (with the outcome); name the task on the rest.
MARK="${CLAUDE_PROJECT_DIR:-$PWD}/.crew-task"
if [ -f "$MARK" ]; then
  [ "$(jq -r '.notification_type // empty' <<<"$INPUT" 2>/dev/null)" = idle_prompt ] && exit 0
  TITLE="crew: $(jq -r '.slug // "worker"' "$MARK" 2>/dev/null)"
fi

# Sanitize: strip quotes and limit length so shell interpolation is safe
MESSAGE=$(printf '%s' "$MESSAGE" | head -c 200 | tr "'" ' ' | tr '"' ' ' | tr -d '\\')
TITLE=$(printf '%s' "$TITLE" | head -c 60 | tr "'" ' ' | tr '"' ' ' | tr -d '\\')

# macOS
if command -v osascript >/dev/null 2>&1; then
  osascript -e "display notification \"$MESSAGE\" with title \"$TITLE\"" 2>/dev/null || true

# Linux with a notification daemon (GNOME, KDE, etc.)
elif command -v notify-send >/dev/null 2>&1; then
  notify-send --urgency=normal --expire-time=4000 "$TITLE" "$MESSAGE" 2>/dev/null || true

# WSL — call PowerShell toast notification
elif command -v powershell.exe >/dev/null 2>&1; then
  powershell.exe -NoProfile -NonInteractive -Command "
    [void][System.Reflection.Assembly]::LoadWithPartialName('System.Windows.Forms')
    \$n = New-Object System.Windows.Forms.NotifyIcon
    \$n.Icon = [System.Drawing.SystemIcons]::Information
    \$n.Visible = \$true
    \$n.ShowBalloonTip(4000, '$TITLE', '$MESSAGE', 'Info')
    Start-Sleep -Milliseconds 4500
    \$n.Dispose()
  " 2>/dev/null &
fi

exit 0
