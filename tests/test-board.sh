#!/usr/bin/env bash
# test-board.sh: crew-board columns from a local .scratch/ tracker joined with crew tasks.
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cd "$TMP" && git init -q
I=.scratch/auth/issues; mkdir -p $I .crew/state
printf '# Login form\nStatus: resolved\n' >$I/01-login-form.md
printf '# Session cookie\nStatus: ready-for-agent\nBlocked by: 01\n' >$I/02-session-cookie.md
printf '# Logout\nStatus: ready-for-agent\nBlocked by: 02\n' >$I/03-logout.md
printf '# Password reset\nStatus: needs-triage\n' >$I/04-password-reset.md
printf '# Remember me\nStatus: ready-for-agent\n' >$I/05-remember-me.md
cat >.crew/state/backlog.json <<'J'
[{"id":"1-a","slug":"cookie","status":"in-flight","task":".scratch/auth/issues/02-session-cookie.md","model":"haiku","attempt":1,"target":"t3","updated_at":"2026-12-05T10:00:00Z"},
 {"id":"2-b","slug":"misc","status":"review","task":"tidy readme","model":"haiku","updated_at":"2026-12-05T10:00:00Z"},
 {"id":"3-c","slug":"perm","status":"in-flight","task":"x","model":"sonnet","updated_at":"2026-12-05T10:00:00Z"}]
J
mkdir -p .crew/state/wake-queue
echo '{"task_id":"3-c","class":"signal","reason":"waiting on a permission prompt"}' >.crew/state/wake-queue/3-c.json
"$CREW_ROOT/bin/crew-board" | grep -q 'local tracker' || { echo "FAIL: tracker not detected" >&2; exit 1; }
count() { python3 -c "import re,sys;h=open('.crew/board.html').read();m=re.search(r'<section class=\"col $1\">.*?</section>',h,re.S);print(m.group(0).count('class=\"card'))"; }
eq() { [ "$(count "$1")" = "$2" ] || { echo "FAIL: $1 has $(count "$1") cards, want $2" >&2; exit 1; }; echo "ok: $1 = $2"; }
eq backlog 2   # 03 waits on 02, 04 needs triage
eq ready 1     # 05 (02 is claimed by a worker)
eq running 1   # cookie
eq you 1       # perm: permission prompt event
eq review 1
eq done 1      # 01 resolved
grep -q 'Session cookie' .crew/board.html && grep -q 'blocked by 02' .crew/board.html || { echo "FAIL: ticket join" >&2; exit 1; }
echo "ok: task joined to its ticket"
# per-task page: live actions + todo checklist from the worktree
mkdir -p .crew/state/tasks/1-a wt-cookie
printf -- '- [x] parse cookie\n- [ ] expiry\n' >wt-cookie/.crew-todo.md
echo '{"now":"edit auth.ts","todo":"1/2","recent":[{"t":"2026-12-05T10:01:00Z","a":"edit auth.ts"}]}' >.crew/state/tasks/1-a/live.json
jq --arg wt "$PWD/wt-cookie" 'map(if .id == "1-a" then .worktree_path = $wt else . end)' .crew/state/backlog.json >b.tmp && mv b.tmp .crew/state/backlog.json
"$CREW_ROOT/bin/crew-board" >/dev/null
P=.crew/task/cookie.html
[ -f "$P" ] && grep -q 'parse cookie' "$P" && grep -q 'edit auth.ts' "$P" && grep -q 'crew-ask cookie' "$P" || { echo "FAIL: task page" >&2; exit 1; }
grep -q 'href="task/cookie.html"' .crew/board.html && grep -q 'todo 1/2' .crew/board.html || { echo "FAIL: card link/todo" >&2; exit 1; }
echo "ok: task page with todo, actions, ask command"
# GitHub tracker: a fresh issues.json cache is used without calling gh
cat >.crew/state/issues.json <<'J'
[{"number":7,"title":"Add search","state":"OPEN","labels":[{"name":"ready-for-agent"}],"url":"https://github.com/o/r/issues/7"},
 {"number":8,"title":"Spec billing","state":"OPEN","labels":[{"name":"needs-triage"}],"url":"https://github.com/o/r/issues/8"},
 {"number":3,"title":"Old bug","state":"CLOSED","labels":[],"url":"https://github.com/o/r/issues/3"}]
J
echo '[{"id":"9-z","slug":"search","status":"in-flight","task":"implement #7","model":"haiku","updated_at":"2026-12-05T10:00:00Z"}]' >.crew/state/backlog.json
rm -f .crew/state/wake-queue/*
"$CREW_ROOT/bin/crew-board" --tracker github >/dev/null
eq backlog 1; eq ready 0; eq running 1; eq done 1
grep -q 'Add search' .crew/board.html || { echo "FAIL: github join" >&2; exit 1; }
echo "ok: github issues joined"
echo "all board checks passed"
