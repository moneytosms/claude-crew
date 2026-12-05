---
description: Show open crew tasks, pending worker events, and outcomes per model (flags labels haiku keeps failing).
---

# /crew:status

Show a digest of all crew tasks and any pending wake events.

## Steps

1. Run `crew-status`.
2. Present the backlog table and pending wake-event table as-is; don't summarize away detail the user might need (branch names, backend, timestamps).
3. If an event is pending, name the most urgent (signal > stale > idle) and the next action: DONE -> `/crew:land`, BLOCKED/idle -> `crew-send`, FAILED/stale -> `crew-run --escalate`.
4. If overlapping branches are listed, say which to land first (the one in review) and that the other then needs `crew-send <slug> "rebase on <branch>"`.
5. If a FLAG line appears, offer to add that rule to `.crew/dispatch.json`.

## Rules

- Read-only; never mutates backlog or worktree state.
- If the backlog is empty, say so plainly (`crew-status` itself prints this); don't imply something is running when nothing is.
