#!/usr/bin/env bash
# test-offload.sh: secret refusal, truncation hint and logging, with a stub agy (no network).
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin"; printf '#!/bin/sh\npython3 -c "print(\\"x\\" * 5000)"\n' >"$TMP/bin/agy"; chmod +x "$TMP/bin/agy"
export PATH="$TMP/bin:$PATH"
cd "$TMP" && git init -q
if "$CREW_ROOT/bin/crew-offload" agy "why does api_key=abcd1234efgh fail" 2>/dev/null; then echo "FAIL: secret not refused" >&2; exit 1; fi
echo "ok: secret-looking question refused"
OUT=$("$CREW_ROOT/bin/crew-offload" agy "summarize the repo")
grep -q 'showing 4000/5001 chars' <<<"$OUT" || { echo "FAIL: truncation hint: $(tail -2 <<<"$OUT")" >&2; exit 1; }
echo "ok: long answer truncated with hint"
[ "$(tail -1 .crew/state/log.jsonl | jq -r .event)" = offload ] || { echo "FAIL: not logged" >&2; exit 1; }
echo "ok: offload logged"
# codex stub: must get read-only sandbox and write the answer to -o
cat >"$TMP/bin/codex" <<'S'
#!/bin/sh
case " $* " in *" --sandbox read-only "*) ;; *) echo "not read-only" >&2; exit 3 ;; esac
# real codex waits on an open non-tty stdin; crew must pass /dev/null
perl -e 'alarm 2; exec @ARGV' cat >/dev/null || { echo "stdin left open" >&2; exit 4; }
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && { echo "codex says hi" >"$2"; }; shift; done
S
chmod +x "$TMP/bin/codex"
OUT=$("$CREW_ROOT/bin/crew-offload" codex "hello"); grep -q 'codex says hi' <<<"$OUT" || { echo "FAIL: codex answer" >&2; exit 1; }
echo "ok: codex runs read-only and returns its last message"
echo "all offload checks passed"
