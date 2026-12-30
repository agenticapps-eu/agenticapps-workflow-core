#!/usr/bin/env bash
# shellcheck disable=SC2016  # jq programs are single-quoted on purpose
# bind-flow.sh — publish the flow scripts and bind their four session hooks.
#
#   bind-flow.sh [--check | --remove] --host <h> [--host <h> …]
#
# Publishes reference-implementations/flow/flow-* to ~/.agenticapps/bin through
# the shared installer (version marker `flow-version`), then, per host:
#   claude  ~/.claude/settings.json   SessionStart, SessionEnd, UserPromptSubmit and
#                                     Stop groups (ADR-0034, ADR-0036, ADR-0037)
#   codex   ~/.codex/hooks.json       the same, tagged "_source":"agenticapps-flow"
#   opencode  ~/.config/opencode/plugins/agenticapps-flow.js, a copy of
#             opencode-plugin.js, which calls the same scripts (ADR-0040). Ours when
#             it carries a flow-version; any other file of that name is left alone.
#   vibe    ~/.vibe/plugins/agenticapps-flow/, a copy of vibe-plugin/, which calls the
#           same scripts (ADR-0043). Ours when no part of it is a symlink and its
#           hooks.toml carries a flow-version. The user's hooks.toml is never read.
#   other   "<host>: no flow adapter" — scripts published, nothing bound
#
# Ownership is the exact command string: a group is ours when it has hooks and
# every one of them runs that command. Nothing else in the file is touched. A
# missing group is appended (Codex keys its trust by position, so nothing moves),
# a differing one is replaced where it stands, a duplicate is removed. Before a
# write the file is backed up to <file>.pre-flow.<n> (mode 600) and replaced
# atomically; a symlink is written through and its target keeps its mode. A file
# that does not parse, or whose hook lists are not lists, is left alone and the
# run exits 1. Codex trust state (config.toml) is never read or written.
#
#   --check   report each hook, and the plugin, as present, missing or different; write nothing
#   --remove  remove our groups (and an event key left empty); publish nothing
#
# Without jq it publishes the scripts, binds nothing, says so and exits 0. One
# writer at a time is assumed; install.sh is that writer.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SHARED="$HERE/../shared-install/install-shared-artifact.sh"
BIN="$HOME/.agenticapps/bin"
mode=bind hosts=""
while [ $# -gt 0 ]; do
  case "$1" in
    --check) mode=check; shift ;;
    --remove) mode=remove; shift ;;
    --host) [ $# -ge 2 ] || { echo "bind-flow: --host needs a value" >&2; exit 2; }; hosts="$hosts $2"; shift 2 ;;
    -h | --help) sed -n '2,33p' "$0"; exit 0 ;;
    *) echo "bind-flow: unknown argument $1" >&2; exit 2 ;;
  esac
done

rc=0 wrote=0

if [ "$mode" = bind ]; then
  for f in "$HERE"/flow-*; do
    n="$(basename "$f")"
    "$SHARED" "$f" "$BIN/$n" flow-version >/dev/null 2>&1
    case $? in 0 | 3) ;; *) echo "bind-flow: could not publish $n to $BIN"; rc=1 ;; esac
  done
  for t in bd wt gh rex; do
    command -v "$t" >/dev/null 2>&1 || echo "flow: $t is not on PATH — flow-start needs bd and wt; gh is for flow-done, rex for panes"
  done
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "flow hooks not bound: jq is missing"
  exit "$rc"
fi

# shellcheck disable=SC2016  # $HOME stays literal: the host expands it
cmd_for() { printf '$HOME/.agenticapps/bin/flow-session-%s --host %s' "$2" "$1"; }
group_for() {  # group_for <host> <start|end|prompt|stop>
  local t=30; { [ "$1/$2" = codex/end ] || [ "$2" = prompt ] || [ "$2" = stop ]; } && t=3
  jq -cn --arg c "$(cmd_for "$1" "$2")" --argjson t "$t" --arg h "$1" \
    '{hooks:[{type:"command", command:$c, timeout:$t}]} | if $h == "codex" then {_source:"agenticapps-flow"} + . else . end'
}
resolve() {  # follow symlinks to the file that is written
  local f="$1" l
  while [ -L "$f" ]; do
    l="$(readlink "$f")"
    case "$l" in /*) f="$l" ;; *) f="$(dirname "$f")/$l" ;; esac
  done
  printf '%s' "$f"
}
# GNU form first: GNU `stat -f` is filesystem status, and it prints that even
# when it fails, so the BSD form tried first leaves junk in the mode. BSD stat
# rejects -c and prints nothing to stdout.
mode_of() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }

JQ_DEFS='def owned($c): type == "object" and (.hooks | type) == "array" and (.hooks | length) > 0
           and all(.hooks[]; type == "object" and .command == $c);
         def idx($e; $c): [(.hooks[$e] // []) | to_entries[] | select(.value | owned($c)) | .key];'
JQ_OK='type == "object" and ((.hooks // {}) | type) == "object"
       and (((.hooks // {}).SessionStart // []) | type) == "array"
       and (((.hooks // {}).SessionEnd // []) | type) == "array"
       and (((.hooks // {}).UserPromptSubmit // []) | type) == "array"
       and (((.hooks // {}).Stop // []) | type) == "array"'
JQ_BIND="$JQ_DEFS"'
  .hooks //= {} | .hooks[$e] //= [] | idx($e; $c) as $i |
  if ($i | length) == 0 then .hooks[$e] += [$g]
  else .hooks[$e][$i[0]] = $g
     | .hooks[$e] |= [to_entries[] | select(.key as $k | $i[1:] | index($k) | not) | .value] end'
JQ_REMOVE="$JQ_DEFS"'
  if (.hooks[$e]? // null) == null then . else
    .hooks[$e] |= map(select(owned($c) | not)) | if (.hooks[$e] | length) == 0 then del(.hooks[$e]) else . end end'
JQ_STATE="$JQ_DEFS"'
  idx($e; $c) as $i | if ($i | length) == 0 then "missing"
  elif (.hooks[$e][$i[0]] == $g) and ($i | length) == 1 then "present" else "different" end'
JQ_OTHER='[(.hooks // {})[]? | .[]? | .hooks[]? | .command? // empty | strings
           | select(test("flow-session-")) | select(. != $a and . != $b and . != $p and . != $s)] | unique | .[]'

# bind_file <host> <file>
bind_file() {
  local h="$1" file="$2" target cur new e c g ev
  target="$(resolve "$file")"
  if [ -s "$target" ]; then cur="$(cat "$target")"; else cur='{}'; fi
  if ! printf '%s' "$cur" | jq -e "$JQ_OK" >/dev/null 2>&1; then
    echo "$h: $file does not parse as a hooks file, or its hook lists are not lists; left unchanged"
    rc=1; return
  fi
  new="$cur"
  for ev in SessionStart:start SessionEnd:end UserPromptSubmit:prompt Stop:stop; do
    e="${ev%%:*}"; c="$(cmd_for "$h" "${ev##*:}")"; g="$(group_for "$h" "${ev##*:}")"
    case "$mode" in
      check) echo "$h $e: $(printf '%s' "$cur" | jq -r --arg e "$e" --arg c "$c" --argjson g "$g" "$JQ_STATE")" ;;
      bind) new="$(printf '%s' "$new" | jq --arg e "$e" --arg c "$c" --argjson g "$g" "$JQ_BIND")" ;;
      remove) new="$(printf '%s' "$new" | jq --arg e "$e" --arg c "$c" "$JQ_REMOVE")" ;;
    esac
  done
  printf '%s' "$cur" | jq -r --arg a "$(cmd_for "$h" start)" --arg b "$(cmd_for "$h" end)" \
    --arg p "$(cmd_for "$h" prompt)" --arg s "$(cmd_for "$h" stop)" "$JQ_OTHER" 2>/dev/null \
    | while read -r o; do echo "$h: another flow hook in $file runs: $o"; done
  [ "$mode" = check ] && return
  if [ "$(printf '%s' "$cur" | jq -cS .)" = "$(printf '%s' "$new" | jq -cS .)" ]; then
    echo "$h: $file already $( [ "$mode" = bind ] && echo bound || echo clear of flow hooks )"
    return
  fi
  mkdir -p "$(dirname "$target")"
  local tmp n=1 m=600 bk=""
  if [ -s "$target" ]; then
    while [ -e "$target.pre-flow.$n" ]; do n=$((n + 1)); done
    bk="$target.pre-flow.$n"
    if ! { cp "$target" "$bk" && chmod 600 "$bk"; }; then echo "$h: could not back up $target"; rc=1; return; fi
    m="$(mode_of "$target")"
  fi
  tmp="$(mktemp "$target.XXXXXX")" || { echo "$h: could not write beside $target"; rc=1; return; }
  if printf '%s\n' "$new" | jq . > "$tmp" && chmod "$m" "$tmp" && mv "$tmp" "$target"; then
    wrote=1
    echo "$h: $( [ "$mode" = bind ] && echo bound || echo removed ) the flow hooks in $file${bk:+ (backup $bk)}"
  else
    rm -f "$tmp"; echo "$h: could not write $target"; rc=1
  fi
}

bind_vibe() {
  local src="$HERE/vibe-plugin" dir="$HOME/.vibe/plugins/agenticapps-flow" toml=ai.mistral.vibe/hooks.toml state p
  if [ ! -e "$dir" ] && [ ! -L "$dir" ]; then state=missing
  elif ! grep -q '^# flow-version: ' "$dir/$toml" 2>/dev/null; then state="not ours"
  elif cmp -s "$src/$toml" "$dir/$toml" && cmp -s "$src/plugin.json" "$dir/plugin.json"; then state=present
  else state=different; fi
  for p in "$dir" "$dir/ai.mistral.vibe" "$dir/$toml" "$dir/plugin.json"; do [ ! -L "$p" ] || state="not ours"; done
  case "$mode/$state" in
    check/*) echo "vibe plugin: $state" ;;
    */"not ours") echo "vibe: $dir is not flow's; left unchanged"; [ "$mode" = remove ] || rc=1 ;;
    bind/present) echo "vibe: $dir already bound" ;;
    bind/*)
      # hooks.toml first: its marker makes the directory ours.
      "$SHARED" "$src/$toml" "$dir/$toml" flow-version >/dev/null 2>&1
      case $? in
        0) if p="$(mktemp "$dir/.plugin.XXXXXX")" && cat "$src/plugin.json" > "$p" && chmod 644 "$p" && mv "$p" "$dir/plugin.json"; then
             wrote=1; echo "vibe: installed the flow plugin in $dir; Vibe loads it at its next start"
           else echo "vibe: could not write $dir/plugin.json"; rc=1; fi ;;
        3) echo "vibe: $dir is newer; left" ;;
        *) echo "vibe: could not write $dir"; rc=1 ;;
      esac ;;
    remove/missing) echo "vibe: $dir already clear of flow hooks" ;;
    remove/*)
      if rm -f "$dir/plugin.json" "$dir/$toml"; then wrote=1; echo "vibe: removed the flow plugin from $dir"; else echo "vibe: could not remove $dir"; rc=1; fi
      rmdir "$dir/ai.mistral.vibe" "$dir" 2>/dev/null ;;
  esac
}
bind_plugin() {
  local src="$HERE/opencode-plugin.js" file="$HOME/.config/opencode/plugins/agenticapps-flow.js" state
  if [ ! -e "$file" ] && [ ! -L "$file" ]; then state=missing
  elif cmp -s "$src" "$file"; then state=present
  elif grep -q '^# flow-version: ' "$file" 2>/dev/null; then state=different
  else state="not ours"; fi
  case "$mode/$state" in
    check/*) echo "opencode plugin: $state" ;;
    */"not ours") echo "opencode: $file is not flow's; left unchanged"; [ "$mode" = remove ] || rc=1 ;;
    bind/present) echo "opencode: $file already bound" ;;
    bind/*)
      "$SHARED" "$src" "$file" flow-version >/dev/null 2>&1
      case $? in
        0) wrote=1; echo "opencode: installed the flow plugin in $file; OpenCode loads it at its next start" ;;
        3) echo "opencode: $file is newer; left" ;;
        *) echo "opencode: could not write $file"; rc=1 ;;
      esac ;;
    remove/missing) echo "opencode: $file already clear of flow hooks" ;;
    remove/*) if rm -f "$file"; then wrote=1; echo "opencode: removed $file"; else echo "opencode: could not remove $file"; rc=1; fi ;;
  esac
}

for h in $hosts; do
  case "$h" in
    opencode) bind_plugin ;;
    vibe) bind_vibe ;;
    claude) bind_file claude "$HOME/.claude/settings.json" ;;
    codex)
      bind_file codex "$HOME/.codex/hooks.json"
      case "$mode" in
        bind) echo "codex: Codex runs these after you trust them in /hooks (install never changes trust)." ;;
        remove) echo "codex: Codex keeps a trust entry per hook position in ~/.codex/config.toml; review stale ones in /hooks." ;;
      esac ;;
    *) echo "$h: no flow adapter (scripts published, nothing bound)" ;;
  esac
done
[ "$mode" = bind ] && [ "$wrote" = 0 ] && [ "$rc" = 0 ] && ! printf '%s' "$hosts" | grep -qwE 'claude|codex|opencode|vibe' \
  && echo "no host configuration written"
exit "$rc"
