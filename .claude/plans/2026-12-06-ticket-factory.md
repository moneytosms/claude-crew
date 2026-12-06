# Ticket factory: Opus plans, Haiku builds, tests first, tests batched

Branch `feat/quality-gates` (continues it). Builds on `2026-12-06-quality-gates.md`.

## Goal

Most implementation tokens go to haiku, because every ticket is specified well enough for haiku to finish it. Opus spends a few turns writing the plan and tickets; sonnet takes only tickets that cannot be split. Workers write tests first and run the suite once per batch, not per edit. Big reads go through haiku, so the main session sees summaries.

## Routing (who does what)

| Role | Model | How it is chosen |
|---|---|---|
| Plan + tickets | opus (high) | `/crew:plan` (frontmatter `model: opus`, for its turn only) |
| Orchestrate (dispatch, answer, land) | sonnet | your main session; guide says so |
| Implement `s` / `m` tickets | haiku (medium) | `dispatch.json` default |
| Implement `l` tickets | sonnet | `dispatch.json` rule; planner must justify `l` with a `Why not split:` line |
| Big reads: logs, CI output, docs, files over ~300 lines | haiku | `crew:scout`, `crew:verifier`, `crew-ask` |
| Review | haiku if RISK low + GUARD PASS, else sonnet | already built (`/crew:land`) |
| Escalate | next rung | unchanged: automatic on FAILED or a second FLAWED; `crew-run --escalate` by hand any time. Never a prompt per task |

## Constraints

- Bash 3.2, jq, python3, git. No new deps.
- Tickets stay in the tracker mattpocock-skills writes (`.scratch/` or GitHub issues). Crew adds a bar the ticket must meet, not a second format.
- Zero-token checks over prompts where a check is possible.
- Surgical: existing flags and behavior keep working; `--force` gets past every new refusal.

## Phases

### Phase 1: test-first, batched tests in the worker brief (`bin/crew-run`)

Replace "Done means" item 1 with a "How to work" section:

1. Write the tests the ticket lists under its tests heading (none listed: one per acceptance criterion). Run only those test files once; they must fail. Commit them (`test: ...`).
2. Implement across all listed files. Do not run tests after each edit; one targeted test file at most when stuck.
3. Commit, then run `crew-check` once. On FAIL fix everything it lists in one pass, commit, run it once more.
4. `GUARD: PASS` is expected (the tests came first). `WEAK` or `NONE` means a test is missing.

Verify: new `tests/test-brief.sh` builds a brief with `--backend none` and greps the four steps; full suite green.

### Phase 2: the ticket bar and a zero-token ticket check

- `templates/ticket.md`: Behavior (exact inputs/outputs, edge cases, errors), Files (path + what changes; "Do not touch"), Tests first (file + case + expected), Checks (crew-check + extra commands), Context (pattern to copy `file:line`, helpers to reuse), Size, and `Why not split:` when size is `l`.
- `crew-run`: for each local ticket file it inlines, check headings case-insensitively: behavior (`behavio|acceptance`), files (`files`), tests (`test`). Missing -> refuse: `ticket X lacks: Files, Tests first. haiku explores without them. Add them (template: <path>) or pass --force`. `--size l` without a `Why not split` line -> same refusal. GitHub issue refs are not checked (needs `gh`, tokens nil but network; later).

Verify: `tests/test-run-gate.sh` gains: ticket missing sections refused with the list; full ticket passes; `l` without `Why not split` refused; `--force` passes; plain-text task unaffected.

### Phase 3: `/crew:plan` (opus writes tickets)

`commands/plan.md`:
1. Read the spec or ask. One `crew:scout` run writes `.crew/notes.md` (shared exploration, inlined in every brief already).
2. Slice with `/to-tickets` if installed, else write `.scratch/<feature>/issues/NN-slug.md` directly. Every ticket meets `templates/ticket.md`.
3. Split before sizing `l`. Target: each ticket haiku-sized (one behavior, at most ~5 files, tests named).
4. Print one `crew-run` line per unblocked ticket. Do not dispatch; the user (or `/crew:run` on sonnet) does.

Frontmatter `model: opus`, `effort: high` (skills docs: "Model for the turn when you run this skill").

Verify: `claude plugin validate .`; `tests/test-rules.sh` module check covers the new command; manual dry run on a fixture spec produces tickets that pass the Phase 2 check.

### Phase 4: haiku reads, the main session sees summaries

- `templates/CLAUDE.md` Crew section: "Logs, CI output, docs or files over ~300 lines: send to `crew:verifier` (commands, logs) or `crew:scout` (code, docs); never read them raw in the main session."
- `commands/run.md`: "Orchestrate on sonnet; planning is `/crew:plan` on opus."
- `agents/scout.md`: when summarizing a big read, cap at 15 lines plus where the rest is (truncation hint).

Verify: `claude plugin validate .`; grep the new lines.

### Phase 5: docs

`docs/guide.md` (Pro section: routing table, ticket bar, test-first loop, `/crew:plan`), `docs/ROUTE.md` (one line: opus writes tickets so haiku can build), README row, `.claude/decisions.md` entry, `CLAUDE.md` active plan.

Verify: site `npm run build && npm run verify`; full suite; CI green on ubuntu and macOS.

## Acceptance criteria

- A worker brief states the test-first, batched loop.
- `crew-run` refuses a local ticket missing Behavior/Files/Tests, or `l` without a reason not to split; `--force` overrides.
- `/crew:plan` exists, writes tickets that pass that check, and runs on opus.
- Guide documents who plans, who writes tickets, who implements, when escalation happens, when haiku summarizes.
- Escalation behavior unchanged (auto on FAILED / second FLAWED; manual command).
- Tests, `bash -n`, `claude plugin validate .`, site verify and CI pass.

## Cost optimizations

| Optimization | Why | Status |
|---|---|---|
| Ticket check before dispatch | Vague tickets are why haiku fails; fail + retry + escalate costs more than one good ticket | Phase 2 |
| Split before `l` | One sonnet session costs ~20x a haiku one (`prices` in dispatch.json) | Phase 2-3 |
| Opus only while planning, sonnet orchestrates | Planning is a few turns; orchestration is hours | Phase 3-4 |
| Haiku reads big text | Main context holds 15 lines instead of 5000, every later turn re-bills less | Phase 4 |
| Tests first, suite once per batch | Fewer long tool outputs re-entering context; GUARD passes first time | Phase 1 |
| `crew-check` cached per commit | Worker, `/crew:land`, `crew-land` share one suite run | done |
| Shared `.crew/notes.md` | N workers do not each explore the same code | done (made routine by `/crew:plan`) |
| `crew-check` output tailed to 20 lines | Full logs re-billed every turn | done |
| Lean workers (no MCP) | Tool definitions cost input tokens every turn | done |
| Per-attempt `budget_usd`, stall detection | Kills loops before they eat the 5h window | done |
| `crew-ask` (haiku) instead of reading a worktree | main-model tokens vs ~1 cent | done |
| `/crew:offload` for read-only questions | Other providers' quota | done |
| Stable brief and CLAUDE.md mid-run | Edits break the prompt cache | guide note, Phase 5 |
| Effort medium for haiku/sonnet, high only for opus specs | Thinking tokens | dispatch.json already; guide note |
| `/clear` between features | Old context re-billed every turn | guide note |
| Lessons that repeat become checks; prune `lessons.md` | Briefs carry its last 20 lines; a check costs 0 tokens | done (`| check:`); prune later |
| Watch first-pass rate per label | Route a label to sonnet at dispatch instead of escalating each time | done (`crew-status`) |

## Unresolved

- Command `model:` frontmatter: "Model for the turn when you run this skill" (code.claude.com/docs/en/skills); `effort:` likewise. Revert after the turn is implied by "the turn", not stated. `/crew:plan` uses `model: opus`, `effort: high`.
- Does `/to-tickets` output already carry files and test lists? If not, `/crew:plan` adds them after slicing.

## Phase 6 (done): follow-ups

- Ticket bar for GitHub issues (`#N` or URL via `gh issue view`; gh failure warns, never refuses). Test: stub gh in `test-run-gate.sh`.
- `crew-status`: lessons.md over 40 lines -> prune hint. Test: `test-lessons.sh`.
- git-guard blast radius without `timeout(1)` (perl fallback). Test: `test-hooks.sh`.
- `crew:researcher` (sonnet): registries for versions, Context7 for API docs (its index can lag: `ctx7 library react` showed v18), official docs, Firecrawl last. `/crew:plan` runs it when a feature picks a library.

## Phase 7 (done): delegation, automation, the remaining four

- Dependency vet: `/crew:land` runs `crew:researcher` on manifest diffs when RISK has `dependencies:`.
- Escalation summary: `crew-run --escalate` appends a `crew-ask` (haiku) summary of the failed attempt.
- `crew:docs` (haiku) in `/crew:ship` and after a batch lands.
- Ticket `Files:` paths must exist or say `(new)`.
- `crew-scout`: headless read-only haiku lookup for any agent, incl. workers (brief step 5).
- Worker Stop hook runs `crew-check` before DONE; one self-fix round, then FAILED.
- `/crew:plan --go` dispatches. Guide: "Delegate or do it inline", "What runs by itself". Main code writer: the crew worker.

## Phase 8 (done): real end-to-end run

- Ran the whole flow on a throwaway project (`~/Projects/crew-trial`): init, tickets, bar refusal, 2 parallel haiku workers, overlap warning, reviewer FLAWED (echo -n), lesson into next brief, land refusal on diverged branch, rebase via crew-send. Written up in `docs/guide.md` ("A real run") and on the landing page.
- Findings, then fixed in the same PR (`crew-status` maybe-stuck hint, `crew-land --reviewed` note, reviewer says "crew-check not provided", `--backend none` check-only); stale-session agents stay documented only. Original findings: first start in a repo blocks on trust + external-imports dialogs (documented); `crew:reviewer` has no shell so cannot run `crew-check` (run it first); `--backend none` passes the gate then fails for a good ticket (tests only cover refusals); `crew:docs` and `crew:researcher` need `/reload-plugins` in an old session.

## Later

- `#N` in task text always reads as an issue ref (a stray `step #2` costs one gh call and a warning).
