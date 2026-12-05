#!/usr/bin/env bash
# test-state.sh — backlog append/status/get and wake-write round-trip
# against a scratch CREW_STATE_DIR. No framework, plain assert-and-exit.
set -euo pipefail
export CREW_NO_NOTIFY=1
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export CREW_STATE_DIR="$TMP/state"
source "$CREW_ROOT/lib/state.sh"

crew_backlog_append '{"id":"t1","slug":"demo","status":"in-flight"}'
[ "$(crew_backlog_list | jq 'length')" = "1" ] || { echo "FAIL: append didn't add entry" >&2; exit 1; }
echo "ok: backlog_append"

[ "$(crew_backlog_get_by_slug demo | jq -r .id)" = "t1" ] || { echo "FAIL: get_by_slug" >&2; exit 1; }
echo "ok: backlog_get_by_slug"

crew_backlog_set_status "t1" "done"
[ "$(crew_backlog_get t1 | jq -r .status)" = "done" ] || { echo "FAIL: set_status" >&2; exit 1; }
echo "ok: backlog_set_status"

crew_wake_write "t1" "signal" "test reason"
[ -f "$CREW_WAKE_DIR/t1.json" ] || { echo "FAIL: wake_write didn't create file" >&2; exit 1; }
[ "$(jq -r .class "$CREW_WAKE_DIR/t1.json")" = "signal" ] || { echo "FAIL: wake_write class" >&2; exit 1; }
echo "ok: wake_write"

echo "all state checks passed"
