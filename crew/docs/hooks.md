# Stop-hook wiring

`.claude/hooks/crew-stop-check.sh` is modeled directly on `keep-going.sh`: same `stop_hook_active` loop guard, same `additionalContext` (not `decision:block`) response shape.

Already merged into `.claude/settings.json` as a **second** entry in the `Stop` array, alongside `keep-going.sh` — both fire on every stop, independently. `crew/settings.snippet.json` documents the same change for anyone hand-applying it elsewhere; it was not needed here since this repo's copy was edited directly.

## What it does

1. `stop_hook_active == true` → exit 0 (Claude Code sets this after any hook already continued the turn once — never re-block).
2. `crew/state/wake-queue/` empty → exit 0. This is the zero-token idle path: no wake events, no extra turn.
3. Non-empty → pick the highest-priority event (signal > stale > check), emit it as `additionalContext`, delete the consumed file so it doesn't re-fire.

`crew-watch` never talks to Claude Code directly — it only writes `wake-queue/*.json`. This hook is the only Claude-facing surface, which keeps the two testable independently.

## Verified: what this actually does (and doesn't)

Manually tested by writing a wake-queue entry and piping a `{"stop_hook_active": false}` payload into `crew-stop-check.sh` directly: it correctly emits `additionalContext` describing the event and deletes the consumed file. That part works exactly as designed.

What's **not** verified, and almost certainly doesn't hold: upstream firstmate's README claims Claude Code's Stop hook (with an `asyncRewake: true` field) can force an *already-idle, fully-stopped* session back into a new turn out-of-band — a true async push. That field has no precedent in this repo's `settings.json` (only a plain `async: true` boolean exists, on `Notification`/`PostToolUse`) and isn't part of Claude Code's documented Stop-hook contract as far as this build shows.

The mechanism a Stop hook actually has is narrower: it fires at the moment Claude is *about to end a turn*, and returning `additionalContext` (without `decision:block`, per `keep-going.sh`'s own comment) prevents that turn from ending and gives Claude one more turn immediately — using tokens for that turn, but the wake-queue *detection* itself (the `crew-watch` poll loop) is genuinely tokenless/free, since it's a plain bash loop with no LLM involved. So "rewake" here means: **the next time this session naturally finishes a turn, any pending wake-queue event gets surfaced instead of letting it stop.** It does not mean crew-watch can reach into a session that's sitting fully idle with no in-flight turn and force it awake from nothing.

Practical effect: if you're actively chatting with the supervisor, a wake event surfaces as soon as your current exchange would otherwise end — effectively real-time. If the supervisor session has gone fully idle (no pending turn at all), the event sits in `wake-queue/` until the next time you send it a message (at which point `/crew-status` or the next Stop hook fire picks it up) — nothing is lost, it's just not a true push notification while fully idle. This is an accurate, tested description, not upstream's `asyncRewake` claim.
