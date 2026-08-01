<h1 align="center">claude-crew</h1>

<p align="center">Opinionated Claude Code starter kit — plus a crew system that spawns isolated Claude Code workers to ship tasks in parallel.</p>

Clone it, run the install script, answer five questions, start building. When you need more than one pair of hands, `/spawn` a worker into its own git worktree and let it work while you keep talking to the main session.

## What you get

| Category         | What's included                                                                                                                                                             |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Memory**        | `CLAUDE.md` with canary, error protocol, context rules — committed, teammates see the same thing                                                                            |
| **Crew**          | `crew/` — spawn Claude Code workers into isolated git worktrees (herdr or tmux), watch them with a tokenless Stop-hook loop, land finished work as a PR or a local merge. See [crew/docs/README.md](crew/docs/README.md). |
| **Token tools**   | RTK (89% avg CLI output compression) · Caveman (70% response compression) · ctx7 (live library docs)                                                                        |
| **Skills**        | addyosmani/agent-skills (24 lifecycle skills) · mattpocock/skills (grill-me, handoff, tdd, git-guardrails, write-a-skill) · Ponytail (anti-overengineering). Full trigger-phrase guide: [SKILLS.md](SKILLS.md) |
| **Hooks**         | session-start · notify · log-bash · pre-deploy-guard (lint + test gate) · privacy-guard (blocks reads of .env/ssh keys/secrets) · git-guard (reasoned block on force-push/reset --hard/git clean/rm -rf) · auto-format · keep-going · crew-stop-check (surfaces crew events) · statusline (model/repo/branch/mode/context%/rate-limit%) |
| **Rules**         | `.claude/rules/` — glob-scoped domain rules, plus `agent-output-conventions.md` (always-on: no silent truncation, explicit empty states, next-step suggestions on all agent-facing output) |
| **Commands**      | `/commit` `/pr` `/ship` `/plan` `/checkpoint` `/batch` `/review` `/verify` `/spawn` `/crew-status` `/crew-send` `/crew-teardown`                                            |
| **Workflows**     | `.claude/workflows/` — dynamic multi-step JS scripts Claude writes, become `/<name>` commands (empty until you need one)                                                   |
| **Agents**        | ReadOnly · BuildValidator · LogAnalyzer · Researcher · CodeReviewer · DocWriter                                                                                             |
| **Logs**          | Decision log · error log · bash audit trail · checkpoint system                                                                                                             |

## How it works day-to-day

### Opening a session

The `session-start` hook fires automatically. It sets your terminal tab title to the current git branch and surfaces any in-progress checkpoint so you start oriented without re-reading context. The statusline shows model, repo, branch, active mode, context %, and rolling usage limits on every render — see [Statusline](#statusline) below.

### During a task

- **Before anything non-trivial:** `/plan` — scaffolds `Goal / Constraints / Acceptance Criteria / Unresolved Questions` in `.claude/plans/`
- **Unfamiliar library:** Claude uses `npx ctx7 library <name> <query>` before writing any API calls — never guesses from training data
- **Files are formatted on every write** — the `auto-format` hook runs `PROJECT_FMT` in the background, invisible
- **All bash commands are logged** to `.claude/bash.log` — full audit trail, no effort required
- **Context getting long:** `/caveman` halves output verbosity. Before stopping: `/checkpoint` saves exact state
- **Need parallel hands:** `/spawn "fix the flaky login test"` puts a Claude Code worker in its own worktree and keeps working while you do something else — see [Crew](#crew)

### Finishing a task

- Every completed task ends with `[Canary:PROJECT_NAME:TASK_NAME]` — the `keep-going` hook checks for it and nudges Claude to continue if it's missing
- `/handoff` instead of `/compact` — precise surgical session doc, not lossy compression

### Shipping

```
/ship
```

That's it. Runs lint → build → test → commits → opens a PR. Stops at the first failure.

Or deploy directly — `pre-deploy-guard` intercepts the deploy command and runs your lint and test suite first. Blocks with a reason if anything fails.

### Code review

```
/review
```

Invokes the `CodeReviewer` agent on your current diff. Returns a structured report with severity-tagged issues. You decide what to act on.

### Working with teammates

Commit `.claude/` and `crew/` — your teammates get the same hooks, agents, commands, and crew tooling automatically. They run through `ONBOARDING.md` to set up their local settings and understand what everything does.

## Crew

`crew/` spawns extra Claude Code sessions ("workers") into isolated `git worktree`s, watches them, and lands finished work — so you're not stuck babysitting one task at a time.

```sh
crew/bin/crew-doctor              # check backend deps (herdr by default, or tmux)
crew/bin/crew-watch &             # start the poll loop once, in the background
crew/bin/crew-spawn fix-login "fix the flaky login test"
crew/bin/crew-status              # backlog + pending events
crew/bin/crew-teardown fix-login  # refuses until the work is committed and landed
```

Or the slash-command form inside Claude Code: `/spawn`, `/crew-status`, `/crew-send`, `/crew-teardown`.

- **Backends:** [herdr](https://herdr.dev) (default — agent-native terminal, richer state) or tmux (fallback, no extra install). Both implement the same adapter contract — see [crew/docs/backends.md](crew/docs/backends.md).
- **Isolation:** every task gets `git worktree add ../crew-worktrees/<slug>`, distinct from your main checkout and every other task — the supervisor session never edits your project directly.
- **Delivery:** `direct-pr` (default — pushes + opens a PR) or `local-only` (fast-forward merge after explicit confirmation).
- **Supervision:** `crew-watch` polls in the background at zero LLM cost; only real events (a commit landed, a worker went stale, a worker finished) get surfaced to you, via the `crew-stop-check` Stop hook.

Full docs: [crew/docs/README.md](crew/docs/README.md) (quickstart), [crew/docs/lifecycle.md](crew/docs/lifecycle.md) (spawn → watch → teardown state machine), [crew/docs/backends.md](crew/docs/backends.md) (adapter contract, herdr/tmux setup), [crew/docs/hooks.md](crew/docs/hooks.md) (what the Stop hook can and can't do — read this before assuming it works like a push notification).

**Platform note:** crew's scripts are bash — on native Windows they need WSL or Git Bash. The tmux backend specifically only works inside WSL/Linux/macOS (no native Windows tmux). herdr has its own cross-platform client — check [herdr.dev](https://herdr.dev) for your platform before picking it as the backend on native Windows.

## Statusline

Two lines, every render:

```
[Sonnet 5] claude-crew main*
default/high | 34% ctx | 5h:12% | 7d:41%
```

Line 1: model, repo name, git branch (`*` if dirty), plus `wt:<name>` if Claude Code's own worktree feature is active and `agent:<name>` if the current session is a subagent. Line 2: active output style / reasoning effort ("mode"), `⚡` prefix if fast mode is on, context-window usage (color-coded: green <50%, yellow <80%, red ≥80%), and rolling 5-hour/7-day rate-limit usage. Implementation: [.claude/hooks/statusline.sh](.claude/hooks/statusline.sh).

## Requirements

- Node.js 18+
- Rust + Cargo (for RTK)
- Claude Code installed and authenticated
- `git`, `gh` (GitHub CLI) for `/commit`, `/pr`, `/ship`, and crew's `direct-pr` delivery mode
- `jq` for the statusline and crew
- For crew: [herdr](https://herdr.dev) (default backend) or `tmux` (fallback) — see [crew/docs/backends.md](crew/docs/backends.md)

## Install

**macOS / Linux / WSL:**

```bash
git clone https://github.com/moneytosms/claude-crew my-project
cd my-project
chmod +x install.sh && ./install.sh
```

**Windows:**

```powershell
git clone https://github.com/moneytosms/claude-crew my-project
cd my-project
.\install.ps1
```

The script installs all tooling, checks crew's backend deps (non-fatal — you can add herdr/tmux later), wipes the template git history, inits a fresh repo, then opens Claude to ask you five questions: project name, description, runtime, formatter, and canary codename. That's the only interactive step.

On native Windows, hooks and crew are `.sh` scripts — `install.ps1` checks for WSL and warns you to `chmod +x` them there (or in Git Bash) if it can't reach WSL itself.

## Adopting into an existing project

Already have a repo with its own `.git` and `CLAUDE.md`? Don't use `install.sh` — it wipes git history. Use `install-existing` instead: it never touches `.git`, backs up your existing `.claude/` before replacing it, adopts `crew/` if you don't already have it, and asks Claude to reconcile anything from the backup plus merge `CLAUDE.md` knowledge into yours (your file stays the base).

**macOS / Linux / WSL:**

```bash
git clone https://github.com/moneytosms/claude-crew /tmp/claude-crew
cd /tmp/claude-crew
chmod +x install-existing.sh
./install-existing.sh /path/to/your/existing/project
```

**Windows (PowerShell):**

```powershell
git clone https://github.com/moneytosms/claude-crew C:\temp\claude-crew
cd C:\temp\claude-crew
.\install-existing.ps1 -Target C:\path\to\your\existing\project
```

What it does:
1. If you have an existing `.claude/`, backs it up to `.claude.backup-<timestamp>/`, then writes the template's `.claude/` (hooks, agents, commands, rules) in its place
2. If you don't already have a `crew/` directory, copies it in; leaves an existing one alone
3. Same for `.mcp.json` — backed up to `.mcp.json.backup` if present, then overwritten
4. Creates `.claude/settings.local.json` from the example if missing
5. `chmod +x` on hooks and crew scripts (Linux/WSL/macOS directly; on Windows, run that step yourself in WSL/Git Bash afterward)
6. If you have no `CLAUDE.md`, copies the template's in as a starting point
7. Opens Claude in your project with one prompt that does three things: merges useful template `CLAUDE.md` sections into yours (your file is the base, nothing overwritten or restructured); detects your stack (package.json, pyproject.toml, Cargo.toml, go.mod, Gemfile, pom.xml/build.gradle, *.csproj, etc.) and fills the `RTK wrappers` line under `## Stack` with the real `rtk` subcommands for what's actually present; and reconciles the `.claude.backup-*/` — ports back anything project-specific (custom hooks/agents/commands/rules) you had before, then deletes the backup and the reference copy

Nothing is committed for you — review the diff (`git status`, `git diff`) and commit when happy.

## After install

1. **Fill in the rest of `CLAUDE.md`** as the project takes shape — Test, Lint, Build, Deploy commands
2. **Create `.claude/rules/`** files as major directories emerge — see `rules/example.md` for the format
3. **Teammates:** run through `ONBOARDING.md` to get their local settings configured
4. **Read [SKILLS.md](SKILLS.md)** — exact trigger phrases for every bundled/recommended skill, and how to combine them
5. **Run `crew/bin/crew-doctor`** to confirm your crew backend is ready, if you plan to spawn workers
6. **Run `/ponytail-audit`** once the codebase has real code — finds complexity to cut
7. **Check `rtk gain`** after a few sessions — shows your actual token savings

## What's not included

- **MCP servers** — add to `.mcp.json` (team-shared, committed) or `settings.local.json` (personal)
- **CI/CD** — `/ship` handles local → remote; pipeline config is project-specific
- **Issue tracker** — add mattpocock's triage skills if needed
- **`no-mistakes`-style CI-gated crew delivery** — crew only supports `direct-pr`/`local-only`; a third gated mode would need a proprietary external CLI this repo doesn't have access to

## License

MIT — see [LICENSE](LICENSE).
