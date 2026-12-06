# Decision Log

Architecture and significant design decisions. Never delete entries.

Format:
```
## [YYYY-MM-DD] <decision>
Context: <why this decision was needed>
Options: <what was considered>
Chosen: <what was picked>
Rejected: <what was dropped and why>
```

---

<!-- Entries appended below by Claude -->

## [2026-12-06] Deterministic gate before LLM review (crew-check)
Context: review spent tokens on red branches; "tests pass" did not mean tests guard the change.
Options: stronger reviewer prompt; agent verifier; shell gate.
Chosen: `crew-check` (shell): CHECKS from Stack, GUARD (changed tests run against base code), RISK rules. Used by briefs, ship, verifier, crew-land.
Rejected: prompt-only quality (SlopCodeBench: prompts do not stop erosion, cost more).

## [2026-12-06] Reviewer model by risk
Context: one Pro plan; sonnet review on every land is the biggest fixed cost.
Chosen: haiku reviewer only when RISK low and GUARD PASS (tests proven to cover the change); otherwise sonnet. Verdicts logged; crew-status shows first-pass rate per model to revisit this.
Rejected: auto-land low risk now; wait for first-pass >= 90% over 20 lands.

## [2026-12-06] Usage pause and max_parallel 7 in crew-run
Context: Pro limits are shared by every session and subagent.
Chosen: refuse new dispatch past 85% 5h / 95% 7d usage, or at 7 live workers (first 5, raised to 7 by the user); --force overrides; escalation exempt. The usage pause is the budget; the worker cap is about how many one person can answer (user: do not cap parallelism just to be cheap).
Rejected: a queue/scheduler (more state, little gain for a solo dev).

## [2026-12-06] Opus writes tickets, haiku builds, ticket bar in crew-run

- Context: user wants Opus planning, haiku doing most implementation, sonnet only when needed; running everything on sonnet burns Pro limits.
- Chosen: `/crew:plan` (frontmatter `model: opus`, for its turn) writes tickets to a bar (Behavior, Files, Tests first; `Why not split:` for size l). `crew-run` checks local tickets against it, zero tokens, `--force` overrides. Worker brief: tests first, `crew-check` once per batch.
- Kept: auto escalation on FAILED or second FLAWED (user: fine).
- Rejected: a crew ticket format (ROUTE: tracker is the truth; crew adds a bar, not a format); checking GitHub issues (later).

## [2026-12-06] crew:researcher on sonnet, registries before Context7
Context: user wants current versions and approaches, not stale training data. Context7 index lagged the registry (`ctx7 library react` listed v18).
Chosen: sonnet agent with read-only Bash; registry (`npm view`, PyPI) is the truth for versions, Context7 for API docs, official docs and release notes, Firecrawl only if configured. Called by `/crew:plan` when a feature picks a library.
Rejected: haiku (has to weigh conflicting sources); requiring Firecrawl or a Context7 key (zero-setup default must work).


## [2026-12-06] Delegate or inline; automate the gate, not the merge
Context: user wants any agent able to hand off scoped work, and the factory to run itself.
Chosen: reuse Claude Code sub-agents plus new `crew-scout` for shells. Worker Stop hook runs crew-check before DONE (one retry). `/crew:plan --go`. Only the crew worker implements.
Rejected: auto-land (review stays); a new agent per role (test writer, debugger, security: overlap with verifier, reviewer, crew-check).
