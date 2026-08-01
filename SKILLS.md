# SKILLS.md — trigger-phrase guide

Everything this repo bundles or recommends, and exactly what to type to get it. Two layers:

- **Plugin marketplace skills** — installed once per machine (`install.sh` does the required ones; a few more are optional, see [Recommended extras](#recommended-extras-optional)). They usually auto-trigger when your request matches their description, but you can always force one by name.
- **This repo's own commands** — `.claude/commands/*.md` slash commands and `crew/` — always available once you've cloned the repo, no install step beyond `install.sh`.

If you're not sure a skill fired, ask directly: *"which skill are you using for this?"* — Claude will name it.

## This repo's own slash commands

| Type `/...` | What happens |
|---|---|
| `/plan` | Scaffolds `Goal / Constraints / Acceptance Criteria / Unresolved Questions` in `.claude/plans/` before you start a non-trivial task |
| `/checkpoint` | Saves exact mid-task state (status, next step, blockers) to `.claude/checkpoint.md` |
| `/commit` | Stages everything, writes a commit message from the diff, commits, pushes |
| `/pr` | Generates a PR title + body from the branch's commits, opens it with `gh pr create` |
| `/ship` | lint → build → test → `/commit` → `/pr`, stops at the first failure |
| `/review` | Runs the `CodeReviewer` agent over your current diff, returns severity-tagged findings |
| `/verify` | Project-specific verification suite — fill this in as the project matures |
| `/batch` | Splits a large task into parallel subtasks — asks permission before spawning anything |
| `/handoff` | Writes a precise session-transition doc — use instead of `/compact` when ending a session |
| `/spawn "<task>"` | Puts a crew worker in its own git worktree and starts it on `<task>` — see [crew/docs/README.md](crew/docs/README.md) |
| `/crew-status` | Backlog + pending crew wake events, read-only |
| `/crew-send <slug> "<msg>"` | Sends a steering message into a running crew worker |
| `/crew-teardown <slug>` | Lands (PR or local merge) and cleans up a crew task; refuses on uncommitted/unmerged work |

These are always on — no marketplace install needed, they ship with the repo.

## Caveman — response compression

Installed by `install.sh` from [JuliusBrussee/caveman](https://github.com/JuliusBrussee/caveman). Cuts response verbosity ~70-75% (drops articles, filler, pleasantries) while keeping all technical content — code blocks, commit messages, and security warnings stay in full prose regardless of level.

| Say this | Get this |
|---|---|
| `/caveman` or "caveman mode" or "use caveman" | Turns on, default (`full`) intensity |
| `/caveman lite` / `/caveman full` / `/caveman ultra` | Pick an intensity explicitly |
| `/caveman-review` | Ultra-compressed PR review comments — one line per finding |
| `/caveman-commit` | Ultra-compressed commit message generator |
| `/caveman-compress <file>` | Compresses a memory file (CLAUDE.md, todos) in place, keeps a `.original.md` backup |
| `/caveman-stats` | Real measured token savings for the current session |
| "stop caveman" / "normal mode" | Turns it off |

Auto-drops back to normal prose for security warnings, irreversible-action confirmations, and anywhere you ask it to clarify.

## Ponytail — anti-overengineering

Installed by `install.sh` from [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail). Forces the laziest solution that actually works: question if the code needs to exist at all, reuse before writing, stdlib before a dependency, one line before fifty — applies to any coding task, not just new features.

| Say this | Get this |
|---|---|
| `/ponytail` or "be lazy" / "lazy mode" / "yagni" / "simplest solution" | Turns on, default (`full`) intensity |
| `/ponytail lite` / `/ponytail full` / `/ponytail ultra` | Pick an intensity |
| `/ponytail-review` | Reviews a diff for exactly one thing: over-engineering — what to delete, what replaces it |
| `/ponytail-audit` | Whole-repo sweep for bloat/reinvented-stdlib/speculative abstractions — run this once real code exists |
| `/ponytail-debt` | Collects every `# ponytail: ...` shortcut comment left in the codebase into one ledger, so deliberate simplifications don't rot into forgotten debt |
| `/ponytail-gain` | Measured impact scoreboard (less code, less cost, more speed) |
| "stop ponytail" / "normal mode" | Turns it off |

Never simplifies away input validation, security, accessibility basics, or anything you explicitly asked for in full.

## RTK — token-compressed command proxy

A Rust CLI (`cargo install --git https://github.com/rtk-ai/rtk`, installed by `install.sh`), not a Claude skill — it wraps common commands and strips the noise before it hits context. Once installed and initialized (`rtk init -g`), a hook rewrites matching Bash calls automatically — you don't need to say anything, `git status` becomes `rtk git status` transparently.

| Say this | Get this |
|---|---|
| (nothing — automatic) | Any command with an RTK wrapper gets rewritten transparently by the hook |
| `rtk gain` | Token savings analytics for this session |
| `rtk gain --history` | Savings history across sessions |
| `rtk discover` | Scans your Claude Code history for commands that could have used an RTK wrapper but didn't |

Full wrapper list: `rtk help`. Full command reference: `CLAUDE.md` → RTK section.

## ctx7 — live library docs

No install step — it's `npx ctx7`, called on demand. `CLAUDE.md` already instructs Claude to use it before touching any external library API instead of guessing from training data, so this is usually automatic. Trigger it yourself:

| Say this | Get this |
|---|---|
| "check ctx7 for `<library>`" | `npx ctx7 library <name> <query>` — pulls current docs before Claude writes any API calls |
| "look up the docs id for `<library>` in ctx7" | Resolves a library to a Context7-compatible ID you can pin with `ctx7 docs <id> <query>` |

## addyosmani/agent-skills — 24 lifecycle skills

Installed by `install.sh` (`claude plugin marketplace add addyosmani/agent-skills`). These mostly auto-trigger by description match — Claude picks them up when your request shape matches (e.g. "review this for security" auto-invokes `security-and-hardening`). Force one explicitly by name if it doesn't fire on its own: *"use the `agent-skills:spec` skill for this."*

| Skill | Use it for |
|---|---|
| `spec-driven-development` | Starting something with unclear/vague requirements — writes a spec before code |
| `planning-and-task-breakdown` | Breaking a spec into ordered, implementable tasks |
| `incremental-implementation` | Any multi-file change — land it in small, landable steps instead of one giant diff |
| `test-driven-development` | Any new logic or bugfix — tests first, then the fix |
| `debugging-and-error-recovery` | Any failing test, broken build, or unexpected behavior — root-cause, not guesswork |
| `doubt-driven-development` | High-stakes or unfamiliar-code changes — adversarial self-review before it stands |
| `code-review-and-quality` | Before merging any change, yours or an agent's |
| `code-simplification` | Code that works but has accumulated unnecessary complexity |
| `security-and-hardening` | Anything touching user input, auth, storage, or third-party integrations |
| `performance-optimization` | Known perf requirements or a suspected regression |
| `api-and-interface-design` | Designing an endpoint, module boundary, or type contract |
| `frontend-ui-engineering` | Building or modifying anything user-facing |
| `observability-and-instrumentation` | Adding logging/metrics/tracing, or diagnosing prod issues with too little data |
| `ci-cd-and-automation` | Setting up or changing build/deploy pipelines |
| `git-workflow-and-versioning` | Branching/committing/conflict strategy, or coordinating parallel work |
| `documentation-and-adrs` | Recording an architectural decision or a public-API change |
| `deprecation-and-migration` | Sunsetting an old system or migrating to a new one |
| `shipping-and-launch` | Pre-launch checklist, rollout/rollback strategy |
| `source-driven-development` | Any framework/library work where correctness needs official-doc citations |
| `context-engineering` | Session feels degraded, or you're setting up rules/context for a new project |
| `interview-me` | An ask that's underspecified — extracts real intent one question at a time |
| `idea-refine` | A raw idea that needs stress-testing before you commit to a plan |
| `browser-testing-with-devtools` | Debugging anything that runs in a browser (needs the chrome-devtools MCP server) |
| `using-agent-skills` | Meta-skill — governs how all the others get discovered; you shouldn't need to call it directly |

## mattpocock/skills — optional, project-local

Not a marketplace plugin — a per-project install via `npx skills@latest add mattpocock/skills` (`install.sh` runs this and preselects five):

| Trigger | What it does |
|---|---|
| "grill me on this" / `/grill-me` | Interrogates a plan or idea before you commit to it |
| `/handoff` | Session-transition doc (see above) |
| "tdd this" | Test-driven-development workflow, mattpocock's variant |
| "check git guardrails" | Git-workflow safety checks |
| "write a skill for X" | Scaffolds a new project-local skill under `.claude/skills/` |

## Recommended extras (optional)

Not installed by `install.sh` — genuinely useful, add them yourself if you want them:

```bash
claude plugin marketplace add anthropics/claude-plugins-official
claude plugin install superpowers@claude-plugins-official   # brainstorming, systematic-debugging, TDD, writing-plans, verification-before-completion — mirrors this repo's own CLAUDE.md philosophy closely
claude plugin install remember@claude-plugins-official       # cross-session memory
claude plugin install skill-creator@claude-plugins-official  # build/tune your own skills
```

Trigger phrases for superpowers (most relevant subset): "let's build X" → `brainstorming` runs first; "fix this bug" → `systematic-debugging` runs first; "write tests for X" → `test-driven-development`; before ending a session with an implementation plan → `writing-plans`; before marking anything done → `verification-before-completion`.

## What's *not* in this repo

If you've read [crew/docs/](crew/docs/) or the earlier design notes and are looking for **`lavish-axi`**, **`tasks-axi`**, **`quota-axi`**, or a **`no-mistakes`**-gated delivery mode — those are proprietary tools from `kunchenguid/firstmate` (the project crew's design was scoped down from). They were never available to this repo and were deliberately not ported. `crew/`'s delivery modes are `direct-pr` and `local-only` only; see [crew/docs/README.md](crew/docs/README.md#delivery-modes).

## Maximizing utility — a suggested loop

1. **New project:** `install.sh` → answer the five bootstrap questions → fill in `CLAUDE.md`'s Stack/Test/Lint/Build/Deploy as the codebase takes shape.
2. **Vague ask:** `interview-me` or `idea-refine` (auto-triggers, or ask by name) before `/plan`.
3. **Clear task:** `/plan` → build with `test-driven-development`/`incremental-implementation` (auto) → `/review` → `/ship`.
4. **Multiple independent tasks:** `/spawn` one worker per task instead of doing them serially; `/crew-status` to check in; `/crew-teardown` to land each as it finishes.
5. **Long session, verbosity costing you tokens:** `/caveman`. **Suspect the diff is more complex than it needs to be:** `/ponytail-review`.
6. **Ending the session:** `/handoff` (not `/compact`) if there's unfinished work to resume; `/checkpoint` mid-task either way.
7. **Periodically:** `rtk gain` to see actual token savings, `/ponytail-audit` once there's enough real code to be worth auditing.
