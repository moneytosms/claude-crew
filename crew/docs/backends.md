# Backends

Every `lib/backend-<name>.sh` implements the same contract, dispatched by `lib/backend.sh` via `$CREW_BACKEND` (default `herdr`):

```
crew_backend_container_ensure()
crew_backend_create_task(label, cwd)          -> prints opaque target string
crew_backend_send_text_submit(target, text)   -> types + submits, verified
crew_backend_send_text_line(target, text)     -> atomic type+Enter
crew_backend_send_literal(target, text)       -> unsubmitted
crew_backend_send_key(target, key)
crew_backend_capture(target, lines)           -> prints text
crew_backend_current_path(target)
crew_backend_current_command(target)
crew_backend_agent_state(target)              -> alive|dead|missing|unreadable
crew_backend_agent_alive(target)              -> alive|dead|unknown
crew_backend_kill(target)
crew_backend_resolve_bare_selector(label)     -> best-effort convenience only
```

## herdr (default)

Requires the `herdr` CLI (protocol ≥ 14, https://herdr.dev — dual-licensed AGPL-3.0-or-later/commercial) and `jq`. `crew-doctor` checks both plus the live protocol version before allowing a spawn.

Target format: `<workspace_id>:<pane_id>`. All tasks live in one herdr workspace (label `crew`, override with `CREW_HERDR_WORKSPACE_LABEL`), one tab/pane per task. Every call goes through `herdr <subcommand> ... --session crew` (override with `CREW_HERDR_SESSION`).

Known quirk (verified against herdr 0.7.x): `pane read --lines N` returns **empty**, not clamped, when `N` is below the pane's current viewport height (~23 rows) — `crew_backend_capture` always fetches ≥200 lines and trims with `tail` itself to work around it.

`pane run <pane> "<cmd>"` types and submits atomically (verified upstream), so `send_text_submit` needs no tmux-style retry-until-idle loop here.

Verified live against herdr 0.7.1: `agent get <pane>` returns `{"result":{"agent":{"agent_status":"idle|working|blocked|unknown"}}}` on success, or an `{"error":{"code":"agent_not_found"}}` (writtten to **stderr**, not stdout — `crew_backend_agent_state` captures with `2>&1` to see it) when the pane has no self-reporting agent, e.g. a bare shell. herdr's `agent_not_found` doesn't distinguish "pane closed" from "pane alive but no agent in it" — both map to `dead` here; this is a known limitation, not a bug, and doesn't affect `crew-watch`'s classification since it only checks `state != alive`.

**Not implemented** (deliberately, v1): protocol-16 workspace-move ordering, the Unix-socket event subscriber, husk/session-restore detection, presentation-lock serialization on kill. `crew-watch` polls herdr the same way it polls tmux — one poll loop, backend-agnostic — rather than subscribing to herdr's push-event socket. If a stale tab from a prior crash blocks `create_task`, rerun with a fresh slug rather than relying on automatic husk cleanup.

## tmux (fallback)

No extra install. Target format: `<session>:<window-name>`, all tasks in one `crew` tmux session, one window per task. `send_text_submit` does need the retry-until-idle loop (literal send, sleep, Enter, re-check the last captured line, resend Enter up to `retries` times) since tmux has no atomic type+submit primitive.

## Adding a backend

Copy `lib/backend-tmux.sh` as a template (it's the simplest), implement each `crew_backend_*` function, add a case arm in `lib/backend.sh`, add a dep-check branch in `bin/crew-doctor`.
