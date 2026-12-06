#!/usr/bin/env bash
# git-guard.sh — PreToolUse hook (Bash matcher)
# Explains *why* a destructive git/fs command is blocked and what to do instead,
# rather than relying on settings.json's deny list (silent, no reason surfaced).
# Exit 2 → blocks the tool call; Claude sees stderr as the reason.
# Exit 0 → passes through.
#
# stdin JSON: { "tool_name": "Bash", "tool_input": { "command": "..." }, ... }

set -uo pipefail

INPUT=$(cat)

CMD=$(jq -r '.tool_input.command // ""' <<<"$INPUT" 2>/dev/null) || CMD=""

[[ -z "$CMD" ]] && exit 0
RAW=$CMD

# Working dir for the dry-run report: `git -C <dir>`, a leading `cd <dir> &&`, else the hook's cwd.
DIR=$(jq -r '.cwd // ""' <<<"$INPUT" 2>/dev/null)
if [[ $RAW =~ git[[:space:]]+-C[[:space:]]+([^[:space:]\;\&\|]+) ]]; then DIR=${BASH_REMATCH[1]}
elif [[ $RAW =~ ^[[:space:]]*cd[[:space:]]+([^[:space:]\;\&\|]+)[[:space:]]*\&\& ]]; then DIR=${BASH_REMATCH[1]}
fi
DIR=${DIR/#\~/$HOME}; DIR=${DIR//\"/}; DIR=${DIR//\'/}
[[ -d $DIR ]] || DIR=$PWD

# Blast radius (from Anthropic's blast-radius mod): a read-only dry run of what the
# command would destroy, so the block says what was at stake, not just "no".
REPORT=""
say() { REPORT+="$1"$'\n'; }
list() { head -n 8 | sed 's/^/    /'; }
# stock macOS has no timeout(1)
command -v timeout >/dev/null || timeout() { perl -e 'alarm shift; exec @ARGV' "$@"; }
g() { timeout 3 git -C "$DIR" "$@" 2>/dev/null; }

# Strip quoted string literals (commit messages, echo text, etc.) so prose
# mentioning a dangerous pattern isn't mistaken for an actual invocation.
# First drop git's global -C <dir> / -c <k=v> so `git -C wt push -f` reads as `git push -f`.
CMD=$(printf '%s' "$CMD" | sed -E "s/git( +-[Cc] +(\"[^\"]*\"|'[^']*'|[^ ;&|'\"]+))+/git/g; s/'[^']*'//g; s/\"[^\"]*\"//g")

[[ -z "$CMD" ]] && exit 0

block() {
  echo "git-guard: blocked — $1" >&2
  [[ -n $REPORT ]] && printf 'blast radius (dry run in %s):\n%s' "$DIR" "$REPORT" >&2
  echo "next: $2" >&2
  echo "Do not retry or work around this; tell the user what it would hit and let them run it." >&2
  exit 2
}

if echo "$CMD" | grep -qE '(^|[; ])git push[^|;&]*(--force([^-]|$)|-f\b)'; then
  ARGS=$(printf '%s' "$CMD" | grep -oE 'git push[^|;&]*' | head -1 | tr ' ' '\n' | grep -vE '^(git|push|-.*)$' || true)
  REMOTE=$(sed -n 1p <<<"$ARGS"); BRANCH=$(sed -n 2p <<<"$ARGS")
  REMOTE=${REMOTE:-origin}; BRANCH=${BRANCH:-$(g branch --show-current)}; BRANCH=${BRANCH##*:}
  LOST=$(g log --oneline "HEAD..$REMOTE/$BRANCH")
  if [[ -n $LOST ]]; then
    say "  drops $(wc -l <<<"$LOST") commit(s) on $REMOTE/$BRANCH that HEAD lacks (as of last fetch):"
    say "$(list <<<"$LOST")"
  else
    say "  $REMOTE/$BRANCH has no commits missing from HEAD (as of last fetch)"
  fi
  block "force-push rewrites remote history, can wipe teammates' work" \
        "use 'git push --force-with-lease' after confirming with the user, or resolve via merge/rebase"
fi

if echo "$CMD" | grep -qE '(^|[; ])git reset[^|;&]*--hard'; then
  DIRTY=$(g status --porcelain --untracked-files=no)
  if [[ -n $DIRTY ]]; then
    say "  discards changes in $(wc -l <<<"$DIRTY") tracked file(s), $(g diff HEAD --shortstat | sed 's/^ *//'):"
    say "$(list <<<"$DIRTY")"
  else
    say "  no uncommitted tracked changes would be lost"
  fi
  block "reset --hard discards uncommitted changes with no recovery path" \
        "run 'git status' first; stash ('git stash -u') if anything should be kept"
fi

if echo "$CMD" | grep -qE '(^|[; ])git clean[^|;&]*-[a-zA-Z]*[fx]'; then
  FLAGS=$(printf '%s' "$CMD" | grep -oE 'git clean[^|;&]*' | grep -oE ' -[a-zA-Z]+' | tr -d ' -' | tr -d 'fn')
  GONE=$(g clean -n ${FLAGS:+-$FLAGS})
  if [[ -n $GONE ]]; then
    say "  deletes $(wc -l <<<"$GONE") untracked path(s):"
    say "$(sed 's/^Would remove //' <<<"$GONE" | list)"
  else
    say "  nothing untracked would be removed"
  fi
  block "git clean -f/-x permanently deletes untracked files" \
        "run 'git clean -n' first to preview what would be removed"
fi

# Recursive force delete. Read the flags of a real `rm` invocation rather than
# grepping the whole line: a path such as lib/statusline-fixtures used to look
# like an -f..r flag and trip this rule. `git rm` is neutralised first, since it
# is recoverable from the index and from history.
RM_SAFE=$(printf '%s' "$CMD" | sed -E 's/(^|[^-a-zA-Z])git +rm/\1git-rm/g')
RM_FLAGS=$(printf '%s' "$RM_SAFE" | grep -oE '(^|[;&| ])rm( +-[a-zA-Z]+)+' | sed 's/.*rm//' | tr -d ' -')
case "$RM_FLAGS" in
  *r*) case "$RM_FLAGS" in
         *f*)
           TARGETS=$(printf '%s' "$RAW" | grep -oE '(^|[;&| ])rm( +-[a-zA-Z]+)+( +[^;&|]+)?' | head -1 | sed -E 's/^[;&| ]?rm( +-[a-zA-Z]+)+ *//')
           for t in $TARGETS; do
             t=${t//\"/}; t=${t//\'/}; t=${t/#\~/$HOME}
             [[ $t = /* ]] || t="$DIR/$t"
             if [[ -e $t ]]; then
               say "  $t: $(timeout 3 find "$t" -type f 2>/dev/null | wc -l) file(s), $(timeout 3 du -sh "$t" 2>/dev/null | cut -f1)"
             else
               say "  $t: does not exist"
             fi
           done
           block "rm -rf permanently deletes files/dirs, no trash/recovery" \
                    "confirm the exact path with the user, or move to a temp location instead of deleting" ;;
       esac ;;
esac

exit 0
