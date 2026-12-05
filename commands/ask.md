---
description: Ask a cheap side question about a running crew worker, or all of them, without interrupting it ("what's it doing?", "why that file?").
argument-hint: <slug|all> <question>
---

# /crew:ask

Answer a question about what the workers are doing without spending your own context and without interrupting a worker. `crew-ask` builds a small status (brief, todo, last actions, commits, changed files, events) and asks haiku with no tools; about a cent.

## Steps

1. No slug given, or "everything" / "what's going on": use `all`. Otherwise check the slug against `crew-status`.
2. Run `crew-ask <slug|all> "<question>"`.
3. Show its answer as-is. Do not read the worktree yourself to improve on it; that is the cost this command avoids.
4. If it says the status cannot answer, offer the command it names (usually `crew-send <slug> "<question>"`, which asks the worker itself and interrupts it).

## Rules

- Read-only: never sends anything to a worker.
- If it fails, run `crew-ask <slug> --context` and answer from that output instead.
