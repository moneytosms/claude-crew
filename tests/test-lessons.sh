#!/usr/bin/env bash
# test-lessons.sh: crew-status hints at pruning lessons.md past 40 lines (briefs carry only the last 20), silent under it.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
cd "$TMP" && git init -q -b main repo && cd repo
git config user.email t@t; git config user.name t; echo x >a; git add a; git commit -qm a
export CREW_STATE_DIR="$PWD/.crew/state" CREW_NO_NOTIFY=1; mkdir -p "$CREW_STATE_DIR"
review() { "$CREW_ROOT/bin/crew-status" | sed -n '/== review ==/,$p'; }

for i in $(seq 1 41); do echo "- lesson $i"; done >.crew/lessons.md
ST=$(review)
grep -q 'lessons.md: 41 lines; briefs carry only the last 20. next: ' <<<"$ST" || fail "41 lines: $ST"
echo "ok: 41 lines -> hint"

for i in $(seq 1 10); do echo "- lesson $i"; done >.crew/lessons.md
grep -q 'lessons.md:' <<<"$(review)" && fail "10 lines hinted: $(review)"
echo "ok: 10 lines -> no hint"
echo "all lessons checks passed"
