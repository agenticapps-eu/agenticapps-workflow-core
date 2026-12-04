#!/usr/bin/env bash
# code-review-input.test.sh — run the commands the workflow skill gives for
# building a code review's input, and check what they leave out.
#
# The commands live in prose, in the *What code review reads* block of
# skills/agentic-apps-workflow/SKILL.md. This test pulls them out of that block
# and runs them on a scratch repository, so the prose and the behaviour cannot
# drift apart. Spec: openspec/specs/code-review-input/spec.md.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILL="$ROOT/skills/agentic-apps-workflow/SKILL.md"
fails=0
pass() { printf '  ok    %s\n' "$*"; }
fail() { printf '  FAIL  %s\n' "$*"; fails=$((fails + 1)); }

# The fenced block after the paragraph that opens "**What code review reads.**".
block=$(awk '
  /^\*\*What code review reads\.\*\*/ { found = 1 }
  found && /^```/ { if (inside) exit; inside = 1; next }
  inside { print }
' "$SKILL")
FETCH=$(grep '^git fetch' <<<"$block")
INPUT=$(grep '^git diff' <<<"$block" | grep -v -- '--name-only')
LEFT=$(grep '^git diff --name-only' <<<"$block")

if [ -z "$FETCH" ] || [ -z "$INPUT" ] || [ -z "$LEFT" ]; then
  fail "SKILL.md has no *What code review reads* block with a fetch, an input and a left-out command"
  exit 1
fi
# The block holds exactly one input line and one left-out line; a second
# `git diff` (a size line, say) would be run as part of the input.
if [ "$(wc -l <<<"$INPUT")" -ne 1 ] || [ "$(wc -l <<<"$LEFT")" -ne 1 ]; then
  fail "the block must hold exactly one input and one left-out git diff line"
  exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

# A bare origin with one commit on main, and a clone on a feature branch.
scratch() {
  local name=$1
  git init -q --bare -b main "$TMP/$name.git"
  git clone -q "$TMP/$name.git" "$TMP/$name" 2>/dev/null
  cd "$TMP/$name" || exit 2
  git config user.email t@t; git config user.name t; git config commit.gpgsign false
  mkdir -p src; echo base > src/a.ts
  git add -A; git commit -qm base; git push -q origin main || exit 2
  git switch -qc feat
}
commit_all() { git add -A; git commit -qm feat; }
# Someone else's work lands on origin/main after the branch was cut. The
# merge-base range must keep it out of the review input.
advance_origin() {
  local name=$1
  git clone -q "$TMP/$name.git" "$TMP/$name-other" 2>/dev/null
  (cd "$TMP/$name-other" && git config user.email o@o && git config user.name o \
    && git config commit.gpgsign false && echo theirs > merged-elsewhere.txt \
    && git add -A && git commit -qm theirs && git push -q origin main) || exit 2
}
input_paths() { eval "$INPUT" | sed -n 's|^diff --git a/\(.*\) b/.*|\1|p' | sort; }
left_paths()  { eval "$LEFT" | sort; }
expect() {  # label, actual, expected
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1"; printf '        got:  %s\n        want: %s\n' "$(tr '\n' ' ' <<<"$2")" "$(tr '\n' ' ' <<<"$3")"; fi
}

echo "repository with generated paths"
scratch marked
echo change >> src/a.ts
mkdir -p fixtures/contract openspec/changes/x openspec/specs/y
echo frozen > fixtures/contract/big.json
mkdir -p fixtures/snapshots; echo snap > fixtures/snapshots/x.snap
echo lock > package-lock.json
echo proposal > openspec/changes/x/proposal.md
echo spec > openspec/specs/y/spec.md
printf '%s\n' 'fixtures/contract/** linguist-generated' \
  'fixtures/snapshots/** linguist-generated=true' \
  'package-lock.json linguist-generated=false' > .gitattributes
commit_all
eval "$FETCH" 2>/dev/null || fail "fetch command failed"
expect "input holds source, the =false path and .gitattributes" \
  "$(input_paths)" "$(printf '.gitattributes\npackage-lock.json\nsrc/a.ts')"
expect "left-out list names both generated forms and both openspec paths" \
  "$(left_paths)" "$(printf 'fixtures/contract/big.json\nfixtures/snapshots/x.snap\nopenspec/changes/x/proposal.md\nopenspec/specs/y/spec.md')"

echo "repository with no .gitattributes, origin/main moved on"
scratch plain
echo change >> src/a.ts
echo readme > README.md
mkdir -p openspec/changes/x; echo proposal > openspec/changes/x/proposal.md
commit_all
advance_origin plain
eval "$FETCH" 2>/dev/null || fail "fetch command failed"
expect "input is the branch's diff without openspec/, not work merged since" \
  "$(input_paths)" "$(printf 'README.md\nsrc/a.ts')"
expect "run from a subdirectory, the input still covers the whole repository" \
  "$(cd src && input_paths)" "$(printf 'README.md\nsrc/a.ts')"
expect "run from a subdirectory, the left-out list still names openspec/" \
  "$(cd src && left_paths)" "openspec/changes/x/proposal.md"
expect "only openspec/ is left out" "$(left_paths)" "openspec/changes/x/proposal.md"

[ "$fails" -eq 0 ] && echo "all passed" || echo "$fails failed"
exit $((fails > 0))
