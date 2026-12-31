#!/usr/bin/env bash
# bind-openspec-tools.test.sh — the machine-level openspec binding, test-first.
#
# The REAL `openspec` CLI does the generating here, deliberately: what it writes
# and where is what changed between 1.6.0 and 2.x. HOME is a scratch directory
# throughout, because the CLI writes into it when it is not kept from doing so.
#
# Usage: tools/bind-openspec-tools.test.sh
# Exit 0 = all pass, 1 = at least one failure.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BINDER="$ROOT/reference-implementations/openspec-tools/bind-openspec-tools.sh"

pass=0
fail=0
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

ok()  { echo "  PASS  $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; shift; for l in "$@"; do echo "        $l"; done; fail=$((fail + 1)); }

# Same trap as the initializer's suite. Most assertions here are "was not
# created", "was not overwritten", "was not copied" — all true of a binder that
# cannot run at all.
if [ ! -x "$BINDER" ]; then
  echo "  FAIL  precondition: binder not executable at $BINDER"
  echo "        Refusing to run: the negative assertions would pass vacuously."
  echo "        This is the expected RED while the implementation does not exist."
  exit 1
fi
command -v openspec >/dev/null 2>&1 || {
  echo "  FAIL  precondition: openspec is not installed, and it is the generator"
  exit 1
}
case "$(OPENSPEC_TELEMETRY=0 openspec --version 2>/dev/null)" in
  0.*|1.*) echo "  FAIL  precondition: needs OpenSpec 2 on PATH, found $(openspec --version)"; exit 1 ;;
esac

export HOME="$TMP/user"; mkdir -p "$HOME"
unset CODEX_HOME XDG_CONFIG_HOME XDG_DATA_HOME

CASE_N=0
HOME_DIR=""; STORE=""; OUT=""; RC=0
# fresh <host>... — a scratch HOME and store, then run the binder for those hosts.
fresh() {
  CASE_N=$((CASE_N + 1))
  HOME_DIR="$TMP/home-$CASE_N"
  STORE="$TMP/store-$CASE_N"
  mkdir -p "$HOME_DIR"
  local args=()
  for h in "$@"; do args+=(--host "$h"); done
  OUT=$( "$BINDER" --home "$HOME_DIR" --store "$STORE" "${args[@]}" 2>&1 )
  RC=$?
}
rerun() {
  local args=()
  for h in "$@"; do args+=(--host "$h"); done
  OUT=$( "$BINDER" --home "$HOME_DIR" --store "$STORE" "${args[@]}" 2>&1 )
  RC=$?
}

SEVEN="openspec openspec-apply-change openspec-archive-change openspec-explore openspec-propose openspec-sync-specs openspec-update-change"
ALL="claude codex opencode pi omp vibe"
dir_of() {
  case "$1" in
    claude) echo .claude/skills ;; codex) echo .codex/skills ;; opencode) echo .config/opencode/skills ;;
    pi) echo .pi/agent/skills ;; omp) echo .omp/agent/skills ;; vibe) echo .vibe/skills ;;
  esac
}
# missing <host> — the skills that are not a link into the shared set.
missing() {
  local s p
  for s in $SEVEN; do
    p="$HOME_DIR/$(dir_of "$1")/$s"
    [ "$(readlink "$p")" = "$STORE/skills/$s" ] && [ -f "$p/SKILL.md" ] || printf ' %s' "$s"
  done
}
dangling() { find "$HOME_DIR" -type l ! -exec test -e {} \; -print; }
scratch() { CASE_N=$((CASE_N + 1)); HOME_DIR="$TMP/home-$CASE_N"; STORE="$TMP/store-$CASE_N"; mkdir -p "$HOME_DIR"; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1" "expected: $2" "got: $3" "$(printf '%s' "$OUT" | head -4)"; fi; }

# ---------------------------------------------------------------------------
echo "A. Every host gets the seven skills in its own directory, and nothing else"
# ---------------------------------------------------------------------------
fresh $ALL
is "exits zero" 0 "$RC"
for h in $ALL; do is "$h: seven links into one shared set, in ~/$(dir_of "$h")" "" "$(missing "$h")"; done
is "nothing but the 42 links is written into the home" 42 "$(find "$HOME_DIR" ! -type d | wc -l | tr -d ' ')"
is "no link dangles" "" "$(dangling)"
[ ! -e "$HOME_DIR/.agents" ] && ok "~/.agents stays untouched" || bad "~/.agents stays untouched" "$(find "$HOME_DIR/.agents" | head -3)"
is "the store holds the skills and nothing else" skills "$(ls -A "$STORE")"
is "the CLI wrote nothing into the user's real home" "" "$(find "$HOME" ! -type d)"
[ -d "$HOME_DIR/.claude/skills/openspec-propose/references" ] \
  && ok "a skill's reference files come with it" || bad "a skill's reference files come with it" "missing"

rerun $ALL
is "a second run exits zero" 0 "$RC"
is "and leaves the same 42 links" 42 "$(find "$HOME_DIR" ! -type d | wc -l | tr -d ' ')"

# ---------------------------------------------------------------------------
echo
echo "B. Each run refreshes the set"
# ---------------------------------------------------------------------------
echo stale > "$STORE/skills/openspec-propose/SKILL.md"
mkdir "$STORE/skills/openspec-gone"; echo x > "$STORE/skills/openspec-gone/SKILL.md"
for h in claude vibe; do ln -s "$STORE/skills/openspec-gone" "$HOME_DIR/$(dir_of "$h")/openspec-gone"; done
rerun claude
grep -q '^name: openspec-propose' "$HOME_DIR/.claude/skills/openspec-propose/SKILL.md" \
  && ok "old content is replaced" || bad "old content is replaced" "still stale"
is "a skill that is no longer generated leaves no link, on hosts not requested either" "" "$(dangling)"
is "the host that was not requested keeps its seven" "" "$(missing vibe)"

# ---------------------------------------------------------------------------
echo
echo "C. What OpenSpec 1 left is removed, for the hosts that are bound"
# ---------------------------------------------------------------------------
# old_host <host> <dir in store> — the layout binder 1.1.0 left for a host.
old_host() {
  local h="$1" src="$2" s
  mkdir -p "$STORE/$h/openspec" "$STORE/$h/$src/commands/opsx" "$HOME_DIR/$(dir_of "$h")"
  echo 'schema: spec-driven' > "$STORE/$h/openspec/config.yaml"
  for s in openspec-propose openspec-explore openspec-retired; do
    mkdir -p "$STORE/$h/$src/skills/$s"; echo old > "$STORE/$h/$src/skills/$s/SKILL.md"
    ln -s "$STORE/$h/$src/skills/$s" "$HOME_DIR/$(dir_of "$h")/$s"
  done
  echo old > "$STORE/$h/$src/commands/opsx/apply.md"; echo old > "$STORE/$h/$src/commands/opsx-apply.md"
}
old_machine() {
  scratch
  old_host claude .claude; old_host opencode .opencode; old_host omp .omp; old_host vibe .vibe
  mkdir -p "$HOME_DIR/.claude/commands" "$HOME_DIR/.config/opencode/commands" "$HOME_DIR/.agents/commands"
  ln -s "$STORE/claude/.claude/commands/opsx" "$HOME_DIR/.claude/commands/opsx"
  ln -s "$STORE/opencode/.opencode/commands/opsx-apply.md" "$HOME_DIR/.config/opencode/commands/opsx-apply.md"
  ln -s "$STORE/omp/.omp/commands/opsx-apply.md" "$HOME_DIR/.agents/commands/opsx-apply.md"
}
old_machine
echo mine > "$HOME_DIR/.config/opencode/commands/opsx-mine.md"
ln -s "$HOME_DIR/.config/opencode/commands/opsx-mine.md" "$HOME_DIR/.config/opencode/commands/opsx-link.md"
echo mine > "$STORE/opencode/note.txt"
mkdir -p "$STORE/opencode/.opencode/skills/my-own" "$TMP/foreign"; echo mine > "$STORE/opencode/.opencode/skills/my-own/SKILL.md"
ln -s "$STORE/../foreign" "$HOME_DIR/.config/opencode/skills/openspec-user"
rerun claude opencode omp
is "exits zero" 0 "$RC"
for h in claude opencode omp; do is "$h: moved to the shared set" "" "$(missing "$h")"; done
is "no opsx command link of ours is left" "" "$(find "$HOME_DIR" -type l -lname "$STORE/*opsx*")"
is "a command file and a link that are not ours stay" "mine mine" \
  "$(cat "$HOME_DIR/.config/opencode/commands/opsx-mine.md" "$HOME_DIR/.config/opencode/commands/opsx-link.md" | xargs)"
[ ! -e "$STORE/claude" ] && [ ! -e "$STORE/omp" ] && ok "the old store directories are gone" || bad "the old store directories are gone" "$(ls "$STORE")"
is "somebody's own files in an old store directory stay, alone" "./.opencode/skills/my-own/SKILL.md ./note.txt" \
  "$(cd "$STORE/opencode" && find . -type f | sort | xargs)"
[ -L "$HOME_DIR/.config/opencode/skills/openspec-user" ] && ok "a link that leaves the store through .. is not ours" \
  || bad "a link that leaves the store through .. is not ours" "removed"
is "vibe, not requested, still resolves to its old skills" old "$(cat "$HOME_DIR/.vibe/skills/openspec-propose/SKILL.md")"
is "nothing dangles" "" "$(dangling)"

scratch; mkdir -p "$STORE" "$TMP/away/.claude/skills/openspec-x" "$TMP/away2/openspec-mine"
echo mine > "$TMP/away/.claude/skills/openspec-x/SKILL.md"; echo mine > "$TMP/away2/openspec-mine/SKILL.md"
ln -s "$TMP/away" "$STORE/claude"; rerun claude
ln -s "$TMP/away/.claude" "$STORE/.tmp" && rm "$STORE/claude" && mkdir "$STORE/claude" && mv "$STORE/.tmp" "$STORE/claude/.claude"; rerun claude
rm -rf "$STORE/skills"; ln -s "$TMP/away2" "$STORE/skills"; rerun claude
[ "$RC" -ne 0 ] && [ "$(cat "$TMP/away/.claude/skills/openspec-x/SKILL.md" "$TMP/away2/openspec-mine/SKILL.md" 2>/dev/null | xargs)" = "mine mine" ] \
  && ok "a symlink inside the store does not lead the clean-up out of it" || bad "a symlink inside the store does not lead the clean-up out of it" "exit $RC" "$OUT"

# ---------------------------------------------------------------------------
echo
echo "D. Codex prompts: the CLI removes its own, after the new skills are linked"
# ---------------------------------------------------------------------------
# The wrapper records what the binder lets the CLI see, then runs it.
REAL_OPENSPEC=$(command -v openspec); mkdir "$TMP/wrap"
cat > "$TMP/wrap/openspec" <<EOF
#!/usr/bin/env bash
printf '%s|%s|%s\n' "\$HOME" "\$CODEX_HOME" "\$(ls "\$WATCH" 2>/dev/null | wc -l | tr -d ' ')" >> "$TMP/calls"
exec "$REAL_OPENSPEC" "\$@"
EOF
chmod +x "$TMP/wrap/openspec"
scratch; mkdir -p "$HOME_DIR/.codex/prompts"
echo edited > "$HOME_DIR/.codex/prompts/opsx-apply.md"; echo mine > "$HOME_DIR/.codex/prompts/review.md"
export WATCH="$HOME_DIR/.codex/skills"
PATH="$TMP/wrap:$PATH" rerun codex
is "exits zero" 0 "$RC"
is "two calls: generate, then clean up" 2 "$(wc -l < "$TMP/calls" | tr -d ' ')"
grep -qv "^$STORE/" "$TMP/calls" && bad "both run in a home inside the store" "$(cat "$TMP/calls")" || ok "both run in a home inside the store"
case "$(sed -n 1p "$TMP/calls" | cut -d'|' -f2)" in "$STORE"/*) ok "generation does not see the Codex home" ;; *) bad "generation does not see the Codex home" "$(cat "$TMP/calls")" ;; esac
is "the clean-up sees it, with seven skills linked" "$HOME_DIR/.codex|7" "$(sed -n 2p "$TMP/calls" | cut -d'|' -f2,3)"
is "an edited prompt and a foreign one stay" "edited mine" "$(cat "$HOME_DIR/.codex/prompts/opsx-apply.md" "$HOME_DIR/.codex/prompts/review.md" | xargs)"
printf '%s' "$OUT" | grep -q 'opsx-apply.md' && ok "the prompt that stays is named" || bad "the prompt that stays is named" "$OUT"
sed -i.bak "s#^exec#case \"\$CODEX_HOME\" in \"$HOME_DIR\"/*) exit 1 ;; esac; exec#" "$TMP/wrap/openspec"
PATH="$TMP/wrap:$PATH" rerun codex
[ "$RC" -ne 0 ] && printf '%s' "$OUT" | grep -q 'could not clean up' && [ -z "$(missing codex)" ] \
  && ok "a clean-up that fails is reported, the skills stay bound" || bad "a clean-up that fails is reported, the skills stay bound" "exit $RC" "$OUT"

# ---------------------------------------------------------------------------
echo
echo "E. When the CLI cannot generate, nothing changes"
# ---------------------------------------------------------------------------
# fails_clean <what> <openspec script body>
fails_clean() {
  old_machine; mkdir -p "$HOME_DIR/.codex/prompts"; echo old > "$HOME_DIR/.codex/prompts/opsx-apply.md"
  mkdir -p "$TMP/stub"; printf '#!/usr/bin/env bash\n[ "$1" = --version ] && { echo 1.6.0; exit; }\n%s\n' "$2" > "$TMP/stub/openspec"; chmod +x "$TMP/stub/openspec"
  before=$(cd "$TMP" && find "home-$CASE_N" "store-$CASE_N" -exec ls -ld {} \; | sort)
  PATH="$TMP/stub:$PATH" rerun claude opencode codex
  [ "$RC" -ne 0 ] && ok "$1: exits non-zero" || bad "$1: exits non-zero" "$OUT"
  after=$(cd "$TMP" && find "home-$CASE_N" "store-$CASE_N" -exec ls -ld {} \; | sort)
  [ "$(printf '%s' "$before" | awk '{print $1,$5,$9,$10,$11}')" = "$(printf '%s' "$after" | awk '{print $1,$5,$9,$10,$11}')" ] \
    && ok "$1: home and store are as they were" || bad "$1: home and store are as they were" "$(diff <(echo "$before") <(echo "$after") | head -5)"
  printf '%s' "$OUT" | grep -q '1\.6\.0' && ok "$1: names the installed version" || bad "$1: names the installed version" "$OUT"
}
fails_clean "a CLI without --scope" "echo \"error: unknown option '--scope'\" >&2; exit 1"
printf '%s' "$OUT" | grep -q "unknown option" && ok "and passes on what the CLI said" || bad "and passes on what the CLI said" "$OUT"
fails_clean "a CLI that leaves half a set" 'mkdir -p .agents/skills/openspec-propose; echo x > .agents/skills/openspec-propose/SKILL.md'

scratch
OUT=$( PATH="/usr/bin:/bin" "$BINDER" --home "$HOME_DIR" --store "$STORE" --host claude 2>&1 ); RC=$?
[ "$RC" -ne 0 ] && printf '%s' "$OUT" | grep -q 'openspec is not installed' && [ -z "$(ls -A "$HOME_DIR")" ] \
  && ok "without openspec it says so and binds nothing" || bad "without openspec it says so and binds nothing" "exit $RC" "$OUT"

# ---------------------------------------------------------------------------
echo
echo "F. Entries that are not ours stay, and the count is what was bound"
# ---------------------------------------------------------------------------
scratch; D="$HOME_DIR/.claude/skills"; mkdir -p "$D/openspec-propose" "$D/somebody-elses" "$TMP/other"
echo foreign > "$D/openspec-propose/SKILL.md"; echo foreign > "$TMP/other/SKILL.md"
ln -s "$TMP/other" "$D/openspec-explore"
rerun claude
[ "$RC" -ne 0 ] && ok "a collision exits non-zero" || bad "a collision exits non-zero" "$OUT"
is "a foreign directory and link under our names stay" "foreign foreign" "$(cat "$D/openspec-propose/SKILL.md" "$D/openspec-explore/SKILL.md" | xargs)"
is "both collisions are named" 2 "$(printf '%s\n' "$OUT" | grep -c 'collision: .*openspec-')"
printf '%s' "$OUT" | grep -q 'skills: 5 bound' && ok "five are reported bound, not seven" || bad "five are reported bound, not seven" "$OUT"
[ -d "$D/somebody-elses" ] && ok "an unrelated skill is untouched" || bad "an unrelated skill is untouched" "gone"

scratch; mkdir -p "$HOME_DIR/.claude/skills"; chmod a-w "$HOME_DIR/.claude/skills"
rerun claude
chmod u+w "$HOME_DIR/.claude/skills"
printf '%s' "$OUT" | grep -q 'could not link' && [ "$RC" -ne 0 ] \
  && ok "a link that cannot be created is named" || bad "a link that cannot be created is named" "exit $RC" "$OUT"

# ---------------------------------------------------------------------------
echo
echo "G. A flag with no value is a usage error, not a shell error (code review I2)"
# ---------------------------------------------------------------------------
# install.sh:328 fixes exactly this and carries a regression test for it — "a
# bare --host is a usage error, not a shell error". The sibling install.sh CALLS
# never got the same fix: `set -u` is on and each arm shifts 2 without checking
# $#, so `--host` alone aborted with `line 49: $2: unbound variable`. A shell
# error names the implementation's line number rather than the operator's
# mistake, and exits with a status the caller cannot tell apart from a crash.
for flag in --host --store --home; do
  OUT=$( "$BINDER" "$flag" 2>&1 ); RC=$?
  [ "$RC" -ne 0 ] \
    && ok "a bare $flag exits non-zero" \
    || bad "a bare $flag exits non-zero" "it exited 0"
  printf '%s' "$OUT" | grep -q 'unbound variable' \
    && bad "a bare $flag is a usage error, not a shell error" "$(printf '%s' "$OUT" | head -1)" \
    || ok "a bare $flag is a usage error, not a shell error"
  printf '%s' "$OUT" | grep -q -- "$flag" \
    && ok "a bare $flag names the flag that was incomplete" \
    || bad "a bare $flag names the flag that was incomplete" "$(printf '%s' "$OUT" | head -1)"
done

OUT=$( "$BINDER" --home "$TMP" --store "" --host claude 2>&1 ); RC=$?
[ "$RC" -eq 2 ] && ok "an empty --store is refused: the store is removed and rewritten" || bad "an empty --store is refused" "exit $RC" "$OUT"

# ---------------------------------------------------------------------------
echo
echo "H. --check counts what is bound and writes nothing"
# ---------------------------------------------------------------------------
check_mode() { OUT=$( PATH="${CHECK_PATH:-$PATH}" "$BINDER" --check --home "$HOME_DIR" --store "$STORE" "$@" 2>&1 ); RC=$?; }
says() { printf '%s\n' "$OUT" | grep -qE "^ *$1: $2 of 7 openspec skills bound"; }
fresh $ALL; check_mode
n=0; for h in $ALL; do says "$h" 7 && n=$((n + 1)); done
is "all six hosts have 7 of 7 after a bind" "0 6" "$RC $n"

D="$HOME_DIR/.vibe/skills"
ln -s "$TMP/other" "$D/openspec-change-review"
check_mode --host vibe
says vibe 7 && ok "openspec-change-review is not counted" || bad "openspec-change-review is not counted" "$OUT"
rm "$D/openspec-propose"; ln -s "$TMP/other" "$D/openspec-propose"
rm "$D/openspec-explore"; mkdir "$D/openspec-explore"; echo x > "$D/openspec-explore/SKILL.md"
check_mode --host vibe
says vibe 5 && ok "a foreign link and a copy are not counted" || bad "a foreign link and a copy are not counted" "$OUT"
rm -rf "$STORE/skills/openspec-sync-specs"
mkdir "$STORE/skills/openspec-extra"; echo x > "$STORE/skills/openspec-extra/SKILL.md"; ln -s "$STORE/skills/openspec-extra" "$D/openspec-extra"
check_mode --host vibe
says vibe 4 && ok "a dangling link is not counted, and an extra skill does not hide it" || bad "a dangling link is not counted, and an extra skill does not hide it" "$OUT"

old_machine; check_mode --host claude
says claude 0 && ok "links from OpenSpec 1 do not count" || bad "links from OpenSpec 1 do not count" "$OUT"

scratch; CHECK_PATH="/usr/bin:/bin" check_mode
n=0; for h in $ALL; do says "$h" 0 && n=$((n + 1)); done
is "on an empty home it reports all six, without openspec, and exits 0" "0 6" "$RC $n"
[ -z "$(ls -A "$HOME_DIR")" ] && [ ! -e "$STORE" ] && ok "the check writes nothing" || bad "the check writes nothing" "$(ls -A "$HOME_DIR")"

mkdir -p "$HOME_DIR/.agents/skills/openspec-propose"; echo global > "$HOME_DIR/.agents/skills/openspec-propose/SKILL.md"
check_mode
printf '%s' "$OUT" | grep -q 'second set.*\.agents/skills' && ok "a set of the CLI's global scope is reported" || bad "a set of the CLI's global scope is reported" "$OUT"
rerun vibe
printf '%s' "$OUT" | grep -q 'second set.*\.agents/skills' && [ "$RC" -eq 0 ] && [ "$(cat "$HOME_DIR/.agents/skills/openspec-propose/SKILL.md")" = global ] \
  && ok "by a run too, which leaves it alone" || bad "by a run too, which leaves it alone" "exit $RC" "$OUT"

echo
echo "  passed: $pass   failed: $fail"
[ "$fail" -eq 0 ]
