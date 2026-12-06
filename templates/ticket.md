# NN-slug: <one-line outcome>

Status: ready
Size: s | m   (l only with "Why not split:" below)
Blocked by: <ticket refs, or none>

## Behavior

Exact inputs -> outputs, edge cases and errors. No "improve" or "handle properly".

## Files

- `path/to/file`: what changes (function name and signature)
- Do not touch: <files that look related but are out of scope>

## Tests first

Write these before any code; each must fail until the change exists.

- `tests/path`: <case> -> <expected>

## Checks

`crew-check` prints `CHECKS: PASS` and `GUARD: PASS`. Extra: <command, or none>

## Context

Pattern to copy: `file:line`. Helpers to reuse: `name` in `file`. Exploration notes: `.crew/notes.md`.

<!-- Size l only: -->
<!-- Why not split: <the reason this cannot be two haiku-sized tickets> -->
