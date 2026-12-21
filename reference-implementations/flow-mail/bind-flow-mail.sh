#!/usr/bin/env bash
# bind-flow-mail.sh — install the board CLI and point `bd mail` at flow-mail.
#
#   bind-flow-mail.sh [--check | --remove]
#
# Installs @vercel/board 0.87.1 into ~/.agenticapps/board (install scripts
# off), then sets `delegate:` in the top-level `mail:` mapping of
# ~/.config/bd/config.yaml to ~/.agenticapps/bin/flow-mail, which bind-flow.sh
# publishes. Every other line of that file is kept. A write is backed up to
# config.yaml.pre-flow-mail.<n> (mode 600) and atomic; a symlink is written
# through and its target keeps its mode.
#
# Mail is optional: without Node >= 22.18 or npm, when npm fails, when the
# provider is not published, or when $HOME holds whitespace (bd splits the
# delegate on spaces) it says why and exits 0. It exits 1 only for a bd config
# it will not edit: a flow-style `mail:`, a second `mail:` or `delegate:`, or a
# delegate that names something else.
#
#   --check   report Node, the CLI and the delegate; write nothing
#   --remove  drop our delegate (and an emptied `mail:`), and the CLI directory
set -uo pipefail

PKG=@vercel/board VER=0.87.1
DIR="$HOME/.agenticapps/board"
PROVIDER="$HOME/.agenticapps/bin/flow-mail"
CFG="$HOME/.config/bd/config.yaml"
mode=bind
case "${1:-}" in
  "") ;;
  --check) mode=check ;;
  --remove) mode=remove ;;
  -h | --help) sed -n '2,20p' "$0"; exit 0 ;;
  *) echo "bind-flow-mail: unknown argument $1" >&2; exit 2 ;;
esac

node_version() { local v; v="$(node --version 2>/dev/null)" || return 1; printf '%s' "${v#v}"; }
node_ok() {
  local a b
  IFS=. read -r a b _ <<<"$1"
  [[ "$a" =~ ^[0-9]+$ && "$b" =~ ^[0-9]+$ ]] || return 1
  [ "$a" -gt 22 ] || { [ "$a" -eq 22 ] && [ "$b" -ge 18 ]; }
}
cli_version() { sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$DIR/node_modules/@vercel/board/package.json" 2>/dev/null | head -1; }
resolve() {
  local f="$1" l
  while [ -L "$f" ]; do l="$(readlink "$f")"; case "$l" in /*) f="$l" ;; *) f="$(dirname "$f")/$l" ;; esac; done
  printf '%s' "$f"
}
mode_of() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }

# edit <bind|remove|read> — the config on stdin, the result on stdout. Exit 3:
# the delegate names something else (bind only); exit 4: the file is not one
# this edits (reason on stderr). `read` prints the delegate's value.
edit() {
  awk -v op="$1" -v want="$PROVIDER" '
    function val(s) {
      sub(/^[^:]*:[ \t]*/, "", s); sub(/[ \t]+#.*$/, "", s); sub(/[ \t]+$/, "", s)
      if (s ~ /^".*"$/ || s ~ /^\047.*\047$/) s = substr(s, 2, length(s) - 2)
      return s
    }
    { line[NR] = $0 }
    /^mail:/ {
      if ($0 !~ /^mail:[ \t]*(#.*)?$/) { print "mail: is written in flow style" > "/dev/stderr"; bad = 1 }
      nm++; ms = NR
    }
    END {
      if (bad) exit 4
      if (nm > 1) { print "more than one top-level mail:" > "/dev/stderr"; exit 4 }
      me = NR
      if (ms) for (i = ms + 1; i <= NR; i++) if (line[i] ~ /^[^ \t#]/) { me = i - 1; break }
      # Only direct children count: lines indented exactly like the first one.
      nd = 0; first = ""; kids = 0
      for (i = ms + 1; ms && i <= me; i++) {
        if (line[i] !~ /^[ \t]+[^ \t#]/) continue
        ind = line[i]; sub(/[^ \t].*$/, "", ind)
        if (first == "") first = ind
        if (ind != first) continue
        kids++
        if (substr(line[i], length(ind) + 1) ~ /^delegate:/) { nd++; di = i }
      }
      if (nd > 1) { print "more than one delegate: under mail:" > "/dev/stderr"; exit 4 }
      cur = nd ? val(line[di]) : ""
      if (op == "read") { print cur; exit 0 }
      if (op == "bind") {
        if (nd && cur != want) { print cur > "/dev/stderr"; exit 3 }
        for (i = 1; i <= NR; i++) {
          print line[i]
          if (i == ms && !nd) print (first == "" ? "    " : first) "delegate: " want
        }
        if (!ms) print "mail:\n    delegate: " want
        exit 0
      }
      # remove
      for (i = 1; i <= NR; i++) {
        if (nd && cur == want && i == di) continue
        if (nd && cur == want && i == ms && kids == 1) continue
        print line[i]
      }
    }'
}

nv="$(node_version)"
if [ "$mode" = check ]; then
  if [ -z "$nv" ]; then echo "mail: node absent (needs >= 22.18)"
  elif node_ok "$nv"; then echo "mail: node $nv"
  else echo "mail: node $nv is too old (needs >= 22.18)"; fi
  cv="$(cli_version)"; echo "mail: board CLI ${cv:-absent}${cv:+ at $DIR}"
  d=""; [ -f "$CFG" ] && d="$(edit read < "$(resolve "$CFG")" 2>/dev/null)"
  if [ -z "$d" ]; then echo "mail: delegate not set in $CFG"
  elif [ "$d" = "$PROVIDER" ]; then echo "mail: delegate is flow-mail"
  else echo "mail: delegate is $d — not flow-mail"; fi
  exit 0
fi

# write_cfg <bind|remove> — edit the config in place, if anything changes.
# The edit goes file to file, so unrelated bytes, trailing blank lines
# included, are kept; only a missing final newline is added.
write_cfg() {
  local target rc tmp n=1 m=600 bk=""
  target="$(resolve "$CFG")"
  [ "$1" = remove ] && [ ! -e "$target" ] && return 0
  mkdir -p "$(dirname "$target")"
  tmp="$(mktemp "$target.XXXXXX")" || { echo "mail: could not write beside $target"; return 1; }
  if [ -f "$target" ]; then edit "$1" < "$target" > "$tmp"; else edit "$1" < /dev/null > "$tmp"; fi; rc=$?
  case $rc in
    0) ;;
    3) rm -f "$tmp"; echo "mail: $CFG already delegates mail to something else; left unchanged"; return 1 ;;
    *) rm -f "$tmp"; echo "mail: $CFG is not a file this edits; left unchanged"; return 1 ;;
  esac
  if [ -f "$target" ] && cmp -s "$tmp" "$target"; then
    rm -f "$tmp"; echo "mail: delegate already $( [ "$1" = bind ] && echo set || echo clear )"; return 0
  fi
  if [ -s "$target" ]; then
    while [ -e "$target.pre-flow-mail.$n" ]; do n=$((n + 1)); done
    bk="$target.pre-flow-mail.$n"
    { cp "$target" "$bk" && chmod 600 "$bk"; } || { rm -f "$tmp"; echo "mail: could not back up $target"; return 1; }
    m="$(mode_of "$target")"
  fi
  if chmod "$m" "$tmp" && mv "$tmp" "$target"; then
    echo "mail: $( [ "$1" = bind ] && echo "bd mail now delegates to flow-mail" || echo "delegate removed") in $CFG${bk:+ (backup $bk)}"
  else
    rm -f "$tmp"; echo "mail: could not write $target"; return 1
  fi
}

if [ "$mode" = remove ]; then
  write_cfg remove; rc=$?
  rm -rf "$DIR" && echo "mail: removed $DIR"
  exit "$rc"
fi

if [ -z "$nv" ] || ! node_ok "$nv" || ! command -v npm >/dev/null 2>&1; then
  echo "mail left out: it needs Node >= 22.18 and npm (found node ${nv:-none})"; exit 0
fi
if [ "$(cli_version)" != "$VER" ]; then
  if ! npm install --prefix "$DIR" --ignore-scripts --no-audit --no-fund --silent "$PKG@$VER" >/dev/null 2>&1; then
    echo "mail left out: npm could not install $PKG@$VER"; exit 0
  fi
  echo "mail: installed $PKG@$VER in $DIR"
fi
[ -x "$PROVIDER" ] || { echo "mail: flow-mail is not published at $PROVIDER (bind-flow.sh publishes it); delegate not set"; exit 0; }
case "$HOME" in *[[:space:]]*) echo "mail: \$HOME contains whitespace, which bd splits the delegate on; delegate not set"; exit 0 ;; esac
write_cfg bind
