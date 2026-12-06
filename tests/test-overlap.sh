#!/usr/bin/env bash
# test-overlap.sh: overlapping branches, live cards with cost, CI refusal in crew-land, usage.py pricing.
set -euo pipefail
export CREW_NO_NOTIFY=1
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
# stock macOS has no timeout(1)
command -v timeout >/dev/null || timeout() { perl -e 'alarm shift; exec @ARGV' "$@"; }
cd "$TMP" && git init -q -b main repo && cd repo
git config user.email t@t; git config user.name t
printf 'one\n' >f1; printf '1\n2\n3\n4\n5\n' >f2; git add . && git commit -qm init
br() { git checkout -qb "$1" main; eval "$2"; git commit -qam "$1"; git checkout -q main; }
br crew/a "printf 'A\n' >f1"
br crew/b "printf 'B\n' >f1"
br crew/c "sed -i.bak 1s/1/C/ f2 && rm f2.bak"
br crew/d "sed -i.bak 5s/5/D/ f2 && rm f2.bak"
mkdir -p .crew/state/tasks/4-d
row() { printf '{"id":"%s","slug":"%s","status":"%s","branch":"crew/%s","worktree_path":"/nonexistent/%s","delivery_mode":"direct-pr","model":"haiku","task":"x","updated_at":"2026-12-05T10:00:00Z"}' "$1" "$2" "$3" "$2" "$2"; }
echo "[$(row 1-a a review),$(row 2-b b in-flight),$(row 3-c c in-flight),$(row 4-d d in-flight)]" >.crew/state/backlog.json
export CREW_STATE_DIR="$PWD/.crew/state"
source "$CREW_ROOT/lib/state.sh"; source "$CREW_ROOT/lib/worktree.sh"; source "$CREW_ROOT/lib/overlap.sh"
OV=$(crew_overlaps)
printf '%s\n' "$OV" | grep -qx "a	b	f1	conflict" || fail "a/b conflict not found: $OV"
printf '%s\n' "$OV" | grep -qx "c	d	f2	overlap" || fail "c/d overlap not found: $OV"
[ "$(printf '%s\n' "$OV" | wc -l | tr -d ' ')" = 2 ] || fail "unexpected pairs: $OV"
[ -z "$(crew_overlaps a | grep -v '^a	b')" ] || fail "slug filter"
echo "ok: conflict and overlap pairs"

# live card + cost on the board
echo '{"line":"editing f2","cost":0.4321,"tokens":1000}' >.crew/state/tasks/4-d/live.json
mkdir -p .crew/state/tasks/1-a; echo '[]' >.crew/state/tasks/1-a/ci.json
echo '{"outcome":"DONE","model":"haiku","cost_usd":1.5}' >.crew/state/log.jsonl
"$CREW_ROOT/bin/crew-board" --tracker none >/dev/null
H=.crew/board.html
grep -q 'editing f2' $H && grep -q '\$0.43' $H || fail "live line/cost missing"
grep -q 'CONFLICTS with b' $H || fail "conflict not on card"
grep -q '≈\$1.93 API-equiv' $H || fail "header total missing"
echo "ok: board live card, cost, conflict"

# crew-land refuses an open PR with failing checks, and keeps everything
git init -q --bare ../origin.git && git remote add origin ../origin.git
mkdir -p "$TMP/bin"
cat >"$TMP/bin/gh" <<'S'
#!/usr/bin/env bash
case "$1 $2" in
  "pr view") echo OPEN ;;
  "pr checks") echo fail ;;
  *) exit 1 ;;
esac
S
chmod +x "$TMP/bin/gh"
if PATH="$TMP/bin:$PATH" "$CREW_ROOT/bin/crew-land" a 2>"$TMP/err"; then fail "land should refuse on red CI"; fi
grep -q 'CI is failing' "$TMP/err" || fail "wrong refusal: $(cat "$TMP/err")"
grep -q 'note: b also changes f1 (conflict)' "$TMP/err" || fail "no overlap note"
[ "$(jq -r '.[0].status' .crew/state/backlog.json)" = review ] || fail "status changed on refusal"
git rev-parse -q --verify crew/a >/dev/null || fail "branch removed"
echo "ok: crew-land refuses red CI, notes overlap"

# usage.py prices cache reads separately
printf '%s\n' '{"message":{"usage":{"input_tokens":1000000,"output_tokens":1000000,"cache_read_input_tokens":1000000,"cache_creation_input_tokens":0}}}' >"$TMP/t.jsonl"
C=$(python3 "$CREW_ROOT/lib/usage.py" "$TMP/t.jsonl" claude-haiku-5-5 "$CREW_ROOT/templates/dispatch.json" | jq .cost)
[ "$C" = 0.61 ] || fail "haiku cost $C, want 0.61"
echo "ok: usage.py cost"

# crew-watch stops a worker that goes over budget_usd, keeps its worktree, reports FAILED
W="$TMP/wt"; mkdir -p "$W"
export CLAUDE_CONFIG_DIR="$TMP/cfg"; P="$CLAUDE_CONFIG_DIR/projects/$(printf '%s' "$W" | sed 's/[^A-Za-z0-9]/-/g')"; mkdir -p "$P"
cp "$TMP/t.jsonl" "$P/s.jsonl"
jq '.budget_usd = 0.5' "$CREW_ROOT/templates/dispatch.json" >.crew/dispatch.json
printf '[{"id":"9-z","slug":"runaway","status":"in-flight","backend":"tmux","target":"crew:runaway","worktree_path":"%s","model":"haiku","label":"x"}]' "$W" >.crew/state/backlog.json
rm -f .crew/state/log.jsonl
cat >"$TMP/bin/tmux" <<S
#!/usr/bin/env bash
case "\$1" in
  list-windows) echo runaway ;;
  display-message) echo claude ;;
  capture-pane) echo "looping on the same test" ;;
  kill-window) touch "$TMP/killed" ;;
esac
S
chmod +x "$TMP/bin/tmux"
PATH="$TMP/bin:$PATH" CREW_POLL_INTERVAL=1 timeout 30 "$CREW_ROOT/bin/crew-watch" 2>/dev/null || fail "watcher did not exit"
[ -f "$TMP/killed" ] || fail "worker not killed"
[ "$(jq -r '.[0].status' .crew/state/backlog.json)" = failed ] || fail "status not failed"
grep -q '"outcome":"FAILED".*over budget' .crew/state/log.jsonl || fail "no FAILED log"
grep -q 'over budget' .crew/state/wake-queue/9-z.json || fail "no wake event"
[ -d "$W" ] || fail "worktree removed"
echo "ok: budget stop"
echo "all overlap checks passed"
