#!/usr/bin/env bash
# dispatch.sh: pick model + effort for a ticket from dispatch.json (haiku first, escalate on evidence).
# Project override: <project>/.crew/dispatch.json, else the plugin's templates/dispatch.json.
# A rule matches when every key it sets (size, label) equals the ticket's; first match wins.

crew_dispatch_file() {
  local p; p="$(dirname "$CREW_STATE_DIR")/dispatch.json"
  [ -f "$p" ] && printf '%s' "$p" || printf '%s' "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/templates/dispatch.json"
}

# crew_dispatch <size> <label> -> "model effort"
crew_dispatch() {
  jq -r --arg size "${1:-}" --arg label "${2:-}" '
    (first(.rules[]? | select((.size == null or .size == $size) and (.label == null or .label == $label))) // {}) as $r
    | "\($r.model // .default.model) \($r.effort // .default.effort)"' "$(crew_dispatch_file)"
}

# crew_dispatch_next <model> -> next model up the ladder, or nothing at the top
crew_dispatch_next() {
  jq -r --arg m "$1" '.ladder as $l | ($l | index($m)) as $i | if $i == null then $l[0] else ($l[$i + 1] // empty) end' "$(crew_dispatch_file)"
}

crew_dispatch_get() {  # crew_dispatch_get <key> <fallback>
  jq -r --arg k "$1" --arg f "$2" '.[$k] // $f' "$(crew_dispatch_file)"
}
