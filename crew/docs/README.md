# crew

Spawn Claude Code workers into isolated git worktrees, watch them from one supervisor session, land finished work as PRs or local merges.

Scoped-down, Claude-Code-only, personal reimplementation of the core idea in [kunchenguid/firstmate](https://github.com/kunchenguid/firstmate) — no multi-harness support, no secondmates, no X mode, no proprietary tool dependencies. See `docs/backends.md` and `docs/lifecycle.md` for how it works.

## Quick start

```sh
crew/bin/crew-doctor              # check deps for the default (herdr) backend
crew/bin/crew-watch &             # start the poll loop once, in the background
crew/bin/crew-spawn fix-login "fix the flaky login test"
crew/bin/crew-status              # see backlog + pending wake events
crew/bin/crew-send fix-login "also add a regression test"
crew/bin/crew-teardown fix-login  # refuses until the work is landed
```

Or via slash commands inside Claude Code: `/spawn`, `/crew-status`, `/crew-send`, `/crew-teardown`.

## Backends

Default is `herdr` (set `CREW_BACKEND=tmux` or `--backend tmux` to use tmux instead). See `docs/backends.md` for the adapter contract and per-backend setup.

## Why worktrees

The supervisor session's own checkout is never edited — every task gets `git worktree add ../crew-worktrees/<slug> -b crew/<slug>`, isolated from the main working tree and from every other task. `crew-spawn`/`crew-teardown` both assert this before acting.

## Delivery modes

- `direct-pr` (default): push branch, open a PR, leave it for review. Teardown only removes the worktree/window.
- `local-only`: after explicit confirmation, fast-forward-merge the branch into the main checkout locally, then remove the worktree/branch.

No `no-mistakes`-style CI-gated mode — that needs a proprietary external CLI this fork doesn't have access to.
