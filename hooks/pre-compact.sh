#!/usr/bin/env bash
# pre-compact.sh: PreCompact hook. stdout becomes instructions for the compaction summary.
# Fires at autoCompactWindow (settings.json) or on /compact.
set -uo pipefail
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || exit 0
echo "Preserve verbatim: modified files, test/build commands run and their result, unresolved questions, current ticket and next step."
CHANGED=$(git status --porcelain 2>/dev/null | head -30)
[ -n "$CHANGED" ] && printf 'Uncommitted files now:\n%s\n' "$CHANGED"
[ -f .claude/checkpoint.md ] && echo "A checkpoint exists at .claude/checkpoint.md; keep its path in the summary."
exit 0
