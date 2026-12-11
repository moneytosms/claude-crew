<p align="center">
  <img src="assets/readme/hero.svg" alt="claude-crew: tickets in, workers you can watch, nothing lands that loses work." width="100%">
</p>

<p align="center">
  <b><a href="https://moneytosms.github.io/claude-crew/">Site</a></b> ·
  <b><a href="docs/guide.md">Guide</a></b> ·
  <b><a href="docs/ROUTE.md">Why it is built this way</a></b>
</p>

A solo-dev software factory for Claude Code. Your main session writes tickets and lands work; each ticket gets its own worker, in its own git worktree, in a Herdr tab you can watch. Haiku goes first. Nothing lands that could lose work.

![The crew board for a demo shop project: six columns from backlog to done. Running cards show each worker's last tool call and cost; a permission prompt sits in Needs you; a review card warns that it conflicts with another branch in cart.py.](assets/readme/board.png)

## How it works

<img src="assets/readme/flow.svg" alt="Ticket, then worker, then event, then land." width="100%">

1. **Ticket:** `/to-tickets` slices a spec into small tickets (local `.scratch/` or GitHub issues).
2. **Worker:** `/crew:run` starts one `claude` per ticket in its own worktree and Herdr tab, on the cheapest model that fits.
3. **Event:** the worker reports `DONE`, `BLOCKED` or `FAILED`; a zero-token watcher catches prompts, stalls and runaway spend.
4. **Land:** `/crew:land` reviews the diff against the ticket, then opens a PR or merges, and only then cleans up.

## Install

**1. Requirements.** Claude Code, git, jq, python3 and a terminal backend: **hc** (ships with the Herdr app, workers show as tabs), or tmux.

<details open>
<summary><b>macOS</b></summary>

```sh
curl -fsSL https://claude.ai/install.sh | bash                 # Claude Code
brew install git jq python                                     # git, jq, python3
curl -fsSL https://releases.herdr.dev/app/install.sh | sh      # Herdr app + hc  (or: brew install tmux)
brew install gh                                                # optional: PRs, GitHub issues
```
</details>

<details>
<summary><b>Linux / WSL</b></summary>

```sh
curl -fsSL https://claude.ai/install.sh | bash                 # Claude Code
sudo apt install git jq python3                                # Arch: sudo pacman -S git jq python
curl -fsSL https://releases.herdr.dev/app/install.sh | sh      # Herdr app + hc  (or: sudo apt install tmux)
sudo apt install gh                                            # optional: PRs, GitHub issues
```
</details>

<details>
<summary><b>Windows</b> (PowerShell to install, then run crew from Git Bash)</summary>

```powershell
irm https://claude.ai/install.ps1 | iex                        # Claude Code
winget install Git.Git                                         # git + Git Bash
winget install jqlang.jq
winget install Python.Python.3.13
irm https://releases.herdr.dev/app/install.ps1 | iex           # Herdr app + hc
winget install GitHub.cli                                      # optional
```
</details>

<details>
<summary>Optional offload targets (read-only second opinions)</summary>

```sh
curl -fsSL https://opencode.ai/v2/install | bash               # opencode
curl -fsSL https://antigravity.google/cli/install.sh | bash    # agy (Antigravity)
npm install -g @openai/codex                                   # codex
```
</details>

**2. The plugin.**

```sh
claude plugin marketplace add moneytosms/claude-crew
claude plugin install crew@claude-crew
```

Inside a running session the same thing is `/plugin marketplace add moneytosms/claude-crew`, then `/plugin install crew@claude-crew`, then `/reload-plugins`. Check it with `claude plugin list`: `crew@claude-crew` should show `✔ enabled`.

To keep it in a synced `~/.claude/settings.json` instead (dotfiles, several machines), declare the GitHub source and let it update itself:

```json
"extraKnownMarketplaces": {
  "claude-crew": { "source": { "source": "github", "repo": "moneytosms/claude-crew" }, "autoUpdate": true }
},
"enabledPlugins": { "crew@claude-crew": true }
```

Use the GitHub source, not a local checkout. A `"source": "directory"` entry breaks silently when the folder moves or is missing on another machine, and crew's guards stop running with it. Hacking on crew itself is the one exception: `claude plugin marketplace add ~/path/to/claude-crew`, and switch back when you are done.

Update with `claude plugin update crew@claude-crew`. Remove with `claude plugin uninstall crew@claude-crew`, then `claude plugin marketplace remove claude-crew`.

**3. Each project.** From the project's root, run `crew-init`. It is a script, not a slash command: inside Claude Code type `! crew-init`; in your own terminal add crew to your PATH once (below) and type `crew-init`. It merges crew's settings, gitignores `.crew/`, adds a `CLAUDE.md` if missing and offers to install [mattpocock-skills](https://github.com/mattpocock/skills). Restart, then run `/setup-matt-pocock-skills` once to pick local or GitHub tickets. `crew-doctor` checks everything.

```sh
# ~/.zshrc (bash: ~/.bashrc): crew's scripts in every terminal
[ -f ~/.claude/crew-root ] && export PATH="$(cat ~/.claude/crew-root)/bin:$PATH"
```

## Use it

```text
/to-spec  →  /to-tickets  →  /crew:run  →  (answer events)  →  /crew:land <slug>
```

Open `/crew:board` to watch. Everything from first init to pushing the finished project: **[the guide](docs/guide.md)**.

## What you get

| Part | What |
|---|---|
| Workers | Each ticket gets an interactive `claude` in its own worktree (`.crew/worktrees/<slug>`), in a terminal you can watch: **hc** (shows in the Herdr app) > herdr > tmux. |
| Planning | `/crew:plan` runs on opus for one turn and writes tickets exact enough for haiku: behavior, files, tests to write first. `crew-run` refuses a local ticket missing them. Workers write tests first and run the suite once per batch. |
| Routing | `dispatch.json`: haiku by default, `size l` to sonnet, `label spec` to opus. A per-attempt `budget_usd` stops runaway workers; no new one starts past 85% of the 5h usage window (up to 7 at once by default), so one Pro plan is enough. `crew-run --escalate` moves a failed ticket one rung up in the same worktree, with the failure in its brief. `crew-status` flags labels haiku keeps failing. |
| Events | A worker's Stop hook reports `DONE` / `BLOCKED` / `FAILED` with token totals. A zero-token watcher catches permission prompts, crashes and stalls. Your next turn starts with the most urgent one. |
| Gates | `crew-check`, zero tokens: lint, build and test from `CLAUDE.md`; whether the new tests fail without the change; and a risk rating (size, dependencies, CI, agent instructions, deleted or skipped tests). Workers, `/crew:ship` and landing all run it. |
| Landing | `crew-land` refuses failing checks, a dirty worktree, a failed push, a missing PR, red CI or a failed merge, and warns when another open branch touches the same files. The reviewer judges the diff against the ticket (haiku only for low-risk changes whose tests are proven to cover them, sonnet otherwise); failures become lessons in later briefs, each with the check that would catch it. `crew-status` shows first-pass review rate per model. |
| View | `/crew:board`: local page of tickets joined with workers, six columns; each running card shows the worker's last action, todo progress and cost, and opens a page per worker. A band above the prompt: `⛭ crew · 2 working (haiku) · 1 need you`, one line per running worker, a toast and a desktop alert when one finishes or needs you. |
| Ask | `/crew:ask <slug\|all> "<question>"`: a side question about a worker, answered by haiku from its status for about a cent, without interrupting it. |
| Offload | `/crew:offload`: read-only questions to opencode, agy (Antigravity) or codex, with timeout, secret refusal and a truncation hint. |
| Guards | `git-guard` (force-push, `reset --hard`, `clean -f`, `rm -rf`, with a dry-run blast radius) and `privacy-guard` (secret files). Hooks with reasons; no deny lists. |
| Checkpoints | Compaction at 200k keeps files, commands, open questions and next step. At 85% of the 5h or 95% of the 7d usage window you are made to `/crew:checkpoint` first. |
| Shipping | `/crew:ship` gates with `crew-check`, commits, opens a PR. `/crew:commit` for a plain commit. |
| Automation | A worker's Stop hook runs `crew-check` before it reports DONE and sends failures back once. `/crew:plan --go` dispatches the tickets. Escalation briefs carry a haiku summary of the failed attempt. `crew-scout` is a headless read-only lookup any agent can call. |
| Agents | `crew:scout`, `crew:verifier`, `crew:docs` (haiku), `crew:reviewer` (sonnet), `crew:researcher` (sonnet: current versions and approach from registries, Context7 and official docs, before tickets are written). |

## Platforms

Tested end to end on macOS. Linux, WSL and Git Bash run the same scripts and are not yet tested; see [platform notes](docs/guide.md#platforms).

## Develop

```sh
claude --plugin-dir .                                  # load from source; /reload-plugins after edits
claude plugin validate .
for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done
claude plugin test .                                   # band mod tests
cd site && npm ci && npm run build && npm run verify  # the site (landing + guide from docs/)
```

## License

MIT. Not affiliated with Anthropic or Herdr.
