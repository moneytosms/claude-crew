#!/usr/bin/env bash
# test-rules.sh: the repo's prose rules (CLAUDE.md, docs/hooks.md) as checks, so they cannot drift.
# `test-rules.sh <file>...` checks only those files (used below to prove each rule catches a bad line).
set -euo pipefail
CREW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ $# -eq 0 ]; then
  set -- "$CREW_ROOT"/bin/* "$CREW_ROOT"/lib/*.sh "$CREW_ROOT"/hooks/*.sh
  FULL=1
fi

python3 - "$CREW_ROOT" "${FULL:-}" "$@" <<'PY'
import json, os, re, sys
root, full, files = sys.argv[1], sys.argv[2], sys.argv[3:]
bad = []

# Bash 3.2 (macOS /bin/sh) cannot parse `case ... )` inside `$( )` (CLAUDE.md Rules).
case_in_subst = re.compile(r'\$\((?:(?!\)).)*?\bcase\b', re.S)
# GNU/BSD differences the scripts avoid (plan 2026-12-05 Gaps): no flock/md5sum/tac, no bare `sed -i`, no `readlink -f`.
nonportable = re.compile(r'\b(flock|md5sum|tac)\b|\bsed -i(\s|$)|\breadlink -f\b')
# Runtime state goes in the project, never the plugin dir (CLAUDE.md Rules).
plugin_write = re.compile(r'>>?\s*"?\$\{?(CREW_ROOT|CLAUDE_PLUGIN_ROOT)\b')

for f in files:
    if os.path.isdir(f) or f.endswith(('.py', '.tsx', '.json')):
        continue
    src = open(f).read()
    code = '\n'.join(l for l in src.splitlines() if not l.lstrip().startswith('#'))
    rel = os.path.relpath(f, root)
    if case_in_subst.search(code):
        bad.append(f"{rel}: `case` inside $( ) breaks bash 3.2; compute it before the substitution")
    for n, line in enumerate(src.splitlines(), 1):
        if line.lstrip().startswith('#'):
            continue
        if nonportable.search(line):
            bad.append(f"{rel}:{n}: not portable to macOS/Linux both: {line.strip()}")
        if plugin_write.search(line):
            bad.append(f"{rel}:{n}: writes into the plugin dir; state goes in <project>/.crew/: {line.strip()}")

if full:
    hooks = json.load(open(os.path.join(root, 'hooks/hooks.json')))
    for event, groups in hooks['hooks'].items():
        for g in groups:
            for h in g['hooks']:
                m = re.fullmatch(r'bash "\$\{CLAUDE_PLUGIN_ROOT\}/(hooks/[\w.-]+)"', h['command'])
                if not m:
                    bad.append(f"hooks.json {event}: command must be bash \"${{CLAUDE_PLUGIN_ROOT}}/hooks/x.sh\": {h['command']}")
                    continue
                path = os.path.join(root, m.group(1))
                if not os.path.isfile(path):
                    bad.append(f"hooks.json {event}: {m.group(1)} does not exist (every turn would fail)")
                    continue
                # A Stop hook that blocks must check stop_hook_active, or it can loop the turn (docs/hooks.md).
                body = open(path).read()
                if event == 'Stop' and re.search(r'decision', body) and 'stop_hook_active' not in body:
                    bad.append(f"{m.group(1)}: Stop hook can block but never checks stop_hook_active")
    for mod in hooks.get('modules', []):
        if not os.path.isfile(os.path.join(root, 'hooks', mod)):
            bad.append(f"hooks.json modules: {mod} does not exist")

for b in bad:
    print("FAIL:", b, file=sys.stderr)
sys.exit(1 if bad else 0)
PY
[ -z "${FULL:-}" ] && exit 0
echo "ok: bash 3.2 syntax, portability, plugin-dir writes, hooks.json targets, Stop hook guards"

# each rule catches a planted bad line
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
plant() { printf '%s\n' "$2" >"$TMP/$1"; ! bash "$0" "$TMP/$1" 2>/dev/null || { echo "FAIL: rule missed: $2" >&2; exit 1; }; }
plant a.sh 'x=$(case "$y" in a) echo 1 ;; esac)'
plant b.sh 'sed -i "s/a/b/" f'
plant c.sh 'echo x >"$CREW_ROOT/state.json"'
plant d.sh 'md5sum f'
printf '%s\n' '# flock is missing on macOS' 'sed -i.bak s/a/b/ f' >"$TMP/ok.sh"
bash "$0" "$TMP/ok.sh" || { echo "FAIL: false positive on a comment or sed -i.bak" >&2; exit 1; }
echo "ok: each rule catches a planted violation, ignores comments"
