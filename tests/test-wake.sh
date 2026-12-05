#!/usr/bin/env bash
# test-wake.sh: crew_wake_classify transitions (blocked, dead debounce, progress, stale).
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$CREW_ROOT/lib/wake.sh"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
git init -q "$TMP/wt"; git -C "$TMP/wt" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
eq() { [ "$1" = "$2" ] || { echo "FAIL: $3: got '$1'" >&2; exit 1; }; echo "ok: $3"; }
c() { crew_wake_classify "$TMP" "$1" "$2" "$TMP/wt"; }

eq "$(c blocked x)" "signal waiting on a permission prompt or question; open its tab" "blocked -> signal"
eq "$(c dead x)" "check" "first dead poll -> check"
eq "$(c dead x)" "signal worker exited (state=dead) without an outcome" "second dead poll -> signal"
eq "$(c alive screen1)" "heartbeat" "new screen -> heartbeat"
eq "$(c dead x)" "check" "alive resets dead debounce"
eq "$(c alive screen1)" "check" "unchanged -> check"
echo $(( $(date +%s) - 1000 )) >"$TMP/.last_change"
case "$(c alive screen1)" in stale*) echo "ok: unchanged past timeout -> stale" ;; *) echo "FAIL: stale" >&2; exit 1 ;; esac
echo "all wake checks passed"
