## Checkpoint 2026-12-05 20:36
Status: done
In progress: none. Branch feat/watcher-visibility pushed (d4170f5): band worker rows, crew-ask + /crew:ask, task pages, desktop alerts, batched events, crew-status TODO/NOW, lean worker launch (worker_setup), jq hooks, v0.4.0.
Next step: open PR for feat/watcher-visibility, then try a real worker with /reload-plugins to see band rows + crew-ask end to end.
Blockers: none
Context notes: marketplace error fix not applied (needs user OK to edit ~/claude-config/settings.json:160). Lean mode drops user allowlist/plugins for workers; "worker_setup": "full" reverts. Skipped: per-event wake filenames, transcript parse caching, crew-ask via offload targets.
