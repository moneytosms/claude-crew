# How to use claude-crew

The short version: you shape the work, crew runs it, you land it. Your main Claude Code session never writes feature code itself; it writes tickets, dispatches workers, answers them and lands their work. The manual is the [guide](guide.md); this page is the loop.

## How it works

Five parts, each doing one job:

| Part | What it is | Where it lives |
|---|---|---|
| **Orchestrator** | Your main Claude session. The only one that talks to you and the only writer to the board. | your terminal |
| **Tracker** | The tickets: local `.scratch/<feature>/issues/NN-*.md` files or GitHub issues, written by mattpocock-skills. The truth about what needs doing. | your repo or GitHub |
| **Workers** | One interactive `claude` per ticket, in its own git worktree and branch, started by `crew-run` in a terminal you can watch: a Herdr tab with `hc`, else herdr or tmux. | `.crew/worktrees/<slug>/` |
| **Signals** | The worker's own Stop hook reports `DONE`, `BLOCKED` or `FAILED`. A watcher that costs no tokens polls each terminal for permission prompts, crashes, stalls and spend. Both write to a queue the orchestrator reads at the end of its turn. | `.crew/state/wake-queue/` |
| **Views** | The board (`.crew/board.html`), the band above your prompt, and `crew-status`. All read the same state. | `.crew/state/` |

One ticket's life:

1. `crew-run` picks a model from `dispatch.json`, makes a worktree and branch, writes a brief (the task, the ticket text, shared notes, lessons) into the worktree, and starts `claude` there.
2. The worker implements, commits, and ends with one outcome line. Its Stop hook logs the outcome with tokens and cost.
3. Your next turn starts with that event. `DONE` goes to `/crew:land`; anything else tells you what to run.
4. `/crew:land` has `crew:reviewer` judge the diff against the ticket, then `crew-land` pushes and opens a PR, or merges, and only then removes the worktree and terminal.

## The loop

### 1. Shape the work: `/to-spec`, `/to-tickets`

Talk the idea through until it is a spec, then slice it into tickets. Each ticket should be small enough to finish in one sitting and carry acceptance criteria a reviewer can check.

- `/to-spec` turns a conversation into a spec.
- `/to-tickets` slices the spec into tickets with `Blocked by:` lines.
- If several tickets touch unfamiliar code, have `crew:scout` write what it finds to `.crew/notes.md` first. Every brief includes it, so workers stop re-exploring the same code.

**Small tickets with clear criteria are what make haiku good enough. Big vague tickets are what make you pay for opus.**

### 2. Dispatch: `/crew:run`

Give it a ticket, a feature or a spec. It slices big asks with `/to-tickets`, sizes and labels each ticket, and starts one worker per unblocked ticket.

- Haiku by default; `size l` goes to sonnet, `spec` and `architecture` labels go to opus (rules in `dispatch.json`).
- Each worker gets its own tab in the Herdr app under the `crew-<repo>` space.
- The watcher starts by itself and exits when nothing is running.

**Dispatch and walk away. The workers do not need you watching; they need you answering.**

### 3. Stay out of the way, answer when asked

Keep the board open (`/crew:board`) or just glance at the band: it lists each running worker with its todo progress and last action. Click a card on the board for that worker's page (checklist, recent actions, changed files). Events also pop a desktop alert, so you can look away.

Curious mid-run? `crew-ask <slug> "why is it touching the schema?"` (or `crew-ask all "what's going on?"`) answers from the worker's status with haiku for about a cent, without interrupting it.

Events come to you:

- `BLOCKED: <question>`: answer with `crew-send <slug> "<answer>"`.
- A permission prompt: open the worker's tab and answer it there; `crew-send` cannot type into a prompt.
- `FAILED` or stale: `crew-run --escalate <slug> "<what went wrong>"` restarts the same worktree on the next model up, with the failure in its brief.
- Over budget: the worker was stopped and its worktree kept. Escalate, or raise `budget_usd`.

**Resist typing into a worker's tab to steer it. Send the correction with `crew-send` so it is in the log, or fix the ticket.**

### 4. Land: `/crew:land <slug>`

The reviewer reads the diff against the ticket. `FLAWED` sends the unmet criteria back to the worker and writes a lesson to `.crew/lessons.md`, which later briefs include. `DONE` lands it.

- `direct-pr` pushes and opens a PR; `local-only` fast-forwards your branch after you agree.
- It refuses a dirty worktree, a failed push, red CI or a failed merge, and removes nothing when it refuses.
- If it warns that another open branch touches the same files, land this one first, then `crew-send` the other to rebase.

**Land one at a time, in the order the board's review column shows. Overlap warnings are cheapest to act on right after a land.**

### 5. When haiku struggles

`crew-status` counts outcomes per model and label. When haiku fails a label more often than `flag_failure_rate`, it prints a `FLAG`. Add a rule to `.crew/dispatch.json` so that label starts on sonnet.

**Escalate on evidence, not on a hunch: one failure is a retry, a pattern is a rule.**

### 6. Once a week

- Read the `total` line of `crew-status`: the API-equivalent cost per model tells you where the money goes, even on a plan.
- Prune `.crew/lessons.md` to the lessons that still apply; briefs carry the last 20 lines.
- Close or re-slice tickets that keep coming back `BLOCKED`.

## Habits that keep it cheap

- One ticket, one worker, one branch. Never two workers on one ticket.
- Ask about a worker with `crew-ask`, not by reading its worktree in your session.
- Ask other models read-only questions with `/crew:offload` (opencode, agy, codex) instead of spending your own context.
- Before a long break or when usage nears its limit, `/crew:checkpoint`. Crew forces one at 85% of the 5-hour or 95% of the weekly window.
- Let the turn end. The orchestrator is woken by the next event; it does not need to poll.
