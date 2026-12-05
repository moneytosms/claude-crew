#!/usr/bin/env bash
# overlap.sh: which open crew branches touch the same files, and whether merging them would conflict.
# Sourced after state.sh and worktree.sh.

# crew_overlaps [slug] -> lines "slugA<TAB>slugB<TAB>file,file<TAB>conflict|overlap" (only pairs with slug, if given)
crew_overlaps() {
  local only=${1:-} root base tmp
  root=$(crew_repo_root) || return 1
  base=$(git -C "$root" rev-parse HEAD) || return 1
  tmp=$(mktemp -d)
  crew_backlog_list | jq -r '.[] | select(.status | IN("in-flight","review","blocked","failed")) | "\(.slug)\t\(.branch)\t\(.worktree_path)"' |
  while IFS=$'\t' read -r slug branch wt; do
    git -C "$root" rev-parse -q --verify "$branch" >/dev/null || continue
    { git -C "$root" diff --name-only "$base...$branch"; [ -d "$wt" ] && git -C "$wt" diff --name-only HEAD; } 2>/dev/null | sort -u >"$tmp/$slug"
    printf '%s\t%s\n' "$slug" "$branch" >>"$tmp/.list"
  done
  local a ba b bb shared kind
  [ -f "$tmp/.list" ] && while IFS=$'\t' read -r a ba; do
    while IFS=$'\t' read -r b bb; do
      [[ "$a" < "$b" ]] || continue
      [ -z "$only" ] || [ "$only" = "$a" ] || [ "$only" = "$b" ] || continue
      shared=$(comm -12 "$tmp/$a" "$tmp/$b" | paste -sd, -)
      [ -n "$shared" ] || continue
      git -C "$root" merge-tree --write-tree --quiet "$ba" "$bb" >/dev/null 2>&1 && kind=overlap || kind=conflict
      printf '%s\t%s\t%s\t%s\n' "$a" "$b" "$shared" "$kind"
    done <"$tmp/.list"
  done <"$tmp/.list"
  find "$tmp" -type f -delete; rmdir "$tmp"
  return 0
}
