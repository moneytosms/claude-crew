---
description: Land and clean up a finished crew task; refuses unsafe cases.
---

# /crew:teardown

Land and clean up a finished (or abandoned) crew task.

## Steps

1. Run `crew-teardown <slug>` (no flags) first.
2. If it refuses (dirty tree, unmerged branch, or `local-only` needs `--yes` confirmation), surface the refusal message verbatim and ask the user how to proceed; do not silently retry with `--force` or `--yes`.
3. Only pass `--force` or `--yes` after the user explicitly confirms they want that specific action (discard uncommitted work / force a local merge).
4. Report the final outcome: PR opened, or local merge done, worktree/branch removed.

## Rules

- Never auto-`--force` a teardown. This can discard uncommitted worker output.
- `local-only` delivery merges into the main checkout; always get explicit user confirmation before passing `--yes`.
