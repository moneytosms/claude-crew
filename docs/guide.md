# claude-crew guide

One way to do each thing. Your main Claude Code session is the **orchestrator**: it slices work into tickets, dispatches workers, answers them, and lands their work. Workers implement. The tracker is the truth; the board is a view of it.

New here? Read [How to use claude-crew](usage.md) first: how the parts fit and the day-to-day loop. This page is the reference.

- [Setup](#setup)
- [Tickets](#tickets)
- [Running workers](#running-workers)
- [Seeing workers](#seeing-workers)
- [Events and what to do](#events-and-what-to-do)
- [Routing and escalation](#routing-and-escalation)
- [Landing](#landing)
- [Offload](#offload)
- [Checkpoints and usage](#checkpoints-and-usage)
- [Guards](#guards)
- [Configuration](#configuration)
- [Files crew writes](#files-crew-writes)
- [Platforms](#platforms)
- [Troubleshooting](#troubleshooting)

## Setup

### Requirements

Claude Code, git, jq, python3, bash, and one terminal backend: **hc** (ships with the Herdr app; workers show as tabs), herdr, or tmux. Optional: `gh` for PRs and GitHub issues; opencode, agy or codex for offload.

| | macOS | Linux / WSL | Windows (then use Git Bash) |
|---|---|---|---|
| Claude Code | `curl -fsSL https://claude.ai/install.sh \| bash` | same | `irm https://claude.ai/install.ps1 \| iex` |
| git, jq, python3 | `brew install git jq python` | `sudo apt install git jq python3` | `winget install Git.Git`, `winget install jqlang.jq`, `winget install Python.Python.3.13` |
| Herdr app + hc | `curl -fsSL https://releases.herdr.dev/app/install.sh \| sh` | same | `irm https://releases.herdr.dev/app/install.ps1 \| iex` |
| or tmux | `brew install tmux` | `sudo apt install tmux` | (use hc) |
| gh | `brew install gh` | `sudo apt install gh` | `winget install GitHub.cli` |
| opencode / agy / codex | `curl -fsSL https://opencode.ai/v2/install \| bash` · `curl -fsSL https://antigravity.google/cli/install.sh \| bash` · `npm install -g @openai/codex` | same | see each tool's site |

### Install

```sh
claude plugin marketplace add moneytosms/claude-crew
claude plugin install crew@claude-crew
```

Then in each project, from a Claude Code session (the plugin's `bin/` is on the Bash tool's PATH), or from any terminal with `"$(cat ~/.claude/crew-root)/bin/crew-init"` after the first session:

```sh
crew-init            # or: crew-init /path/to/project
```

It merges `templates/settings.json` into `.claude/settings.json` (your existing values win), gitignores `.crew/`, `.claude/state/` and `.claude/settings.local.json`, copies a `CLAUDE.md` template if you have none, and offers to install mattpocock-skills (asks on a terminal, otherwise prints the install command to run; never installs silently). Restart Claude Code in the project, then run `/setup-matt-pocock-skills` once.

Fill the `## Stack` section of `CLAUDE.md`: workers and `/crew:ship` run its **Test** / **Lint** / **Build** lines, and the auto-format hook runs its **Format** line after every edit.

`crew-doctor` checks dependencies for the backend crew will use.

## Tickets

Crew does not have its own ticket format. mattpocock-skills records the tracker in `docs/agents/issue-tracker.md`:

| Tracker | Where tickets live | Board reads |
|---|---|---|
| Local | `.scratch/<feature>/issues/NN-slug.md` with `Status:` and `Blocked by:` lines | the files |
| GitHub | issues with `ready-for-agent` / `needs-triage` / ... labels | `gh issue list` (cached 120s) |

Typical flow: `/to-spec` (idea to spec), `/to-tickets` (spec to tickets), `/triage` (label them). A ticket marked `ready-for-agent` whose blockers are done is on the **Ready** column of the board.

## Running workers

`/crew:run` is the entry point: it slices the request into tickets if needed, writes shared exploration notes once with `crew:scout`, sizes each ticket, and calls:

```sh
crew-run <slug> "<ticket ref + one-line goal>" --size s|m|l --label <label> [--delivery direct-pr|local-only]
```

What happens:

1. A worktree at `.crew/worktrees/<slug>` on branch `crew/<slug>` (inside the repo, so the repo's folder trust covers it; excluded from git status).
2. A brief at `.crew/state/tasks/<id>/brief.md`, copied into the worktree as `.crew-brief.md` so the worker never reads outside it: the task, the full text of any local ticket file it names, `.crew/notes.md`, the last 20 lines of `.crew/lessons.md`, the done criteria, and the required last line (`CREW_DONE`, `CREW_BLOCKED: <question>`, `CREW_FAILED: <why>`).
3. An interactive `claude --model <routed> --effort <routed> --permission-mode auto -n crew-<slug> "Read .crew-brief.md ..."` in a new terminal on the backend.
4. A backlog entry, a `start` line in `log.jsonl`, and `crew-watch` started if it is not running.

Delivery: `direct-pr` (default) means the worker pushes and opens a PR; `local-only` means it only commits, and you merge with `crew-land --merge`.

Workers run in `auto` permission mode: Claude Code's classifier approves routine commands such as running tests, and crew's guards still block destructive ones. With `acceptEdits` a worker stalls on its first test run. Change it with `permission_mode` in `.crew/dispatch.json`.

## Seeing workers

**Do spawned agents show up in the Herdr app?** Yes, with the `hc` backend. `crew-run` starts each worker with `hc run` and the labels `herdr.space=crew-<repo>` and `herdr.tab=<slug>`; the Herdr app shows every hc terminal that carries a space label, so each worker is a tab in the `crew-<repo>` space, live and steerable. The watcher is a tab too (`crew-watch`).

Not visible in the app:

- Background subagents (the Agent tool) live inside the main Claude process, so they have no terminal. Crew uses them only for quick read-only lookups (`crew:scout`).
- Workers on the `herdr` TUI backend run in the herdr TUI server: `herdr attach --session crew`.
- Workers on `tmux`: `tmux attach -t crew`.
- On WSL, an hc inside Linux is not the Windows app's core. See [Platforms](#platforms).

Other views:

| View | What |
|---|---|
| `/crew:board` | `.crew/board.html`: backlog, ready, running, needs you, review, done. Running cards show the worker's latest screen line and its cost so far; review cards show the PR's CI state; any card whose branch touches the same files as another open branch says so (`overlaps` or `CONFLICTS`). The header totals the API-equivalent spend. Refreshes every 10s; rewritten on every crew change. Four palettes (workshop, claude, terminal, concrete; claude is the dark default), saved in the browser. |
| Task page | Click a running card: `.crew/task/<slug>.html` shows the worker's last action, its todo checklist, the last 20 actions, commits, changed and uncommitted files, its event timeline, and the commands to act on it. |
| Band | One line above the prompt in every session of the project, then a line per running worker (up to 3): slug, todo progress, last action. A toast when a worker finishes, blocks or fails. Shipped as a mod in the plugin; appears after `/reload-plugins` or a restart. |
| `/crew:ask` | `crew-ask <slug\|all> "<question>"`: a side question answered by haiku from a small status (brief, todo, last actions, commits, events). No tools, about a cent; the worker is not interrupted. `--context` prints the status without calling a model. |
| Desktop alerts | Every event (DONE, BLOCKED, permission prompt, stale, over budget) also raises a desktop notification titled with the slug, so you can look away. `CREW_NO_NOTIFY=1` turns them off. |
| `/crew:status` | Open tasks (model, attempt, live cost, todo, last action), pending events, overlapping branches, outcomes per model and label with tokens and cost, and the total. `crew-status --all` includes closed tasks. |
| `hc attach <t>` | Jump into one worker's terminal from any shell. |

## Events and what to do

Events reach the orchestrator by themselves: the worker's Stop hook and the watcher write `.crew/state/wake-queue/`, and the orchestrator's Stop hook continues your turn once with all pending events, most urgent first, each with its next command. A session sitting fully idle is not woken by a hook: the band's toast tells you, and the event waits for your next message.

| Event | Source | Do |
|---|---|---|
| `DONE` | worker hook | `/crew:land <slug>` |
| `BLOCKED: <question>` | worker hook | answer: `crew-send <slug> "<answer>"`, or ask the user |
| `idle` (stopped without an outcome line) | worker hook | read its last words in the event; `crew-send` |
| `FAILED: <why>` | worker hook | `crew-run --escalate <slug> "<what went wrong>"` |
| waiting on a permission prompt | watcher (hc `blocked`) | open its tab and answer it; `crew-send` cannot type into a prompt |
| exited without an outcome | watcher | look at its tab; escalate or abandon |
| stale (no screen or commit change for 15 min) | watcher | look at its tab; `crew-send` or escalate |
| over budget | watcher | the worker was stopped, worktree kept; `crew-run --escalate`, or raise `budget_usd` |

**Turn-end guard:** if tasks are in flight and `crew-watch` is not running, the orchestrator cannot end its turn once without being told to run `crew-watch --bg`. The watcher costs no tokens and exits by itself after two idle polls.

## Routing and escalation

Routing lives in `dispatch.json`: the plugin's `templates/dispatch.json`, or your project's `.crew/dispatch.json` if present (copy the template to start).

```json
{
  "default": { "model": "haiku", "effort": "medium" },
  "rules": [
    { "label": "spec", "model": "opus", "effort": "high" },
    { "label": "architecture", "model": "opus", "effort": "high" },
    { "size": "l", "model": "sonnet", "effort": "medium" }
  ],
  "ladder": ["haiku", "sonnet", "opus"],
  "permission_mode": "auto",
  "flag_failure_rate": 0.3,
  "budget_usd": 3,
  "worker_setup": "lean",
  "prices": { "haiku": { "in": 0.10, "out": 0.50, "cache_read": 0.01, "cache_write": 0.125 }, "sonnet": { ... }, "opus": { ... } }
}
```

A rule matches when every key it sets (`size`, `label`) equals the ticket's; first match wins; otherwise `default`.

Haiku first, escalate on evidence:

- `crew-run --escalate <slug> ["<note>"]` kills the worker, appends attempt N with the last outcome and your note to the brief, and relaunches the **same worktree** on the next model in `ladder`. The branch keeps the earlier attempt's commits.
- Every outcome is logged with model, label, size and tokens. `crew-status` prints a `FLAG` when haiku fails more than `flag_failure_rate` of 3 or more runs on a label: add a rule so that label starts on sonnet.
- **Cost:** `prices` (USD per million tokens, API list prices) turn each worker's transcript into an API-equivalent estimate: live on the board and in `crew-status`, and logged with every outcome. On a subscription you pay the plan; the number is for comparing models and tickets.
- **Lean workers:** `worker_setup: "lean"` (default) starts workers with only project settings, no user plugins and no MCP servers (`--strict-mcp-config --setting-sources project,local`), which halves the context every turn pays for. Workers then do not get your user-level permission allowlist or user plugins. `"full"` starts them like your own session.
- **Budget:** the watcher stops any worker whose estimate passes `budget_usd` for its attempt, keeps the worktree, and reports `FAILED: over budget`. `null` turns it off.
- `env.CLAUDE_CODE_SUBAGENT_MODEL=haiku` (from `crew-init`) makes any subagent without a model run on haiku.

## Landing

`/crew:land <slug>` runs `crew:reviewer` (sonnet) on the diff against the ticket. **FLAWED**: the lesson goes to `.crew/lessons.md` (fed into later briefs) and the worker gets the unmet criteria; a second FLAWED escalates. **DONE**: `crew-land`.

`crew-land` refuses whenever work could be lost, and removes nothing when it refuses:

| Case | Refused when |
|---|---|
| any | the worktree has uncommitted changes (ask the worker to commit) |
| `direct-pr` | `git push` fails, or no PR exists and `gh pr create --fill` fails, or the PR is open and its checks are failing (`--ignore-ci` to override) |
| `local-only` | `--merge` not given, or the fast-forward merge fails |

Before landing, `crew-land` notes any other open branch that touches the same files, and whether merging both would conflict, with the `crew-send <other> "rebase on <branch>"` to run next.

`crew-land <slug> --abandon` drops a task: uncommitted edits are discarded, the branch and its commits are kept unless already merged.

## Offload

`/crew:offload` sends read-only questions to another provider to save Claude tokens or quota: lookups, summaries, second opinions. Never edits.

```sh
crew-offload <opencode|agy|codex|auto> "<question>" [--timeout 300] [--model M] [--full]
```

| Target | Runs as | Read-only by |
|---|---|---|
| opencode | `opencode run --agent plan --format json` | opencode's `plan` agent |
| agy (Antigravity) | `agy --mode plan --print-timeout <t> -p` | agy's plan mode |
| codex | `codex exec --sandbox read-only --ephemeral -o <file>` | codex's sandbox |

`auto` picks the first installed (opencode, agy, codex). All three were run live against this repo. A question that looks like it holds a secret is refused, since it leaves the machine. Answers over 4000 characters are cut with a note; the full answer is in `.crew/state/offload/`. Treat answers as leads and check what they cite.

## Checkpoints and usage

- `autoCompactWindow: 200000` compacts earlier than the default; the PreCompact hook tells the summary to keep modified files, commands run and their results, open questions, the current ticket and the next step.
- The statusline writes the 5h and 7d usage numbers to `.claude/state/usage.json`. At `CREW_CHECKPOINT_AT` percent (85) of the 5h window or `CREW_CHECKPOINT_AT_7D` (95) of the 7d window, the Stop hook makes Claude run `/crew:checkpoint` once per window, so work survives the limit. Subscription plans only; silent otherwise.
- `/crew:checkpoint` writes `.claude/checkpoint.md`; the SessionStart hook surfaces it in the next session.

## Guards

Hooks block only what destroys work, and say why:

- **git-guard**: `git push --force` (use `--force-with-lease`), `git reset --hard`, `git clean -f`/`-x`, `rm -rf`, each with a dry run of what it would hit.
- **privacy-guard**: reading or printing `.env*`, `*.pem`, `*.key`, `id_rsa` / `id_ed25519` (`.pub` allowed), `.ssh/*`, `credentials.json`.

There are no permission deny lists. Everything else is allowed, or approved by auto mode in workers.

## Configuration

| Variable | Default | What |
|---|---|---|
| `CREW_BACKEND` | `auto` | `hc`, `herdr`, `tmux`, or the first found in that order |
| `CREW_HC_SPACE` | `crew-<repo>` | Herdr app space for this project's workers |
| `HC_SESSION` | `default` | hc session (the one the app shows) |
| `CREW_HERDR_SESSION` / `CREW_TMUX_SESSION` | `crew` | session for the fallback backends |
| `CREW_WORKTREE_ROOT` | `<repo>/.crew/worktrees` | where worktrees go |
| `CREW_POLL_INTERVAL` | `30` | watcher poll, seconds |
| `CREW_STALE_TIMEOUT` | `900` | seconds without progress before a stale event |
| `CREW_CHECKPOINT_AT` | `85` | 5h usage percent that forces a checkpoint |
| `CREW_CHECKPOINT_AT_7D` | `95` | 7d usage percent that forces a checkpoint |
| `CREW_ASK_MODEL` | `haiku` | model `crew-ask` uses |
| `CREW_NO_NOTIFY` | unset | `1` turns off desktop alerts for events |
| `PROJECT_FMT` | Format line of `CLAUDE.md` | formatter command for auto-format |

## Files crew writes

All in the project, never in the plugin.

| Path | What |
|---|---|
| `.crew/state/backlog.json` | tasks: slug, branch, worktree, backend, terminal, model, attempt, status |
| `.crew/state/log.jsonl` | one line per start, outcome (with tokens and cost), event, question asked, escalation, land (with PR or commit and total cost), offload |
| `.crew/state/tasks/<id>/brief.md` | the worker's brief |
| `.crew/state/tasks/<id>/live.json`, `ci.json` | the worker's last screen line, last actions, todo progress and cost; PR check cache |
| `.crew/task/<slug>.html` | per-task page |
| `.crew/worktrees/<slug>/.crew-todo.md` | the worker's checklist (`- [ ]` / `- [x]`), excluded from git |
| `.crew/state/overlaps.tsv` | open branches touching the same files |
| `.crew/state/wake-queue/` | pending events |
| `.crew/worktrees/<slug>/` | worker worktrees (`.crew-task` marks them) |
| `.crew/board.html` | the board |
| `.crew/notes.md`, `.crew/lessons.md` | shared exploration notes, reviewer lessons |
| `.crew/dispatch.json` | optional routing override |
| `.claude/state/usage.json`, `.claude/checkpoint.md` | usage numbers, checkpoint |

## Platforms

| Platform | Status |
|---|---|
| macOS | tested end to end (hc and tmux) |
| Linux | same scripts, not yet run; GNU vs BSD differences avoided (`cksum`, `mkdir` lock, no `sed -i`) |
| WSL | same as Linux. hc inside WSL is its own core: the Windows Herdr app does not see it. Use the Linux Herdr app (WSLg), or tmux. `crew-board --open` opens the Windows browser |
| Windows (Git Bash) | hooks run through Git Bash; the hc backend passes `C:\` paths (`cygpath -w`) and runs workers and the watcher as programs, no shell needed. Not yet run on Windows |

## Troubleshooting

| Symptom | Fix |
|---|---|
| A worker sits at "trust this folder" | first run in a new repo: answer it once in its tab; later workers are covered |
| `crew-send` fails | the worker is on a prompt; open its tab |
| `slug ... already has an open task` | land or abandon it, or pick another slug |
| `git worktree add` fails for a reused slug | an abandoned branch with commits still exists: delete `crew/<slug>` or pick another slug |
| `crew state lock held >5s` | no crew command running: `rmdir .crew/state/backlog.json.lock.d` |
| Band not showing | `/reload-plugins` or restart; it draws only while the project has open tasks |
| Offload returns nothing | run the tool once interactively to log in |
