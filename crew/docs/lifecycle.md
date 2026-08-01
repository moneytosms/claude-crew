# Lifecycle

```
crew-spawn  ->  in-flight  ->  (crew-watch classifies)  ->  wake-queue signal/stale
                                                                    |
                                                     Stop hook surfaces it to you
                                                                    |
                                                  crew-send (steer) or crew-teardown (land)
```

## `crew-spawn <slug> "<prompt>" [--branch] [--backend] [--delivery]`

1. Refuse if run from inside an existing crew worktree (`worktree.sh::crew_assert_main_checkout`) — prevents a worker accidentally nesting a spawn.
2. `git worktree add ../crew-worktrees/<slug> -b crew/<slug>`, then re-verify via `git worktree list --porcelain` that the new path is a real, distinct worktree.
3. `backend.container_ensure` + `create_task` — creates the visible terminal window/pane (a bare shell, cwd = the new worktree).
4. Launch the worker harness into that shell (`CREW_WORKER_CMD`, default `claude`), wait `CREW_WORKER_STARTUP_WAIT` seconds (default 5) for it to come up, then deliver the prompt via `send_text_submit`.
5. Write `state/tasks/<id>/meta.json`, append a backlog entry (`status: in-flight`).

## `crew-watch`

Background loop (start once — `crew-spawn` doesn't auto-start it, run it manually or wire it into `session-start.sh`). Per in-flight task, each poll:

- `agent_state` + `capture` → `wake.sh::crew_wake_classify`, which looks for (in order): a new commit on the branch, a `CREW_TASK_DONE`/`CREW_TASK_BLOCKED` marker or PR link in the capture, the agent no longer being alive, or output going stale for `CREW_STALE_TIMEOUT` seconds (default 900).
- **signal** or **stale** → write `state/wake-queue/<id>.json` (this is what the Stop hook surfaces).
- **check** (routine, capture unchanged, not yet stale) or **heartbeat** (capture changed, nothing worth reporting) → logged to `state/tasks/<id>/log.txt` only, no wake-queue entry. This is what keeps you from being interrupted on routine progress.

## `crew-teardown <slug> [--force] [--yes]`

1. Reuses the isolation assertion.
2. Refuses (without `--force`) if the worktree has uncommitted changes, or the branch isn't merged into the default branch and has no open/merged PR.
3. `direct-pr`: push + `gh pr create` if missing; only the worktree/window are removed, branch+PR survive.
4. `local-only`: requires `--yes` to actually run `git merge --ff-only`, then removes worktree + branch.
5. Always kills the backend target and marks the backlog entry `done`.
