---
description: Gate (lint, build, test), commit, push and open a PR. Stops at the first failure.
---

# /crew:ship

Gate, commit, push, open a PR. Stops at the first failure.

## Steps

1. Refuse on `main`/`master` (`git branch --show-current`).
2. Run lint, build, test from CLAUDE.md `## Stack`, in that order. Skip a step whose command is unset and say so. On failure print the failed command and the relevant error lines, then stop. Do not fix.
3. Run `/crew:commit` (stages, commits, pushes).
4. If the branch has no commits ahead of the default branch, stop and say so.
5. Read `git log <default>..HEAD --oneline` and `git diff <default>..HEAD`, then `gh pr create --title "<imperative, max 72 chars>" --body "<What / Why / Testing / Notes>"`. No squash or rebase. Issue numbers only if a ticket is linked.
6. Print the PR URL.
