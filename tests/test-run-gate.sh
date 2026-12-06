#!/usr/bin/env bash
# test-run-gate.sh: crew-run refuses at max_parallel, past the usage pause, or on a ticket below the bar; --force skips them. The brief states the test-first loop.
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

# ticket bar: local ticket files and GitHub issues need Behavior, Files, Tests; size l needs "Why not split"
rm -f .claude/state/usage.json; echo '[]' >"$CREW_STATE_DIR/backlog.json"
mkdir -p t; printf '# x\n## Acceptance criteria\n- y\n' >t/vague.md
OUT=$("$CREW_ROOT/bin/crew-run" v "do t/vague.md" --backend none 2>&1 || true)
grep -q 'ticket t/vague.md lacks: Files, Tests first. Add them (template: .*templates/ticket.md)' <<<"$OUT" || fail "vague ticket: $OUT"
cp "$CREW_ROOT/templates/ticket.md" t/full.md
OUT=$("$CREW_ROOT/bin/crew-run" f "do t/full.md" --backend none 2>&1 || true)
grep -q 'lacks' <<<"$OUT" && fail "full ticket refused: $OUT"
grep -q 'lacks: Why not split' <<<"$("$CREW_ROOT/bin/crew-run" b "do t/full.md" --size l --backend none 2>&1 || true)" || fail "size l with only the template comment"
printf 'Why not split: one migration\n' >>t/full.md
grep -q 'lacks' <<<"$("$CREW_ROOT/bin/crew-run" b "do t/full.md" --size l --backend none 2>&1 || true)" && fail "size l with a reason refused"
grep -q 'lacks' <<<"$("$CREW_ROOT/bin/crew-run" v "do t/vague.md" --backend none --force 2>&1 || true)" && fail "--force did not skip the ticket bar"
grep -q 'lacks' <<<"$("$CREW_ROOT/bin/crew-run" p "plain task" --backend none 2>&1 || true)" && fail "plain task checked"
# GitHub issues: gh stub prints $GH_BODY, or fails when it is unset
mkdir -p "$TMP/bin"; printf '#!/bin/sh\n[ "$1 $2" = "issue view" ] && [ -n "${GH_BODY+x}" ] || exit 1\nprintf "%%s\\n" "$GH_BODY"\n' >"$TMP/bin/gh"; chmod +x "$TMP/bin/gh"
gi() { PATH="$TMP/bin:$PATH" "$CREW_ROOT/bin/crew-run" "$@" --backend none 2>&1 || true; }
OUT=$(GH_BODY=$(cat t/vague.md) gi i "do #12")
grep -q 'ticket #12 lacks: Files, Tests first. Add them (template: .*templates/ticket.md)' <<<"$OUT" || fail "vague issue: $OUT"
OUT=$(GH_BODY=$(cat t/vague.md) gi i "do https://github.com/o/r/issues/7")
grep -q 'ticket https://github.com/o/r/issues/7 lacks: Files' <<<"$OUT" || fail "vague issue url: $OUT"
OUT=$(GH_BODY=$(cat t/full.md) gi i "do #12")
grep -q 'lacks' <<<"$OUT" && fail "full issue refused: $OUT"
OUT=$(gi i "do #12")
grep -q 'crew-run: could not read #12 (gh); ticket bar not checked' <<<"$OUT" || fail "gh failure not warned: $OUT"
grep -q 'lacks' <<<"$OUT" && fail "gh failure refused: $OUT"
grep -q 'lacks' <<<"$(GH_BODY=$(cat t/vague.md) gi i "do #12" --force)" && fail "--force did not skip the issue bar"
echo "ok: ticket bar"

# brief: tests first, batched (stub tmux backend)
mkdir -p "$TMP/bin"; printf '#!/bin/sh\nexit 0\n' >"$TMP/bin/tmux"; cp "$TMP/bin/tmux" "$TMP/bin/gh"; chmod +x "$TMP/bin/"*
PATH="$TMP/bin:$PATH" "$CREW_ROOT/bin/crew-run" br "plain task" --backend tmux --delivery local-only >/dev/null 2>&1 || fail "stub launch failed"
B=$(cat "$CREW_STATE_DIR"/tasks/*-br/brief.md)
for want in 'tests first, tests batched' 'they must fail. Commit them' 'Do not run tests after each edit' 'run `.*crew-check` once' 'Expect `GUARD: PASS`'; do
  grep -q "$want" <<<"$B" || fail "brief missing '$want'"
done
echo "ok: brief states the test-first, batched loop"
echo "all run-gate checks passed"
