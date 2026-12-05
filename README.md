<h1 align="center">claude-crew</h1>

<p align="center">A Claude Code plugin that turns one session into a solo-dev software factory: tickets in, visible workers out.</p>

> Revamp in progress (branch `feat/factory-revamp`). Plan: `.claude/plans/2026-12-05-factory-revamp.md`.

## Install

```sh
claude plugin marketplace add moneytosms/claude-crew
claude plugin install crew@claude-crew
```

Then, in each project:

```sh
crew-init            # from a Claude Code session (bin/ is on the Bash PATH), or:
"$(cat ~/.claude/crew-root)/bin/crew-init"   # from any terminal after the first session
```

`crew-init` merges crew's project settings (statusline, compaction at 200k tokens, `/ship` override), ignores crew state, adds a `CLAUDE.md` if missing, and offers to install [mattpocock-skills](https://github.com/mattpocock/skills) for the ticket workflow. Then run `/setup-matt-pocock-skills` once to pick the tracker (GitHub or local).

## What you get

| Part | What |
|---|---|
| Guards | `git-guard` (force-push, `reset --hard`, `git clean -f`, `rm -rf`, with a dry-run blast radius) and `privacy-guard` (secret files). Hooks with reasons, no deny lists. |
| Checkpoints | Compaction at 200k tokens keeps files, commands, open questions and next step. At 85% of the 5h/7d usage window Claude is made to `/crew:checkpoint` first. |
| Workers | `/crew:run` gives each ticket an interactive Claude worker in its own worktree (`.crew/worktrees/<slug>`), in a terminal you can watch: **hc** (shows in the Herdr app) > herdr > tmux. Model from `dispatch.json`: haiku first, `crew-run --escalate` moves up on failure. Each worker's Stop hook reports DONE / BLOCKED / FAILED with token totals; `/crew:status`, `/crew:send`, `/crew:land` (refuses anything that could lose work). |
| View | `/crew:board`: local page of tickets (`.scratch/` or GitHub issues) joined with workers in six columns, refreshes itself, three palettes. A band above the prompt shows `⛭ crew · 2 working (haiku) · 1 need you` and toasts when a worker finishes or needs you. |
| Offload | `/crew:offload`: read-only questions to opencode (`--agent plan`) or agy (`--mode plan`), with timeout, secret refusal and a truncation hint. |
| Agents | `crew:scout`, `crew:verifier` (haiku), `crew:reviewer` (sonnet). |
| Shipping | `/crew:ship` gates lint, build, test, then commits and opens a PR. `/crew:commit` for a plain commit. |

## Requirements

git, jq, python3, bash (macOS, Linux, WSL; Git Bash on Windows). Optional: `hc` (Herdr core) or `herdr` or `tmux` for workers, `gh` for PRs.

## Develop

```sh
claude --plugin-dir .        # load from source, /reload-plugins after edits
claude plugin validate .
for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done
```

## License

MIT
