#!/usr/bin/env bash
# test-scout.sh: crew-scout is read-only (Read/Glob/Grep, web only with --web), haiku by default, sonnet with --deep.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
S="$CREW_ROOT/bin/crew-scout"
unset CREW_SCOUT_MODEL CREW_SCOUT_BUDGET

D=$("$S" --dry "where is x defined?")
grep -qF -- "--model haiku" <<<"$D" || fail "default model not haiku"
grep -qF -- "--tools Read\,Glob\,Grep " <<<"$D" || fail "tools not read-only: $D"
grep -qF -- "--max-budget-usd 0.25" <<<"$D" || fail "budget"
grep -qF '15\ lines' <<<"$D" || fail "15-line rule"
grep -qF "where is x defined?" <<<"$D" || fail "question"
for bad in Web Edit Write Bash; do grep -qF "$bad" <<<"$D" && fail "$bad present without --web"; done
echo "ok: haiku, read-only tools, budget, 15-line rule"

D=$("$S" --dry --deep "q")
grep -qF -- "--model sonnet" <<<"$D" || fail "--deep not sonnet"
D=$("$S" --dry --deep --model opus "q")
grep -qF -- "--model opus" <<<"$D" || fail "--model should beat --deep"
D=$(CREW_SCOUT_MODEL=sonnet "$S" --dry "q"); grep -qF -- "--model sonnet" <<<"$D" || fail "env model"
echo "ok: --deep, --model, env"

D=$("$S" --dry --web "q")
grep -qF "WebSearch" <<<"$D" && grep -qF "WebFetch" <<<"$D" || fail "--web missing web tools"
for bad in Edit Write Bash; do grep -qF "$bad" <<<"$D" && fail "$bad present with --web"; done
echo "ok: web tools only with --web"

mkdir -p "$TMP/bin"; printf '#!/bin/sh\nprintf "%%s\\n" "$@" >"%s/args"\necho "foo.sh:3 defines it"\n' "$TMP" >"$TMP/bin/claude"; chmod +x "$TMP/bin/claude"
OUT=$(PATH="$TMP/bin:$PATH" "$S" "where is foo?")
[ "$OUT" = "foo.sh:3 defines it" ] || fail "answer: $OUT"
grep -qxF "where is foo?" "$TMP/args" || fail "question not passed"
for want in -p --no-session-persistence --strict-mcp-config haiku; do grep -qxF -- "$want" "$TMP/args" || fail "flag $want"; done
echo "ok: stub claude answer printed, question passed"
"$S" 2>/dev/null && fail "empty question accepted"
echo "all scout checks passed"
