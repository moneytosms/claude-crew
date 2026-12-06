#!/usr/bin/env bash
# test-run-gate.sh: crew-run refuses a new task at max_parallel live workers or past the usage pause, --force skips both.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
cd "$TMP" && git init -q -b main repo && cd repo
git config user.email t@t; git config user.name t; echo x >a; git add a; git commit -qm a
export CREW_STATE_DIR="$PWD/.crew/state" CREW_NO_NOTIFY=1; mkdir -p "$CREW_STATE_DIR" .claude/state
run() { "$CREW_ROOT/bin/crew-run" new "do it" --backend none 2>&1 || true; }

row() { printf '{"id":"%s","slug":"%s","status":"%s"}' "$1" "$1" "$2"; }
echo '{"max_parallel": 2}' >.crew/dispatch.json
echo "[$(row a in-flight),$(row b blocked),$(row c review)]" >"$CREW_STATE_DIR/backlog.json"
grep -q '2 workers already live (max_parallel 2' <<<"$(run)" || fail "max_parallel: $(run)"
echo "[$(row a in-flight),$(row c review)]" >"$CREW_STATE_DIR/backlog.json"
grep -q 'already live' <<<"$(run)" && fail "review counted as live"
echo "ok: max_parallel counts in-flight and blocked"

FUT=$(( $(date +%s) + 3600 ))
echo "{\"five_hour\":{\"used_percentage\":91,\"resets_at\":$FUT},\"seven_day\":{\"used_percentage\":40,\"resets_at\":$FUT}}" >.claude/state/usage.json
grep -q 'usage: five_hour window at 91%' <<<"$(run)" || fail "5h pause: $(run)"
echo '{"five_hour":{"used_percentage":91,"resets_at":1}}' >.claude/state/usage.json
grep -q 'usage:' <<<"$(run)" && fail "stale window counted"
echo "{\"seven_day\":{\"used_percentage\":96,\"resets_at\":$FUT}}" >.claude/state/usage.json
grep -q 'seven_day window at 96%' <<<"$(run)" || fail "7d pause: $(run)"
echo "ok: usage pause, stale window ignored"

OUT=$("$CREW_ROOT/bin/crew-run" new "do it" --backend none --force 2>&1 || true)
grep -qE 'usage:|already live' <<<"$OUT" && fail "--force did not skip the gate: $OUT"
echo "ok: --force"
echo "all run-gate checks passed"
