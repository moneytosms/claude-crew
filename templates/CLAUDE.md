# [PROJECT_NAME]

> [One sentence: what this project does.]

## Stack

- **Runtime:** <!-- Node 20, Python 3.12, etc. -->
- **Framework:** <!-- Next.js 14, FastAPI, etc. -->
- **Key deps:** <!-- Prisma, Redis, etc. -->
- **Test:** <!-- pnpm test, pytest, etc. -->
- **Lint:** <!-- npm run lint, ruff check ., etc. -->
- **Format:** <!-- prettier --write, ruff format . (crew auto-format runs it on each edited file) -->
- **Build:** <!-- pnpm build, cargo build --release -->
- **Deploy:** <!-- fly deploy, vercel --prod -->

## Tooling

- **ctx7**: `npx ctx7 library <name> <query>` before touching any external API. Never rely on training data for library APIs.

## Context rules

- Flag before any phase that risks one context window.
- Running low → `/checkpoint`, then stop. SessionStart hook will surface it.
- All commands must work headless.

## Error protocol

- **Minor** (typo, wrong flag): note inline, continue.
- **Major** (wrong architecture, repeated mistake):
  1. Append to `.claude/errors.md`
  2. Seen twice → make it a check first: a lint rule, a test, or a hook that blocks it. A check runs every time; prose is read when it is remembered.
  3. Not checkable but a repeatable procedure → create `.claude/skills/<name>/SKILL.md`
  4. Neither → append to **Learned rules** below

## Crew

Plugin `crew`: `/crew:plan` (opus writes tickets), `/crew:run`, `/crew:status`, `/crew:ask`, `/crew:send`, `/crew:land`, `/crew:board`, `/crew:offload`, `/crew:ship`, `/crew:commit`, `/crew:checkpoint`. Routing: `.crew/dispatch.json` (copy from the plugin's `templates/dispatch.json` to override).
Agents: `crew:scout`, `crew:verifier` and `crew:docs` (haiku), `crew:reviewer` and `crew:researcher` (sonnet; current versions and APIs, never from memory).
Delegate or inline: hand off big reads, research, verification and review (cheaper, returns a summary); do small or on-the-critical-path work inline; never hand off the code of your own ticket. Shell: `crew-scout "<question>"` is a read-only haiku lookup.
Logs, CI output, docs or files over ~300 lines: hand them to `crew:verifier` (commands, logs) or `crew:scout` (code, docs) and read the summary, not the raw text. Tickets via mattpocock-skills (`/to-spec`, `/to-tickets`, `/triage`).

## Folder map

Append the reference to each major folder here and what it contains. Each major dir has a `CLAUDE.md`. Follow the route to find the sections you need.

<!-- src/: app logic | infra/: do not edit generated files -->

## Scoped rules

`.claude/rules/` files load by glob match. Add per-project.

<!-- api.md → src/api/** | db.md → src/db/** -->

## Learned rules

<!-- Claude appends here on major errors. Do not delete. -->
