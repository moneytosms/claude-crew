---
description: Answer or steer a running crew worker by slug (puts a blocked task back in flight).
---

# /crew:send

Send a steering message into a running crew worker.

## Steps

1. Identify the task by slug (check `crew-status` if unsure which slug the user means).
2. Run `crew-send <slug> "<message>"`.
3. Report whether it sent successfully.

## Rules

- Only ever target a slug that appears in `crew-status`'s backlog; never a raw tmux/herdr target string the user might type.
- If the slug isn't found, say so and show the current backlog instead of guessing.
