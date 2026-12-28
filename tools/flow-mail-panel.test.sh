#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2329  # literal $ strings are intended; m and lacks run through check
# flow-mail-panel.test.sh - the Orca panel for Donald's mail.
#
# The manifest and the sources are checked everywhere. The panel's own tests
# need Orca's runtime: they run when `orca` is on PATH, else they are SKIPPED
# and nothing about the panel's behaviour is proven.
#
# Usage: tools/flow-mail-panel.test.sh     Exit 0 = no failure, 1 = a failure.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
P="$ROOT/reference-implementations/flow-mail/orca-panel"
fail=0
check() { local n="$1"; shift; if "$@"; then echo "  PASS  $n"; else echo "  FAIL  $n"; fail=1; fi; }
m() { jq -e "$1" "$P/orca-plugin.json" >/dev/null 2>&1; }
src() { find "$P/src" -name '*.ts*' ! -name '*.test.*' ! -name '*.check.*' -exec cat {} +; }
lacks() { [ -n "$(src)" ] && ! src | grep -Eq "$1"; }

for f in orca-plugin.json src/worker.ts src/panel.tsx; do check "$f exists" test -f "$P/$f"; done
check "asks for workspace:read only" m '.capabilities == [{"kind":"workspace:read"}]'
check "contributes one panel and nothing else" m '(.contributes | keys) == ["panels"] and (.contributes.panels | length) == 1'
check "draws with components, not HTML" m '.contributes.panels[0].ui == "components"'
check "no markup, links or outside opening" lacks '\b(Markdown|Link|Image|openExternal|saveAs)\b'
check "no network of its own" lacks '\bfetch\(|node:(http|https|net|tls|dgram)|WebSocket'
check "one program, no shell" bash -c '[ "$(grep -Ec "\b(execFile|spawn|exec|execSync|spawnSync|fork)\(" <<<"$1")" -eq 1 ] && grep -q "execFile(" <<<"$1" && ! grep -q "shell:" <<<"$1"' _ "$(src)"
check "install.sh does not touch it" bash -c '! grep -q orca-panel "$1"' _ "$ROOT/install.sh"

if command -v orca >/dev/null 2>&1; then
  out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
  # Without FLOW_BIN the live scenarios find no script, so no board is read.
  orca plugin types "$P" >/dev/null 2>&1
  orca plugin test "$P" > "$out/test" 2>&1 & t=$!
  env -u FLOW_BIN orca plugin check "$P" > "$out/check" 2>&1 & c=$!
  wait "$t"; tr=$?; wait "$c"; cr=$?
  [ "$tr" -eq 0 ] || cat "$out/test"; [ "$cr" -eq 0 ] || cat "$out/check"
  check "orca plugin test" test "$tr" -eq 0
  check "orca plugin check" test "$cr" -eq 0
  grep -E '^. (tests|pass|fail) ' "$out/test"
else
  echo "  SKIP  the panel's own tests: orca is not on PATH"
fi
exit "$fail"
