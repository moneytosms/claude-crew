# Hooks

All hooks ship in the plugin (`hooks/hooks.json`, paths via `${CLAUDE_PLUGIN_ROOT}`), so every project with crew enabled gets them and nothing is copied into projects. Each is zero-cost when it has nothing to do.

| Event | Hook | What | Cost when idle |
|---|---|---|---|
| SessionStart | `session-start.sh` | refreshes `~/.claude/crew-root` (for the statusline), surfaces an in-progress checkpoint, one crew line (open tasks, pending events), sets the session title to the branch | one short context block |
| Notification `idle_prompt\|permission_prompt` | `notify.sh` (async) | desktop notification | none |
| PreToolUse Bash | `git-guard.sh` (fails closed) | blocks force-push, `reset --hard`, `clean -f/-x`, `rm -rf` with a dry-run blast radius and a reason | a regex per Bash call |
| PreToolUse Read\|Bash | `privacy-guard.sh` (fails closed) | blocks reading secret files | a regex per call |
| PostToolUse Edit\|Write | `auto-format.sh` (async) | runs `PROJECT_FMT` or the CLAUDE.md **Format** line on the edited file | none without a formatter |
| Stop | `worker-stop.sh` | in a worker worktree only: parses `CREW_DONE/BLOCKED/FAILED`, logs outcome and tokens, sets status, writes an event; never blocks the worker | exits at once outside workers |
| Stop | `crew-stop-check.sh` | orchestrator only: continues the turn once with the most urgent event; turn-end guard when tasks are in flight and the watcher is down | exits at once without `.crew/state` |
| Stop | `usage-checkpoint.sh` | at 85% of the 5h or 95% of the 7d window, makes Claude `/crew:checkpoint` once per window | one file read |
| PreCompact | `pre-compact.sh` | tells the summary what to keep: modified files, commands and results, open questions, current ticket, next step | runs only on compaction |
| (mod) | `band.tsx` | one line above the prompt while the project has open tasks; toasts on worker transitions | a 5s file read, no tokens |

Statusline: plugins cannot ship one, so `crew-init` writes a project `statusLine` that runs `hooks/statusline.sh` through the `crew-root` pointer. It shows model, context and usage, and writes the usage numbers the checkpoint hook reads.

## Rules for hooks here

- Block only destructive actions, in a hook, with a reason and a next step. No deny lists.
- Every Stop hook checks `stop_hook_active` (or never blocks), so a turn is continued at most once per hook.
- Stop hooks fire when a turn is about to end. They cannot wake a session sitting fully idle; that is what the band's toasts and `notify.sh` are for.
- Bash 3.2 compatible (macOS `/bin/sh`): never a `case ... )` inside `$( )`.
