#!/usr/bin/env bash
# flow-bind.test.sh — reference-implementations/flow/bind-flow.sh, test-first.
#
# Covers flow-beads-in-core task 1.1: every scenario of the flow-hook-binding
# spec. Each case runs with HOME set to a scratch directory, so nothing here
# touches the real ~/.claude, ~/.codex or ~/.agenticapps.
#
# Usage: tools/flow-bind.test.sh        Exit 0 = all pass, 1 = a failure.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BINDER="$ROOT/reference-implementations/flow/bind-flow.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
pass=0 fail=0
ok()  { echo "  PASS  $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; shift; for l in "$@"; do echo "        $l"; done; fail=$((fail + 1)); }
check() { local name="$1"; shift; if "$@"; then ok "$name"; else bad "$name" "${DETAIL:-}"; fi; DETAIL=""; }

if [ ! -x "$BINDER" ]; then
  echo "  FAIL  precondition: binder not executable at $BINDER"
  echo "        Refusing to run: the negative assertions would pass vacuously."
  exit 1
fi
command -v jq >/dev/null || { echo "  FAIL  precondition: jq is needed by this test"; exit 1; }

# The exact strings the binder owns. `$HOME` is literal: the host expands it.
# shellcheck disable=SC2016
cmd() { printf '$HOME/.agenticapps/bin/flow-session-%s --host %s' "$2" "$1"; }

N=0 H="" OUT="" RC=0
fresh() { N=$((N + 1)); H="$TMP/home-$N"; mkdir -p "$H"; }
bind() { OUT="$(HOME="$H" "$BINDER" "$@" 2>&1)"; RC=$?; }
CS() { printf '%s/.claude/settings.json' "$H"; }
CX() { printf '%s/.codex/hooks.json' "$H"; }
# groups <file> <Event> -> the event's array, compact
groups() { jq -c --arg e "$2" '.hooks[$e] // []' "$1"; }
count_ours() { jq --arg e "$2" --arg c "$3" '[.hooks[$e][]? | select(.hooks|length>0) | select(all(.hooks[]; .command == $c))] | length' "$1"; }
foreign() { printf '{"hooks":[{"type":"command","command":"echo %s"}]}' "$1"; }

seed_codex() {   # three foreign SessionStart groups, as the real file has
  mkdir -p "$H/.codex"
  jq -n --argjson a "$(foreign a)" --argjson b "$(foreign b)" --argjson c "$(foreign c)" \
    '{hooks:{SessionStart:[($a + {_source:"nyx"}), $b, $c], Stop:[$a]}}' > "$(CX)"
  printf '[hooks.state]\n' > "$H/.codex/config.toml"
}
seed_claude() {
  mkdir -p "$H/.claude"
  jq -n --argjson a "$(foreign a)" --argjson b "$(foreign b)" --argjson c "$(foreign c)" \
    '{model:"x",hooks:{SessionStart:[$a,$b,$c],SessionEnd:[$a]}}' > "$(CS)"
}

echo "A. both hosts bound, exact entries"
fresh; seed_codex; seed_claude
before_x="$(groups "$(CX)" SessionStart)"
bind --host claude --host codex
check "exits 0" test "$RC" -eq 0
for h in claude codex; do
  f="$(CS)"; [ "$h" = codex ] && f="$(CX)"
  for ev in SessionStart:start SessionEnd:end UserPromptSubmit:prompt Stop:stop; do
    DETAIL="$(groups "$f" "${ev%%:*}")"
    check "$h ${ev%%:*}: exactly one flow group" test "$(count_ours "$f" "${ev%%:*}" "$(cmd $h "${ev##*:}")")" -eq 1
  done
done
DETAIL="$(groups "$(CX)" SessionEnd)"
check "codex SessionEnd timeout is 3" test "$(jq '.hooks.SessionEnd[-1].hooks[0].timeout' "$(CX)")" = 3
for f in "$(CS)" "$(CX)"; do
  check "Stop timeout is 3, no matcher in ${f##*/}" test "$(jq -c '.hooks.Stop[-1] | [.hooks[0].timeout, has("matcher")]' "$f")" = '[3,false]'
  check "UserPromptSubmit timeout is 3 in ${f##*/}" test "$(jq '.hooks.UserPromptSubmit[-1].hooks[0].timeout' "$f")" = 3
  check "UserPromptSubmit has no matcher in ${f##*/}" test "$(jq '.hooks.UserPromptSubmit[-1] | has("matcher")' "$f")" = false
done
check "codex UserPromptSubmit carries _source" test "$(jq -r '.hooks.UserPromptSubmit[-1]._source' "$(CX)")" = agenticapps-flow
check "foreign codex Stop group unchanged at 0, flow at 1" test "$(jq -c '[.hooks.Stop[].hooks[0].command]' "$(CX)")" = "[\"echo a\",\"$(cmd codex stop)\"]"
check "stop hook published" test -x "$H/.agenticapps/bin/flow-session-stop"
check "the overview script is not this binder's" test ! -e "$H/.agenticapps/bin/flow-overview"
check "prompt hook published" test -x "$H/.agenticapps/bin/flow-session-prompt"
check "mail pane published" test -x "$H/.agenticapps/bin/flow-mail-ui"
check "codex groups carry _source" test "$(jq -r '.hooks.SessionStart[-1]._source' "$(CX)")" = agenticapps-flow
check "claude groups carry no _source" test "$(jq -r '.hooks.SessionStart[-1]._source // "none"' "$(CS)")" = none
check "claude SessionStart timeout is 30" test "$(jq '.hooks.SessionStart[-1].hooks[0].timeout' "$(CS)")" = 30
DETAIL="$(groups "$(CX)" SessionStart)"
check "foreign codex groups unchanged at 0-2, flow at 3" \
  test "$(jq -c '.hooks.SessionStart[0:3]' "$(CX)")" = "$before_x"
check "flow codex group is index 3" test "$(jq -r '.hooks.SessionStart[3].hooks[0].command' "$(CX)")" = "$(cmd codex start)"
check "other keys kept" test "$(jq -r .model "$(CS)")" = x
check "output names both files" grep -q "$(CS)" <<<"$OUT"
check "output names the codex file" grep -q "$(CX)" <<<"$OUT"
check "output names /hooks" grep -q '/hooks' <<<"$OUT"
check "config.toml unchanged" test "$(cat "$H/.codex/config.toml")" = "[hooks.state]"
check "scripts published" test -x "$H/.agenticapps/bin/flow-start"
check "flow-lib published" test -f "$H/.agenticapps/bin/flow-lib"
check "repos.example.yaml not published" test ! -e "$H/.agenticapps/bin/repos.example.yaml"

echo "B. idempotent: second run changes no byte, makes no backup"
s1="$(cat "$(CS)" "$(CX)")"; nb="$(find "$H" -name '*.pre-flow.*' | wc -l)"
bind --host claude --host codex
check "exits 0" test "$RC" -eq 0
check "no byte changed" test "$(cat "$(CS)" "$(CX)")" = "$s1"
check "no new backup" test "$(find "$H" -name '*.pre-flow.*' | wc -l)" -eq "$nb"
check "backup was made on first write" test "$nb" -ge 2

echo "C. a differing flow group is replaced in place; a duplicate is removed"
fresh; seed_codex; bind --host codex
jq --arg c "$(cmd codex start)" '.hooks.SessionStart[3].hooks[0].timeout = 99
  | .hooks.SessionStart += [{hooks:[{type:"command",command:$c,timeout:30}]}]' "$(CX)" > "$TMP/x" && mv "$TMP/x" "$(CX)"
bind --host codex
check "still exactly one flow SessionStart group" test "$(count_ours "$(CX)" SessionStart "$(cmd codex start)")" -eq 1
check "it stayed at index 3" test "$(jq -r '.hooks.SessionStart[3].hooks[0].command' "$(CX)")" = "$(cmd codex start)"
check "its timeout was restored" test "$(jq '.hooks.SessionStart[3].hooks[0].timeout' "$(CX)")" = 30

echo "D. look-alike groups are never touched"
fresh; mkdir -p "$H/.claude"
# shellcheck disable=SC2016
jq -n --arg c "$(cmd claude start)" '{hooks:{SessionStart:[
  {hooks:[]},
  {hooks:[{type:"command",command:"$HOME/.agenticapps/bin/flow-session-custom"}]},
  {hooks:[{type:"command",command:$c},{type:"command",command:"echo mine"}]},
  {hooks:[{type:"command",command:"$HOME/.beads-stores/bin/flow-session-start"}]}]}}' > "$(CS)"
la="$(jq -c '.hooks.SessionStart' "$(CS)")"
bind --host claude
check "the four look-alikes are unchanged at 0-3" test "$(jq -c '.hooks.SessionStart[0:4]' "$(CS)")" = "$la"
check "a flow group was appended at 4" test "$(jq -r '.hooks.SessionStart[4].hooks[0].command' "$(CS)")" = "$(cmd claude start)"
check "another flow hook reported" grep -qi 'another flow hook' <<<"$OUT"

echo "E. fresh home, empty file, symlinked file"
fresh; bind --host claude --host codex
check "exits 0 on a fresh home" test "$RC" -eq 0
check "claude file created with only flow groups" test "$(jq '[.hooks[] | length] | add' "$(CS)")" -eq 4
check "codex file created with only flow groups" test "$(jq '[.hooks[] | length] | add' "$(CX)")" -eq 4
fresh; mkdir -p "$H/.codex"; : > "$(CX)"; bind --host codex
check "empty file counts as {}" test "$(jq '[.hooks[] | length] | add' "$(CX)" 2>/dev/null)" = 4
fresh; mkdir -p "$H/dots" "$H/.claude"; echo '{"theme":"dark"}' > "$H/dots/settings.json"; chmod 640 "$H/dots/settings.json"
ln -s "$H/dots/settings.json" "$(CS)"; bind --host claude
check "symlink kept" test -L "$(CS)"
check "target holds the flow groups" test "$(count_ours "$H/dots/settings.json" SessionStart "$(cmd claude start)")" -eq 1
check "target keeps its mode" test "$(stat -c %a "$H/dots/settings.json" 2>/dev/null || stat -f %Lp "$H/dots/settings.json")" = 640
bk="$(find "$H/dots" -name 'settings.json.pre-flow.*' | head -1)"
check "backup beside the target, mode 600" test -n "$bk" -a "$(stat -c %a "$bk" 2>/dev/null || stat -f %Lp "$bk")" = 600

echo "F. broken and incompatible JSON: reported, untouched, exit 1"
fresh; mkdir -p "$H/.codex"; printf '{"hooks": [' > "$(CX)"; b="$(cat "$(CX)")"; bind --host codex
check "broken: exit 1" test "$RC" -eq 1
check "broken: untouched" test "$(cat "$(CX)")" = "$b"
check "broken: reported" grep -q "$(CX)" <<<"$OUT"
fresh; mkdir -p "$H/.codex"; echo '{"hooks":{"SessionStart":{"a":1}}}' > "$(CX)"; b="$(cat "$(CX)")"; bind --host codex
check "incompatible: exit 1" test "$RC" -eq 1
check "incompatible: untouched" test "$(cat "$(CX)")" = "$b"
fresh; mkdir -p "$H/.claude"; echo '{"hooks":{"UserPromptSubmit":{"a":1}}}' > "$(CS)"; b="$(cat "$(CS)")"; bind --host claude
# shellcheck disable=SC2016  # $1-$3 are the inner shell's
check "non-array UserPromptSubmit: exit 1, untouched" bash -c '[ "$1" -eq 1 ] && [ "$(cat "$2")" = "$3" ]' _ "$RC" "$(CS)" "$b"

echo "G. --check reports, writes nothing"
fresh; seed_codex; s="$(cat "$(CX)")"; bind --check --host codex
check "missing reported" grep -qi 'missing' <<<"$OUT"
check "nothing written" test "$(cat "$(CX)")" = "$s"
bind --host codex; s="$(cat "$(CX)")"; bind --check --host codex
check "present reported" grep -qi 'present' <<<"$OUT"
jq '.hooks.SessionEnd[-1].hooks[0].timeout = 9' "$(CX)" > "$TMP/x" && mv "$TMP/x" "$(CX)"; s="$(cat "$(CX)")"
bind --check --host codex
check "different reported" grep -qi 'differ' <<<"$OUT"
check "still nothing written" test "$(cat "$(CX)")" = "$s"

echo "H. --remove round-trips; trust line only for codex"
fresh; seed_codex; seed_claude; v0x="$(jq -S . "$(CX)")"; v0c="$(jq -S . "$(CS)")"
bind --host claude --host codex
jq --argjson z "$(foreign z)" '.hooks.SessionStart += [$z]' "$(CX)" > "$TMP/x" && mv "$TMP/x" "$(CX)"
jq --argjson z "$(foreign z)" '.hooks.SessionStart += [$z]' "$(CS)" > "$TMP/x" && mv "$TMP/x" "$(CS)"
bind --remove --host claude
# shellcheck disable=SC2016  # $1 is the inner shell's
check "claude remove: no trust line" bash -c '! grep -qi trust <<<"$1"' _ "$OUT"
bind --remove --host codex
check "codex remove: trust position named" grep -qi 'trust' <<<"$OUT"
check "codex back to its JSON value plus z" test "$(jq -S 'del(.hooks.SessionStart[-1])' "$(CX)")" = "$v0x"
check "claude back to its JSON value plus z" test "$(jq -S 'del(.hooks.SessionStart[-1])' "$(CS)")" = "$v0c"
check "codex SessionEnd key dropped when emptied" test "$(jq '.hooks | has("SessionEnd")' "$(CX)")" = false
check "codex UserPromptSubmit key dropped when emptied" test "$(jq '.hooks | has("UserPromptSubmit")' "$(CX)")" = false

echo "I. hosts without an adapter"
for h in pi omp; do
  fresh; bind --host "$h"
  check "$h: exit 0" test "$RC" -eq 0
  check "$h: no flow adapter" grep -q "$h: no flow adapter" <<<"$OUT"
  check "$h: scripts still published" test -x "$H/.agenticapps/bin/flow-session-start"
  check "$h: no host config written" grep -q 'no host configuration written' <<<"$OUT"
done

echo "K. opencode: one plugin file, nothing else"
OC() { printf '%s/.config/opencode/plugins/agenticapps-flow.js' "$H"; }
octree() { (cd "$H/.config/opencode" && find . -type f ! -name agenticapps-flow.js -exec shasum {} + | sort); }
fresh; mkdir -p "$H/.config/opencode/plugins" "$H/.config/opencode/plugin"
echo '{"model":"x"}' > "$H/.config/opencode/opencode.json"; echo a > "$H/.config/opencode/plugins/other.js"; echo b > "$H/.config/opencode/plugin/old.ts"; t0="$(octree)"
bind --check --host opencode
check "check: missing, nothing written" test "$OUT" = "opencode plugin: missing" -a ! -e "$(OC)"
bind --host opencode
DETAIL="$OUT"; check "bound: exit 0, the file is there" test "$RC" -eq 0 -a -f "$(OC)"
check "bound: it is the plugin of this checkout" cmp -s "$ROOT/reference-implementations/flow/opencode-plugin.js" "$(OC)"
check "bound: the output names the file" grep -q "$(OC)" <<<"$OUT"
check "bound: every other file unchanged" test "$(octree)" = "$t0"
check "bound: the plugin is not published to the bin" test ! -e "$H/.agenticapps/bin/opencode-plugin.js"
bind --host opencode
DETAIL="$OUT"; check "second run: already bound" grep -q 'already bound' <<<"$OUT"
bind --check --host opencode; check "check: present" test "$OUT" = "opencode plugin: present"
echo '// mine' >> "$(OC)"; bind --check --host opencode; check "check: different" test "$OUT" = "opencode plugin: different"
bind --host opencode; check "a changed one of ours is replaced" cmp -s "$ROOT/reference-implementations/flow/opencode-plugin.js" "$(OC)"
bind --remove --host opencode
DETAIL="$OUT"; check "remove: gone, the others unchanged" test "$RC" -eq 0 -a ! -e "$(OC)" -a "$(octree)" = "$t0"
bind --remove --host opencode; check "remove again: exit 0" test "$RC" -eq 0
echo 'export const X = 1' > "$(OC)"; bind --host opencode
DETAIL="$OUT"; check "a foreign file: left, named, exit 1" test "$RC" -eq 1 -a "$(cat "$(OC)")" = 'export const X = 1' -a -n "$(grep -F "$(OC)" <<<"$OUT")"
bind --remove --host opencode; check "a foreign file: remove leaves it" test -e "$(OC)"

echo "M. vibe: one plugin directory, nothing else"
VP="$ROOT/reference-implementations/flow/vibe-plugin"
VD() { printf '%s/.vibe/plugins/agenticapps-flow' "$H"; }
vtree() { (cd "$H/.vibe" && find . -path ./plugins/agenticapps-flow -prune -o -print | sort; find . -path ./plugins/agenticapps-flow -prune -o -type f -exec shasum {} + | sort); }
fresh; mkdir -p "$H/.vibe/plugins/other"; echo mine > "$H/.vibe/AGENTS.md"; echo '[[hooks]]' > "$H/.vibe/hooks.toml"; echo 'active_model = "x"' > "$H/.vibe/config.toml"; echo '{}' > "$H/.vibe/plugins/other/plugin.json"; t0="$(vtree)"
bind --check --host vibe
DETAIL="$OUT"; check "check: missing, nothing written" test "$OUT" = "vibe plugin: missing" -a ! -e "$(VD)"
bind --host vibe
DETAIL="$OUT"; check "bound: exit 0, named" test "$RC" -eq 0 -a -n "$(grep -F "$(VD)" <<<"$OUT")" -a -z "$(grep 'no host configuration' <<<"$OUT")"
DETAIL="$(find "$(VD)")"; check "bound: exactly the two files of this checkout" diff -r "$VP" "$(VD)"
check "bound: every other file unchanged" test "$(vtree)" = "$t0"
check "bound: the hook script is published" test -x "$H/.agenticapps/bin/flow-vibe-hook"
bind --host vibe; DETAIL="$OUT"; check "second run: already bound" grep -q 'already bound' <<<"$OUT"
bind --check --host vibe; check "check: present" test "$OUT" = "vibe plugin: present"
for f in plugin.json ai.mistral.vibe/hooks.toml; do
  echo '# x' >> "$(VD)/$f"; bind --check --host vibe; check "check: $f different" test "$OUT" = "vibe plugin: different"
  bind --host vibe; check "a changed $f of ours is replaced" diff -r "$VP" "$(VD)"
done
rm "$(VD)/plugin.json"; bind --host vibe; check "a missing plugin.json comes back" diff -r "$VP" "$(VD)"
sed -i.b 's/^# flow-version: .*/# flow-version: 99.0.0/' "$(VD)/ai.mistral.vibe/hooks.toml"; rm "$(VD)/ai.mistral.vibe/hooks.toml.b"; echo '{"newer":1}' > "$(VD)/plugin.json"
bind --host vibe; DETAIL="$OUT"; check "a newer one stays, both files" test "$RC" -eq 0 -a -n "$(grep newer <<<"$OUT")" -a "$(cat "$(VD)/plugin.json")" = '{"newer":1}' -a -n "$(grep 99.0.0 "$(VD)/ai.mistral.vibe/hooks.toml")"
bind --remove --host vibe
DETAIL="$OUT"; check "remove: gone, the others unchanged" test "$RC" -eq 0 -a ! -e "$(VD)" -a "$(vtree)" = "$t0"
bind --remove --host vibe; check "remove again: exit 0" test "$RC" -eq 0
bind --host vibe; echo x > "$H/elsewhere"; echo '# x' >> "$(VD)/plugin.json"; ln -s "$H/elsewhere" "$(VD)/plugin.json.tmp"; bind --host vibe
check "a symlink at a temporary name is not followed" test "$(cat "$H/elsewhere")" = x -a ! -L "$(VD)/plugin.json" -a -L "$(VD)/plugin.json.tmp"
rm "$(VD)/plugin.json.tmp"; echo note > "$(VD)/note"; bind --remove --host vibe
check "remove leaves a file that is not ours" test "$(cd "$(VD)" && find . -type f)" = ./note
not_ours() {  # not_ours <case> - left, named, exit 1; check and remove agree
  local b; b="$(find "$H" -path "$H/.agenticapps" -prune -o -print -exec cat {} \; 2>/dev/null)"
  bind --host vibe; DETAIL="$OUT"; check "$1: left, named, exit 1" test "$RC" -eq 1 -a -n "$(grep -F "$(VD)" <<<"$OUT")"
  bind --check --host vibe; check "$1: check says not ours" test "$OUT" = "vibe plugin: not ours"
  bind --remove --host vibe; check "$1: remove leaves it, exit 0" test "$RC" -eq 0
  check "$1: nothing changed" test "$(find "$H" -path "$H/.agenticapps" -prune -o -print -exec cat {} \; 2>/dev/null)" = "$b"
}
fresh; mkdir -p "$(VD)/ai.mistral.vibe"; echo '[[hooks]]' > "$(VD)/ai.mistral.vibe/hooks.toml"; not_ours "a foreign directory"
for l in . ai.mistral.vibe ai.mistral.vibe/hooks.toml plugin.json; do
  fresh; bind --host vibe; p="$(VD)"; [ "$l" = . ] || p="$p/$l"; mv "$p" "$H/target"; ln -s "$H/target" "$p"; not_ours "a symlink at $l"
done

echo "J. tools: bd missing is reported; jq missing writes nothing and exits 0"
mkbin() {   # a PATH holding everything the binder may use except the named tools
  local d="$TMP/bin-$N" t; mkdir -p "$d"
  for t in bash sh cat cp mv rm mkdir mktemp chmod stat ln readlink dirname basename grep sed awk tr \
           find date printf head tail wc cut sort jq bd gh wt rex env realpath od shasum sha256sum ps; do
    case " $* " in *" $t "*) continue ;; esac
    command -v "$t" >/dev/null 2>&1 && ln -sf "$(command -v "$t")" "$d/$t"
  done
  printf '%s' "$d"
}
fresh; P="$(mkbin bd)"; OUT="$(HOME="$H" PATH="$P" "$BINDER" --host claude 2>&1)"; RC=$?
check "bd missing: named" grep -qw bd <<<"$OUT"
check "bd missing: still bound" test "$(count_ours "$(CS)" SessionStart "$(cmd claude start)")" -eq 1
fresh; seed_claude; s="$(cat "$(CS)")"; P="$(mkbin jq)"; OUT="$(HOME="$H" PATH="$P" "$BINDER" --host claude 2>&1)"; RC=$?
check "jq missing: exit 0" test "$RC" -eq 0
check "jq missing: said so" grep -q 'flow hooks not bound: jq is missing' <<<"$OUT"
check "jq missing: file unchanged" test "$(cat "$(CS)")" = "$s"
check "jq missing: no vibe plugin" test "$(HOME="$H" PATH="$P" "$BINDER" --host vibe 2>&1 | grep -c 'jq is missing')" -eq 1 -a ! -e "$H/.vibe"
check "jq missing: scripts published" test -x "$H/.agenticapps/bin/flow-start"

echo
echo "flow-bind: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
