# claude-crew revamp: solo software factory

Status: **All phases (0-4) done** (2026-12-05, branch `feat/factory-revamp`, not pushed). Owner decisions recorded under **Decisions**.

## Phase 4: done and verified

| Change | Verified |
|---|---|
| Docs: README (front page), `docs/guide.md` (the one manual, incl. Herdr visibility answer, events table, routing, landing, offload, config, files, platforms, troubleshooting), `docs/hooks.md`, `docs/AUDIT.md` (every component: kept / merged / rewritten / removed), `docs/ROUTE.md` (route recommendation); Pages site `docs/index.html` body rewritten on the same design | link check; HTML tag balance; stale-term grep clean |
| Removed: SKILLS.md, ONBOARDING.md, docs/crew.md, lifecycle.md, backends.md, unused templates (claude-root, rules-example, settings.local example); RTK lines out of the project template | |
| `crew-offload codex`: `codex exec --sandbox read-only --ephemeral --skip-git-repo-check -C <root> -o <file>`; flags from codex source via ctx7 (codex not installed here) | `tests/test-offload.sh` stub asserts `--sandbox read-only` and `-o` |
| Fresh-machine path: empty `CLAUDE_CONFIG_DIR` -> `marketplace add` + `install crew@claude-crew` -> enabled | live |
| Orchestrator flow: headless `claude -p "/crew:run <ticket>"` dispatched haiku in hc, worker DONE, board moved it to Review, headless `/crew:land` reviewed and correctly refused a dirty worktree, land merged | live, scratch repo |
| Bug found live: the worker's brief lived outside its worktree, so reading it prompted ("Read outside the working directories"). Now the brief is copied to `<worktree>/.crew-brief.md` (git-excluded), and local ticket files and `.crew/notes.md` are inlined into it (`.scratch/` may be gitignored) | live rerun: no prompt, DONE, 238k in tokens vs 478k before |
| `/crew:land` now closes the ticket (local `Status: resolved`, GitHub `Closes #N` / `gh issue close`) so the board stops showing it Ready | |

Closing pass (after Phase 4):

| Item | Result |
|---|---|
| Band live | seen in an interactive session in hc: `⛭ crew · 1 working (haiku) · crew-board`, then the toast `crew: bandtest done, ready to land`, band `1 to land`, then cleared when closed |
| Board visual | rendered all three palettes with Quick Look (`qlmanage`); columns now wrap (`auto-fit`) instead of overflowing; JetBrains Mono from the local font, monospace fallback, no web request |
| Site font | Plus Jakarta Sans (flagged as overused by the design check) replaced with JetBrains Mono, at the owner's request; hero terminal lines are static HTML (were JS-only) |
| Native Windows hc | `--cwd` goes through `cygpath -w`; workers and the watcher run as argv (`bash crew-watch`), so no Git Bash shell branch is needed. Not run on Windows |

| codex, real (codex-cli 0.174.0) | flags confirmed in `codex exec --help`; live answer in 10-12s; the read-only sandbox itself rejected `touch` / append (`exec_command failed ... Rejected`), nothing written. Bug found: `codex exec` waits on a non-tty stdin ("Reading additional input from stdin..."), so offload hung until timeout; every target now gets `</dev/null`, timeout hard-kills after 5s (`-k 5`), and the stub test fails if stdin is left open. Answer footer now on its own line |

Still open, blocked here: Linux/WSL run (no docker, podman, lima, colima or multipass on this Mac); Windows run (no Windows machine). Both use code paths already covered by tests.

## Phase 3: done and verified

| Change | Verified |
|---|---|
| `crew-board` + `lib/board.py`: tracker auto-detect (`.scratch/*/issues/*.md` > GitHub per `docs/agents/issue-tracker.md` > none), joins tasks to tickets by ticket ref in the task text, six columns (backlog, ready, running, needs you, review, done), header roster + done rate per model, refreshes every 10s, rewritten by crew-run/crew-land/crew-watch once it exists; GitHub issues cached 120s; `--open` handles macOS, Linux, WSL, Git Bash | `tests/test-board.sh` (local + GitHub fixture); live `--tracker github` on this repo (0 issues) |
| Board palettes, three rendered, switchable, saved in localStorage; default follows OS light/dark: **workshop** `#F4F1EA` paper / `#1F1D1A` ink / `#E4572E` signal orange (factory floor, orange = needs attention), **terminal** `#111412` / `#D8E0DA` / `#5BD08A` green + `#FF6B5A` coral (matches the Herdr/terminal dark), **concrete** `#E6E7E3` / `#22262A` / `#0F8B8D` teal + `#D1495B` red (neutral industrial) | not screenshotted: no browser on this machine |
| Crew band mod in the plugin itself (`hooks/hooks.json` `modules: ["./band.tsx"]` next to the command hooks, contract `types/index.d.ts`): one line above the prompt (`⛭ crew · 2 working (haiku) · 1 need you · 1 to land`), toasts when a worker goes to review/blocked/failed, polls `.crew/state` every 5s, draws nothing without crew state | `claude plugin validate .` lists the module; `claude plugin test .` 2/2 (`tests/band.test.tsx`); `tsc` clean against the 2.1.337 API types |
| `crew-offload <opencode|agy|auto>`: read-only (opencode `--agent plan --format json`, agy `--mode plan -p`), timeout (default 300s), refuses secret-looking questions, 4000-char cap with a truncation hint, full answer in `.crew/state/offload/`, logged | live: opencode 10s and agy 22s answered correctly; `tests/test-offload.sh` (stub, offline) |
| `/crew:board`, `/crew:offload` commands; doctor lists offload targets; README + template updated | validate |

Deviations from the plan, and why:
- **No statusline crew line.** The band shows the same thing, updates every 5s without waiting for a turn, and adds toasts; two places for one fact breaks "one way". Statusline keeps model, context and usage.
- **No codex target.** Not installed here and its flags could not be checked; opencode and agy were the ones asked for.
- **quota-axi and gh-axi skipped.** Neither is installed; their interfaces were not verified, so nothing calls them.

Gaps:
- Band verified by validator, unit test and types, not yet seen in a live session: it loads after `/reload-plugins` or a restart.
- Board design not checked visually (no browser installed). Open `.crew/board.html` once and say if anything looks off.

## Phase 2: done and verified

| Change | Verified |
|---|---|
| Routing: `templates/dispatch.json` (default haiku/medium; `label:spec|architecture` -> opus/high; `size:l` -> sonnet; ladder haiku > sonnet > opus; `permission_mode`; `flag_failure_rate`), project override `.crew/dispatch.json`, `lib/dispatch.sh` | `tests/test-dispatch.sh` |
| `crew-run` replaces crew-spawn: one worker per ticket, worktree `.crew/worktrees/<slug>` (inside the trusted repo, excluded via `.git/info/exclude`), brief file `.crew/state/tasks/<id>/brief.md` (ticket, shared notes, last 20 lessons, done criteria, outcome line), `.crew-task` marker, hc runs `claude --model --effort --permission-mode -n crew-<slug> "<brief pointer>"` directly; herdr/tmux type the same line once | live: haiku fixed a bug in a scratch repo, visible in the Herdr app (space `crew-e2e`, tab `fix-add`) |
| `crew-run --escalate <slug> [note]`: kills the worker, appends attempt N + last outcome + note to the brief, relaunches same worktree one rung up | live on tmux: haiku -> sonnet, attempt 2 |
| Worker Stop hook `hooks/worker-stop.sh`: parses `CREW_DONE` / `CREW_BLOCKED:` / `CREW_FAILED:`, sums transcript tokens, sets status (review/blocked/failed), appends `log.jsonl`, writes a wake event; no outcome line -> `idle` event | `tests/test-hooks.sh`; live DONE logged with 297k in / 1.6k out tokens (mostly cache reads) |
| `crew-stop-check.sh`: surfaces the most urgent wake event once (consumes it) with the next command; turn-end guard blocks once when tasks are in flight and crew-watch is dead | `tests/test-hooks.sh` |
| `crew-watch`: zero-token poll, catches only what hooks cannot (permission prompt = hc `blocked`, crash, stall); dedups repeat events; `--bg` starts itself as a visible task; exits after 2 idle polls; `crew-run` starts it | live: flagged the blocked worker; exited by itself after landing |
| `lib/wake.sh` rewritten: blocked/dead/progress/stale; dead needs 2 polls (launch shows a shell first); progress = HEAD + screen minus bottom 12 rows (spinner); `cksum` (no `md5sum` on macOS) | `tests/test-wake.sh` |
| `crew-land` replaces teardown: refuses dirty worktree, failed push, missing PR, local-only without `--merge`, failed ff-merge; `--abandon` discards edits but keeps unmerged branches; deletes local branch only when merged | live: refusal without `--merge`, merge, abandon x2 |
| `crew-status`: open tasks with model#attempt, events, outcomes per model+label with tokens, FLAG when haiku fails > `flag_failure_rate` on a label (n>=3) | live |
| `crew-send` refuses closed tasks, puts blocked/idle back in flight | |
| Commands: `/crew:run` (tickets first, scout notes once, size + label, event playbook), `/crew:land` (reviewer -> lessons -> land), status/send updated; spawn/teardown removed | `claude plugin validate .` |
| `state.sh`: `mkdir` lock (no flock on macOS), jq `--arg` everywhere, `patch`, `log_event`, newest-entry-by-slug. `worktree.sh`: `pwd -P` compare | the 2 old macOS failures now pass |
| hc adapter: argv launch (`hc run --json ... -- argv`), `blocked` from `.status.state` (an object, not a string); dead helper fns removed from all adapters | live |
| auto-format reads `- **Format:**` from CLAUDE.md; session-start prints one crew line (open tasks by status, pending events); `env.CLAUDE_CODE_SUBAGENT_MODEL=haiku` in templates/settings.json | |

Deviations from the plan, and why:
- **No `claude -w`.** crew needs to own the worktree lifecycle so `crew-land` can refuse; worktrees sit in `.crew/worktrees/` (inside the repo, so its folder trust covers them).
- **`crew-watch` kept instead of `hc wait`.** Workers run `--no-parent` so they outlive the orchestrator; `hc wait --children` needs the parent link. One poll loop works on all three backends at zero tokens; outcomes come from the worker hook, not the poll.
- **Workers run in `auto` permission mode** (dispatch `permission_mode`). Live test: `acceptEdits` stalled haiku on its first `python3 test_calc.py`. Auto mode's classifier approves routine commands; crew's git-guard and privacy-guard hooks still block destructive actions.

Gaps:
- Linux container test not run (no docker/podman here). Same scripts; GNU vs BSD differences avoided (`cksum`, `mkdir` lock, no `sed -i`, no `tac`).
- A new repo shows the folder-trust dialog once; the worker sits `blocked` until answered (watcher reports it). Trusted repos skip it.
- Reusing the slug of an abandoned task whose branch kept commits fails at `git worktree add`; pick a new slug or delete the branch.
- Land refusal paths verified live, not in an automated test (needs a remote + gh).

## Phase 1: done and verified

| Change | Verified |
|---|---|
| Repo is a plugin: `.claude-plugin/plugin.json` (name **`crew`**; `claude-*` plugin names are reserved) + `marketplace.json` (name `claude-crew`, source `./`) | `claude plugin validate .` passes (remaining warnings: no icon, bin/ not allowed on claude.ai, undeclared network hosts) |
| Layout moved to plugin root: `hooks/` (+ `hooks.json`, `${CLAUDE_PLUGIN_ROOT}` paths), `commands/`, `agents/`, `bin/`, `lib/`, `tests/`, `docs/`; `crew/` gone | validate lists 8 hooks, 7 commands, 3 agents, 7 bins |
| Commands are namespaced by the plugin: `/crew:ship`, `/crew:commit`, `/crew:checkpoint`, `/crew:spawn`, `/crew:status`, `/crew:send`, `/crew:teardown`. All got frontmatter | no frontmatter warnings |
| Agents merged early (planned P2) because none had frontmatter, so none ever registered: `crew:scout`, `crew:verifier` (haiku), `crew:reviewer` (sonnet, DONE/FLAWED + lesson line) | validate lists them |
| Removed: log-bash, pre-deploy-guard, keep-going + Canary, `/plan`, `/batch`, `/review`, `/verify`, `/pr` (merged into `/crew:ship`), workflows/, output-styles/, .mcp.json, settings.snippet.json, 4 installers, DocWriter refs, bash.log | stale-ref grep clean outside docs pending P4 |
| `crew-init [path]` replaces installers: merges `templates/settings.json` (existing values win), gitignores `.crew/` + `.claude/state/`, adds CLAUDE.md, offers mattpocock-skills (asks on a TTY, prints a todo otherwise, never installs silently) | ran on this repo |
| Statusline: plugins cannot ship one, so `crew-init` writes a project `statusLine` that reads `~/.claude/crew-root`, a pointer the SessionStart hook refreshes (plugin cache path changes on update) | |
| Crew state moved from the plugin dir to `<project>/.crew/state` (main checkout, shared by worktrees) | |
| Templates: `templates/CLAUDE.md`, `claude-root.md`, `rules-example.md`, `settings.json`, `settings.local.json.example`. Repo CLAUDE.md now describes claude-crew itself | |
| Installed for the owner: `claude plugin marketplace add ~/Projects/claude-crew` + `claude plugin install crew@claude-crew` (user scope; directory marketplace reads the repo live) | headless haiku run in a scratch repo: `crew-doctor` on PATH from `bin/`, plugin git-guard blocked `rm -rf` with blast radius |
| Global dedupe in `~/claude-config`: git-guard + privacy-guard entries and scripts removed (crew provides them everywhere), duplicate herdr SessionStart removed, 28 deny entries for uninstalled plugins removed | Todoist deny kept (deliberate) |
| Interim README (install, parts, requirements, dev). SKILLS.md, ONBOARDING.md, docs/*.md, docs/index.html still stale until P4 | |

Previously failing `tests/test-state.sh` and `tests/test-worktree-isolation.sh`: fixed in Phase 2.

## Goal

Turn claude-crew into a cheap, low-touch, self-contained solo-dev software factory:
tickets in, a board you can watch, workers visible in the Herdr app, every worker on the
cheapest model that can do the job, built on native Claude Code features. One way to do each thing.

## Constraints

- Native first: plugins, hooks, `claude -w` worktrees, built-in `/code-review`, `/simplify`, `/loop`.
- No agent teams (cost). No pstack. Delegate skill stays personal (skillshare), never in this repo.
- Self-contained: every hook, mod, agent, setting and script the product needs ships in this repo.
- Cheap: no per-tool-call hook unless it blocks real damage. No canary text tax.
- Trust the model: no blanket rules or deny lists. Hooks block only destructive actions, with a reason.
- Any OS: macOS (bash 3.2 `/bin/sh`), Linux (dash `/bin/sh`), WSL, Git Bash on Windows.
- Ticket workflow = Matt Pocock's skills. Crew asks to install them by default. Reuse his tracker config, never a second ticket format.

## Phase 0: done and verified

| Change | Files | Verified |
|---|---|---|
| Hook/statusline path wrapper broke bash 3.2 (`case ... )` inside `$( )`). Now `bash "$CLAUDE_PROJECT_DIR/.claude/hooks/x.sh"` | `.claude/settings.json`, `crew/settings.snippet.json` | every Stop/PreCompact/SessionStart command run via `/bin/sh -c`: exit 0, empty stderr; every hook path exists |
| `/ship` conflict: `"skillOverrides": {"ship-local": "off"}`. Keeps local gate + built-in `/steward` | `.claude/settings.json` | `/ship` now listed as a loaded skill in-session |
| Smaller compaction window: `"autoCompactWindow": 200000` (min allowed 100k) | `.claude/settings.json` | setting per docs; takes effect on restart |
| PreCompact hook: tells the summary to keep modified files, commands run, open questions, ticket + next step; lists uncommitted files | `.claude/hooks/pre-compact.sh` | output checked |
| Checkpoint before usage limit: statusline writes `rate_limits` to `.claude/state/usage.json`; Stop hook blocks once per window at >= `CREW_CHECKPOINT_AT` (85%) with "run /checkpoint" | `.claude/hooks/statusline.sh`, `.claude/hooks/usage-checkpoint.sh` | 91% fixture: blocks on 1st stop, silent on 2nd, silent when `stop_hook_active` |
| Guards fail closed: `onFailure: "block"` on git-guard, privacy-guard | `.claude/settings.json` | |
| Deny list removed (git-guard already blocks the same 4 commands, with reasons) | `.claude/settings.json` | |
| hc backend; default backend `auto` = hc > herdr > tmux | `crew/lib/backend-hc.sh`, `crew/lib/backend.sh`, `crew/bin/crew-spawn`, `crew/bin/crew-doctor` | live hc 0.1.23: terminal created with `herdr.space`/`herdr.tab` labels, **Herdr app attached it** (app added `where` label), shell=dead, running=alive, kill=missing |
| Crew asks to install mattpocock-skills (default Yes), doctor warns if missing | `install.sh`, `install.ps1`, `crew/bin/crew-doctor` | `bash -n`; doctor run |
| pstack removed: plugin uninstalled, `cursor-plugins` marketplace removed, `~/claude-config/rules/pstack-models.md` deleted | global | `rg -i pstack` over both repos: none |
| gh-only / no-raw-API rule deleted | `~/claude-config/CLAUDE.md:60`, `claude-root.md:75` | `rg -i 'raw api'`: none |
| Runtime state ignored | `.gitignore` (`.claude/state/`, `crew/state/`) | |

Delegate skill untouched at `~/.config/skillshare/skills/delegate` (symlinked into `~/.claude/skills`); none in this repo.

### Platform gaps (Phase 0)

- **Verified on macOS only.** Linux/WSL use the same plain `bash "..."` commands (no bashisms in `/bin/sh` part), not executed there yet.
- **WSL + Herdr app:** hc inside WSL runs its own Linux core; a Windows-side Herdr app will not see it. Use the Linux Herdr app via WSLg, or herdr/tmux. Needs a test.
- **Native Windows:** hooks run through Git Bash; `CLAUDE_PROJECT_DIR` is a `C:\` path (untested). `backend-hc.sh` lacks firstmate's Git Bash shell branch (code comment marks it).
- **Pre-existing test failures on macOS** (same before Phase 0): `test-state.sh` needs `flock` (absent on macOS), `test-worktree-isolation.sh` trips on `/var` vs `/private/var`. Fixed in Phase 2.
- `rate_limits` only exists for subscription plans and only after the first response; usage checkpoint is silent otherwise.

## Decisions

### 1. Setup location: ship crew as a Claude Code plugin (chosen)

| Option | Verdict |
|---|---|
| Copy `.claude/` + `crew/` into every project (today) | drift, every update is a re-copy, hooks run twice with global ones |
| One dedicated workspace dir holding projects | forces a folder layout, breaks existing repos |
| Per-session env vars | invisible, easy to forget, hooks need persistent config |
| **Plugin, marketplace = this repo** | native: hooks, agents, commands, mods all ship in a plugin; one install, `claude plugin update` to upgrade; enable per project |

How it works (as built in Phase 1): this repo is the marketplace and the dev checkout. Install once at user scope;
the plugin's hooks, commands, agents and `bin/` are then active in every project (guards and checkpoints are wanted
everywhere; crew-specific hooks no-op without `.crew/`). `crew-init` adds the per-project part: statusline,
compaction, `/ship` override, gitignore, CLAUDE.md. Tracker choice stays in Matt's `docs/agents/issue-tracker.md`.
One project at a time is just "the repo you opened"; no env vars. Plugin `bin/` is on the Bash tool PATH (verified);
statusline cannot come from a plugin, hence the `crew-root` pointer.

### 2. Multiplexer: hc > herdr > tmux (done in Phase 0)

`CREW_BACKEND=auto` picks the first installed. hc is the only one the Herdr app shows.

### 3. Board: local HTML page + one-line mod band (default accepted)

`crew board` renders tracker + `.crew/state/log.jsonl`: ready, running (ticket, model, terminal), review, done, blocked.
Works on WSL and with a GitHub tracker. Orchestrator is the only writer.

### 4. Workers: separate interactive `claude` sessions in hc terminals (chosen)

- In-process background subagents **cannot** appear in hc: they live inside the main Claude process.
- Headless `claude -p` (delegate-style) in an hc terminal shows a blank pane until it ends, and a permission prompt stalls it invisibly.
- **Interactive `claude` launched directly by hc** shows the live TUI in the app, takes steering via `hc send`,
  and hc reports `idle/working/blocked` itself, so `hc wait --children any` replaces the poll loop at zero tokens.
  One launch line, no typed-in prompt, no 5s sleep:
  `hc run --bg --json --no-parent --outlive-parent --no-notify --label herdr.space=crew-<repo> --label herdr.tab=<ticket> claude -w crew-<ticket> --model <routed> "<brief pointer>"`
  `claude -w` makes the worktree natively, so `worktree.sh` mostly goes.
- Cost equals a subagent (fresh context per ticket). Subagents stay only for the orchestrator's own quick read-only lookups (scout on haiku).

### 5. Compaction + usage checkpoint (done in Phase 0)

`autoCompactWindow` 200k (tunable), PreCompact keeps the important bits, Stop hook forces `/checkpoint` at 85% of the 5h or 7d window.
Phase 2: workers get the same hooks via the plugin, so each worker checkpoints into its own worktree.

### 6. Improvements (added, default yes)

- **Haiku first, escalate on evidence** (replaces the static table):
  1. Each ticket is the routing unit. At triage, haiku tags it `size:s|m|l`. Rules in `crew/config/dispatch.json` map labels/size to `{model, effort}`: s and m go to haiku, l goes to sonnet, spec/wayfinder work goes to opus.
  2. A haiku worker that ends BLOCKED/FAILED, or whose diff fails the verifier twice, is re-dispatched on sonnet **with the failure log**. Never guess up front.
  3. `log.jsonl` records model, outcome, escalations per label. Doctor flags a label whose haiku failure rate passes 30% so its rule can start on sonnet.
  4. Haiku also does triage, board writes, verification, commit/PR text, log triage. `CLAUDE_CODE_SUBAGENT_MODEL=haiku` so unspecified subagents default cheap. Main session stays sonnet.
  5. Haiku succeeds when briefs are tight: one scout pass writes shared notes once (Matt's implement-spec pattern), workers get pointers, never re-explore. Shared brief prefix keeps prompt cache warm.
- **Typed outcomes** DONE / FLAWED / BLOCKED / FAILED. Only DONE lands. FLAWED appends to `.crew/lessons.md`, which feeds future briefs (Vercel factory rule).
- **`crew land` refuses** unless pushed + PR open, or merged. Fixes the teardown work-loss bug.
- **Turn-end guard** (firstmate): Stop blocks while workers run and no `hc wait` is armed.
- **Offload lane:** `crew offload <opencode|agy|codex>` read-only, with timeout, secret check, truncation hint. agy is installed; Phase 3 confirms its flags.
- **Optional deps:** `quota-axi` (offload routes to whichever provider has quota when Claude's 5h window is high), `gh-axi` (fewer tokens on GitHub tracker ops). Used if present, never required.
- **Global dedupe:** drop the global git-guard/privacy-guard/atuin duplicates and ~30 dead deny entries in `~/claude-config/settings.json`, so plugin hooks don't run twice.
- **Character, capped:** crew voice only in statusline, toasts, board; never in commits, PRs, code.

### 7. pstack and delegate (done in Phase 0)

pstack fully removed. Delegate left exactly where it is.

### 8. Name: keep claude-crew (default)

## Audit (status after Phase 0; action lands in the phase shown)

### Hooks

| Hook | Status | Action |
|---|---|---|
| statusline.sh | fixed, writes usage | keep; add crew line (P3) |
| session-start.sh | fixed | keep; print board frontier + live workers (P2) |
| notify.sh | fixed | keep |
| git-guard.sh, privacy-guard.sh | fixed, fail closed | keep one copy (plugin); global copies removed (P1) |
| auto-format.sh | fixed, inert until fmt set | keep; read fmt from CLAUDE.md Stack (P2) |
| usage-checkpoint.sh, pre-compact.sh | new | keep |
| log-bash.sh | dup of atuin/transcript | remove (P1) |
| pre-deploy-guard.sh | inert, 300s timeout | remove (P1) |
| keep-going.sh | canary nudge | remove + Canary section (P1) |
| crew-stop-check.sh | queue only filled by crew-watch | replace with turn-end guard (P2) |
| (new) worker Stop hook | | worker appends outcome + cost to `log.jsonl` (P2) |

### Commands

| Command | Action |
|---|---|
| /ship | keep (only land path), absorbs /pr (P1) |
| /commit, /checkpoint | keep |
| /plan, /batch, /review, /verify | remove: built-ins / Matt skills cover them (P1) |
| /spawn, /crew-status, /crew-send, /crew-teardown | merge into `/crew run|status|send|land|board` (P2) |

### Agents

| Agent | Action |
|---|---|
| ReadOnly + Researcher | merge into `scout` (haiku, read + web, no writes) |
| BuildValidator + LogAnalyzer | merge into `verifier` (haiku) |
| CodeReviewer | becomes `reviewer` (sonnet): diff vs ticket acceptance only |
| DocWriter | remove; docs are part of each ticket's done-criteria |

Model aliases (`haiku`, `sonnet`, `opus`) everywhere; `claude-haiku-4-5-20251001` and `claude-sonnet-5` pins go.

### crew/ scripts

| Part | Action |
|---|---|
| crew-spawn | rewrite: one `hc run ... claude -w` line, routed model (P2) |
| crew-teardown | rewrite as `crew land` with refusal (P2) |
| crew-watch + wake.sh | replace with `hc wait`/`hc events` (tmux/herdr keep a light poll) (P2) |
| state.sh | `mkdir` lock instead of `flock` (P2) |
| backend-hc.sh | added (P0); Git Bash branch later |
| backend-herdr.sh, backend-tmux.sh | keep as fallbacks; drop 6 unused fns (P1) |
| worktree.sh | shrink to non-hc fallback (P2) |
| tests | fix 2 macOS failures; add land-refusal, board parser, dispatch rules (P2) |

### Docs, install, other

| Item | Action |
|---|---|
| README, SKILLS, ONBOARDING, docs/index.html | rewrite (P4) |
| install*.sh/ps1 (4) | replace with plugin install + `crew init` (P1/P4) |
| claude-root.md, rules/example.md | move to `templates/` (P1) |
| CLAUDE.md | fill for claude-crew itself (P1) |
| workflows/, output-styles/, .mcp.json | remove (P1) |
| caveman install step | remove (dropped upstream) (P1) |

## Phases

| Phase | Work | Verify |
|---|---|---|
| 0 Fix | done | see table above |
| 1 Prune + package | done | see Phase 1 table |
| 2 Core | dispatch.json + escalation, merge spawn/status/send/teardown into `/crew:run|status|send|land`, hc launch line (`claude -w`, routed model), `crew land` refusal, turn-end guard, worker Stop hook, auto-format reads Stack, fix 2 macOS tests | tests green on macOS + Linux container; one haiku ticket end-to-end in the Herdr app |
| 3 View | `crew board`, statusline crew line, mod band, offload lane (opencode, agy, codex) | board on local + GitHub sample; `crew offload agy` answers a read-only question |
| 4 Ship | `crew init`, docs, `docs/AUDIT.md`, `docs/ROUTE.md` | fresh machine path: install plugin, `crew init`, `/to-tickets`, `/crew run` lands one ticket |

## Acceptance Criteria

- [x] No hook errors; every hook command points at an existing script.
- [x] No `/ship` load warning.
- [x] pstack gone; delegate untouched and not in repo.
- [x] gh-only rule gone; only hook blocks remain.
- [x] Compaction at 200k with PreCompact preservation; checkpoint forced before usage limit.
- [x] Workers created by crew appear in the Herdr app (hc backend).
- [x] Crew prompts to install mattpocock-skills.
- [x] `docs/AUDIT.md`, `docs/ROUTE.md`, board, routing, offload (Phases 1-4).

## Route recommendation (becomes docs/ROUTE.md)

Crew is a **plugin-shaped thin layer over native Claude Code + Matt's ticket skills + hc**. Tickets are the unit of
work and the tracker is the truth. The main session orchestrates and is the only board writer. Each ticket runs as its own
interactive `claude` in an hc terminal you can watch in the Herdr app, on haiku unless evidence says otherwise.
Why: the work is inspectable (you see every worker live), cheap (haiku first, escalation only on failure, no polling tokens),
and small to maintain. From firstmate take only rule-based dispatch, the turn-end guard, refuse-on-ambiguity spawn and the
hc backend; skip its 260-script, 8-harness breadth.

## Open questions

None blocking. Phase 1 starts on your go.

## Phase 5: additions from public research (2026-12-05)

Sources: Cline Kanban (live card line), Composio Agent Orchestrator (CI on board), Baton/Vibe Kanban (worktree per ticket, already ours), community cost hooks.

| Addition | Where | Test |
|---|---|---|
| Live card + API-equiv cost | `lib/usage.py`, watcher writes `tasks/<id>/live.json`, board + `crew-status`, cost in outcome log | `tests/test-overlap.sh` |
| Overlap/conflict check (`git merge-tree`) | `lib/overlap.sh`, board, `crew-status`, `crew-land` note | same |
| CI on review cards, land refuses red CI (`--ignore-ci`) | `board.py ci_of`, `crew-land` | same (gh stub) |
| Per-attempt `budget_usd` stop | `crew-watch` | same (tmux stub) |

## Phase 6: site and usage guide (2026-12-05)

| Item | Where |
|---|---|
| Control-room landing (Claude palette from anthropics/skills brand-guidelines, JetBrains Mono, session replay, pixel crew avatars) | `site/src/pages/index.astro`, `site/src/styles/room.css`, `site/src/scripts/room.ts`, `site/src/components/Crew.astro` |
| Guide rendered from `docs/*.md` + README, search, Claude palette | `site/` rails, `docs/guide.md` is `/guide/` |
| How-to page (how it works + the loop) | `docs/usage.md` |
| Board `claude` theme (dark default) | `lib/board.py` |
| README hero + real board screenshot | `assets/readme/` |
| Pages deploy | `.github/workflows/pages.yml`; old `docs/index.html` removed |
