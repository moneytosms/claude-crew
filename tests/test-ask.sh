#!/usr/bin/env bash
# test-ask.sh: crew-ask builds a worker's status (todo, actions, commits, events) and asks a tool-less model.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
export CREW_NO_NOTIFY=1
PROJ="$TMP/proj"; WT="$TMP/wt"; mkdir -p "$PROJ" && cd "$PROJ" && git init -q && git commit -q --allow-empty -m init
git worktree add -q -b crew/demo "$WT"
export CREW_STATE_DIR="$PROJ/.crew/state"
source "$CREW_ROOT/lib/state.sh"
crew_backlog_append "$(jq -n --arg wt "$WT" '{id:"1-demo",slug:"demo",status:"in-flight",model:"haiku",attempt:1,branch:"crew/demo",worktree_path:$wt,task:"add login"}')"
D=$(crew_task_dir 1-demo); mkdir -p "$D"
git -C "$WT" rev-parse HEAD >"$D/.last_commit"
echo "# Task: demo" >"$D/brief.md"
printf -- '- [x] form\n- [ ] tests\n' >"$WT/.crew-todo.md"
echo hi >"$WT/login.ts"; git -C "$WT" add login.ts; git -C "$WT" commit -q -m "feat: login form"
echo '{"now":"run: npm test","line":"","recent":[{"t":"2026-12-05T10:01:00Z","a":"edit login.ts"},{"t":"2026-12-05T10:02:00Z","a":"run: npm test"}],"todo":"1/2","cost":0.02}' >"$D/live.json"
crew_log_event '{"id":"1-demo","event":"start","model":"haiku"}'

OUT=$("$CREW_ROOT/bin/crew-ask" demo --context)
for want in "## demo" "now: run: npm test" "10:01 edit login.ts" "- [x] form" "feat: login form" "+hi" "login.ts" "# Task: demo" "start"; do
  grep -qF -- "$want" <<<"$OUT" || fail "context missing '$want'"
done
echo "ok: context has status, actions, todo, commits, brief, events"

# stub claude: record args, answer
mkdir -p "$TMP/bin"; printf '#!/bin/sh\nprintf "%%s\\n" "$@" >"%s/args"\necho "it is running tests"\n' "$TMP" >"$TMP/bin/claude"; chmod +x "$TMP/bin/claude"
OUT=$(PATH="$TMP/bin:$PATH" "$CREW_ROOT/bin/crew-ask" demo "what is it doing?")
[ "$OUT" = "it is running tests" ] || fail "answer: $OUT"
for want in "--tools" "--strict-mcp-config" "--no-session-persistence" "haiku"; do grep -qxF -- "$want" "$TMP/args" || fail "flag $want"; done
grep -qF "Question: what is it doing?" "$TMP/args" || fail "question not in prompt"
[ "$(tail -1 "$CREW_STATE_DIR/log.jsonl" | jq -r '"\(.event) \(.q)"')" = "ask what is it doing?" ] || fail "ask not logged"
echo "ok: asks a tool-less haiku and logs the question"

OUT=$("$CREW_ROOT/bin/crew-ask" all --context); grep -qF "## demo" <<<"$OUT" || fail "all"
"$CREW_ROOT/bin/crew-ask" nope "x" 2>/dev/null && fail "unknown slug accepted"
echo "ok: all + unknown slug"
echo "all ask checks passed"
