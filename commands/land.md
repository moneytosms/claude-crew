---
description: Review a finished worker's diff against its ticket, then land it (PR or local merge) and clean up. Refuses anything that could lose work.
argument-hint: <slug> [--merge]
---

# /crew:land

1. `crew-status` to get the task's branch and brief (`.crew/state/tasks/<id>/brief.md`).
2. Run the `crew:reviewer` agent with the ticket (from the brief) and `git diff <default>...<branch>`.
3. **FLAWED**: append the reviewer's Lesson line to `.crew/lessons.md`, then `crew-send <slug> "<the unmet criteria>"`. Second FLAWED on the same task: `crew-run --escalate <slug> "<the unmet criteria>"`. Stop here.
4. **DONE**: `crew-land <slug>` (direct-pr: pushes and makes sure a PR exists). For `local-only` tasks pass `--merge` only after the user agrees to merge into their branch.
5. If `crew-land` refuses, show the refusal verbatim. Red CI: `crew-send <slug> "fix the failing checks"` and land again once DONE; `--ignore-ci` only if the user says so. Anything else: ask the user. Use `--abandon` only when the user says to drop the task (keeps the branch, discards uncommitted edits).
6. Close the ticket in the tracker: local `.scratch/` ticket: set its `Status:` line to `resolved` after a merge (`done` waiting on the PR for direct-pr is fine: write `Status: resolved` once merged); GitHub: the PR body says `Closes #N`, or `gh issue close N` after a local merge.
7. Report: PR URL or merge, ticket closed, and that the worktree and terminal are gone. If `crew-land` printed `note:` lines about overlapping branches, run the `crew-send ... "rebase on ..."` they suggest.
