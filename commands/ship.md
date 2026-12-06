---
description: Gate (crew-check: lint, build, test, guard, risk), commit, push and open a PR. Stops at the first failure.
---

# /crew:ship

Gate, commit, push, open a PR. Stops at the first failure.

## Steps

1. Refuse on `main`/`master` (`git branch --show-current`).
2. Commit first if the tree is dirty (`/crew:commit`), then run `crew-check`: lint, build, test from CLAUDE.md `## Stack`, plus GUARD and RISK. On `CHECKS: FAIL` print its output and stop. Do not fix. `GUARD: WEAK` or `RISK: high`: say so and put that line in the PR body's Notes.
3. Run the `crew:docs` agent (haiku) on `git diff <default>...HEAD`; it fixes verifiable doc facts in place. Show its `Fixed:` list. Then run `/crew:commit` (stages, commits, pushes).
4. If the branch has no commits ahead of the default branch, stop and say so.
5. Read `git log <default>..HEAD --oneline` and `git diff <default>..HEAD`, then `gh pr create --title "<imperative, max 72 chars>" --body "<What / Why / Testing / Notes>"`. No squash or rebase. Issue numbers only if a ticket is linked.
6. Print the PR URL.
