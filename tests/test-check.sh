#!/usr/bin/env bash
# test-check.sh: crew-check CHECKS / GUARD / RISK on a fixture repo, and that GUARD leaves the worktree exactly as it was.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
CHECK="$CREW_ROOT/bin/crew-check"
cd "$TMP" && git init -q -b main repo && cd repo
git config user.email t@t; git config user.name t
cat >CLAUDE.md <<'M'
## Stack
- **Lint:** `bash -n add.sh`
- **Build:** none
- **Test:** `for t in tests/*.sh; do bash "$t" || exit 1; done`
M
mkdir tests
printf 'add() { echo $(($1 + $2)); }\n' >add.sh
printf 'old\n' >old.txt
printf '. ./add.sh; [ "$(add 1 2)" = 3 ]\n' >tests/test_add.sh
git add . && git commit -qm init

# a worktree off main, like a crew worker's
wt() { git worktree add -q "$TMP/$1" -b "crew/$1" main; cd "$TMP/$1"; }
snap() { git status --porcelain; find . -path ./.git -prune -o -type f -print | sort | xargs cksum; }

# 1. good change: new file + deleted file + new test that fails without it
wt good
printf 'mul() { echo $(($1 * $2)); }\n' >mul.sh; git rm -q old.txt
printf '. ./mul.sh; [ "$(mul 2 3)" = 6 ]\n' >tests/test_mul.sh
git add . && git commit -qm mul
BEFORE=$(snap)
OUT=$("$CHECK") || fail "good change exited nonzero: $OUT"
grep -qx 'lint: PASS (bash -n add.sh)' <<<"$OUT" || fail "lint line: $OUT"
grep -q '^build: SKIPPED' <<<"$OUT" || fail "build skip: $OUT"
grep -qx 'CHECKS: PASS' <<<"$OUT" || fail "checks pass: $OUT"
grep -q '^GUARD: PASS (1 changed test' <<<"$OUT" || fail "guard pass: $OUT"
grep -q '^RISK: low' <<<"$OUT" || fail "risk low: $OUT"
[ "$(snap)" = "$BEFORE" ] || fail "GUARD did not restore the worktree exactly"
echo "ok: checks pass, GUARD PASS, worktree restored exactly"
grep -q '^(cached' <<<"$OUT" && fail "first run was cached"
OUT2=$("$CHECK"); grep -q '^(cached result' <<<"$OUT2" || fail "second run not cached: $OUT2"
[ "$(grep -v '^(cached' <<<"$OUT2")" = "$OUT" ] || fail "cached output differs"
grep -q '^(cached' <<<"$("$CHECK" --fresh)" && fail "--fresh used the cache"
[ "$(snap)" = "$BEFORE" ] || fail "cache file landed in the worktree"
echo "ok: result cached per commit, --fresh reruns"

# 2. weak: a test that passes with or without the change
cd "$TMP/repo"; wt weak
printf '# faster\nadd() { echo $(($1 + $2)); }\n' >add.sh
printf '. ./add.sh; [ "$(add 2 2)" = 4 ]\n' >tests/test_add2.sh
git add . && git commit -qm weak
OUT=$("$CHECK"); grep -q '^GUARD: WEAK' <<<"$OUT" || fail "guard weak: $OUT"
echo "ok: GUARD WEAK"

# 3. no tests changed; dirty tree skips GUARD
printf 'add() { echo $(($1+$2)); }\n' >add.sh; git commit -qam src-only
OUT=$("$CHECK" --base HEAD~1); grep -q '^GUARD: NONE (no test files' <<<"$OUT" || fail "guard none: $OUT"
printf 'true\n' >tests/test_wip.sh
OUT=$("$CHECK"); grep -q '^GUARD: SKIPPED (uncommitted' <<<"$OUT" || fail "guard dirty: $OUT"
rm tests/test_wip.sh
echo "ok: GUARD NONE, dirty tree skipped"

# 4. failing test: exit 1, failing tail, next step
cd "$TMP/repo"; wt broken
printf 'add() { echo 0; }\n' >add.sh; git commit -qam broken
if OUT=$("$CHECK"); then fail "failing test exited 0"; fi
grep -qx 'CHECKS: FAIL: test' <<<"$OUT" || fail "checks fail: $OUT"
grep -q '^GUARD: NONE' <<<"$OUT" || fail "guard on failing branch: $OUT"
grep -q '^next: fix test' <<<"$OUT" || fail "next step: $OUT"
echo "ok: failing test exits 1 with a next step"

# 5. risk rules
cd "$TMP/repo"; wt risky
mkdir -p .github; echo x >.github/ci.yml; echo '{}' >package.json; echo more >>CLAUDE.md
git rm -q tests/test_add.sh
mkdir -p tests; printf 'it.skip("later", () => {})\n' >tests/x.test.js
seq 1 400 >big.txt
git add . && git commit -qm risky
OUT=$("$CHECK" || true); R=$(grep '^RISK:' <<<"$OUT")
for want in 'RISK: high' 'lines changed (>300)' 'dependencies: package.json' 'CI: .github/ci.yml' 'agent instructions: CLAUDE.md' 'deleted tests: tests/test_add.sh' '1 skipped-test marker'; do
  grep -qF "$want" <<<"$R" || fail "risk missing '$want': $R"
done
echo "ok: RISK rules"

# 6. crew-land runs crew-check: refuses a failing worktree and keeps everything; --ignore-checks gets past it
cd "$TMP/repo"; export CREW_STATE_DIR="$PWD/.crew/state" CREW_NO_NOTIFY=1; mkdir -p "$CREW_STATE_DIR"
printf '[{"id":"1-broken","slug":"broken","status":"review","branch":"crew/broken","worktree_path":"%s","delivery_mode":"local-only","backend":"tmux","target":"x"}]' "$TMP/broken" >"$CREW_STATE_DIR/backlog.json"
if "$CREW_ROOT/bin/crew-land" broken --merge 2>"$TMP/err"; then fail "land should refuse failing checks"; fi
grep -q 'refused: checks fail' "$TMP/err" || fail "wrong refusal: $(cat "$TMP/err")"
[ "$(jq -r '.[0].status' "$CREW_STATE_DIR/backlog.json")" = review ] && [ -d "$TMP/broken" ] || fail "state changed on refusal"
"$CREW_ROOT/bin/crew-land" broken --ignore-checks 2>"$TMP/err" && fail "should still refuse" || grep -q 'rerun with --merge' "$TMP/err" || fail "--ignore-checks: $(cat "$TMP/err")"
echo "ok: crew-land refuses failing checks, --ignore-checks overrides"
grep -q 'note: no review recorded for broken' "$TMP/err" || fail "no review note: $(cat "$TMP/err")"
"$CREW_ROOT/bin/crew-land" broken --ignore-checks --reviewed 2>"$TMP/err" || true
grep -q 'no review recorded' "$TMP/err" && fail "--reviewed still warned"
echo "ok: crew-land notes a missing review, --reviewed silences it"

# 7. --flawed: logs, appends the lesson, next command crew-send then escalate; crew-status counts it
jq '.[0].model = "haiku"' "$CREW_STATE_DIR/backlog.json" >"$TMP/b" && mv "$TMP/b" "$CREW_STATE_DIR/backlog.json"
OUT=$("$CREW_ROOT/bin/crew-land" --flawed broken "add() must add" "test: add 1 2 = 3")
grep -q 'next: crew-send broken' <<<"$OUT" || fail "first flawed: $OUT"
grep -qx -- '- add() must add | check: test: add 1 2 = 3' .crew/lessons.md || fail "lesson: $(cat .crew/lessons.md)"
OUT=$("$CREW_ROOT/bin/crew-land" --flawed broken "still wrong")
grep -q 'next: crew-run --escalate broken' <<<"$OUT" || fail "second flawed: $OUT"
[ "$(jq -r '.[0].status' "$CREW_STATE_DIR/backlog.json")" = review ] || fail "--flawed changed status"
printf '{"event":"landed","id":"2-x","model":"haiku","flawed":0}\n' >>"$CREW_STATE_DIR/log.jsonl"
ST=$("$CREW_ROOT/bin/crew-status" | sed -n '/== review ==/,$p')
grep -q 'haiku *landed 1 *first-pass 1/1 *FLAWED reviews 2' <<<"$ST" || fail "review stats: $ST"
grep -q 'lessons proposing a check: 1' <<<"$ST" || fail "check count: $ST"
echo "ok: --flawed and review stats"

# 7b. a worker with no API call minutes after it started is flagged as maybe stuck
jq '.[0].status="in-flight" | .[0].updated_at="2020-01-01T00:00:00Z"' "$CREW_STATE_DIR/backlog.json" >"$TMP/b" && mv "$TMP/b" "$CREW_STATE_DIR/backlog.json"
ST=$("$CREW_ROOT/bin/crew-status"); grep -q '== maybe stuck ==' <<<"$ST" && grep -q 'broken: no API call in .*trust or external-imports' <<<"$ST" || fail "stuck hint: $ST"
jq '.[0].status="review"' "$CREW_STATE_DIR/backlog.json" >"$TMP/b" && mv "$TMP/b" "$CREW_STATE_DIR/backlog.json"
grep -q 'maybe stuck' <<<"$("$CREW_ROOT/bin/crew-status")" && fail "stuck hint on a task in review"
echo "ok: maybe-stuck hint"

# 8. no Stack: everything skipped, exit 0
cd "$TMP"; git init -q -b main bare-stack; cd bare-stack; git config user.email t@t; git config user.name t
echo x >a; git add a; git commit -qm a
OUT=$("$CHECK") || fail "no stack exited nonzero"
grep -q '^CHECKS: SKIPPED' <<<"$OUT" || fail "skipped: $OUT"
echo "ok: no Stack -> SKIPPED"
echo "all check checks passed"
