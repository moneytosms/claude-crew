---
description: Plan a feature and write haiku-sized tickets on opus, so cheap workers can build them. Writes tickets; never dispatches.
argument-hint: <spec, issue or feature ask> [--go]
model: opus
effort: high
---

# /crew:plan

You run on opus for this turn only. Your job is to make every ticket small and exact enough that haiku finishes it without exploring. The tokens you spend here save many more in workers.

1. **Understand.** Read the spec or issue. If the goal or scope is ambiguous, ask before writing anything.
2. **Research what is current.** If the feature picks or upgrades a library, framework or approach, run the `crew:researcher` agent first: it reads registries, Context7 and official docs, so tickets name current versions and APIs, not stale ones. Put its findings in `.crew/notes.md`. Skip it for work inside code the project already has.
3. **Explore once.** Run the `crew:scout` agent (haiku) on the code the feature touches and save its notes to `.crew/notes.md`. Every worker brief includes them, so workers do not re-explore. Read logs, docs and big files through scout too, not yourself.
4. **Slice.** Use `/to-tickets` if it is installed, else write `.scratch/<feature>/issues/NN-slug.md` directly. Then make every ticket meet the bar in crew's `templates/ticket.md` (`crew-run` prints its path when it refuses a ticket):
   - **Behavior**: exact inputs -> outputs, edge cases, errors.
   - **Files**: each path and what changes in it (function and signature), plus "Do not touch".
   - **Tests first**: test file, case, expected result. Each fails until the change exists.
   - **Checks**: `crew-check` plus any extra command.
   - **Context**: `file:line` of the pattern to copy and helpers to reuse.
5. **Size for haiku.** One behavior, about 5 files or fewer, tests named: `s` or `m`. Before sizing anything `l`, split it. Keep `l` only with a `Why not split:` line (it goes to sonnet, which costs about 20x haiku). Label `spec`/`architecture` only for design work.
6. **Order.** Fill `Blocked by:` so independent tickets can run in parallel.
7. **Hand off.** Print one line per unblocked ticket and stop; do not dispatch:
   `crew-run <slug> "<ticket path>: <one-line goal>" --size <s|m|l> --label <label>`
   Then: "Switch back to sonnet (`/model sonnet`) and run these, or `/crew:run` them." `crew-run` refuses a ticket below the bar, so fix it rather than `--force`.
   With `--go`, run those `crew-run` lines yourself instead (they are shell calls; up to `max_parallel`); the Stop hook then brings each worker's result, and each worker runs `crew-check` and fixes its own failures before it reports DONE.
