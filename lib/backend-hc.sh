#!/usr/bin/env bash
# backend-hc.sh: herdr-core adapter (`hc`, the runtime under Herdr.app). Requires hc + jq.
# Target format: the hc terminal address (e.g. "t7").
#
# Workers land on the hc session the app shows (HC_SESSION, else "default") and carry
# herdr.space/herdr.tab labels, which is what makes the app project them into its window.
# Pattern from firstmate bin/backends/hc.sh. Verified against hc 0.1.23 (run/get/read/kill/rm).
# Native Windows (Git Bash): hc.exe wants C:\ paths, so --cwd goes through cygpath; programs run as argv, no shell.

CREW_HC_SPACE="${CREW_HC_SPACE:-crew-$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")}"

crew_hc() { hc "$1" --json "${@:2}"; }  # --json before any program argv

crew_backend_container_ensure() {
  command -v hc >/dev/null 2>&1 || { echo "error: hc not found (https://herdr.dev/core)" >&2; return 1; }
  command -v jq >/dev/null 2>&1 || { echo "error: jq not found (required for hc backend)" >&2; return 1; }
}

# crew_backend_create_task <label> <cwd> [program args...] -> prints terminal address
# With a program, hc runs it directly (and tracks its idle/working/blocked status); without, a login shell.
crew_backend_create_task() {
  local label=$1 cwd=$2 out address; shift 2
  command -v cygpath >/dev/null 2>&1 && cwd=$(cygpath -w "$cwd")
  crew_backend_container_ensure || return 1
  out=$(crew_hc run --bg --no-parent --outlive-parent --no-notify --cwd "$cwd" \
    --label "crew.task=$label" --label "herdr.space=$CREW_HC_SPACE" --label "herdr.tab=$label" ${1:+-- "$@"} 2>&1) \
    || { echo "error: hc run failed for $label: $out" >&2; return 1; }
  address=$(printf '%s' "$out" | jq -r '.address // empty' 2>/dev/null)
  [ -n "$address" ] || { echo "error: hc run returned no address for $label: $out" >&2; return 1; }
  printf '%s' "$address"
}

# hc send pastes and presses Enter in one call; it waits for a person's draft and refuses a blocked program.
crew_backend_send_text_line() { crew_hc send "$1" "$2" >/dev/null 2>&1; }
crew_backend_send_text_submit() { crew_hc send "$1" "$2" >/dev/null 2>&1; }

crew_backend_capture() {
  local lines=${2:-200}
  case "$lines" in ''|*[!0-9]*) lines=200 ;; esac
  hc read "$1" --lines "$lines" 2>/dev/null | tail -n "$lines"
}

# alive while the foreground program is not a bare shell; blocked when hc says the agent waits on a prompt.
crew_backend_agent_state() {
  local out state fg
  out=$(crew_hc get "$1" 2>/dev/null) || { printf 'missing'; return 0; }
  state=$(printf '%s' "$out" | jq -r '.state // empty' 2>/dev/null)
  case "$state" in
    finished) printf 'dead'; return 0 ;;
    live) ;;
    *) printf 'unreadable'; return 0 ;;
  esac
  [ "$(printf '%s' "$out" | jq -r '.status | if type == "object" then .state else . end // empty' 2>/dev/null)" = "blocked" ] && { printf 'blocked'; return 0; }
  fg=$(printf '%s' "$out" | jq -r '.foreground.argv[0] // empty' 2>/dev/null)
  case "${fg##*/}" in
    ''|bash|zsh|sh|fish|-bash|-zsh|-sh) printf 'dead' ;;
    *) printf 'alive' ;;
  esac
}

crew_backend_kill() {
  crew_hc kill "$1" >/dev/null 2>&1
  crew_hc rm "$1" >/dev/null 2>&1
}
