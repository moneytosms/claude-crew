// Replays the control-room session. The server-rendered panes hold the final state (no-JS and
// reduced-motion visitors see that); this clears them and plays the session back line by line.
type Step =
  | { pane: string; line: number; type?: boolean }
  | { pane: string; html: string }
  | { clear: string; title?: string }
  | { band: string }
  | { toast: boolean }
  | { mood: string; to: "work" | "done" | "stuck" }
  | { wait: number };

const BAND = (s: string) => `⛭ crew · ${s} · crew-board`;
const steps: Step[] = [
  { pane: "main", line: 0, type: true }, { wait: 500 },
  { pane: "main", line: 1 }, { pane: "main", line: 2 }, { pane: "main", line: 3 },
  { band: BAND("3 working (haiku)") }, { wait: 600 },
  { pane: "w1", line: 0 }, { pane: "w2", html: "⏺ Read(.crew-brief.md)" }, { pane: "w3", line: 0 },
  { pane: "w1", line: 1 }, { pane: "w2", html: "⏺ Bash(pytest tests/test_webhook.py) 2 failed" },
  { pane: "w2", html: '<span class="bad">CREW_FAILED: webhook signature test</span>' }, { mood: "w2", to: "stuck" }, { wait: 400 },
  { pane: "main", line: 4 }, { band: BAND("2 working (haiku) · 1 need you · 1 event") }, { wait: 700 },
  { pane: "main", line: 5, type: true }, { pane: "main", line: 6 },
  { clear: "w2", title: "sonnet#2" }, { mood: "w2", to: "work" }, { band: BAND("3 working (haiku, sonnet)") },
  { pane: "w2", line: 0 }, { pane: "w3", line: 1 }, { pane: "w3", line: 2 }, { mood: "w3", to: "stuck" },
  { band: BAND("3 working (haiku, sonnet) · 1 event") },
  { pane: "w1", line: 2 }, { pane: "w2", line: 1 }, { pane: "w1", line: 3 }, { mood: "w1", to: "done" }, { wait: 300 },
  { pane: "main", line: 7 }, { toast: true }, { band: BAND("2 working (haiku, sonnet) · 1 to land · 1 event") }, { wait: 1400 },
  { toast: false }, { pane: "main", line: 8, type: true }, { pane: "w2", line: 2 },
  { pane: "main", line: 9 }, { wait: 500 }, { pane: "main", line: 10 },
  { band: BAND("2 working (haiku, sonnet) · 1 event") },
];

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

export function replay() {
  const room = document.querySelector<HTMLElement>(".room");
  if (!room || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
  const box: HTMLElement = room;
  const panes = new Map<string, { el: HTMLElement; lines: string[] }>();
  room.querySelectorAll<HTMLElement>("[data-pane]").forEach((el) =>
    panes.set(el.dataset.pane!, { el, lines: el.innerHTML.split("\n") }),
  );
  const band = room.querySelector<HTMLElement>("[data-band]")!;
  const toast = room.querySelector<HTMLElement>("[data-toast]")!;
  const title = room.querySelector<HTMLElement>('[data-title="w2"]')!;
  const button = room.querySelector<HTMLButtonElement>("[data-replay]")!;
  const finalBand = band.textContent!;
  let run = 0;

  const add = (el: HTMLElement, html: string) => {
    el.innerHTML += (el.innerHTML ? "\n" : "") + html;
  };

  async function play() {
    const me = ++run;
    button.hidden = true;
    panes.forEach((p) => (p.el.innerHTML = ""));
    title.textContent = "haiku#1";
    band.textContent = BAND("idle");
    toast.classList.remove("is-on");
    box.querySelectorAll<SVGElement>("[data-crew]").forEach((c) => (c.dataset.mood = "work"));
    for (const s of steps) {
      if (me !== run) return;
      if ("wait" in s) await sleep(s.wait);
      else if ("band" in s) band.textContent = s.band;
      else if ("toast" in s) toast.classList.toggle("is-on", s.toast);
      else if ("mood" in s) { const c = box.querySelector<SVGElement>(`[data-crew="${s.mood}"]`); if (c) c.dataset.mood = s.to; }
      else if ("clear" in s) { panes.get(s.clear)!.el.innerHTML = ""; if (s.title) title.textContent = s.title; }
      else if ("html" in s) { add(panes.get(s.pane)!.el, s.html); await sleep(420); }
      else {
        const p = panes.get(s.pane)!;
        const html = p.lines[s.line];
        if (s.type) {
          const text = html.replace(/<[^>]+>/g, "");
          add(p.el, '<span class="u caret"></span>');
          const span = p.el.lastElementChild as HTMLElement;
          for (let i = 1; i <= text.length; i++) {
            if (me !== run) return;
            span.textContent = text.slice(0, i);
            await sleep(38);
          }
          span.classList.remove("caret");
          await sleep(250);
        } else {
          add(p.el, html);
          await sleep(420);
        }
      }
    }
    band.textContent = finalBand;
    button.hidden = false;
  }

  button.addEventListener("click", play);
  // start when the room is on screen, once
  new IntersectionObserver((entries, obs) => {
    if (entries.some((e) => e.isIntersecting)) { obs.disconnect(); play(); }
  }, { threshold: 0.3 }).observe(room);
}

// The prompt at the bottom: a section name jumps there; anything else searches the guide.
export function prompt() {
  const form = document.querySelector<HTMLFormElement>("[data-prompt]");
  const map = JSON.parse(document.getElementById("commands")?.textContent || "{}") as Record<string, string>;
  form?.addEventListener("submit", (e) => {
    const v = (form.elements.namedItem("q") as HTMLInputElement).value.trim().toLowerCase();
    const to = map[v];
    if (!to) return; // falls through to guide/?q=
    e.preventDefault();
    if (to.startsWith("#")) document.querySelector(to)?.scrollIntoView({ behavior: "smooth" });
    else location.href = to;
  });
}

export function copy() {
  document.querySelectorAll<HTMLButtonElement>("[data-copy]").forEach((b) =>
    b.addEventListener("click", async () => {
      try { await navigator.clipboard.writeText(b.dataset.copy!); b.textContent = "copied"; }
      catch { b.textContent = "select + copy"; }
      setTimeout(() => (b.textContent = "copy"), 1600);
    }),
  );
}
