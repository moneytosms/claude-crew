#!/usr/bin/env bash
# test-worktree-isolation.sh — asserts crew_assert_main_checkout / _isolated_worktree
# behave correctly, in a disposable scratch repo. No framework, plain assert-and-exit.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$CREW_ROOT/lib/worktree.sh"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

git init -q "$TMP/main"
cd "$TMP/main"
git config user.email t@t.local
git config user.name t
echo x >f.txt && git add f.txt && git commit -qm init

# main checkout: assert_main_checkout must PASS
if ! crew_assert_main_checkout; then
  echo "FAIL: assert_main_checkout rejected the real main checkout" >&2
  exit 1
fi
echo "ok: assert_main_checkout passes in main checkout"

# create a worktree; assert_isolated_worktree must PASS on it, FAIL on main
git worktree add -q "$TMP/wt1" -b crew/wt1
if ! crew_assert_isolated_worktree "$TMP/wt1"; then
  echo "FAIL: assert_isolated_worktree rejected a real worktree" >&2
  exit 1
fi
echo "ok: assert_isolated_worktree passes on a real worktree"

# many worktrees, target listed early: must still pass (grep -q + pipefail SIGPIPE regression)
for i in 2 3 4 5 6; do git worktree add -q "$TMP/wt$i" -b crew/wt$i; done
for i in 1 2 6; do crew_assert_isolated_worktree "$TMP/wt$i" || { echo "FAIL: wt$i rejected among many worktrees" >&2; exit 1; }; done
echo "ok: assert_isolated_worktree passes among many worktrees"

if crew_assert_isolated_worktree "$TMP/main" 2>/dev/null; then
  echo "FAIL: assert_isolated_worktree accepted the main checkout" >&2
  exit 1
fi
echo "ok: assert_isolated_worktree refuses the main checkout"

# from inside the worktree, assert_main_checkout must FAIL (nested-spawn guard)
cd "$TMP/wt1"
if crew_assert_main_checkout 2>/dev/null; then
  echo "FAIL: assert_main_checkout accepted a linked worktree" >&2
  exit 1
fi
echo "ok: assert_main_checkout refuses from inside a worktree"

echo "all worktree isolation checks passed"
