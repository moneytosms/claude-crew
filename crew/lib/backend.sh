#!/usr/bin/env bash
# backend.sh — dispatch to the selected backend adapter.
# Every crew_backend_* function below is implemented by exactly one of
# backend-tmux.sh / backend-herdr.sh, sourced here based on $CREW_BACKEND.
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

CREW_BACKEND="${CREW_BACKEND:-herdr}"
CREW_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

case "$CREW_BACKEND" in
  herdr) source "$CREW_LIB_DIR/backend-herdr.sh" ;;
  tmux)  source "$CREW_LIB_DIR/backend-tmux.sh" ;;
  *) echo "error: unknown CREW_BACKEND '$CREW_BACKEND' (want tmux|herdr)" >&2; return 1 2>/dev/null || exit 1 ;;
esac
