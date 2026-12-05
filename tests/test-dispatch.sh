#!/usr/bin/env bash
# test-dispatch.sh: routing rules and escalation ladder from templates/dispatch.json.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
export CREW_STATE_DIR="$TMP/.crew/state"
source "$CREW_ROOT/lib/dispatch.sh"
eq() { [ "$1" = "$2" ] || { echo "FAIL: $3: got '$1' want '$2'" >&2; exit 1; }; echo "ok: $3"; }

eq "$(crew_dispatch s '')" "haiku medium" "small ticket -> haiku"
eq "$(crew_dispatch m bug)" "haiku medium" "unmatched label -> default"
eq "$(crew_dispatch l '')" "sonnet medium" "large ticket -> sonnet"
eq "$(crew_dispatch s spec)" "opus high" "spec label -> opus"
eq "$(crew_dispatch_next haiku)" "sonnet" "ladder haiku -> sonnet"
eq "$(crew_dispatch_next opus)" "" "ladder top -> nothing"
eq "$(crew_dispatch_get permission_mode x)" "auto" "permission mode default"

mkdir -p "$TMP/.crew"; echo '{"default":{"model":"sonnet","effort":"low"},"rules":[],"ladder":["sonnet","opus"]}' >"$TMP/.crew/dispatch.json"
eq "$(crew_dispatch s '')" "sonnet low" "project override wins"
echo "all dispatch checks passed"
