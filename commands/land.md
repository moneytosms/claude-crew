---
description: Review a finished worker's diff against its ticket, then land it (PR or local merge) and clean up. Refuses anything that could lose work.
argument-hint: <slug> [--merge]
---

# /crew:land

1. `crew-status` to get the task's branch and brief (`.crew/state/tasks/<id>/brief.md`).
2. `crew-check <worktree>` (zero tokens). `CHECKS: FAIL`: `crew-send <slug> "crew-check fails: <failing lines>"` and stop; no review spent on a red branch.
3. **New dependencies.** If the `RISK:` line has `dependencies:`, run `crew:researcher` on the manifest diff (`git diff <default>...<branch> -- <manifests>`) before review: for each added package, does it exist on the registry, is it maintained, is it the latest, is the name a typo of a well-known one? A missing or suspicious package is FLAWED (lesson: "do not add <pkg>", check: none).
4. Run the `crew:reviewer` agent with the ticket (from the brief), `git diff <default>...<branch>` and the crew-check output. Pass `model: haiku` to the Agent call only when `RISK: low` and `GUARD: PASS` (small change, tests proven to cover it); otherwise the reviewer's default (sonnet).
5. **FLAWED**: `crew-land --flawed <slug> "<Lesson>" "<Check, unless none>"`, then run the `next:` command it prints (crew-send on the first FLAWED, `crew-run --escalate` on the second). Stop here.
6. **DONE**: `crew-land <slug> --reviewed` (direct-pr: pushes and makes sure a PR exists). For `local-only` tasks add `--merge` only after the user agrees to merge into their branch.
7. If `crew-land` refuses, show the refusal verbatim. Red CI: `crew-send <slug> "fix the failing checks"` and land again once DONE; `--ignore-ci` only if the user says so. Anything else: ask the user. Use `--abandon` only when the user says to drop the task (keeps the branch, discards uncommitted edits).
8. Close the ticket in the tracker: local `.scratch/` ticket: set its `Status:` line to `resolved` after a merge (`done` waiting on the PR for direct-pr is fine: write `Status: resolved` once merged); GitHub: the PR body says `Closes #N`, or `gh issue close N` after a local merge.
9. Report: PR URL or merge, ticket closed, and that the worktree and terminal are gone. If `crew-land` printed `note:` lines about overlapping branches, run the `crew-send ... "rebase on ..."` they suggest.
10. When the last ticket of a batch has landed, run the `crew:docs` agent (haiku) on `git diff <default>~<n>..<default> --stat` for the batch, so README and guides match what shipped. Show its `Fixed:` list.
