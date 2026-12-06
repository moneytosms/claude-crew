# Quality gates: a cheap factory that does not ship slop

Branch `feat/quality-gates`. Sources are in `docs/sources.md`.

## Goal

A claude-crew user on **one Pro subscription** gets a factory whose quality comes from deterministic, zero-token checks first and LLM review second. Corrections become checks, not prose. The plugin itself gets the same back pressure.

## What the research says (and what crew takes)

| Source | Finding | Crew takes |
|---|---|---|
| Potato (Grokbot talk) | Trust comes from the codebase. Every correction becomes a lint rule, a test or an API change; prose last | Reviewer proposes a `Check:` with every lesson; the template's error protocol becomes "check first" |
| Dex, 12 factor factories | Back pressure: let agents hill-climb on checks before a human looks; plan in proportion to expected pain | `crew-check` gate for workers, `/crew:ship` and `crew-land` |
| SlopCodeBench (arXiv 2603.24755) | Quality prompts improve the first draft but do not stop erosion over iterations | Measure, do not just prompt: review stats in `crew-status` |
| Strands Factory (`implement`, `code-review` skills) | "Every changed behaviour gets a test that fails without the change." Reviews run the same experiment on base and head | `crew-check` GUARD: run the changed tests against base code |
| Strands Factory blog | Auto-merge risk rules run deterministically first: size, deps, CI, agent instructions, removed or skipped tests | `crew-check` RISK: picks the reviewer model (haiku for low, sonnet for high) |
| Strands `implement` | At most 2 review rounds, then escalate | FLAWED count kept in state, not in the orchestrator's memory |
| Claude Code costs docs, Pro support article | 5h and weekly limits shared by Claude, Claude Code, every subagent and session | `max_parallel`, usage pause in `crew-run` |
| anti-slop, cloudflare/oxlint-config, Factory eslint-plugin | Lint rules steer agents; vendor and adapt, do not import blindly | `crew-init` points TS and Python projects at them; never installs |
| AXI (kunchenguid/axi) | Truncation hints, definitive empty states, next-step hints | Already the house style; source now linked |

## Constraints

- Bash 3.2, jq, python3, git. No new runtime deps.
- Zero tokens where possible: gates are shell, not agents.
- Never lose work: GUARD restores the worktree exactly; checks run only on a clean tree.
- Surgical: existing commands keep their flags and behavior unless listed.

## Phases

### Phase 1: crew's own back pressure

| Step | Verify |
|---|---|
| `tests/test-rules.sh`: prose rules as checks: no `case` inside `$( )`; no `flock`, `md5sum`, `tac`, `sed -i`, `readlink -f` in code; every hooks.json command points at an existing script; a Stop hook that blocks checks `stop_hook_active`; nothing writes into the plugin dir | suite passes; each check fails on a planted bad line |
| `.github/workflows/ci.yml`: `bash -n`, every `tests/*.sh`, shellcheck at error level, on ubuntu and macOS | green run on the pushed branch |
| AXI source URL in `.claude/rules/agent-output-conventions.md` | link present |

### Phase 2: zero-token gate (`crew-check`)

`crew-check [dir] [--base <ref>]` prints three sections and exits 1 only when CHECKS fail:

- **CHECKS**: Lint, Build, Test from CLAUDE.md `## Stack`, each PASS / FAIL / SKIPPED, failing tail capped with a hint.
- **GUARD**: base = merge-base with the main checkout's branch (or `--base`). Puts the non-test changed files back to base, keeps the changed tests, runs Test, restores exactly. Fails on base = `PASS` (tests guard the change); passes on base = `WEAK`; no test files changed = `NONE`.
- **RISK**: `high` with reasons (diff > 300 lines, dependency manifests, CI files, agent instructions, deleted test files, added skip markers) or `low`.

| Step | Verify |
|---|---|
| `bin/crew-check` | `tests/test-check.sh`: pass/fail/skip, GUARD PASS / WEAK / NONE, worktree byte-identical after GUARD, each RISK rule |
| Brief "Done means": run `crew-check`, CHECKS PASS, GUARD not WEAK for new behavior | brief fixture grep |
| `crew-land` runs `crew-check` before landing (not on `--abandon`), refuses on FAIL, `--ignore-checks` override; logs risk | test: refusal keeps worktree and task open |
| `agents/verifier.md`, `commands/ship.md` use `crew-check` | validate |

### Phase 3: risk-tiered review, verdicts as data, lessons become checks

| Step | Verify |
|---|---|
| `crew-land --flawed <slug> "<lesson>" ["<check>"]`: logs the verdict, appends the lesson, prints the next command (`crew-send` on the first, `crew-run --escalate` on the second) | test: count and next command |
| `agents/reviewer.md`: takes crew-check output, does not rerun tests, flags GUARD WEAK, adds a `Check:` line | validate |
| `commands/land.md`: crew-check first; low risk -> reviewer on haiku, high -> sonnet; FLAWED via `crew-land --flawed` | validate |
| `crew-status` "review" section: landed, first-pass rate, FLAWED per model; lessons that propose a check | test |

### Phase 4: one Pro subscription

| Step | Verify |
|---|---|
| `dispatch.json`: `max_parallel` 7, `pause_at` 85 (5h) and 95 (7d); `crew-run` refuses past either, `--force` overrides; escalation exempt | test: refusals with a fixture usage.json and backlog |
| Guide section "Running on one Pro plan" | read |

### Phase 5: templates, sources, docs

| Step | Verify |
|---|---|
| `templates/CLAUDE.md` error protocol: check first, skill second, prose last | read |
| `crew-init` prints one lint suggestion per detected ecosystem (TS/JS, Python), never installs | run in fixture dirs |
| `docs/sources.md`; guide, README, hooks/AUDIT notes; `.claude/decisions.md` entries | link check, stale-term grep |

## Acceptance criteria

- All `tests/*.sh` pass locally (bash 3.2) and in CI (ubuntu, macOS); `claude plugin validate .` passes.
- A worker's brief, `/crew:ship`, verifier and `crew-land` all run the same `crew-check`.
- No LLM call is needed to know whether lint/build/test pass or whether a change is risky.
- `crew-status` shows first-pass review rate per model.
- `crew-run` will not start an eighth worker or start past 85% of the 5h window without `--force`.

## Later (not in this branch), with the evidence that would justify each

| Idea | Source | Start when |
|---|---|---|
| Auto-land low-risk changes | Strands risk rules, Potato auto-merge | first-pass rate >= 90% over 20 low-risk lands |
| Evidence artifacts (screenshots, command output) in the PR body; per-project feature map | Dex, Potato | a UI project uses crew |
| Property-based UI tests (Bombadil) | Potato | a web UI project uses crew |
| State chart or model check of `lib/state.sh` statuses | Potato (TLA+, state chart) | a state bug reaches a user |
| Scheduled or incident intake | Dex forward pressure, Strands schedules | a backlog exists to feed it |
| Erosion metric (SlopCodeBench `CC x sqrt(SLOC)` share above CC 10) per landed diff | SlopCodeBench | Python projects use crew |

## Unresolved

- Opus on Pro: not confirmed by an official page read verbatim. Default routing sends only `spec` / `architecture` labels to opus; Pro users can set those rules to sonnet.
- `claude plugin validate .` is not run in CI (needs the claude CLI); stays a local step.
