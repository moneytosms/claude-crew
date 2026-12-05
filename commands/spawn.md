---
description: Spawn a visible worker (hc/herdr/tmux) in its own git worktree for one task.
---

# /crew:spawn

Spawn a worker into an isolated git worktree to handle a task, supervised in the background.

## Steps

1. Infer a short kebab-case slug from the task description (e.g. "fix flaky login test" -> `fix-login-test`).
2. Run `crew-doctor` (backend auto-picks hc, then herdr, then tmux; override with `--backend`). If it reports missing deps, stop and report exactly what's missing; do not attempt to spawn anyway.
3. Run `crew-spawn <slug> "<task description>" [--backend auto|hc|herdr|tmux] [--delivery direct-pr|local-only]`.
4. Report the task id, worktree path, and how to attach to watch it live.
5. If `crew-watch` isn't already running (`.crew/state/watch.pid` stale or missing), start it in the background: `crew-watch &`.

## Rules

- Never spawn from inside an existing crew worktree (nested spawn); `crew-spawn` refuses this itself; surface the refusal verbatim.
- Never edit the main checkout yourself for this task; that's the worker's job in its own worktree.
- Default delivery mode is `direct-pr` unless the user says otherwise.
