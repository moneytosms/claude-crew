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

for task in reversed(tasks):
    t = ticket_of(task)
    if t and task["status"] in OPEN:
        claimed.add(t["id"])
    title = t["title"] if t else task.get("task", task["slug"])[:90]
    sub = f'{task["slug"]} · {task.get("model", "?")}#{task.get("attempt", 1)} · {task.get("target", "")}'
    ev = events.get(task["id"])
    live = load(f"{state}/tasks/{task['id']}/live.json", {})
    if live.get("cost") is not None:
        sub += " · " + money(live["cost"])
    meta = (ev or {}).get("reason", "") or live.get("line", "") or age(task.get("updated_at", ""))
    ov = "".join(f" · {'CONFLICTS' if kind == 'conflict' else 'overlaps'} with {other}: {files[:80]}"
                 for other, files, kind in overlaps.get(task["slug"], []))
    meta += ov
    href = t["url"] if t else ""
    s = task["status"]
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
spent = sum(l.get("cost_usd") or 0 for l in runs) + sum(
    load(f"{state}/tasks/{t['id']}/live.json", {}).get("cost") or 0 for t in tasks if t["status"] == "in-flight")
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

print(f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta http-equiv="refresh" content="10">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>crew · {E(os.path.basename(root))}</title>
<style>
:root,[data-theme=workshop]{{--bg:#F4F1EA;--panel:#FFFDF8;--ink:#1F1D1A;--mute:#8A847A;--line:#E2DCCF;--acc:#E4572E;--ok:#2E7D5B;--run:#1F6F8B}}
[data-theme=terminal]{{--bg:#111412;--panel:#1A1F1C;--ink:#D8E0DA;--mute:#7C8A80;--line:#2A322D;--acc:#FF6B5A;--ok:#5BD08A;--run:#4FB3C8}}
[data-theme=claude]{{--bg:#141413;--panel:#1C1C1A;--ink:#FAF9F5;--mute:#B0AEA5;--line:#2F2E2A;--acc:#D97757;--ok:#788C5D;--run:#6A9BCC}}
[data-theme=concrete]{{--bg:#E6E7E3;--panel:#F5F5F2;--ink:#22262A;--mute:#6E747A;--line:#CDD0CA;--acc:#D1495B;--ok:#0F8B8D;--run:#3D5A80}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--bg);color:var(--ink);font:13px/1.45 "JetBrains Mono",ui-monospace,SFMono-Regular,Menlo,Consolas,monospace}}
header{{display:flex;flex-wrap:wrap;gap:12px 24px;align-items:baseline;padding:18px 24px;border-bottom:1px solid var(--line)}}
h1{{margin:0;font-size:18px;letter-spacing:.02em}}h1 b{{color:var(--acc)}}.roster{{font-weight:600}}.dim{{color:var(--mute)}}
.themes{{margin-left:auto}}.themes button{{background:none;border:1px solid var(--line);color:var(--ink);border-radius:6px;padding:2px 8px;cursor:pointer;font:inherit;font-size:12px}}
main{{display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:12px;padding:16px 24px}}
.col h2{{margin:0;font-size:13px;text-transform:uppercase;letter-spacing:.08em}}.col h2 span{{color:var(--mute);font-weight:400}}.hint{{margin:2px 0 10px;color:var(--mute);font-size:12px}}
ul{{list-style:none;margin:0;padding:0;display:grid;gap:8px}}.card{{background:var(--panel);border:1px solid var(--line);border-left:3px solid var(--line);border-radius:6px;padding:8px 10px}}
.card a{{color:inherit;text-decoration:none}}.card a:hover{{text-decoration:underline}}.t{{font-weight:600}}
.sub,.meta{{font-size:12px;color:var(--mute);overflow-wrap:anywhere}}
.ready{{border-left-color:var(--ok)}}.run{{border-left-color:var(--run)}}.you{{border-left-color:var(--acc)}}.you .meta{{color:var(--acc)}}.rev{{border-left-color:var(--ok)}}.done{{opacity:.6}}
.empty{{color:var(--mute);font-size:12px}}footer{{padding:0 24px 18px;color:var(--mute);font-size:12px}}
</style></head><body>
<header><h1><b>⛭</b> crew · {E(os.path.basename(root))}</h1><span class="roster">{E(roster)}</span><span class="dim">{E(stats)}</span>
<span class="themes"><button data-t="workshop">workshop</button> <button data-t="claude">claude</button> <button data-t="terminal">terminal</button> <button data-t="concrete">concrete</button></span></header>
<main>{body}</main>
<footer>{E(src)} · updated {time.strftime("%H:%M:%S")} · refreshes every 10s · the orchestrator is the only writer</footer>
<script>
const d=document.documentElement,k="crew-theme",s=localStorage.getItem(k)||(matchMedia("(prefers-color-scheme: dark)").matches?"claude":"workshop");
d.dataset.theme=s;document.querySelectorAll(".themes button").forEach(b=>b.onclick=()=>{{d.dataset.theme=b.dataset.t;localStorage.setItem(k,b.dataset.t)}});
</script></body></html>""")
