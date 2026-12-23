#!/usr/bin/env bash
# bind-flow-overview.sh - publish flow-overview and install its Rex plugin.
#
#   bind-flow-overview.sh [--check | --remove]
#
# Publishes flow-overview to ~/.agenticapps/bin and copies init.lua to
# ~/.config/rex/plugins/agent-overview/, atomically and through a symlink. A
# file there that differs is backed up to init.lua.pre-flow.<n>. Without rex on
# PATH the plugin is left out, with exit 0. Rex's own init.lua is never written:
# when it does not declare the plugin, the line to add is printed.
#
#   --check   report script, plugin and declaration; write nothing
#   --remove  delete the script, and the plugin when it is ours
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.agenticapps/bin/flow-overview"
PLUGIN="$HOME/.config/rex/plugins/agent-overview/init.lua"
CONF="$HOME/.config/rex/init.lua"
MARK='-- agenticapps flow-overview plugin'
LINE='rex.plugin{ name = "dev.factiv.overview", module = "plugins.agent-overview" }'

declared() { awk '!/^[ \t]*--/ && /plugins\.agent-overview/ { f = 1 } END { exit !f }' "$CONF" 2>/dev/null; }
state() { if [ ! -e "$2" ]; then echo missing; elif cmp -s "$1" "$2"; then echo present; else echo different; fi; }

[ $# -le 1 ] || { echo "bind-flow-overview: one argument at most" >&2; exit 2; }
case "${1:-}" in
  "") ;;
  --check)
    echo "overview: script $(state "$HERE/flow-overview" "$BIN")"
    echo "overview: plugin $(state "$HERE/init.lua" "$PLUGIN")"
    echo "overview: declaration $(declared && echo present || echo missing) in $CONF"
    exit 0 ;;
  --remove)
    rc=0
    if [ -e "$BIN" ]; then if rm -f "${BIN:?}"; then echo "overview: removed $BIN"; else rc=1; fi; fi
    if [ ! -e "$PLUGIN" ]; then :
    elif [ "$(head -c ${#MARK} "$PLUGIN")" != "$MARK" ]; then echo "overview: $PLUGIN is not ours; left"
    elif rm -f "${PLUGIN:?}"; then echo "overview: removed $PLUGIN"
    else rc=1; fi
    ! declared || echo "overview: take the line with plugins.agent-overview and the flow_overview_toggle action out of $CONF"
    exit "$rc" ;;
  -h | --help) sed -n '2,15p' "$0"; exit 0 ;;
  *) echo "bind-flow-overview: unknown argument $1" >&2; exit 2 ;;
esac

rc=0
"$HERE/../shared-install/install-shared-artifact.sh" "$HERE/flow-overview" "$BIN" flow-overview-version >/dev/null 2>&1
case $? in 0 | 3) ;; *) echo "overview: could not publish $BIN"; rc=1 ;; esac

command -v rex >/dev/null 2>&1 || { echo "overview: Rex is not on PATH; the plugin is left out"; exit "$rc"; }

if cmp -s "$HERE/init.lua" "$PLUGIN"; then echo "overview: plugin already current"
else
  target="$PLUGIN" bk="" tmp="" hops=0
  while [ -L "$target" ]; do
    hops=$((hops + 1)); [ "$hops" -le 40 ] || { echo "overview: $PLUGIN is a circular link"; exit 1; }
    l="$(readlink "$target")"; case "$l" in /*) target="$l" ;; *) target="$(dirname "$target")/$l" ;; esac
  done
  if [ -s "$target" ]; then
    n=1; while [ -e "$PLUGIN.pre-flow.$n" ]; do n=$((n + 1)); done
    bk="$PLUGIN.pre-flow.$n"
    cp "$target" "$bk" || { echo "overview: could not back up $target"; exit 1; }
  fi
  if mkdir -p "$(dirname "$target")" && tmp="$(mktemp "$target.XXXXXX")" \
    && cp "$HERE/init.lua" "$tmp" && chmod 644 "$tmp" && mv "$tmp" "$target"; then
    echo "overview: installed the plugin in $PLUGIN${bk:+ (backup $bk)}; rex config reload loads it"
  else [ -z "$tmp" ] || rm -f "${tmp:?}"; echo "overview: could not write $target"; rc=1; fi
fi
declared || printf 'overview: Rex does not load the plugin yet. Add to %s:\n  %s\n' "$CONF" "$LINE"
exit "$rc"
