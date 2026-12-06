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
Chosen: RISK low -> haiku reviewer, high -> sonnet. Verdicts logged; crew-status shows first-pass rate per model to revisit this.
Rejected: auto-land low risk now; wait for first-pass >= 90% over 20 lands.

## [2026-12-06] max_parallel 2 and usage pause in crew-run
Context: Pro limits are shared by every session and subagent.
Chosen: refuse new dispatch at 2 live workers or 85% 5h / 95% 7d; --force overrides; escalation exempt.
Rejected: a queue/scheduler (more state, little gain for a solo dev).
