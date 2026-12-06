# claude-crew

> Claude Code plugin (`crew@claude-crew`): a solo-dev software factory. Tickets in, visible workers in Herdr (hc), haiku-first routing, guards and checkpoints.

## Stack

- **Runtime:** bash (3.2-compatible: macOS `/bin/sh`), jq, python3 (guards), git
- **Test:** `for t in tests/*.sh; do bash "$t" || echo "FAIL $t"; done`
- **Lint:** `claude plugin validate .` and `bash -n hooks/*.sh bin/* lib/*.sh`
- **Mod test:** `claude plugin test .` (runs `tests/*.test.tsx`)
- **Format:** none
- **Build:** none (plugin is loaded from source)
- **Site:** `cd site && npm ci && npx astro check && npm run build && npm run verify` (preview + `npm test` for the smoke run)
- **Dev load:** `claude --plugin-dir .` then `/reload-plugins` after edits

## Layout

| Path | What |
|---|---|
| `.claude-plugin/` | `plugin.json` (name `crew`) + `marketplace.json` (name `claude-crew`, source `./`) |
| `hooks/` | `hooks.json` + hook scripts (guards, statusline, session-start, usage checkpoint, pre-compact, notify, auto-format, crew-stop-check, worker-stop) + `band.tsx` (mod: crew band + toasts; contract in `types/`) |
| `commands/` | `/crew:*` commands |
| `agents/` | `crew:scout`, `crew:verifier`, `crew:docs` (haiku), `crew:reviewer`, `crew:researcher` (sonnet) |
| `bin/` | `crew-*` CLI, on the Bash tool PATH while the plugin is enabled |
| `lib/` | backends (`hc` > `herdr` > `tmux`), state, worktree, wake, dispatch (model routing), `board.py` (board renderer) |
| `templates/` | what `crew-init` writes into a project; `dispatch.json` default routing |
| `tests/` | plain bash asserts |
| `docs/` | user docs (`guide.md`: the one guide, first init to push); rendered into the site's guide |
| `site/` | Astro site: control-room landing + guide from `docs/`, deployed to GitHub Pages by `.github/workflows/pages.yml` |
| `assets/readme/` | README hero SVG and board screenshot |
| `.claude/` | dev-only: plans, rules, decisions, errors, this repo's own settings |

## Rules

- Hook commands: `bash "${CLAUDE_PLUGIN_ROOT}/hooks/x.sh"`. Never put `case ... )` inside `$( )`; bash 3.2 breaks on it.
- Per-project runtime state goes in `<project>/.crew/` or `<project>/.claude/state/`, never in the plugin dir.
- Block only destructive actions, in a hook, with a reason. No deny lists, no blanket rules.
- Anything that talks back to Claude follows `.claude/rules/agent-output-conventions.md`.
- Active plan: `.claude/plans/2026-12-06-ticket-factory.md` (previous: `2026-12-06-quality-gates.md`).
