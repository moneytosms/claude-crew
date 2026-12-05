---
description: Open the local task board (tickets + workers, refreshes itself) in the browser.
---

# /crew:board

1. Run `crew-board --open`. It reads the tracker (`.scratch/` tickets or GitHub issues per `docs/agents/issue-tracker.md`), joins crew workers, writes `.crew/board.html` and opens it.
2. Say which columns have cards, in one line (for example: 2 ready, 1 running, 1 needs you).
3. If **Needs you** has cards, name each and its next action (`crew-send`, open its Herdr tab, or `crew-run --escalate`).

The board is a view. Tickets change only through the tracker skills (`/to-tickets`, `/triage`); you, the orchestrator, are the only writer.
