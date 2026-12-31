#!/usr/bin/env bash
# The gate against the installed `openspec`. change-gate-conformance.sh stubs
# the CLI, so it cannot notice a release that changes what an exit code means.
# Also checks that both CI workflows pin the same exact version.
#
# Usage: tools/openspec-cli.test.sh    (OPENSPEC_BIN picks another CLI)
set -uo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
GATE=$ROOT/reference-implementations/openspec-change-gate/openspec-change-gate.sh
CORE=$ROOT/.github/workflows/openspec-gate.yml
PUBLISHED=$ROOT/reference-implementations/openspec-change-gate/hooks/openspec-gate.ci.yml
export OPENSPEC_BIN=${OPENSPEC_BIN:-openspec} OPENSPEC_TELEMETRY=0
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1

fails=0
ok()   { printf '  ok    %s\n' "$*"; }
fail() { printf '  FAIL  %s\n' "$*"; fails=$((fails + 1)); }
expect() { # <what> <wanted exit> <actual exit>
  if [ "$2" = "$3" ]; then ok "$1 (exit $3)"; else fail "$1: exit $3, expected $2"; fi
}

# Prints the exact version a workflow installs; nothing if any install has none.
pin() {
  local installs
  installs=$(grep -vE '^[[:space:]]*#' "$1" | grep -oE '@fission-ai/openspec[^[:space:];&|]*' | sort -u)
  [[ $installs =~ ^@fission-ai/openspec@([0-9]+\.[0-9]+\.[0-9]+)$ ]] && printf '%s' "${BASH_REMATCH[1]}"
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo 'run: npm i -g @fission-ai/openspec && npm i -g @fission-ai/openspec@2.5.0' > "$TMP/two.yml"
if [ -z "$(pin "$TMP/two.yml")" ]; then ok "an unpinned install beside a pinned one is found"
else fail "an unpinned install beside a pinned one is not found"; fi

core=$(pin "$CORE"); published=$(pin "$PUBLISHED")
[ -n "$core" ] || fail "no single exact openspec version in $CORE"
[ -n "$published" ] || fail "no single exact openspec version in $PUBLISHED"
if [ -n "$core" ] && [ -n "$published" ]; then
  if [ "$core" = "$published" ]; then ok "both workflows pin openspec $core"
  else fail "the workflows pin different versions: core $core, published $published"; fi
fi

if ! command -v "$OPENSPEC_BIN" >/dev/null 2>&1; then
  fail "no openspec CLI found ($OPENSPEC_BIN)"
  exit 1
fi
echo "  openspec $("$OPENSPEC_BIN" --version)"

scratch() { # <name> ; stdin = the spec delta
  local change=$TMP/$1/openspec/changes/demo
  mkdir -p "$change/specs/greeting"
  git -C "$TMP/$1" init -q
  printf '## Why\n\nThe test needs a change that has a proposal.\n\n## What Changes\n\n- A greeting.\n' \
    > "$change/proposal.md"
  printf -- '- [ ] 1.1 Greet\n' > "$change/tasks.md"
  cat > "$change/specs/greeting/spec.md"
}
ci()   { (cd "$TMP/$1" && bash "$GATE" --ci >/dev/null 2>&1); }
hook() {
  (cd "$TMP/$1" && printf '{"tool_name":"Edit","tool_input":{"file_path":"%s/a.sh"}}' "$PWD" |
    bash "$GATE" >/dev/null 2>&1)
}

requirement='## ADDED Requirements

### Requirement: Greeting

The system SHALL greet.
'
scenario='
#### Scenario: A visitor

- **WHEN** a visitor arrives
- **THEN** the system greets
'
printf '%s%s' "$requirement" "$scenario" | scratch sound
printf '%s' "$requirement" | scratch broken

ci sound;    expect "CI mode passes a sound change" 0 $?
hook sound;  expect "hook mode passes a sound change" 0 $?
ci broken;   expect "CI mode blocks a requirement without a scenario" 1 $?
hook broken; expect "hook mode blocks a requirement without a scenario" 2 $?

[ "$fails" -eq 0 ] || { echo "openspec-cli: $fails failed"; exit 1; }
echo "openspec-cli: all passed"
