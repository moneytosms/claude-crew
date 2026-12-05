---
description: Show all crew tasks and pending wake events.
---

# /crew:status

Show a digest of all crew tasks and any pending wake events.

## Steps

1. Run `crew-status`.
2. Present the backlog table and pending wake-event table as-is; don't summarize away detail the user might need (branch names, backend, timestamps).
3. If a wake event is pending, call out the highest-priority one (signal > stale > check) and suggest the next action (`/crew:send` to steer, `/crew:teardown` to land).

## Rules

- Read-only; never mutates backlog or worktree state.
- If the backlog is empty, say so plainly (`crew-status` itself prints this); don't imply something is running when nothing is.
