---
description: Ask opencode, agy (Antigravity) or codex a read-only question about the repo to save Claude tokens or quota.
argument-hint: [opencode|agy|codex] <question>
---

# /crew:offload

Use for lookups, summaries and second opinions that do not need Claude: "where is X handled", "summarize this module", "is this approach sound". Never for edits, and never with secrets in the question.

1. Run `crew-offload <opencode|agy|codex|auto> "<question>"` (`auto` picks the first installed). Add `--timeout 600` for big questions.
2. Treat the answer as a lead, not a fact: check any `file:line` it cites before acting on it.
3. If it refuses (secret-looking text), times out, or returns nothing, say so and answer with `crew:scout` (haiku) instead.
