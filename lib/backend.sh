#!/usr/bin/env bash
# backend.sh — dispatch to the selected backend adapter.
# Every crew_backend_* function below is implemented by exactly one of
# backend-hc.sh / backend-herdr.sh / backend-tmux.sh, sourced here based on $CREW_BACKEND.
# Default "auto": hc (visible in Herdr.app) > herdr (TUI) > tmux.
#
# Contract (all functions take an opaque "target" string as first arg,
# whose shape is backend-private):
#   crew_backend_container_ensure
#   crew_backend_create_task <label> <cwd>            -> prints target
#   crew_backend_send_text_submit <target> <text>     -> types + submits
#   crew_backend_send_text_line <target> <text>       -> atomic type+Enter
#   crew_backend_send_literal <target> <text>         -> unsubmitted
#   crew_backend_send_key <target> <key>
#   crew_backend_capture <target> <lines>              -> prints text
#   crew_backend_current_path <target>                 -> prints cwd
#   crew_backend_agent_state <target>                  -> alive|dead|missing|unreadable
#   crew_backend_kill <target>

# crew_backend_resolve [name] -> prints hc|herdr|tmux (first installed when name is auto/empty)
crew_backend_resolve() {
  case "${1:-auto}" in
    auto) for b in hc herdr tmux; do command -v "$b" >/dev/null 2>&1 && { printf '%s' "$b"; return 0; }; done
          echo "error: no backend found (install hc, herdr or tmux)" >&2; return 1 ;;
    *) printf '%s' "$1" ;;
  esac
}

CREW_BACKEND="$(crew_backend_resolve "${CREW_BACKEND:-auto}")" || { return 1 2>/dev/null || exit 1; }
CREW_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$CREW_BACKEND" in
  hc)    source "$CREW_LIB_DIR/backend-hc.sh" ;;
  herdr) source "$CREW_LIB_DIR/backend-herdr.sh" ;;
  tmux)  source "$CREW_LIB_DIR/backend-tmux.sh" ;;
  *) echo "error: unknown CREW_BACKEND '$CREW_BACKEND' (want auto|hc|herdr|tmux)" >&2; return 1 2>/dev/null || exit 1 ;;
esac
