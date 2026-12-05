## Checkpoint 2026-12-05 19:50
Status: done
In progress: nothing. Completed: crew 0.3.0 additions (live cost cards via lib/usage.py, lib/overlap.sh overlap/conflict check, CI gate in crew-land, budget_usd stop in crew-watch; tests/test-overlap.sh), control-room site in site/ (Claude palette, Crew.astro pixel avatars, room.ts replay), docs/usage.md, board "claude" theme, README hero. Pushed to main (bc6f82a); Pages live at https://moneytosms.github.io/claude-crew/; repo description/homepage/topics updated.
Next step: none required. Optional: upload site/public/og.png as the social preview in GitHub Settings; delete the old Vercel project claude-crew-one.vercel.app.
Blockers: none
Context notes: Lighthouse not run (no Chrome on this Mac). Linux/WSL/Windows still untested. Site checks: cd site && npx astro check && npm run build && npm run verify; preview on 127.0.0.1:4321 then npm test. Crew checks: for t in tests/*.sh; do bash "$t"; done; claude plugin validate .; claude plugin test .
