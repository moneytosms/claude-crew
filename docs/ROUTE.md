# Route: why crew is built this way

**Crew is a thin plugin over three things that already work: native Claude Code, mattpocock's ticket skills, and hc (the Herdr app's core).** It adds only what they lack: routing, visible workers, typed outcomes, a landing gate, and a view.

## The shape

- **Tickets are the unit of work, and the tracker is the truth.** Local `.scratch/` files or GitHub issues, chosen once per project. Crew adds no second format. This is Matt Pocock's issue-driven loop: spec, tickets, one agent per ticket, fresh context each.
- **One orchestrator.** Your main session slices, dispatches, answers and lands. It is the only writer to the tracker; the board is a view.
- **One worker per ticket, in a terminal you can watch.** An interactive `claude` in its own worktree, launched by hc so it is a tab in the Herdr app. You can read it, type into it, or take it over. Nothing happens off-screen.
- **Delegate or inline, per piece of work.** A hand-off costs a brief and a context load and returns a summary: worth it for big reads, research, verification, review; not for small or next-edit work, and never for the code of your own ticket. The crew worker is the one agent that implements.
- **Opus writes tickets, haiku builds them.** `/crew:plan` spends opus on making each ticket exact (behavior, files, tests first); `crew-run` refuses one that is not. A well-specified ticket is what makes haiku enough.
- **Haiku first, escalate on evidence.** Most tickets are small once sliced; haiku does them for a fraction of sonnet's price. A failure moves the same worktree one rung up with the failure in its brief. The log shows where haiku is not enough, so routing improves from data, not guesses.
- **Outcomes are typed and come from the worker.** `DONE`, `BLOCKED`, `FAILED` from the worker's own Stop hook, with token counts. A bash loop that costs no tokens catches only what a hook cannot see: prompts, crashes, stalls.
- **Nothing lands that could lose work.** A sonnet reviewer judges the diff against the ticket; `crew-land` refuses dirty trees, failed pushes, missing PRs and failed merges.

## Why this route

| Goal | How the route meets it |
|---|---|
| Explainable | every step is a file you can read: the ticket, the brief, `log.jsonl`, the diff, the review |
| Viewable | workers are live terminals in the Herdr app; the board and the band show the whole state |
| Cheap | haiku by default, escalation only on failure, compaction at 200k, a checkpoint before the usage limit, zero-token watching, offload of lookups to other providers |
| Low interaction | auto permission mode in workers, events arrive by themselves, landing is one command |
| Small to maintain | bash, jq and python3; no daemon, no server, no database |
| Portable | one plugin install, then `crew-init` per project; macOS, Linux, WSL, Git Bash |

## Alternatives considered

| Route | Why not |
|---|---|
| Agent teams | per-teammate cost, no headless mode, teammates lost on resume |
| Subagents as workers | invisible: they live inside the main process |
| Headless `claude -p` workers | blank pane until done, silent stalls on prompts |
| firstmate as is | strong ideas, too much surface for one developer; crew keeps its dispatch rules, turn-end guard and hc backend |
| A hosted board (Vercel) | ticket text leaves the machine; a local file does the job |
