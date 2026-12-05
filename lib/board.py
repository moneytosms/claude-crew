#!/usr/bin/env python3
"""board.py: render <project>/.crew/board.html from the issue tracker + crew state. Called by bin/crew-board."""
import calendar, glob, html, json, os, re, subprocess, sys, time

root, state, tracker = sys.argv[1], sys.argv[2], sys.argv[3]
E = html.escape

def load(path, default):
    try:
        with open(path) as f:
            return json.load(f)
    except Exception:
        return default

tasks = load(f"{state}/backlog.json", [])
log = []
try:
    log = [json.loads(l) for l in open(f"{state}/log.jsonl") if l.strip()]
except Exception:
    pass
events = {}
for p in glob.glob(f"{state}/wake-queue/*.json"):
    e = load(p, {})
    events[e.get("task_id")] = e

overlaps = {}
try:
    for l in open(f"{state}/overlaps.tsv"):
        a, b, files, kind = l.rstrip("\n").split("\t")
        overlaps.setdefault(a, []).append((b, files, kind))
        overlaps.setdefault(b, []).append((a, files, kind))
except Exception:
    pass

def ci_of(task):
    """PR check summary for a direct-pr task in review; cached 120s per task."""
    if task.get("delivery_mode") != "direct-pr":
        return ""
    cache = f"{state}/tasks/{task['id']}/ci.json"
    if not os.path.exists(cache) or time.time() - os.path.getmtime(cache) > 120:
        try:
            r = subprocess.run(["gh", "pr", "checks", task["branch"], "--json", "bucket"], cwd=root,
                               capture_output=True, text=True, timeout=20)
            os.makedirs(os.path.dirname(cache), exist_ok=True)
            with open(cache, "w") as f:
                f.write(r.stdout if r.stdout.strip().startswith("[") else "[]")
        except Exception:
            return ""
    b = {c.get("bucket") for c in load(cache, [])}
    return "CI failing" if "fail" in b else "CI running" if "pending" in b else "CI green" if b else ""

def money(c):
    return f"${c:.2f}" if isinstance(c, (int, float)) else ""

STYLE = """
:root,[data-theme=workshop]{--bg:#F4F1EA;--panel:#FFFDF8;--ink:#1F1D1A;--mute:#8A847A;--line:#E2DCCF;--acc:#E4572E;--ok:#2E7D5B;--run:#1F6F8B}
[data-theme=terminal]{--bg:#111412;--panel:#1A1F1C;--ink:#D8E0DA;--mute:#7C8A80;--line:#2A322D;--acc:#FF6B5A;--ok:#5BD08A;--run:#4FB3C8}
[data-theme=claude]{--bg:#141413;--panel:#1C1C1A;--ink:#FAF9F5;--mute:#B0AEA5;--line:#2F2E2A;--acc:#D97757;--ok:#788C5D;--run:#6A9BCC}
[data-theme=concrete]{--bg:#E6E7E3;--panel:#F5F5F2;--ink:#22262A;--mute:#6E747A;--line:#CDD0CA;--acc:#D1495B;--ok:#0F8B8D;--run:#3D5A80}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:13px/1.45 "JetBrains Mono",ui-monospace,SFMono-Regular,Menlo,Consolas,monospace}
header{display:flex;flex-wrap:wrap;gap:12px 24px;align-items:baseline;padding:18px 24px;border-bottom:1px solid var(--line)}
h1{margin:0;font-size:18px;letter-spacing:.02em}h1 b{color:var(--acc)}.roster{font-weight:600}.dim{color:var(--mute)}
.themes{margin-left:auto}.themes button{background:none;border:1px solid var(--line);color:var(--ink);border-radius:6px;padding:2px 8px;cursor:pointer;font:inherit;font-size:12px}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;padding:16px 24px}
.col h2{margin:0;font-size:13px;text-transform:uppercase;letter-spacing:.08em}.col h2 span{color:var(--mute);font-weight:400}.hint{margin:2px 0 10px;color:var(--mute);font-size:12px}
ul{list-style:none;margin:0;padding:0;display:grid;gap:8px}.card{background:var(--panel);border:1px solid var(--line);border-left:3px solid var(--line);border-radius:6px;padding:8px 10px}
.card a{color:inherit;text-decoration:none}.card a:hover{text-decoration:underline}.t{font-weight:600}
.sub,.meta{font-size:12px;color:var(--mute);overflow-wrap:anywhere}
.ready{border-left-color:var(--ok)}.run{border-left-color:var(--run)}.you{border-left-color:var(--acc)}.you .meta{color:var(--acc)}.rev{border-left-color:var(--ok)}.done{opacity:.6}
.empty{color:var(--mute);font-size:12px}footer{padding:0 24px 18px;color:var(--mute);font-size:12px}
.page{grid-template-columns:repeat(auto-fit,minmax(320px,1fr))}.page h2{margin:14px 0 6px}.page h2:first-child{margin-top:0}
.page section{background:var(--panel);border:1px solid var(--line);border-radius:6px;padding:12px 14px}
pre{margin:0;white-space:pre-wrap;overflow-wrap:anywhere;font:inherit;font-size:12px}.list,.todo{gap:4px}.todo .ok{color:var(--ok)}
h1 a{color:inherit;text-decoration:none}
"""
SCRIPT = """
const d=document.documentElement,k="crew-theme",s=localStorage.getItem(k)||(matchMedia("(prefers-color-scheme: dark)").matches?"claude":"workshop");
d.dataset.theme=s;document.querySelectorAll(".themes button").forEach(b=>b.onclick=()=>{d.dataset.theme=b.dataset.t;localStorage.setItem(k,b.dataset.t)});
"""

def page(title, body, refresh=10):
    return (f'<!doctype html><html lang="en"><head><meta charset="utf-8"><meta http-equiv="refresh" content="{refresh}">'
            f'<meta name="viewport" content="width=device-width,initial-scale=1"><title>{E(title)}</title><style>{STYLE}</style></head>'
            f'<body>{body}<script>{SCRIPT}</script></body></html>')

# ---- tickets: {id, ref, title, status, blocked_by, done, url}
def local_tickets():
    out = []
    for p in sorted(glob.glob(f"{root}/.scratch/*/issues/*.md")):
        text = open(p, errors="replace").read()
        head = text[:2000]
        m = re.search(r"^Status:\s*(.+)$", head, re.M | re.I)
        status = (m.group(1).strip().lower() if m else "open")
        b = re.search(r"^Blocked by:\s*(.+)$", head, re.M | re.I)
        t = re.search(r"^#\s+(.+)$", text, re.M)
        stem = os.path.basename(p)[:-3]
        out.append({"id": stem, "feature": os.path.basename(os.path.dirname(os.path.dirname(p))),
                    "ref": os.path.relpath(p, root), "title": t.group(1).strip() if t else stem, "status": status,
                    "blocked_by": [x for x in re.findall(r"\d+", b.group(1))] if b and not re.search(r"none", b.group(1), re.I) else [],
                    "url": "file://" + p})
    # a blocker is open until its file in the same feature is resolved/done/closed
    closed = {(t["feature"], t["id"].split("-")[0]) for t in out if t["status"] in ("resolved", "done", "closed", "wontfix")}
    for t in out:
        t["done"] = t["status"] in ("resolved", "done", "closed", "wontfix")
        t["waiting"] = [n for n in t["blocked_by"] if (t["feature"], n.zfill(2)) not in closed]
        t["match"] = [t["id"], t["ref"]]
    return out

def github_tickets():
    cache = f"{state}/issues.json"
    # shortcut: 120s cache so the 30s watcher does not hammer gh; delete issues.json to force a refresh
    if not os.path.exists(cache) or time.time() - os.path.getmtime(cache) > 120:
        try:
            raw = subprocess.run(["gh", "issue", "list", "--state", "all", "--limit", "100", "--json",
                                  "number,title,state,labels,url"], cwd=root, capture_output=True, text=True, timeout=20)
            if raw.returncode == 0:
                with open(cache, "w") as f:
                    f.write(raw.stdout)
        except Exception:
            pass
    out = []
    for i in load(cache, []):
        labels = [l["name"] for l in i.get("labels", [])]
        status = "closed" if i["state"] == "CLOSED" else next((l for l in labels if l.startswith(("ready-for", "needs-"))), "open")
        out.append({"id": f"#{i['number']}", "ref": f"#{i['number']}", "title": i["title"], "status": status,
                    "done": i["state"] == "CLOSED", "waiting": [], "url": i["url"],
                    "match": [f"#{i['number']}", f"/issues/{i['number']}"]})
    return out

tickets = local_tickets() if tracker == "local" else github_tickets() if tracker == "github" else []

def ticket_of(task):
    text = task.get("task", "") + " " + task.get("slug", "")
    for t in tickets:
        for m in t["match"]:
            if re.search(re.escape(m) + r"(?![\w/])", text):
                return t
    return None

OPEN = ("in-flight", "blocked", "failed", "review")
claimed = set()
cols = {k: [] for k in ("backlog", "ready", "running", "you", "review", "done")}
now = time.time()

def age(ts):
    try:
        sec = now - calendar.timegm(time.strptime(ts, "%Y-%m-%dT%H:%M:%SZ"))
        return f"{int(sec // 3600)}h" if sec >= 3600 else f"{max(int(sec // 60), 0)}m"
    except Exception:
        return ""

def card(title, sub="", meta="", href="", cls=""):
    t = f'<a href="{E(href)}">{E(title)}</a>' if href else E(title)
    return (f'<li class="card {cls}"><div class="t">{t}</div>'
            + (f'<div class="sub">{E(sub)}</div>' if sub else "") + (f'<div class="meta">{E(meta)}</div>' if meta else "") + "</li>")

def hm(ts):
    """ISO UTC timestamp -> local HH:MM."""
    try:
        return time.strftime("%H:%M", time.localtime(calendar.timegm(time.strptime(ts[:19], "%Y-%m-%dT%H:%M:%S"))))
    except Exception:
        return ""

def git(wt, *args):
    try:
        return subprocess.run(["git", "-C", wt, *args], capture_output=True, text=True, timeout=10).stdout.strip()
    except Exception:
        return ""

def event_line(l):
    e = l.get("event")
    if l.get("outcome"):
        return f'{l["outcome"]}{": " + l["reason"] if l.get("reason") else ""} ({l.get("model", "?")}#{l.get("attempt", 1)}' + (
            f', {money(l["cost_usd"])})' if isinstance(l.get("cost_usd"), (int, float)) else ")")
    if e == "start":
        return f'started on {l.get("model", "?")}'
    if e == "escalate":
        return f'escalated {l.get("from", "?")} → {l.get("to", "?")}'
    if e == "wake":
        return f'{l.get("class", "")}: {l.get("reason", "")}'
    if e == "ask":
        return f'asked: {l.get("q", "")}'
    if e in ("landed", "abandoned"):
        return e + (f' {l["ref"]}' if l.get("ref") else "")
    return e or ""

PAGES = os.path.join(root, ".crew", "task")
os.makedirs(PAGES, exist_ok=True)

def task_page(task, t, live):
    """One page per crew task: now, todo, recent actions, changes, timeline, and the commands to act on it."""
    wt, slug = task.get("worktree_path", ""), task["slug"]
    todo = ""
    try:
        todo = open(os.path.join(wt, ".crew-todo.md")).read()
    except Exception:
        pass
    marks = re.findall(r"^\s*- \[([ xX])\]\s*(.+)$", todo, re.M)
    items = "".join(f'<li class="{"ok" if m.lower() == "x" else ""}">{"☑" if m.lower() == "x" else "☐"} {E(txt)}</li>' for m, txt in marks)
    # the checklist file is current even after the watcher stops updating live.json
    done = f'{sum(m.lower() == "x" for m, _ in marks)}/{len(marks)}' if marks else live.get("todo")
    recent = "".join(f'<li><span class="dim">{E(hm(r.get("t", "")))}</span> {E(r.get("a", ""))}</li>' for r in reversed(live.get("recent", [])))
    changes = ""
    if os.path.isdir(wt):
        start = ""
        try:
            start = open(f"{state}/tasks/{task['id']}/.last_commit").read().strip()
        except Exception:
            pass
        stat = git(wt, "diff", "--stat", f"{start}..HEAD") if start else ""
        dirty = git(wt, "status", "--short", "--untracked-files=normal")
        commits = git(wt, "log", "--oneline", f"{start}..HEAD") if start else ""
        changes = (f"<h2>Commits</h2><pre>{E(commits or 'none yet')}</pre><h2>Changed files</h2><pre>{E(stat or 'none committed yet')}</pre>"
                   + (f"<h2>Uncommitted</h2><pre>{E(dirty)}</pre>" if dirty else ""))
    timeline = "".join(f'<li><span class="dim">{E(hm(l.get("t", "")))}</span> {E(event_line(l))}</li>'
                       for l in log if l.get("id") == task["id"])
    ticket = f'<a href="{E(t["url"])}">{E(t["ref"])}</a>' if t else E(task.get("task", "")[:200])
    head = " · ".join(x for x in (task["status"], f'{task.get("model", "?")}#{task.get("attempt", 1)}', money(live.get("cost")),
                                  f'todo {done}' if done else "") if x)
    acts = (f'<pre>crew-ask {E(slug)} "what are you stuck on?"   # cheap question, does not interrupt it\n'
            f'crew-send {E(slug)} "&lt;message&gt;"              # tell the worker something\n'
            + (f'/crew:land {E(slug)}\n' if task["status"] == "review" else f'crew-run --escalate {E(slug)} "&lt;why&gt;"\n')
            + f'brief: {E(task.get("brief", ""))}</pre>')
    body = (f'<header><h1><a href="../board.html">⛭ crew</a> / {E(slug)}</h1><span class="roster">{E(head)}</span></header><main class="page">'
            f'<section><h2>Ticket</h2><p>{ticket}</p><h2>Now</h2><p>{E(live.get("now") or live.get("line") or "-")}</p>'
            f'<h2>Todo</h2>' + (f'<ul class="todo">{items}</ul>' if items else '<p class="dim">no .crew-todo.md yet</p>')
            + f'<h2>Act</h2>{acts}</section>'
            f'<section><h2>Recent actions</h2><ul class="list">{recent or "<li class=dim>none yet</li>"}</ul>{changes}</section>'
            f'<section><h2>Timeline</h2><ul class="list">{timeline or "<li class=dim>none yet</li>"}</ul></section></main>')
    with open(os.path.join(PAGES, f"{slug}.html.tmp"), "w") as f:
        f.write(page(f"crew · {slug}", body))
    os.replace(os.path.join(PAGES, f"{slug}.html.tmp"), os.path.join(PAGES, f"{slug}.html"))
    return f"task/{slug}.html"

for task in reversed(tasks):
    t = ticket_of(task)
    if t and task["status"] in OPEN:
        claimed.add(t["id"])
    title = t["title"] if t else task.get("task", task["slug"])[:90]
    sub = f'{task["slug"]} · {task.get("model", "?")}#{task.get("attempt", 1)} · {task.get("target", "")}'
    ev = events.get(task["id"])
    live = load(f"{state}/tasks/{task['id']}/live.json", {})
    if live.get("todo"):
        sub += " · todo " + live["todo"]
    if live.get("cost") is not None:
        sub += " · " + money(live["cost"])
    meta = (ev or {}).get("reason", "") or live.get("now", "") or live.get("line", "") or age(task.get("updated_at", ""))
    ov = "".join(f" · {'CONFLICTS' if kind == 'conflict' else 'overlaps'} with {other}: {files[:80]}"
                 for other, files, kind in overlaps.get(task["slug"], []))
    meta += ov
    s = task["status"]
    href = task_page(task, t, live) if s in OPEN or (s == "landed" and len(cols["done"]) < 12) else (t["url"] if t else "")
    if s == "in-flight" and not (ev and ev.get("class") in ("signal", "stale")):
        cols["running"].append(card(title, sub, meta, href, "run"))
    elif s in ("in-flight", "blocked", "failed"):
        cols["you"].append(card(title, sub, meta or s, href, "you"))
    elif s == "review":
        ci = ci_of(task)
        cols["review"].append(card(title, sub, " · ".join(x for x in (ci, "ready to land: /crew:land " + task["slug"]) if x) + ov, href,
                                   "rev you" if ci == "CI failing" else "rev"))
    elif s == "landed" and len(cols["done"]) < 12:
        cols["done"].append(card(title, sub, "landed " + age(task.get("updated_at", "")) + " ago", href, "done"))

for t in tickets:
    if t["id"] in claimed:
        continue
    if t["done"]:
        if len(cols["done"]) < 20:
            cols["done"].append(card(t["title"], t["ref"], t["status"], t["url"], "done"))
    elif t["waiting"]:
        cols["backlog"].append(card(t["title"], t["ref"], "blocked by " + ", ".join(t["waiting"]), t["url"]))
    elif t["status"] in ("needs-triage", "needs-info", "ready-for-human", "claimed"):
        cols["backlog"].append(card(t["title"], t["ref"], t["status"], t["url"]))
    else:
        cols["ready"].append(card(t["title"], t["ref"], t["status"], t["url"], "ready"))

# ---- header numbers
runs = [l for l in log if l.get("outcome")]
by_model = {}
for l in runs:
    m = by_model.setdefault(l.get("model", "?"), [0, 0])
    m[0] += 1
    m[1] += l["outcome"] == "DONE"
stats = " · ".join(f"{m} {d}/{n} done" for m, (n, d) in sorted(by_model.items())) or "no finished runs yet"
# cost_usd is the session's running total at each outcome: keep the last per attempt, the live one for running attempts
per_attempt = {(l.get("id"), l.get("attempt", 1)): l.get("cost_usd") or 0 for l in runs}
for t in tasks:
    if t["status"] == "in-flight":
        live_cost = load(f"{state}/tasks/{t['id']}/live.json", {}).get("cost")
        if live_cost is not None:
            per_attempt[(t["id"], t.get("attempt", 1))] = live_cost
spent = sum(per_attempt.values())
if spent:
    stats += f" · ≈{money(spent)} API-equiv"
roster = " · ".join(x for x in [
    f"{len(cols['running'])} working" if cols["running"] else "",
    f"{len(cols['you'])} need you" if cols["you"] else "",
    f"{len(cols['review'])} to land" if cols["review"] else "",
    f"{len(cols['ready'])} ready" if cols["ready"] else ""] if x) or "idle"

NAMES = [("backlog", "Backlog", "triage, blocked, or for a human"), ("ready", "Ready", "unblocked, no worker yet"),
         ("running", "Running", "worker on it"), ("you", "Needs you", "blocked, failed, prompt, stall"),
         ("review", "Review", "done, waiting to land"), ("done", "Done", "landed or closed")]
body = "".join(f'<section class="col {k}"><h2>{n} <span>{len(cols[k])}</span></h2><p class="hint">{h}</p><ul>'
               + ("".join(cols[k]) or '<li class="empty">none</li>') + "</ul></section>" for k, n, h in NAMES)
src = {"local": ".scratch/ tickets", "github": "GitHub issues", "none": "no tracker found (crew tasks only)"}[tracker]

print(page(f"crew · {os.path.basename(root)}",
           f'<header><h1><b>⛭</b> crew · {E(os.path.basename(root))}</h1><span class="roster">{E(roster)}</span><span class="dim">{E(stats)}</span>'
           '<span class="themes"><button data-t="workshop">workshop</button> <button data-t="claude">claude</button> '
           '<button data-t="terminal">terminal</button> <button data-t="concrete">concrete</button></span></header>'
           f'<main>{body}</main><footer>{E(src)} · updated {time.strftime("%H:%M:%S")} · refreshes every 10s · '
           'click a worker for its page · the orchestrator is the only writer</footer>'))
