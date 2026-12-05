# Audit: what the 2026-12 revamp kept, merged and removed

Starting point: a template repo copied into projects by four installers, with a `crew/` folder, project-level hooks (two of them pointing at missing scripts, which made every Stop fail), a local `/ship` that clashed with the built-in one, unregistered agents, and pstack. End point: one Claude Code plugin, enabled per project, with all state kept in the project.

## Fixed first (Phase 0)

| Problem | Fix |
|---|---|
| Stop hooks failed on every turn: a `case ... )` inside `$( )` broke bash 3.2's parser, and `crew-stop-check.sh` / `keep-going.sh` paths did not exist | plain hook commands, later `${CLAUDE_PLUGIN_ROOT}` paths; keep-going removed |
| `⚠ Not loaded: your /ship` | `skillOverrides: {"ship-local": "off"}` turns off only the built-in `/ship` (keeps `/steward`); crew's is `/crew:ship` |
| pstack plugin and its references | uninstalled, all references removed |
| `gh` only, no raw API rule | removed; guards are hooks with reasons, not rules |

## Components

| Component | Was | Now | Status |
|---|---|---|---|
| Distribution | 4 installers copying files into each project | plugin `crew@claude-crew`, this repo is the marketplace; `crew-init` per project | replaced |
| `git-guard`, `privacy-guard` | duplicated in project and global config | one copy in the plugin; global copies removed | merged |
| `statusline.sh` | project hook | plugin hook via `crew-root` pointer; writes usage numbers | kept |
| `session-start.sh` | checkpoint + bash.log | checkpoint, crew line, session title | kept |
| `notify.sh`, `auto-format.sh` | project hooks | plugin hooks; formatter read from CLAUDE.md | kept |
| `log-bash.sh` | duplicated shell history | | removed |
| `pre-deploy-guard.sh` | inert, 300s timeout | | removed |
| `keep-going.sh` + Canary | nudged Claude to continue | | removed |
| `crew-stop-check.sh` | surfaced watcher events | events + turn-end guard | rewritten |
| worker Stop hook | | `worker-stop.sh`: outcomes and tokens from the worker itself | added |
| `usage-checkpoint.sh`, `pre-compact.sh` | | checkpoint before the usage limit; what compaction keeps | added |
| `/ship`, `/pr` | two commands | `/crew:ship` | merged |
| `/commit`, `/checkpoint` | | `/crew:commit`, `/crew:checkpoint` | kept |
| `/plan`, `/batch`, `/review`, `/verify` | | built-ins and mattpocock-skills cover them | removed |
| `/spawn`, `/crew-status`, `/crew-send`, `/crew-teardown` | | `/crew:run`, `/crew:status`, `/crew:send`, `/crew:land` | merged |
| | | `/crew:board`, `/crew:offload` | added |
| ReadOnly, Researcher agents | no frontmatter, never registered | `crew:scout` (haiku) | merged |
| BuildValidator, LogAnalyzer | never registered | `crew:verifier` (haiku) | merged |
| CodeReviewer | never registered | `crew:reviewer` (sonnet, judges diff vs ticket, writes lessons) | rewritten |
| DocWriter | | docs are part of each ticket's done criteria | removed |
| delegate skill | in skills, routed delegation | not in this repo; stays the owner's personal skill | moved out |
| `crew-spawn` | typed a prompt after a 5s sleep | `crew-run`: routed model, brief file, argv launch on hc, escalation | rewritten |
| `crew-teardown` | removed worktrees after an unchecked `git push` (lost work) | `crew-land`: refuses whenever work could be lost | rewritten |
| `crew-watch`, `wake.sh` | false wakes, `md5sum`, ignored `blocked` | zero-token poll for prompts, crashes, stalls; outcomes come from the hook | rewritten |
| `state.sh` | `flock` (missing on macOS) | `mkdir` lock, `jq --arg`, `log.jsonl` | fixed |
| `worktree.sh` | worktrees beside the repo; `/var` vs `/private/var` bug | inside `.crew/worktrees` (trusted folder); `pwd -P` | fixed |
| backends | herdr, tmux | **hc** (Herdr app) > herdr > tmux; unused functions removed | extended |
| routing | static model table, old model pins | `dispatch.json`, haiku first, escalation ladder, failure-rate flag; aliases only | replaced |
| board | | `crew-board`: tracker + workers, local HTML | added |
| band | | mod in the plugin: crew line + toasts | added |
| offload | | `crew-offload`: opencode, agy, codex, read-only | added |
| README, SKILLS.md, ONBOARDING.md, `docs/*.md` | described the template repo | README, `docs/guide.md`, `docs/hooks.md`, this file, `docs/ROUTE.md` | rewritten / removed |
| `templates/claude-root.md`, `rules-example.md`, `settings.local.json.example` | unused by any script | | removed |
| workflows/, output-styles/, `.mcp.json`, settings snippet | unused | | removed |
| tests | 2 of 2 failing on macOS | 7 shell suites + mod tests, all passing | fixed |

## Not adopted

| Idea | Why not |
|---|---|
| Agent teams | expensive; no `-p`; teammates do not survive `/resume` |
| Headless `claude -p` workers | blank pane until done; a permission prompt stalls invisibly |
| Background subagents as workers | cannot appear in the Herdr app |
| `claude -w` worktrees | crew must own the worktree lifecycle so `crew-land` can refuse |
| firstmate wholesale | 260 scripts and 8 harnesses; crew takes its dispatch rules, turn-end guard and hc backend |
| quota-axi, gh-axi | not installed; interfaces unverified |
