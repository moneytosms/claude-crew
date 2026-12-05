<h1 align="center">claude-crew</h1>

<p align="center">
  <img src="assets/readme/hero.svg" alt="claude-crew: tickets in, workers you can watch, nothing lands that loses work. An orchestrator pane dispatches three workers; one is done on haiku, one escalated to sonnet, one waits on a permission prompt." width="100%">
</p>

<p align="center">A solo-dev software factory for Claude Code. Tickets go in; workers you can watch implement them on the cheapest model that works; nothing lands that could lose work.</p>

**[Site](https://moneytosms.github.io/claude-crew/) · [How to use it](docs/usage.md) · [Guide](docs/guide.md) · [Why it is built this way](docs/ROUTE.md)**

![The crew board for a demo shop project: six columns from backlog to done. Running cards show each worker's last tool call and cost; a permission prompt sits in Needs you; a review card warns that it conflicts with another branch in cart.py.](assets/readme/board.png)

```
you ──► tickets (.scratch/ or GitHub) ──► /crew:run ──► one worker per ticket, own worktree, visible in Herdr
                                                          haiku first ─► sonnet ─► opus only on failure
        ◄── board + band + "DONE / BLOCKED / FAILED" events ◄──┘
        /crew:land ──► reviewer checks the diff against the ticket ──► PR or local merge
```

## Install

```sh
claude plugin marketplace add moneytosms/claude-crew
claude plugin install crew@claude-crew
```

In each project (from a Claude Code session, where `bin/` is on PATH):

```sh
crew-init
```

`crew-init` merges crew's project settings (statusline, 200k compaction, haiku subagents, `/ship` override), gitignores `.crew/`, adds a `CLAUDE.md` if missing, and asks to install [mattpocock-skills](https://github.com/mattpocock/skills). Restart Claude Code there and run `/setup-matt-pocock-skills` once to pick a tracker: local `.scratch/` files or GitHub issues.

## A day with crew

```text
/to-spec            turn an idea into a spec          (mattpocock-skills)
/to-tickets         slice it into tickets
/crew:run           one visible worker per unblocked ticket, routed by dispatch.json
/crew:board         see who is doing what
                    ...events arrive by themselves: DONE, BLOCKED, FAILED, a permission prompt, a stall
/crew:land <slug>   review the diff against the ticket, then PR or merge, then clean up
```

## What you get

| Part | What |
|---|---|
| Workers | Each ticket gets an interactive `claude` in its own worktree (`.crew/worktrees/<slug>`), in a terminal you can watch: **hc** (shows in the Herdr app) > herdr > tmux. |
| Routing | `dispatch.json`: haiku by default, `size l` to sonnet, `label spec` to opus. A per-attempt `budget_usd` stops runaway workers. `crew-run --escalate` moves a failed ticket one rung up in the same worktree, with the failure in its brief. `crew-status` flags labels haiku keeps failing. |
| Events | A worker's Stop hook reports `DONE` / `BLOCKED` / `FAILED` with token totals. A zero-token watcher catches permission prompts, crashes and stalls. Your next turn starts with the most urgent one. |
| Landing | `crew-land` refuses a dirty worktree, a failed push, a missing PR, red CI or a failed merge, and warns when another open branch touches the same files. The reviewer (sonnet) judges the diff against the ticket; failures become lessons in later briefs. |
| View | `/crew:board`: local page of tickets joined with workers, six columns, each running card showing the worker's latest line and cost so far. A band above the prompt: `⛭ crew · 2 working (haiku) · 1 need you`, plus a toast when a worker finishes. |
| Offload | `/crew:offload`: read-only questions to opencode, agy (Antigravity) or codex, with timeout, secret refusal and a truncation hint. |
| Guards | `git-guard` (force-push, `reset --hard`, `clean -f`, `rm -rf`, with a dry-run blast radius) and `privacy-guard` (secret files). Hooks with reasons; no deny lists. |
| Checkpoints | Compaction at 200k keeps files, commands, open questions and next step. At 85% of the 5h or 7d usage window you are made to `/crew:checkpoint` first. |
| Shipping | `/crew:ship` gates lint, build and test, commits, opens a PR. `/crew:commit` for a plain commit. |
| Agents | `crew:scout`, `crew:verifier` (haiku), `crew:reviewer` (sonnet). |

Full manual: [docs/guide.md](docs/guide.md) (also on the [site](https://moneytosms.github.io/claude-crew/guide/)). Hooks: [docs/hooks.md](docs/hooks.md). Why it is built this way: [docs/ROUTE.md](docs/ROUTE.md). What the revamp kept and cut: [docs/AUDIT.md](docs/AUDIT.md).

## Requirements

git, jq, python3, bash, Claude Code. One of `hc` (Herdr core, recommended), `herdr` or `tmux` for workers. Optional: `gh` (PRs, GitHub tracker), `opencode` / `agy` / `codex` (offload).

Tested end to end on macOS. Linux, WSL and Git Bash use the same scripts and are not yet tested; see [platform notes](docs/guide.md#platforms).

## Develop

```sh
claude --plugin-dir .                                  # load from source; /reload-plugins after edits
claude plugin validate .
for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done
claude plugin test .                                   # band mod tests
cd site && npm ci && npm run build && npm run verify  # the site (landing + guide from docs/)
```

## License

MIT
