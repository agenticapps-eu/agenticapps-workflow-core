#!/usr/bin/env bash
# bind-openspec-tools.sh — bind the openspec CLI's skills into each host's
# MACHINE-level directory, so no repository has to carry them.
#
# bind-openspec-tools-version: 2.0.0
#
#   bind-openspec-tools.sh --host claude --host opencode
#     [--store DIR]   where the generated skills persist (default ~/.agenticapps/openspec-tools)
#     [--home DIR]    the home to bind into (default $HOME)
#     [--check]       report what is bound, for every host when none is named;
#                     writes nothing and needs no openspec
#
# Needs OpenSpec 2. It generates one set of skills for all hosts, on every run,
# and links it from <store>/skills into the directory each host reads. The CLI's
# own global scope would do something similar in ~/.agents/skills; ADR-0044 says
# why it is not used.

set -uo pipefail

STORE="${HOME}/.agenticapps/openspec-tools"
BIND_HOME="$HOME"
HOSTS=""
CHECK=0
rc=0

ALL_HOSTS="claude codex opencode pi omp vibe"
# What OpenSpec 2.5.0 generates by default. A set that lacks one is not bound,
# and --check counts these names because it must not call the CLI.
SKILLS="openspec openspec-apply-change openspec-archive-change openspec-explore openspec-propose openspec-sync-specs openspec-update-change"

# `set -u` is on, so an arm that shifts 2 without checking $# aborts on an unset
# $2 with a shell error naming THIS file's line number instead of the operator's
# mistake. An empty value is refused too: the store is removed and rewritten.
need() { [ "$1" -ge 2 ] && [ -n "$4" ] || { printf 'bind-openspec-tools: %s needs %s\n' "$2" "$3" >&2; exit 2; }; }

while [ $# -gt 0 ]; do
  case "$1" in
    --host)  need $# --host  "a host name" "${2:-}";  HOSTS="$HOSTS $2"; shift 2 ;;
    --store) need $# --store "a directory" "${2:-}";  STORE="$2";        shift 2 ;;
    --home)  need $# --home  "a directory" "${2:-}";  BIND_HOME="$2";    shift 2 ;;
    --check) CHECK=1; shift ;;
    *) printf 'bind-openspec-tools: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

[ "$CHECK" = 1 ] && [ -z "$HOSTS" ] && HOSTS="$ALL_HOSTS"
[ -n "$HOSTS" ] || { printf 'bind-openspec-tools: no --host given\n' >&2; exit 2; }

note() { printf '  %s\n' "$1"; }

# host : its skill directory : where binder 1.x put commands : its directory in
# the store of binder 1.x
where() {
  cmds=""
  case "$1" in
    claude)   skills=.claude/skills;          cmds=.claude/commands;          src=.claude ;;
    codex)    skills=.codex/skills;           src=.codex ;;
    opencode) skills=.config/opencode/skills; cmds=.config/opencode/commands; src=.opencode ;;
    pi)       skills=.pi/agent/skills;        src=.pi ;;
    # From omp's own dist: "NEVER edit user-authored skills under ~/.omp/agent/skills".
    omp)      skills=.omp/agent/skills;       cmds=.agents/commands;          src=.omp ;;
    # Vibe loads ~/.vibe/skills and ~/.agents/skills (3.2.9, user_skills_dirs).
    # The first is its own: omp reads the second and would see a second set.
    vibe)     skills=.vibe/skills;            src=.vibe ;;
    *) return 1 ;;
  esac
}

# link <src> <dst> — symlink, never copy. Returns 0 only for a link that now
# exists, because the caller counts by it.
link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ]; then
    [ "$(readlink "$dst")" = "$src" ] && return 0
    note "collision: $dst already links elsewhere — left alone"
    rc=1
    return 1
  fi
  if [ -e "$dst" ]; then
    note "collision: $dst exists and is not ours — left alone"
    rc=1
    return 1
  fi
  mkdir -p "$(dirname "$dst")" && ln -s "$src" "$dst" && return 0
  note "could not link $dst"
  rc=1
  return 1
}

# run_openspec <CODEX_HOME> — in the scratch project, with a scratch home: init
# writes its project list and settings into the home it is given.
run_openspec() (
  cd "$tmp/project" && unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME &&
    HOME="$tmp/home" CODEX_HOME="$1" OPENSPEC_TELEMETRY=0 CI=1 \
      openspec init --scope project --tools codex </dev/null 2>&1
)

generate() {
  local out s
  mkdir -p "$STORE" && tmp="$(mktemp -d "$STORE/.new.XXXXXX")" && mkdir "$tmp/home" "$tmp/project" || return 1
  out="$(run_openspec "$tmp/home/.codex")" || { note "$(printf '%s\n' "$out" | tail -1)"; return 1; }
  for s in $SKILLS; do
    [ -f "$tmp/project/.agents/skills/$s/SKILL.md" ] || { note "openspec generated no skill $s"; return 1; }
  done
}

# drop_old <host is bound> — remove our links that this run does not want: for
# a bound host all but those into the current set, for another only dead ones.
drop_old() {
  local p t
  for p in "$BIND_HOME/$skills"/openspec* "$BIND_HOME/${cmds:-$skills}"/opsx "$BIND_HOME/${cmds:-$skills}"/opsx-*.md; do
    [ -L "$p" ] || continue
    t="$(readlink "$p")"
    case "$t" in */../*) continue ;; "$STORE"/*) ;; *) continue ;; esac
    if [ -e "$p" ] && { [ "$1" = 0 ] || [ "$t" = "$STORE/skills/${p##*/}" ]; }; then continue; fi
    rm "$p" || rc=1
  done
}

second_set() {
  local s n=0
  for s in $SKILLS; do [ -e "$BIND_HOME/.agents/skills/$s" ] && n=$((n + 1)); done
  [ "$n" = 0 ] || note "second set: $n openspec skills in ~/.agents/skills, which several hosts read too — not ours, left alone"
}

if [ "$CHECK" = 1 ]; then
  for host in $HOSTS; do
    where "$host" || { note "$host: unknown host, skipped"; rc=1; continue; }
    n=0
    for s in $SKILLS; do
      # By name and target: core's own openspec-change-review lives here too.
      [ "$(readlink "$BIND_HOME/$skills/$s")" = "$STORE/skills/$s" ] && [ -f "$BIND_HOME/$skills/$s/SKILL.md" ] && n=$((n + 1))
    done
    note "$host: $n of 7 openspec skills bound in ~/$skills"
  done
  second_set
  exit $rc
fi

command -v openspec >/dev/null 2>&1 || {
  printf 'bind-openspec-tools: openspec is not installed, and it generates what this binds\n' >&2
  exit 1
}

tmp=""
trap '[ -z "$tmp" ] || rm -rf "$tmp"' EXIT
generate || {
  note "openspec $(OPENSPEC_TELEMETRY=0 openspec --version 2>/dev/null) did not generate the skills; OpenSpec 2 is needed. Nothing was changed."
  exit 1
}
[ ! -L "$STORE/skills" ] && mkdir -p "$STORE/skills" && rm -rf "${STORE:?}"/skills/openspec* && mv "$tmp"/project/.agents/skills/openspec* "$STORE/skills/" ||
  { note "could not replace the skills in $STORE/skills"; exit 1; }

for host in $HOSTS; do where "$host" || { note "$host: unknown host, skipped"; rc=1; }; done

for host in $ALL_HOSTS; do
  where "$host"
  case " $HOSTS " in *" $host "*) ;; *) drop_old 0; continue ;; esac
  printf '%s\n' "$host"
  drop_old 1
  n=0
  for s in "$STORE"/skills/openspec*; do
    link "$s" "$BIND_HOME/$skills/${s##*/}" && n=$((n + 1))
  done
  note "skills: $n bound into ~/$skills"

  # What init 1.x wrote for this host, file by file. Anything else in there
  # stays, and a symlink is not followed out of the store.
  old="$STORE/$host"
  if [ -d "$old" ] && [ -z "$(find "$old" "$old/$src" "$old/$src/skills" "$old/$src/commands" "$old/$src/commands/opsx" "$old/openspec" -maxdepth 0 -type l 2>/dev/null)" ]; then
    rm -f "$old/$src"/skills/openspec-*/SKILL.md "$old/$src"/commands/opsx/*.md "$old/$src"/commands/opsx-*.md \
      "$old/$src"/prompts/opsx-*.md "$old/openspec/config.yaml"
    find "$old" -depth -type d -empty -delete
  fi

  # init 1.x wrote Codex prompts into the real home. The CLI knows its own texts,
  # removes those and keeps edited ones.
  if [ "$host" = codex ] && ls "$BIND_HOME"/.codex/prompts/opsx-*.md >/dev/null 2>&1; then
    if run_openspec "$BIND_HOME/.codex" >/dev/null; then
      for s in "$BIND_HOME"/.codex/prompts/opsx-*.md; do
        [ -e "$s" ] && note "kept $s: edited, or not written by openspec"
      done
    else
      note "openspec could not clean up ~/.codex/prompts"
      rc=1
    fi
  fi
done
second_set

exit $rc
