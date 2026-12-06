# claude-crew guide

Everything in one place, in the order you will need it: install, set up a project, run your first tickets, land them, and push the finished project. The reference sections at the end cover every setting and file.

The short version: you shape the work, crew runs it, you land it. Your main Claude Code session never writes feature code itself; it writes tickets, dispatches workers, answers them and lands their work.

1. [How it works](#how-it-works)
2. [Install](#install)
3. [Running crew's commands](#running-crews-commands)
4. [Set up a project](#set-up-a-project)
5. [Shape the work into tickets](#shape-the-work-into-tickets)
6. [Dispatch workers](#dispatch-workers)
7. [Watch without interrupting](#watch-without-interrupting)
8. [Answer events](#answer-events)
9. [Land finished work](#land-finished-work)
10. [Close out and push the project](#close-out-and-push-the-project)
11. [A real run, start to finish](#a-real-run-start-to-finish)
12. [Keep it cheap](#keep-it-cheap)
13. Reference: [routing](#routing-and-escalation) · [offload](#offload) · [checkpoints](#checkpoints-and-usage) · [guards](#guards) · [configuration](#configuration) · [files](#files-crew-writes) · [platforms](#platforms) · [troubleshooting](#troubleshooting)

## How it works

Five parts, each doing one job:

| Part | What it is | Where it lives |
|---|---|---|
| **Orchestrator** | Your main Claude session. The only one that talks to you and the only writer to the board. | your terminal |
| **Tracker** | The tickets: local `.scratch/<feature>/issues/NN-*.md` files or GitHub issues, written by mattpocock-skills. The truth about what needs doing. | your repo or GitHub |
| **Workers** | One interactive `claude` per ticket, in its own git worktree and branch, in a terminal you can watch: a Herdr tab with `hc`, else herdr or tmux. | `.crew/worktrees/<slug>/` |
| **Signals** | The worker's Stop hook reports `DONE`, `BLOCKED` or `FAILED`. A watcher that costs no tokens catches permission prompts, crashes, stalls and spend. Both feed a queue the orchestrator reads at the end of its turn. | `.crew/state/wake-queue/` |
| **Views** | The board (`.crew/board.html`), the band above your prompt, and `crew-status`. All read the same state. | `.crew/state/` |

One ticket's life:

1. `crew-run` picks a model from `dispatch.json`, makes a worktree and branch, writes a brief (the task, the ticket text, shared notes, lessons) into the worktree, and starts `claude` there.
2. The worker implements, commits, and ends with one outcome line. Its Stop hook logs the outcome with tokens and cost.
3. Your next turn starts with that event. `DONE` goes to `/crew:land`; anything else tells you what to run.
4. `/crew:land` has `crew:reviewer` judge the diff against the ticket, then `crew-land` pushes and opens a PR, or merges, and only then removes the worktree and terminal.

## Install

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

### The plugin

```sh
claude plugin marketplace add moneytosms/claude-crew
claude plugin install crew@claude-crew
```

Then start `claude` once in any folder. The plugin's SessionStart hook writes the plugin's install path to `~/.claude/crew-root`, which the next section uses.

Updates: `claude plugin update crew@claude-crew`, or set `"autoUpdate": true` on the `claude-crew` marketplace entry in `~/.claude/settings.json`. Run `/reload-plugins` in open sessions afterwards.

## Running crew's commands

Crew has two kinds of commands, and they run in different places.

| Kind | Examples | Where you type it |
|---|---|---|
| **Slash commands** | `/crew:plan`, `/crew:run`, `/crew:land`, `/crew:board`, `/crew:status`, `/crew:ship` | the Claude Code prompt |
| **Scripts** | `crew-init`, `crew-doctor`, `crew-status`, `crew-run`, `crew-send`, `crew-ask`, `crew-land`, `crew-board`, `crew-watch`, `crew-offload` | a shell |

Typing a script name such as `crew-init` as a normal prompt does not run it: Claude reads it as a request and goes looking for what you meant. Typing it in a plain terminal gives `command not found` until you add it to your PATH. Use one of these:

**1. Inside Claude Code, with `!`.** While the plugin is enabled its `bin/` folder is on the PATH of Claude Code's shell, so prefix the script with `!` at the prompt:

```text
! crew-init
! crew-status
```

The output lands in the conversation, so Claude sees it too. You can also just ask Claude ("run crew-status") and it runs the script the same way.

**2. In your own terminal, once per shell.** Use the full path from the pointer file:

```sh
"$(cat ~/.claude/crew-root)/bin/crew-init"
```

**3. In your own terminal, everywhere (recommended).** Add crew's `bin/` to your PATH in your shell's startup file, then open a new terminal:

```sh
# ~/.zshrc (zsh, the macOS default)
[ -f ~/.claude/crew-root ] && export PATH="$(cat ~/.claude/crew-root)/bin:$PATH"
```

Other shells take the same line in their own file:

| Shell | File | Line |
|---|---|---|
| zsh | `~/.zshrc` | the line above |
| bash (Linux, WSL, Git Bash on Windows) | `~/.bashrc` | the line above |
| fish | `~/.config/fish/config.fish` | `test -f ~/.claude/crew-root; and fish_add_path (cat ~/.claude/crew-root)/bin` |

The line reads the pointer at every new shell, so it keeps working after plugin updates move the install. Check it with `command -v crew-init`.

All scripts print what they did and what to run next. The rest of this guide writes scripts bare (`crew-status`); run them whichever way you set up.

## Set up a project

Do this once per repo, from the repo's root folder.

1. **Init.** Run `crew-init` (or `! crew-init` inside Claude). It:
   - merges crew's settings into `.claude/settings.json` (your existing values win),
   - adds `.crew/`, `.claude/state/` and `.claude/settings.local.json` to `.gitignore`,
   - copies a `CLAUDE.md` template if you have none,
   - offers to install mattpocock-skills (asks in a terminal; inside Claude it prints the install command instead, and never installs silently).
2. **Restart Claude Code** in the project so the new settings load.
3. **Pick a tracker.** Run `/setup-matt-pocock-skills` once and choose local tickets (`.scratch/`) or GitHub issues.
4. **Fill `## Stack` in `CLAUDE.md`.** Workers and `/crew:ship` run its **Test**, **Lint** and **Build** lines to check their work, and the auto-format hook runs its **Format** line after every edit. Leave a line empty and that check is skipped, so fill in every command your project has.
5. **Check.** `crew-doctor` lists anything missing for the backend crew will use.
6. **Commit the setup:** `.claude/settings.json`, `.gitignore`, `CLAUDE.md`.

## Shape the work into tickets

Talk the idea through with Claude until it is clear, then run `/crew:plan <spec or ask>`. It runs on opus for that one turn, has `crew:researcher` look up current versions and APIs when the feature picks a library (registries and Context7 first, since training data is stale), has `crew:scout` write `.crew/notes.md`, slices with `/to-tickets`, brings every ticket up to the bar below, and prints the `crew-run` lines without dispatching. Opus spends a few turns so haiku can do the rest.

By hand, the same pieces:

- `/to-spec` turns the conversation into a spec.
- `/to-tickets` slices the spec into tickets with acceptance criteria and `Blocked by:` lines.
- `/triage` labels them. A ticket marked `ready-for-agent` whose blockers are done shows on the board's **Ready** column.

Crew has no ticket format of its own, only a bar a local ticket must meet before `crew-run` dispatches it (template: `templates/ticket.md`):

| Heading | What it holds |
|---|---|
| Behavior (or Acceptance criteria) | Exact inputs -> outputs, edge cases, errors |
| Files | Each path and what changes in it; what not to touch |
| Tests first | Test file, case, expected result; each fails until the change exists |
| Checks, Context | Extra commands; `file:line` of the pattern to copy |
| `Why not split:` line | Only for `--size l`, which goes to sonnet (about 20x haiku) |

A ticket without the first three headings, or `size l` without the reason, is refused with what is missing (`--force` overrides). GitHub issues named as `#N` or by URL are checked the same way through `gh`; if `gh` cannot read one, `crew-run` warns and goes on.

mattpocock-skills records the tracker in `docs/agents/issue-tracker.md`:

| Tracker | Where tickets live | Board reads |
|---|---|---|
| Local | `.scratch/<feature>/issues/NN-slug.md` with `Status:` and `Blocked by:` lines | the files |
| GitHub | issues with `ready-for-agent` / `needs-triage` / ... labels | `gh issue list` (cached 120s) |

If several tickets touch code nobody has explored, have `crew:scout` write what it finds to `.crew/notes.md` first. Every brief includes it, so workers stop re-exploring the same code.

**Small tickets with clear criteria are what make haiku good enough. Big vague tickets are what make you pay for opus.**

## Dispatch workers

```text
/crew:run <ticket, feature or spec>
```

It slices big asks with `/to-tickets`, sizes and labels each ticket, and starts one worker per unblocked ticket by calling:

```sh
crew-run <slug> "<ticket ref + one-line goal>" --size s|m|l --label <label> [--delivery direct-pr|local-only]
```

What happens per ticket:

1. A worktree at `.crew/worktrees/<slug>` on branch `crew/<slug>` (inside the repo, so its folder trust covers it; excluded from git status).
2. A brief at `.crew/state/tasks/<id>/brief.md`, copied into the worktree as `.crew-brief.md`: the task, the full text of any local ticket it names, `.crew/notes.md`, the last 20 lines of `.crew/lessons.md`, the done criteria, and the required last line (`CREW_DONE`, `CREW_BLOCKED: <question>`, `CREW_FAILED: <why>`).
3. An interactive `claude` on the routed model, in auto permission mode, in a new terminal: a tab in the Herdr app under the `crew-<repo>` space.
4. `crew-watch` starts if it is not running, and exits by itself when nothing is.

Models: haiku by default, `size l` to sonnet, `spec` and `architecture` labels to opus (see [routing](#routing-and-escalation)).

Limits: a new task is refused while `max_parallel` (7) workers are in flight or blocked, or once the 5h window is past `pause_at_5h` (85%) or the weekly one past `pause_at_7d` (95%). `--force` overrides; `--escalate` is never refused. See [one Pro plan](#run-on-one-pro-plan).

How a worker works (from its brief): **tests first, tests batched.**

1. Write the ticket's tests, run only those files once to see them fail, commit them.
2. Implement across all the files without running tests after each edit.
3. Commit, run `crew-check` once (lint, build, full suite, guard); on FAIL fix everything it lists in one pass and run it once more.

Done means `crew-check` prints `CHECKS: PASS`; `GUARD: PASS` follows from the tests coming first. The result is cached per commit, so `/crew:land` and `crew-land` do not rerun the suite.

Delivery: `direct-pr` (default) means the worker pushes and opens a PR; `local-only` means it only commits, and you merge it when landing.

Workers run in `auto` permission mode: Claude Code's classifier approves routine commands such as running tests, and crew's guards still block destructive ones.

**Dispatch and walk away. The workers do not need you watching; they need you answering.**

## Watch without interrupting

| View | What |
|---|---|
| `/crew:board` | `.crew/board.html`: backlog, ready, running, needs you, review, done. Running cards show the worker's latest screen line and cost so far; review cards show the PR's CI state; cards whose branches touch the same files say so (`overlaps` or `CONFLICTS`). Refreshes every 10s. |
| Task page | Click a running card: the worker's last action, todo checklist, last 20 actions, commits, changed files, event timeline, and the commands to act on it. |
| Band | One line above your prompt in every session of the project, then a line per running worker (up to 3): slug, todo progress, last action. A toast when a worker finishes, blocks or fails. Appears after `/reload-plugins` or a restart. |
| `crew-ask` | `crew-ask <slug\|all> "<question>"`: a side question answered by haiku from the worker's status, about a cent, without interrupting it. `--context` prints the status without calling a model. Also `/crew:ask`. |
| `crew-status` | Open tasks (model, attempt, live cost, todo, last action), pending events, overlapping branches, outcomes per model and label, and the total. `--all` includes closed tasks. Also `/crew:status`. |
| Desktop alerts | Every event raises a notification titled with the slug. `CREW_NO_NOTIFY=1` turns them off. |
| The worker's tab | Live in the Herdr app (hc backend); `hc attach <t>` from any shell. herdr backend: `herdr attach --session crew`; tmux: `tmux attach -t crew`. |

Background subagents (the Agent tool) run inside your main Claude process and have no tab; crew uses them only for quick read-only lookups (`crew:scout`).

**Resist typing into a worker's tab to steer it. Send the correction with `crew-send` so it is in the log, or fix the ticket.**

## Answer events

Events reach your session by themselves: the worker's Stop hook and the watcher write `.crew/state/wake-queue/`, and your session's Stop hook continues your turn once with all pending events, most urgent first, each with its next command. A fully idle session is not woken: the band's toast and the desktop alert tell you, and the event waits for your next message.

| Event | Do |
|---|---|
| `DONE` | `/crew:land <slug>` |
| `BLOCKED: <question>` | `crew-send <slug> "<answer>"` |
| `idle` (stopped without an outcome line) | read its last words in the event, then `crew-send` |
| `FAILED: <why>` | `crew-run --escalate <slug> "<what went wrong>"` restarts the same worktree on the next model up |
| waiting on a permission prompt | open its tab and answer there; `crew-send` cannot type into a prompt |
| exited without an outcome | look at its tab; escalate or abandon |
| stale (no screen or commit change for 15 min) | look at its tab; `crew-send` or escalate |
| over budget | the worker was stopped, worktree kept; escalate, or raise `budget_usd` |

**Turn-end guard:** if tasks are in flight and `crew-watch` is not running, your session is told once to run `crew-watch --bg` before it ends its turn.

Let the turn end. Your session is woken by the next event; it does not need to poll.

## Land finished work

```text
/crew:land <slug>
```

First `crew-check` runs in the worktree, for zero tokens:

| Line | Means |
|---|---|
| `CHECKS` | Lint, Build, Test from `## Stack`: PASS, FAIL or SKIPPED each. FAIL goes straight back to the worker; no review is spent on a red branch |
| `GUARD` | the changed non-test files are put back to the base for a moment and Test runs with the new tests. `PASS`: the tests fail without the change, so they guard it. `WEAK`: they pass anyway. `NONE`: no test changed |
| `RISK` | `high` for more than 300 changed lines, dependency manifests, CI files, `CLAUDE.md` / `AGENTS.md` / `.claude/`, deleted tests or added skip markers; otherwise `low` |

Then `crew:reviewer` reads the diff against the ticket, with that output (it does not rerun tests). Haiku reviews only a low-risk change whose new tests fail without it (`RISK: low` and `GUARD: PASS`); everything else gets sonnet.

- **FLAWED:** `crew-land --flawed <slug> "<lesson>" "<check>"` logs the verdict and appends the lesson to `.crew/lessons.md`, which later briefs include, with the lint rule or test the reviewer thinks would catch it. The unmet criteria go back to the worker; a second FLAWED on the same attempt escalates it to the next model.
- **DONE:** `crew-land` delivers it. `direct-pr` pushes and opens a PR; `local-only` fast-forwards your current branch after you agree (`crew-land <slug> --merge`). By hand, add `--reviewed` once the reviewer said DONE, or it notes that no review was recorded. Then the worktree and terminal are removed and the ticket is closed in the tracker.

`crew-land` refuses whenever work could be lost, and removes nothing when it refuses:

| Case | Refused when |
|---|---|
| any | the worktree has uncommitted changes (ask the worker to commit) |
| any | `crew-check` fails (`--ignore-checks` to override) |
| `direct-pr` | `git push` fails, or no PR exists and `gh pr create --fill` fails, or the PR's checks are failing (`--ignore-ci` to override) |
| `local-only` | `--merge` not given, or the fast-forward merge fails |

Before landing, `crew-land` notes any other open branch that touches the same files, and whether merging both would conflict, with the `crew-send <other> "rebase on <branch>"` to run next.

To drop a task: `crew-land <slug> --abandon`. Uncommitted edits are discarded; the branch and its commits are kept unless already merged.

**Land one at a time, in the order the board's review column shows. Overlap warnings are cheapest to act on right after a land.**

## Close out and push the project

When the board's running, needs-you and review columns are empty:

1. **Merge the PRs** (`direct-pr`). Merge each landed PR on GitHub, then bring your main branch up to date:
   ```sh
   git switch main && git pull
   ```
2. **Push local merges** (`local-only`). `crew-land --merge` only fast-forwarded your local branch, so push it:
   ```sh
   git push
   ```
3. **Your own changes.** Anything you edited in your main session (docs, config, the setup commit) goes out with:
   - `/crew:ship`: runs `crew-check` (lint, build, test, guard, risk), commits, pushes and opens a PR. Refuses on `main`, so branch first.
   - `/crew:commit`: stages, commits and pushes without the gate.
4. **Check nothing is left.** `crew-status` should show no open tasks and no pending events. `crew-status --all` shows the closed ones with their cost; its `total` line is what the project cost in API-equivalent terms.
5. **Tidy up.** Turn each `| check:` lesson into the lint rule or test it names (`crew-status` counts them), then prune `.crew/lessons.md` to the lessons that still apply (briefs carry its last 20 lines). Close or re-slice tickets that kept coming back `BLOCKED`.
6. **Taking a break mid-project?** Run `/crew:checkpoint`. It writes `.claude/checkpoint.md`, and your next session opens with it.

`.crew/` is gitignored, so nothing crew wrote while running ends up in your repo.

## A real run, start to finish

This is a recorded run on a throwaway project (`crew-trial`, a bash text tool called `textkit`), not a mock-up. Every line below is what crew printed. It used the current plugin: the ticket bar, the test-first brief, `crew-check`, the haiku reviewer and the lessons loop.

**1. Set up.** `! crew-init`, then fill the three `## Stack` lines (`Test`, `Lint`, `Build`) in `CLAUDE.md`. `crew-check` reads them.

**2. Write tickets.** Three files in `.scratch/textkit/issues/`: `01-slug`, `02-count`, and a deliberately vague `03-vague` ("make textkit better"). The first two follow `templates/ticket.md`: Behavior, Files, Tests first, Checks, Context.

**3. The bar refuses the vague one**, before any token is spent:

```text
crew-run: ticket .scratch/textkit/issues/03-vague.md lacks: Files, Tests first. Add them (template: .../templates/ticket.md), or --force
```

**4. Dispatch the two real ones.** Both start on haiku, each in its own worktree and tmux window:

```text
started slug: model=haiku effort=medium attempt=1 backend=tmux target=crew:slug
started count: model=haiku effort=medium attempt=1 backend=tmux target=crew:count
```

`crew-status` then listed `conflict  count + slug  textkit`: both tickets edit the same file, so land one and rebase the other.

**5. The workers finish in about a minute each.** Each wrote its tests first and committed them, implemented, then ran `crew-check`. The `slug` worker's first tests were too loose (`GUARD: WEAK`: they passed without the change). It tightened them until `GUARD: PASS` on its own, before reporting `CREW_DONE`. Cost: `$0.0097` for `slug`, `$0.0155` for `count` (API-equivalent; a plan bills differently).

**6. Review, then land.** `crew-check` said `CHECKS: PASS`, `GUARD: PASS`, `RISK: low`, so the haiku `crew:reviewer` ran. Both diffs came back **FLAWED** with the same real bug: the code copied `echo "$*"` from the existing `upper` case, and `echo` reads a leading `-n` as a flag, so `textkit count -n` printed `0`, not `1`. Both passed their tests because no test used a dash-leading argument.

```text
$ crew-land --flawed count 'Shell commands that take user text: use printf "%s\n" "$*", never echo' 'test: textkit count -n -> 1'
FLAWED (1/2 on attempt 1). next: crew-send count "<the unmet criteria>"
lesson proposes a check: make it a lint rule or test, not more prose
```

**7. Fix loop.** `crew-send count "..."` put the unmet criterion in the worker's tab. It added the dash test first, watched it fail, fixed the code, re-ran `crew-check` and reported done again. `crew-land count --merge` then fast-forwarded it into `main`.

**8. The lesson carries over.** The flaw was also in the already-landed `slug`. A new ticket (`04-slug-dash`) fixed it, and its brief already contained the lesson under "Lessons from past attempts". Reviewer verdict: DONE. Landed.

**9. Land order matters.** `crew-land count --merge` right after landing `slug` was refused: `fast-forward of 'crew/count' failed (diverged?); nothing was removed`. `crew-send count "rebase on main..."` had the worker rebase and keep both cases, then it landed.

**10. Docs.** `crew:docs` (haiku) listed the three commands in the README. It said which examples it could not run (its shell was denied), so we ran them and they matched.

**Totals** from `crew-status`:

```text
haiku  feature  4 runs  0 not done  1492745 in / 10283 out tok  $0.03
haiku  fix      1 runs  0 not done  272811 in / 1761 out tok    $0.01
review: haiku  landed 3  first-pass 2/3  FLAWED reviews 1
```

Three tickets landed, one reviewer catch, about four cents. The cost lines count tokens across a worker's whole session, so a ticket that was sent back shows the cumulative total.

**What the run showed, and what changed because of it**

- **Land order.** The first landing happened before its review came back, so the bug reached `main` and needed ticket 04. `/crew:land` reviews first. Fixed: `crew-land` now prints `note: no review recorded` unless you pass `--reviewed`, which `/crew:land` does after `crew:reviewer` says DONE. It warns, never refuses.
- **Reviewer limits.** The reviewer's shell is read-only git, so it cannot run `crew-check`; `/crew:land` pastes the output in. Fixed: the agent now says "crew-check not provided" instead of guessing, and never marks a criterion that depends on it as met. By hand, run `crew-check <worktree>` first.
- **First-run dialogs.** A new repo asks the worker "trust this folder" and then "external imports". Both wait in the worker's tab; this run sat about 10 minutes. Fixed in part: `crew-status` now prints a `== maybe stuck ==` line for a worker with no API call after 3 minutes (`CREW_STUCK_SECS` to change). Crew cannot answer the dialogs for you: they are your trust decision. Answer once per repo.
- **`--backend none`.** It used to pass the ticket gate and then die for a good ticket. Fixed: it is now a check-only run that prints `ok: <slug> passes the gates; would run model=...` and starts nothing.
- **Stale session.** `crew:docs` and `crew:researcher` appear only after `/reload-plugins` or a new session. Documented only; a running session cannot pick up new agents. Headless works without that: `claude -p --plugin-dir <crew> --agent crew:docs "..."`.
- **Not exercised in this run:** `/crew:plan`, `--go`, `crew:researcher` and the dependency-vet step (the project has no dependencies).

## Keep it cheap

- One ticket, one worker, one branch. Never two workers on one ticket.
- Ask about a worker with `crew-ask`, not by reading its worktree in your session.
- Escalate on evidence, not on a hunch: one failure is a retry, a pattern is a rule. When `crew-status` prints a `FLAG` (haiku failing a label more than `flag_failure_rate`), add a rule to `.crew/dispatch.json` so that label starts on sonnet.
- Ask other models read-only questions with `/crew:offload` (opencode, agy, codex) instead of spending your own context.
- Once a week, read the `total` line of `crew-status`: the API-equivalent cost per model tells you where the money goes, even on a plan.
- Before a long break or when usage nears its limit, `/crew:checkpoint`. Crew forces one at 85% of the 5-hour or 95% of the weekly window.

## Run on one Pro plan

A Pro plan's 5-hour and weekly limits are shared by everything on the account: claude.ai, your session, every worker and every subagent ([costs](https://code.claude.com/docs/en/costs)). Crew's defaults fit that:

- **The usage pause is the real budget**, not the worker count. Haiku workers use a small share of the limit, so several fit; up to 7 run at once by default (`max_parallel` in `.crew/dispatch.json`). Raise it when you need more parallelism; the pause still stops new work before the wall.
- **Pause before the wall.** New dispatches stop at 85% of the 5h window and 95% of the weekly one; your session is made to `/crew:checkpoint` at the same points. Escalations and landing still work.
- **Haiku first.** Workers, `crew:verifier`, `crew-ask` and reviews of small, test-proven changes run on haiku; sonnet takes `size l` and every other review.
- **Who does what.**

  | Role | Model |
  |---|---|
  | Plan and write tickets | opus, through `/crew:plan` (that turn only) |
  | Orchestrate: dispatch, answer, land | sonnet, your main session |
  | Implement `s` / `m` tickets | haiku |
  | Implement `l` tickets (could not be split) | sonnet |
  | Read logs, CI output, docs, big files | haiku: `crew:verifier`, `crew:scout`, `crew-ask` |
  | Current versions and APIs before tickets | sonnet: `crew:researcher` (`ctx7` and Firecrawl optional) |
  | Review | haiku for low-risk, test-proven changes; else sonnet |
  | Escalate | next rung, on FAILED or a second FLAWED review, or `crew-run --escalate` by hand |

- **Opus writes, haiku builds.** Pro includes Opus; it draws on the same limits faster, so it spends a few turns on tickets exact enough that haiku finishes them. A vague ticket costs more: haiku explores, fails, and escalates. `spec` and `architecture` labels also go to opus.
- **Gates cost nothing.** `crew-check` is shell: a worker that loops on it until green spends no review tokens, and a red branch never reaches the reviewer.
- **Your own session:** `/clear` between unrelated tasks; leave exploration and big reads to `crew:scout` and `crew:verifier` (haiku); do not edit `CLAUDE.md` or a brief mid-run (it breaks the prompt cache).

## Delegate or do it inline

Every agent in crew, the orchestrator and the workers alike, decides per piece of work whether to hand it off or do it inline. A hand-off costs a brief and a fresh context load, and returns only a summary. So:

- **Delegate** when the work reads a lot but you need only the conclusion (a log, a doc, an unfamiliar area of more than 3 files, a web lookup), when it is independent of what you do next, or when a cheaper model does it as well (research, verification, review).
- **Do it inline** when it is small (under about 50 lines of reading), when it needs the context you already hold, when you need the result for your very next edit, or when the brief would cost as much as the work.
- **Never hand off writing the code of your own ticket.**

| Work | Who does it | Inline or delegate |
|---|---|---|
| Write the code | **The crew worker**: one interactive `claude` per ticket in its own worktree, started by `crew-run` (haiku by default, sonnet for `size l`, opus for `spec`/`architecture`). This is the only agent that implements | Inline for a one-line fix in your own session; otherwise a worker |
| Build, lint, test | `crew-check`: shell, no model | Always the script; no agent reads a suite |
| Verify a failure | `crew:verifier` (haiku) | Delegate when the log is long; read it yourself when it is a few lines |
| Research | `crew:researcher` (sonnet) for current versions and approach; `crew:scout` (haiku) or `crew-scout` for "where is X" | Delegate; inline only for a file you already have open |
| Review | `crew:reviewer` (haiku or sonnet by risk) | Always delegate: fresh eyes judge the diff, not your story about it |
| Plan and write tickets | `/crew:plan` on opus | Inline in that turn; delegate only its exploration to scout and researcher |
| Keep docs true | `crew:docs` (haiku) after a batch lands and in `/crew:ship` | Delegate |
| A question about a running worker | `crew-ask` (haiku) | Delegate |

Sub-agents are Claude Code's own (`crew:scout`, `crew:verifier`, `crew:reviewer`, `crew:researcher`, `crew:docs`), spawned through the Agent tool. For a shell, including a worker or another tool such as Codex, `crew-scout "<question>" [--web] [--deep]` runs the same read-only haiku lookup headlessly and prints at most 15 lines. `crew-offload` sends a read-only question to another provider's quota.

## What runs by itself

| Step | Automatic how |
|---|---|
| Watch workers, usage, budget | `crew-watch`, started by `crew-run`; zero tokens |
| Gate before DONE | A worker's Stop hook runs `crew-check` when it says `CREW_DONE`. On FAIL it hands the failures back to the worker once; a second failure reports FAILED so the orchestrator escalates |
| Bring events to you | The orchestrator's Stop hook (DONE, BLOCKED, FAILED, idle) |
| Dispatch after planning | `/crew:plan <spec> --go` runs the `crew-run` lines |
| Escalation brief | `crew-run --escalate` adds a haiku summary of what the last attempt did |
| Dependency check, review, docs | `/crew:land` runs them in order |

You still decide: what to build, merging local-only work, and `--force`.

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

- `crew-run --escalate <slug> ["<note>"]` kills the worker, appends attempt N with the last outcome and your note to the brief, and relaunches the **same worktree** on the next model in `ladder`. The branch keeps the earlier attempt's commits.
- Every outcome is logged with model, label, size and tokens. `crew-status` prints a `FLAG` when haiku fails more than `flag_failure_rate` of 3 or more runs on a label.
- **Cost:** `prices` (USD per million tokens, API list prices) turn each worker's transcript into an API-equivalent estimate, live on the board and in `crew-status`. On a subscription you pay the plan; the number is for comparing models and tickets.
- **Lean workers:** `worker_setup: "lean"` (default) starts workers with only project settings, no user plugins and no MCP servers, which halves the context every turn pays for. Workers then do not get your user-level permission allowlist or plugins. `"full"` starts them like your own session.
- **Budget:** the watcher stops any worker whose estimate passes `budget_usd` for its attempt, keeps the worktree, and reports `FAILED: over budget`. `null` turns it off.
- **Permissions:** `permission_mode` (default `auto`). With `acceptEdits` a worker stalls on its first test run.
- `env.CLAUDE_CODE_SUBAGENT_MODEL=haiku` (from `crew-init`) makes any subagent without a model run on haiku.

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

`auto` picks the first installed (opencode, agy, codex). A question that looks like it holds a secret is refused, since it leaves the machine. Answers over 4000 characters are cut with a note; the full answer is in `.crew/state/offload/`. Treat answers as leads and check what they cite.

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

All in the project, never in the plugin, except the one pointer file.

| Path | What |
|---|---|
| `~/.claude/crew-root` | the plugin's install path, for the statusline and your shell PATH |
| `.crew/state/backlog.json` | tasks: slug, branch, worktree, backend, terminal, model, attempt, status |
| `.crew/state/log.jsonl` | one line per start, outcome (with tokens and cost), event, question asked, escalation, land, offload |
| `.crew/state/tasks/<id>/brief.md` | the worker's brief |
| `.crew/state/tasks/<id>/live.json`, `ci.json` | the worker's last screen line, last actions, todo progress and cost; PR check cache |
| `.crew/task/<slug>.html` | per-task page |
| `.crew/worktrees/<slug>/.crew-todo.md` | the worker's checklist (`- [ ]` / `- [x]`), excluded from git |
| `.crew/state/overlaps.tsv` | open branches touching the same files |
| `.crew/state/wake-queue/` | pending events |
| `.crew/worktrees/<slug>/` | worker worktrees (`.crew-task` marks them) |
| `.crew/board.html` | the board |
| `.crew/notes.md`, `.crew/lessons.md` | shared exploration notes, reviewer lessons (`\| check: ...` marks one that should become a lint rule or test) |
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
| `crew-init: command not found` | it is a script, not a slash command: `! crew-init` inside Claude, or [add crew to your PATH](#running-crews-commands) |
| Typing `crew-init` in Claude makes it search | same: prefix it with `!` |
| `~/.claude/crew-root` missing | start `claude` once with the plugin enabled; the SessionStart hook writes it |
| `marketplace add` says the source does not match `extraKnownMarketplaces` | the marketplace is already registered from another source (for example a local folder); the plugin is installed, nothing to do |
| A worker sits at "trust this folder" (then "external imports") | first run in a new repo: answer both once in its tab; later workers are covered. `crew-status` shows `in-flight` at `$0.00` until you do |
| `crew-send` fails | the worker is on a prompt; open its tab |
| `crew-status` prints `maybe stuck` | the worker has made no API call for 3 minutes: open its tab; it is probably at a first-run dialog |
| `slug ... already has an open task` | land or abandon it, or pick another slug |
| `git worktree add` fails for a reused slug | an abandoned branch with commits still exists: delete `crew/<slug>` or pick another slug |
| `crew state lock held >5s` | no crew command running: `rmdir .crew/state/backlog.json.lock.d` |
| Band not showing | `/reload-plugins` or restart; it draws only while the project has open tasks |
| Offload returns nothing | run the tool once interactively to log in |
