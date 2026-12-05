#!/usr/bin/env python3
"""usage.py <transcript.jsonl | worktree-dir> <model> <dispatch.json>
Prints one JSON line for one Claude session: token counts, an API-equivalent cost estimate, and what it is
doing ("now": its last tool call, "recent": the last 20 as {t, a}).
A directory means: the newest transcript Claude Code wrote for a session started in that directory."""
import glob, json, os, re, sys

src, model, dispatch = sys.argv[1], sys.argv[2], sys.argv[3]

def newest_transcript(d):
    base = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "projects")
    files = []
    for p in {d, os.path.realpath(d)}:
        files += glob.glob(os.path.join(base, re.sub(r"[^A-Za-z0-9]", "-", p), "*.jsonl"))
    return max(files, key=os.path.getmtime) if files else ""

def action(name, i):
    """One short human line for a tool call."""
    f = os.path.basename(str(i.get("file_path") or i.get("notebook_path") or i.get("path") or ""))
    if name == "Bash":
        s = str(i.get("description") or i.get("command") or "").strip()
        return "run: " + s.splitlines()[0][:80] if s else "run"
    if name in ("Edit", "Write", "NotebookEdit", "MultiEdit"):
        return f"edit {f}"
    if name == "Read":
        return f"read {f}"
    if name in ("Grep", "Glob"):
        return f"search {str(i.get('pattern', ''))[:60]}"
    if name in ("Agent", "Task"):
        return f"subagent: {str(i.get('description', ''))[:60]}"
    if name in ("WebSearch", "WebFetch"):
        return f"web: {str(i.get('query') or i.get('url') or '')[:60]}"
    return name

path = newest_transcript(src) if os.path.isdir(src) else src
t = {"in": 0, "out": 0, "cache_read": 0, "cache_write": 0}
recent = []
seen = set()
try:
    for line in open(path):
        try:
            e = json.loads(line)
        except Exception:
            continue
        msg = e.get("message") or {}
        # one API response is written as one line per content block, each repeating its usage: count it once
        u = {} if msg.get("id") in seen else (msg.get("usage") or {})
        if msg.get("id"):
            seen.add(msg["id"])
        t["in"] += u.get("input_tokens", 0)
        t["out"] += u.get("output_tokens", 0)
        t["cache_read"] += u.get("cache_read_input_tokens", 0)
        t["cache_write"] += u.get("cache_creation_input_tokens", 0)
        if e.get("type") == "assistant" and isinstance(msg.get("content"), list):
            for c in msg["content"]:
                if isinstance(c, dict) and c.get("type") == "tool_use":
                    recent.append({"t": e.get("timestamp", ""), "a": action(c.get("name", "?"), c.get("input") or {})})
            recent = recent[-20:]
except Exception:
    pass

try:
    prices = json.load(open(dispatch)).get("prices", {})
except Exception:
    prices = {}
p = next((v for k, v in prices.items() if k in model), None)
# shortcut: flat per-MTok prices from dispatch.json (no long-context tiers); an estimate, not your bill
t["cost"] = round(sum(t[k] * p.get(k, 0) for k in ("in", "out", "cache_read", "cache_write")) / 1e6, 4) if p else None
t["now"] = recent[-1]["a"] if recent else ""
t["recent"] = recent
t["transcript"] = path
print(json.dumps(t))
