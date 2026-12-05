#!/usr/bin/env bash
# worktree.sh — git worktree isolation helpers.
# Sourced by bin/crew-run, crew-land, crew-status.

crew_repo_root() {
  git rev-parse --show-toplevel 2>/dev/null
}

# assert_main_checkout: refuse if run from inside a worktree crew itself
# created (prevents nested spawn from a worker session).
crew_assert_main_checkout() {
  local root git_common
  root=$(crew_repo_root) || { echo "error: not inside a git repo" >&2; return 1; }
  git_common=$(git rev-parse --git-common-dir 2>/dev/null)
  git_common=$(cd "$root" && cd "$(dirname "$git_common")" && pwd)/$(basename "$git_common")
  # In a linked worktree, --git-dir != --git-common-dir. In the main
  # checkout, they're the same.
  local git_dir
  git_dir=$(git rev-parse --git-dir 2>/dev/null)
  git_dir=$(cd "$root" && cd "$(dirname "$git_dir")" 2>/dev/null && pwd)/$(basename "$git_dir")
  [ "$git_dir" = "$git_common" ] || {
    echo "error: refusing to run from inside a crew worktree (nested spawn)" >&2
    return 1
  }
}

# assert_isolated_worktree <path>: confirm <path> is a real linked worktree,
# distinct from the main checkout, per `git worktree list --porcelain`.
crew_assert_isolated_worktree() {
  local path=$1 root main_wt
  root=$(crew_repo_root) || return 1
  main_wt=$(git worktree list --porcelain | awk '/^worktree /{print $2; exit}')
  [ -n "$main_wt" ] || { echo "error: could not determine main worktree" >&2; return 1; }
  path=$(cd "$path" 2>/dev/null && pwd -P) || { echo "error: no such dir: $1" >&2; return 1; }
  main_wt=$(cd "$main_wt" 2>/dev/null && pwd -P)
  [ "$path" != "$main_wt" ] || {
    echo "error: target is the main checkout, not an isolated worktree" >&2
    return 1
  }
  # collect first: grep -q exits on the first match, and under pipefail the SIGPIPE'd loop fails the check
  local all
  all=$(git worktree list --porcelain | awk '/^worktree /{print substr($0, 10)}' | while IFS= read -r w; do
    (cd "$w" 2>/dev/null && pwd -P)
  done)
  grep -qxF "$path" <<<"$all" || {
    echo "error: '$path' is not a registered git worktree" >&2
    return 1
  }
}

# create <slug> <branch> -> prints absolute worktree path on stdout
crew_worktree_create() {
  local slug=$1 branch=$2 root wt_root path
  root=$(crew_repo_root) || return 1
  # inside the project (gitignored .crew/): the folder trust Claude Code asks for covers subfolders
  wt_root="${CREW_WORKTREE_ROOT:-$root/.crew/worktrees}"
  mkdir -p "$wt_root"
  path="$wt_root/$slug"
  [ -e "$path" ] && { echo "error: worktree path already exists: $path" >&2; return 1; }
  git -C "$root" worktree add "$path" -b "$branch" >&2 || return 1
  crew_assert_isolated_worktree "$path" || return 1
  printf '%s' "$path"
}

# dirty <path> -> exit 0 if uncommitted changes present
crew_worktree_dirty() {
  [ -n "$(git -C "$1" status --porcelain 2>/dev/null)" ]
}

# landed <path> <branch> <target-branch> -> exit 0 if branch is merged into
# target, or has an open/merged PR (gh).
crew_worktree_landed() {
  local path=$1 branch=$2 target=${3:-main} state
  if git -C "$path" merge-base --is-ancestor "$branch" "$target" 2>/dev/null; then
    return 0
  fi
  state=$(gh pr view "$branch" --json state --jq .state 2>/dev/null)
  [ "$state" = "MERGED" ] || [ "$state" = "OPEN" ]
}

# remove <path> <branch> [--force]
crew_worktree_remove() {
  local path=$1 branch=$2 force=${3:-}
  local root
  root=$(crew_repo_root) || return 1
  git -C "$root" worktree remove "$path" ${force:+--force} || return 1
  git -C "$root" branch -d "$branch" 2>/dev/null || [ -z "$force" ] || git -C "$root" branch -D "$branch"
  return 0
}
