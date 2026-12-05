#!/usr/bin/env python3
"""usage.py <transcript.jsonl | worktree-dir> <model> <dispatch.json>
Prints one JSON line: token counts and an API-equivalent cost estimate for one Claude session.
A directory means: the newest transcript Claude Code wrote for a session started in that directory."""
import glob, json, os, re, sys

src, model, dispatch = sys.argv[1], sys.argv[2], sys.argv[3]

def newest_transcript(d):
    base = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "projects")
    files = []
    for p in {d, os.path.realpath(d)}:
        files += glob.glob(os.path.join(base, re.sub(r"[^A-Za-z0-9]", "-", p), "*.jsonl"))
    return max(files, key=os.path.getmtime) if files else ""

path = newest_transcript(src) if os.path.isdir(src) else src
t = {"in": 0, "out": 0, "cache_read": 0, "cache_write": 0}
try:
    for line in open(path):
        try:
            u = json.loads(line).get("message", {}).get("usage") or {}
        except Exception:
            continue
        t["in"] += u.get("input_tokens", 0)
        t["out"] += u.get("output_tokens", 0)
        t["cache_read"] += u.get("cache_read_input_tokens", 0)
        t["cache_write"] += u.get("cache_creation_input_tokens", 0)
except Exception:
    pass

try:
    prices = json.load(open(dispatch)).get("prices", {})
except Exception:
    prices = {}
p = next((v for k, v in prices.items() if k in model), None)
# shortcut: flat per-MTok prices from dispatch.json (no long-context tiers); an estimate, not your bill
t["cost"] = round(sum(t[k] * p.get(k, 0) for k in t) / 1e6, 4) if p else None
t["transcript"] = path
print(json.dumps(t))
