#!/usr/bin/env bash
# bind-openspec-tools.test.sh — the machine-level openspec binding, test-first.
#
# Covers fresh-clone-needs-nothing tasks 9.1-9.6. Written and observed RED before
# reference-implementations/openspec-tools/bind-openspec-tools.sh existed.
#
# The REAL `openspec` CLI does the generating here, deliberately. The per-host
# shapes are the whole difficulty of this task — claude nests its commands,
# opencode flattens them, codex emits none — so a doubled generator would be a
# test of my assumptions rather than of the hosts. Everything it writes lands in
# a scratch store and a scratch HOME; nothing touches the real machine.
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

# ---------------------------------------------------------------------------
echo "A. claude — nested command directory (task 9.1)"
# ---------------------------------------------------------------------------
fresh claude
[ "$RC" -eq 0 ] && ok "exits zero" || bad "exits zero" "got $RC" "$(printf '%s' "$OUT" | head -3)"

[ -L "$HOME_DIR/.claude/skills/openspec-propose" ] \
  && ok "a skill is bound by symlink (task 9.4)" \
  || bad "a skill is bound by symlink (task 9.4)" "missing, or copied rather than linked"

case "$(readlink "$HOME_DIR/.claude/skills/openspec-propose" 2>/dev/null)" in
  "$STORE"/*) ok "the skill link points into the store" ;;
  *) bad "the skill link points into the store" \
         "target: $(readlink "$HOME_DIR/.claude/skills/openspec-propose" 2>/dev/null)" ;;
esac

[ -e "$HOME_DIR/.claude/commands/opsx/propose.md" ] \
  && ok "claude's nested opsx commands resolve" \
  || bad "claude's nested opsx commands resolve" \
         "expected .claude/commands/opsx/propose.md"

# ---------------------------------------------------------------------------
echo
echo "B. opencode — flat, hyphenated commands (task 9.1)"
# ---------------------------------------------------------------------------
fresh opencode
[ "$RC" -eq 0 ] && ok "exits zero" || bad "exits zero" "got $RC" "$(printf '%s' "$OUT" | head -3)"
[ -L "$HOME_DIR/.config/opencode/skills/openspec-propose" ] \
  && ok "skills bind into ~/.config/opencode/skills" \
  || bad "skills bind into ~/.config/opencode/skills" "missing"
[ -e "$HOME_DIR/.config/opencode/commands/opsx-propose.md" ] \
  && ok "commands bind flat as opsx-propose.md, not into a directory" \
  || bad "commands bind flat as opsx-propose.md, not into a directory" \
         "opencode's shape is flat and hyphenated; claude's is nested"
[ ! -e "$HOME_DIR/.config/opencode/commands/opsx/propose.md" ] \
  && ok "claude's nested shape is NOT applied to opencode" \
  || bad "claude's nested shape is NOT applied to opencode" \
         "one pattern was applied to two hosts that do not share it"

# ---------------------------------------------------------------------------
echo
echo "C. codex — a real prompt directory with nothing to put in it (task 9.5)"
# ---------------------------------------------------------------------------
fresh codex
[ "$RC" -eq 0 ] \
  && ok "an empty command surface is not a failed install" \
  || bad "an empty command surface is not a failed install" "got $RC" "$(printf '%s' "$OUT" | head -3)"
[ -L "$HOME_DIR/.codex/skills/openspec-propose" ] \
  && ok "codex skills are bound" || bad "codex skills are bound" "missing"
[ -z "$(ls -A "$HOME_DIR/.codex/prompts" 2>/dev/null)" ] \
  && ok "nothing is invented for codex's prompt directory" \
  || bad "nothing is invented for codex's prompt directory" \
         "the CLI generates no codex commands, so there is nothing to bind"
printf '%s' "$OUT" | grep -qi 'codex' \
  && ok "the empty command surface is reported" \
  || bad "the empty command surface is reported" "silence makes it indistinguishable from success"

# ---------------------------------------------------------------------------
echo
echo "D. pi — no bindable command directory anywhere (tasks 9.2, 9.2a)"
# ---------------------------------------------------------------------------
fresh pi
[ "$RC" -eq 0 ] && ok "exits zero" || bad "exits zero" "got $RC" "$(printf '%s' "$OUT" | head -3)"
[ -L "$HOME_DIR/.pi/agent/skills/openspec-propose" ] \
  && ok "pi skills bind into ~/.pi/agent/skills" \
  || bad "pi skills bind into ~/.pi/agent/skills" "missing — note this is the corrected path, not .agents/skills"

# The measurement: pi has no global prompt directory and names none in its
# settings. It installs extensions as packages. Creating one here would be the
# same inference that left pi bound to a directory it never read.
[ ! -e "$HOME_DIR/.pi/agent/prompts" ] && [ ! -e "$HOME_DIR/.pi/prompts" ] \
  && ok "no prompt directory is invented for pi" \
  || bad "no prompt directory is invented for pi" \
         "pi writes .pi/prompts INSIDE a repo; that is not evidence about ~/"
printf '%s' "$OUT" | grep -qi 'unverified\|unconfirmed' \
  && ok "pi's command surface is recorded unverified" \
  || bad "pi's command surface is recorded unverified" "$(printf '%s' "$OUT" | head -3)"

# ---------------------------------------------------------------------------
echo
echo "E. omp — established from its own source, no longer unverified"
# ---------------------------------------------------------------------------
# omp is @oh-my-pi/pi-coding-agent. Its own dist names the directories it reads:
#   "NEVER edit user-authored skills under ~/.omp/agent/skills or .omp/skills"
#   "Load commands from .agent/commands and .agents/commands (project walk-up
#    + user home)"
# That is source evidence about what the host loads, which is what this change's
# requirement asks for — not a directory's existence, and not symmetry with pi.
fresh omp
[ "$RC" -eq 0 ] && ok "exits zero" || bad "exits zero" "got $RC" "$(printf '%s' "$OUT" | head -3)"

[ -L "$HOME_DIR/.omp/agent/skills/openspec-propose" ] \
  && ok "omp skills bind into ~/.omp/agent/skills" \
  || bad "omp skills bind into ~/.omp/agent/skills" "missing"

# omp also reads ~/.claude/commands and ~/.config/opencode/commands, so it would
# inherit opsx from those if they happen to be bound. It gets its own anyway:
# otherwise omp works only on machines where another host was also requested.
[ -e "$HOME_DIR/.agents/commands/opsx-propose.md" ] \
  && ok "omp commands bind into ~/.agents/commands, so omp stands alone" \
  || bad "omp commands bind into ~/.agents/commands, so omp stands alone" \
         "omp would then depend on claude or opencode also being installed"

printf '%s' "$OUT" | grep -qi 'unverified\|unconfirmed' \
  && bad "omp is no longer reported unverified" \
         "its source establishes both directories: $(printf '%s' "$OUT" | head -3)" \
  || ok "omp is no longer reported unverified"

# ---------------------------------------------------------------------------
echo
echo "F. Binding is idempotent and never copies (tasks 9.4, and the install-twice rule)"
# ---------------------------------------------------------------------------
fresh claude opencode
first=$(cd "$HOME_DIR" && find . -type l | sort | md5 -q 2>/dev/null || cd "$HOME_DIR" && find . -type l | sort | md5sum)
rerun claude opencode
second=$(cd "$HOME_DIR" && find . -type l | sort | md5 -q 2>/dev/null || cd "$HOME_DIR" && find . -type l | sort | md5sum)
[ "$RC" -eq 0 ] && ok "second run exits zero" || bad "second run exits zero" "got $RC"
# The count guard is not decoration: comparing two EMPTY link sets is equal, so
# without it this assertion passes for a binder that binds nothing at all.
links_now=$(cd "$HOME_DIR" && find . -type l | wc -l | tr -d ' ')
[ "$first" = "$second" ] && [ "$links_now" -gt 0 ] \
  && ok "second run binds the same set" \
  || bad "second run binds the same set" "changed, or nothing was bound at all ($links_now links)"

copied=$(cd "$HOME_DIR" && find . -name 'openspec-*' -type d -not -type l 2>/dev/null | head -3)
[ -z "$copied" ] && ok "no skill is copied — every one is a link" \
  || bad "no skill is copied — every one is a link" "copied: $copied"

# ---------------------------------------------------------------------------
echo
echo "G. It leaves another tool's entries alone (co-tenancy)"
# ---------------------------------------------------------------------------
fresh claude
mkdir -p "$HOME_DIR/.claude/skills/somebody-elses"
printf 'not ours\n' > "$HOME_DIR/.claude/skills/somebody-elses/SKILL.md"
rerun claude
[ -f "$HOME_DIR/.claude/skills/somebody-elses/SKILL.md" ] \
  && ok "an unrelated skill is untouched" || bad "an unrelated skill is untouched" "it was removed"

# A name collision with a foreign entry is reported, never silently replaced —
# pi's skill directory is populated by another tool, so this is not theoretical.
rm -rf "$HOME_DIR/.claude/skills/openspec-propose"
mkdir -p "$HOME_DIR/.claude/skills/openspec-propose"
printf 'foreign\n' > "$HOME_DIR/.claude/skills/openspec-propose/SKILL.md"
rerun claude
[ -f "$HOME_DIR/.claude/skills/openspec-propose/SKILL.md" ] \
  && grep -q foreign "$HOME_DIR/.claude/skills/openspec-propose/SKILL.md" 2>/dev/null \
  && ok "a foreign entry under our own name is not overwritten" \
  || bad "a foreign entry under our own name is not overwritten" \
         "another tool's file was replaced by our link"
printf '%s' "$OUT" | grep -qi 'collision\|exists\|refus\|skip' \
  && ok "the collision is reported" || bad "the collision is reported" "$(printf '%s' "$OUT" | head -3)"

# ---------------------------------------------------------------------------
echo
echo "H. The generator is a prerequisite, and its absence is named (task 9.3)"
# ---------------------------------------------------------------------------
CASE_N=$((CASE_N + 1))
HOME_DIR="$TMP/home-$CASE_N"; STORE="$TMP/store-$CASE_N"; mkdir -p "$HOME_DIR"
OUT=$( PATH="/usr/bin:/bin" "$BINDER" --home "$HOME_DIR" --store "$STORE" --host claude 2>&1 ); RC=$?
[ "$RC" -ne 0 ] && ok "refuses when openspec is unavailable" \
  || bad "refuses when openspec is unavailable" "exited 0 with no generator"
printf '%s' "$OUT" | grep -qi 'openspec' \
  && ok "names openspec as the missing generator" || bad "names openspec as the missing generator" "$(printf '%s' "$OUT" | head -2)"
[ ! -e "$HOME_DIR/.claude/skills/openspec-propose" ] \
  && ok "binds nothing when it cannot generate" || bad "binds nothing when it cannot generate" "a link was made"

# ---------------------------------------------------------------------------
echo
echo "I. The reported count is what was bound, not what was attempted (code review I1)"
# ---------------------------------------------------------------------------
# Section G proved a collision is REPORTED. It never read the count on the next
# line, and the count was wrong: link() returned 0 on both collision paths, so
# the caller's `&& n=$((n + 1))` scored every refusal as a success. Measured
# before this was written — three colliding destinations printed three
# `collision: ... left alone` lines and then `skills: 3 bound`, having created
# no symlinks at all. A binder that reports binding what it declined to bind is
# worse than one that fails, because the operator has no reason to look.
fresh claude
foreign_n=0
for s in "$HOME_DIR"/.claude/skills/openspec-*; do
  [ -e "$s" ] || continue
  rm -rf "$s"; mkdir -p "$s"; printf 'foreign\n' > "$s/SKILL.md"
  foreign_n=$((foreign_n + 1))
done
[ "$foreign_n" -gt 0 ] \
  && ok "precondition: $foreign_n destinations made to collide" \
  || bad "precondition: destinations made to collide" "the first run bound nothing to collide with"
rerun claude
printf '%s' "$OUT" | grep -q 'skills: 0 bound' \
  && ok "a run that bound nothing reports zero, not the number it attempted" \
  || bad "a run that bound nothing reports zero, not the number it attempted" \
         "$(printf '%s' "$OUT" | grep 'skills:')"
[ -z "$(find "$HOME_DIR/.claude/skills" -maxdepth 1 -type l 2>/dev/null)" ] \
  && ok "and no symlink was in fact created" \
  || bad "and no symlink was in fact created" "a link exists despite every destination colliding"

# A link that cannot be created is a different failure from one that collided,
# and it was silent: `mkdir -p ... && ln -s ...` returned non-zero, the caller
# declined to count it, and nothing said why.
#
# The links must be ABSENT and the directory unwritable. Leaving the first run's
# links in place tested nothing: link() found them already pointing where they
# should and returned 0 on its own merits, so the run reported "6 bound" and was
# right to. Caught by this assertion failing for the wrong reason.
fresh claude
rm -rf "$HOME_DIR"/.claude/skills/openspec-*
chmod a-w "$HOME_DIR/.claude/skills" 2>/dev/null
rerun claude
chmod u+w "$HOME_DIR/.claude/skills" 2>/dev/null
printf '%s' "$OUT" | grep -qi 'could not link\|failed' \
  && ok "a link that cannot be created is named, not passed over in silence" \
  || bad "a link that cannot be created is named, not passed over in silence" \
         "$(printf '%s' "$OUT" | head -4)"

# ---------------------------------------------------------------------------
echo
echo "J. A flag with no value is a usage error, not a shell error (code review I2)"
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

# ---------------------------------------------------------------------------
echo
echo "K. vibe - its own skill directory, no commands"
# ---------------------------------------------------------------------------
SIX="apply-change archive-change explore propose sync-specs update-change"
fresh vibe
[ "$RC" -eq 0 ] && ok "exits zero" || bad "exits zero" "got $RC" "$(printf '%s' "$OUT" | head -3)"
miss=""; for s in $SIX; do [ -e "$HOME_DIR/.vibe/skills/openspec-$s/SKILL.md" ] || miss="$miss $s"; done
[ -z "$miss" ] && ok "all six skills resolve in ~/.vibe/skills" || bad "all six skills resolve in ~/.vibe/skills" "missing:$miss"
[ "$(ls -A "$HOME_DIR")" = .vibe ] && [ "$(ls -A "$HOME_DIR/.vibe")" = skills ] \
  && ok "nothing else is written, ~/.agents/skills included" \
  || bad "nothing else is written, ~/.agents/skills included" "$(cd "$HOME_DIR" && find . -maxdepth 2 | head -5)"
printf '%s' "$OUT" | grep -q 'none generated for vibe' \
  && ok "the empty command surface is reported for vibe" \
  || bad "the empty command surface is reported for vibe" "$OUT"

fresh vibe omp
[ -L "$HOME_DIR/.omp/agent/skills/openspec-propose" ] && [ -L "$HOME_DIR/.vibe/skills/openspec-propose" ] \
  && [ ! -e "$HOME_DIR/.agents/skills" ] \
  && ok "with omp, each host has its own set and the shared directory none" \
  || bad "with omp, each host has its own set and the shared directory none" "$OUT"

mkdir -p "$HOME_DIR/.vibe/skills/mine"; printf 'x\n' > "$HOME_DIR/.vibe/AGENTS.md"; printf 'y\n' > "$HOME_DIR/.vibe/skills/mine/SKILL.md"
rerun vibe
[ "$RC" -eq 0 ] && [ "$(cat "$HOME_DIR/.vibe/AGENTS.md" "$HOME_DIR/.vibe/skills/mine/SKILL.md")" = "$(printf 'x\ny')" ] \
  && ok "the user's own files under ~/.vibe stay as they are" || bad "the user's own files under ~/.vibe stay as they are" "$OUT"

# ---------------------------------------------------------------------------
echo
echo "L. --check counts what is bound and writes nothing"
# ---------------------------------------------------------------------------
check_mode() { OUT=$( PATH="${CHECK_PATH:-$PATH}" "$BINDER" --check --home "$HOME_DIR" --store "$STORE" "$@" 2>&1 ); RC=$?; }
says() { printf '%s\n' "$OUT" | grep -qE "^ *$1: $2 of 6 openspec skills bound"; }
for h in claude codex opencode pi omp vibe; do
  fresh "$h"; check_mode --host "$h"
  [ "$RC" -eq 0 ] && says "$h" 6 && ok "$h: 6 of 6 after a bind" || bad "$h: 6 of 6 after a bind" "exit $RC" "$OUT"
done

fresh vibe
D="$HOME_DIR/.vibe/skills"
mkdir -p "$TMP/other"; printf 'x\n' > "$TMP/other/SKILL.md"
ln -s "$TMP/other" "$D/openspec-change-review"
check_mode --host vibe
says vibe 6 && ok "openspec-change-review is not counted" || bad "openspec-change-review is not counted" "$OUT"
rm "$D/openspec-propose"; ln -s "$TMP/other" "$D/openspec-propose"
rm "$D/openspec-explore"; mkdir "$D/openspec-explore"; printf 'x\n' > "$D/openspec-explore/SKILL.md"
check_mode --host vibe
says vibe 4 && ok "a foreign link and a copy are not counted" || bad "a foreign link and a copy are not counted" "$OUT"
rm -rf "$STORE/vibe/.vibe/skills/openspec-sync-specs"
check_mode --host vibe
says vibe 3 && ok "a dangling link is not counted" || bad "a dangling link is not counted" "$OUT"

mkdir -p "$STORE/vibe/.vibe/skills/openspec-extra"; printf 'x\n' > "$STORE/vibe/.vibe/skills/openspec-extra/SKILL.md"
ln -s "$STORE/vibe/.vibe/skills/openspec-extra" "$D/openspec-extra"
check_mode --host vibe
says vibe 3 && ok "a seventh skill does not hide a missing one" || bad "a seventh skill does not hide a missing one" "$OUT"

CASE_N=$((CASE_N + 1)); HOME_DIR="$TMP/home-$CASE_N"; STORE="$TMP/store-$CASE_N"; mkdir -p "$HOME_DIR"
CHECK_PATH="/usr/bin:/bin" check_mode
n=0; for h in claude codex opencode pi omp vibe; do says "$h" 0 && n=$((n + 1)); done
[ "$RC" -eq 0 ] && [ "$n" = 6 ] && ok "without a host it reports all six, needs no openspec and exits 0" \
  || bad "without a host it reports all six, needs no openspec and exits 0" "exit $RC, $n hosts" "$OUT"
[ -z "$(ls -A "$HOME_DIR")" ] && [ ! -e "$STORE" ] && ok "the check writes nothing" || bad "the check writes nothing" "$(ls -A "$HOME_DIR")"

echo
echo "  passed: $pass   failed: $fail"
[ "$fail" -eq 0 ]
