---
description: Dispatch a ticket or task to a visible worker on the cheapest model that fits (haiku first). Use for implementation work that fits one context window.
argument-hint: <ticket ref or task> [--size s|m|l] [--label L]
---

# /crew:run

Turn the request into one worker per ticket. You orchestrate; workers implement.

1. **Tickets first.** If the user gave a spec or a big ask, suggest `/crew:plan` (opus writes haiku-sized tickets) and dispatch the unblocked ones; orchestrating needs no more than sonnet. One ticket = one worker. If the request is ambiguous, ask before dispatching; never spawn on a guess.
2. **Big reads go to haiku.** Logs, CI output, docs or files over ~300 lines: `crew:verifier` (commands, logs) or `crew:scout` (code, docs) reads them and you get the summary.
3. **Shared notes once.** If several tickets touch unfamiliar code, run the `crew:scout` agent once and save its notes to `.crew/notes.md`; every brief points workers there so they do not re-explore.
4. **Size each ticket** (`s` few files and obvious, `m` a vertical slice with tests, `l` cross-cutting or design-heavy) and pass `--label` (`bug`, `feature`, `spec`, ...). Routing is in `.crew/dispatch.json` (else the plugin default: haiku, `l` -> sonnet, `spec` -> opus). Do not pass `--model` unless the user asks.
5. Run `crew-run <slug> "<ticket ref + one-line goal>" --size <s|m|l> --label <label> [--delivery local-only]` per ticket. Slug: short kebab-case. Default delivery is `direct-pr`.
6. Report each slug, model and where to watch it (the Herdr app tab for hc). Then stop; the Stop hook brings you each worker's DONE / BLOCKED / FAILED as it happens.

On an event:
- **DONE**: `/crew:land <slug>`.
- **BLOCKED** or **idle**: answer with `crew-send <slug> "<answer>"`, or ask the user if it is theirs to decide.
- **FAILED**, or the reviewer says FLAWED twice: `crew-run --escalate <slug> "<what went wrong>"` (next model up, same worktree).
- **permission prompt**: tell the user which tab needs them.
