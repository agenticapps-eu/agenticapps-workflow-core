#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2015,SC2088  # literal $ and ~ strings; ok/bad never fail
# flow-overview.test.sh - reference-implementations/flow-overview/, test-first.
#
# Each case gets a scratch HOME with a git repository, the published scripts and
# stubs for rex, ps, lsof and bd. Nothing touches the real machine.
#
# Usage: tools/flow-overview.test.sh     Exit 0 = all pass, 1 = a failure.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/reference-implementations/flow" OVS="$ROOT/reference-implementations/flow-overview"
STUBS="$ROOT/tools/flow-stubs"
TMP="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "${TMP:?}"' EXIT
pass=0 fail=0
ok()  { echo "  PASS  $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; [ -z "${2:-}" ] || echo "        $2"; fail=$((fail + 1)); }
check() { local n="$1"; shift; if "$@"; then ok "$n"; else bad "$n" "${DETAIL:-}"; fi; DETAIL=""; }
is() { DETAIL="got '$1', want '$2'"; [ "$1" = "$2" ]; }
has() { grep -qF -- "$2" <<<"$1"; }
hasnt() { ! has "$1" "$2"; }

for f in "$OVS/flow-overview" "$OVS/init.lua" "$OVS/bind-flow-overview.sh" "$SRC/flow-session-stop"; do
  [ -f "$f" ] || { echo "  FAIL  precondition: $f does not exist"; exit 1; }
done

BASEPATH="$PATH"
A=block:01a20d29-ba99-7d2b-9067-aaaaaaaaaaaa   # the agent's pane
B=block:01a20d29-ba99-7d2b-9067-bbbbbbbbbbbb   # the pane the daemon came from
N=0
fresh() {  # fresh [store]
  N=$((N + 1)); H="$TMP/h$N"; R="$H/src/demo"
  mkdir -p "$H/.agenticapps/bin" "$H/stubs" "$H/ov" "$H/tmp" "$R/openspec/changes/archive/2026-01-01-old"
  for s in flow-lib flow-session-start flow-session-prompt flow-session-stop flow-mail; do cp "$SRC/$s" "$H/.agenticapps/bin/"; done
  cp "$OVS/flow-overview" "$H/.agenticapps/bin/"
  cp "$STUBS/rex-overview" "$H/stubs/rex"; cp "$STUBS/ps-overview" "$H/stubs/ps"; cp "$STUBS/bd" "$H/stubs/bd"
  printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = -p ] && p="$2"; shift; done\ncat "$FAKE_PS.cwd.$p" 2>/dev/null\n' > "$H/stubs/lsof"
  chmod 755 "$H"/stubs/* "$H"/.agenticapps/bin/*
  git -C "$R" init -q -b main; git -C "$R" -c user.email=t@t -c user.name=t -c commit.gpgsign=false commit -q --allow-empty -m init
  git -C "$R" remote add origin 'https://user:s3cret@host.example/owner/demo.git'
  export HOME="$H" PATH="$H/stubs:$BASEPATH" TMPDIR="$H/tmp" FAKE_LOG="$H/log" FAKE_OV="$H/ov" FAKE_PS="$H/ps" FAKE_BD_DB="$H/bd.json" REX_BLOCK="$A"
  unset FAKE_REX_MODE REX_BIN_DIR REX_SERVER REX_SESSION FLOW_BIN FLOW_STATE_DIR CLAUDE_ENV_FILE CLAUDE_PROJECT_DIR
  : > "$FAKE_LOG"; echo '[]' > "$FAKE_BD_DB"; printf '9000 9001 ttys001 claude\n9001 1 ttys001 -zsh\n' > "$FAKE_PS"
  [ "${1:-}" != store ] || mkdir -p "$H/.beads-stores/demo"
}
change() {  # change <id> - an open change on its own branch, one of three tasks done
  mkdir -p "$R/openspec/changes/$1"; printf '# T\n\n- [x] 1.1 One\n- [ ] 1.2 Two\n- [ ] 1.3 Three\n' > "$R/openspec/changes/$1/tasks.md"
  git -C "$R" checkout -q -B "$1"
}
bead() { jq --arg i "$1" --arg t "$2" --arg s "$3" --arg p "$4" --arg l "$5" \
  '. + [{id:$i,title:$i,type:$t,status:$s,parent:$p,labels:($l|split(",")|map(select(.!="")))}]' "$FAKE_BD_DB" > "$H/b" && mv "$H/b" "$FAKE_BD_DB"; }
OV() { "$HOME/.agenticapps/bin/flow-overview" "$@"; }
pay() { jq -cn --arg c "${CWD:-$R}" --arg s "${SID:-s1}" --arg src "${1:-startup}" --arg t "${TR:-}" \
  '{cwd:$c,session_id:$s,source:$src,transcript_path:$t,prompt:"SECRETPROMPT"}'; }
settle() { local i=0; while pgrep -f "$H/.agenticapps/bin/flow-overview --worker" >/dev/null && [ $i -lt 120 ]; do sleep 0.1; i=$((i+1)); done; }
hook() {  # hook <verb> [source] [host]
  OUT="$(pay "${2:-startup}" | OV hook "$1" --host "${3:-claude}" 2>&1)"; RC=$?; [ -n "${NOWAIT:-}" ] || settle; }
panels() { [ -f "$FAKE_OV/panels" ] && grep -c . "$FAKE_OV/panels" || { [ -f "$FAKE_OV/panels" ] || echo 0; }; }
val() { if [ -f "$FAKE_OV/overview-aaaaaa.json" ]; then jq -r --arg k "$1" '.v[$k] // "-"' "$FAKE_OV/overview-aaaaaa.json"; else echo none; fi; }

echo "A. outside Rex, without tools, never in the way"
fresh; unset REX_BLOCK
for v in "hook start --host claude" "hook prompt --host codex" statusline toggle; do
  # shellcheck disable=SC2086
  OUT="$(pay | OV $v 2>&1)"; RC=$?; settle
  check "no pane, $v: silent, exit 0, no Rex" is "$RC:$OUT:$(grep -c rex "$FAKE_LOG")" "0::0"
done
fresh; rm "${H:?}/stubs/rex"; NOREX="$(printf '%s' "$BASEPATH" | tr ':' '\n' | while read -r d; do [ -x "$d/rex" ] || printf '%s:' "$d"; done)"
PATH="$H/stubs:$NOREX"; hook start; check "no rex: silent, exit 0" is "$RC:$OUT" "0:"
fresh; OUT="$(echo 'not json' | OV hook start --host claude 2>&1)"; check "broken payload: silent, exit 0" is "$?:$OUT" "0:"
OUT="$(OV nonsense 2>&1 </dev/null)"; check "unknown verb: silent, exit 0" is "$?:$OUT" "0:"
fresh; export FAKE_REX_MODE=hang
t0=$(perl -MTime::HiRes=time -e 'print time'); NOWAIT=1 hook start
dt=$(perl -MTime::HiRes=time -e 'printf "%d", (time - $ARGV[0]) * 1000' "$t0")
DETAIL="$dt ms"; check "hanging Rex: hook returns at once" test "$dt" -lt 700
check "hanging Rex: silent, exit 0" is "$RC:$OUT" "0:"
sleep 9; check "hanging Rex: nothing left after 9 s" is "$(pgrep -f "$H/.agenticapps/bin/flow-overview" | wc -l | tr -d ' '):$(pgrep -fx 'sleep 47' | wc -l | tr -d ' ')" "0:0"
unset FAKE_REX_MODE; hook start; check "a killed opener blocks no later start" is "$(panels)" 1
fresh; export FAKE_REX_MODE=noplugin; hook start
check "no plugin: silent, one failed new, no set" is "$RC:$OUT:$(grep -c 'block new' "$FAKE_LOG"):$(grep -c '^set' "$FAKE_LOG")" "0::1:0"

echo "B. a session start opens and fills the panel"
fresh store; change ch1
bead e1 epic open "" change:ch1; bead e2 epic open "" change:ch2
for i in 1 2; do bead "o$i" task open e1 ""; done; for i in 1 2 3; do bead "c$i" task closed e1 ""; done; bead x task open e2 ""
echo x > "$R/new"; hook start
check "one panel" is "$(panels)" 1
check "beside the pane, 30 percent, no focus" has "$(grep 'block new' "$FAKE_LOG")" "block new -b $A --split=right --ratio 30 --focus=false --label overview-aaaaaa"
check "agent" is "$(val agent)" claude
check "repo and branch" is "$(val repo)/$(val branch)" demo/ch1
check "dir" is "$(val dir)" "~/src/demo"
check "remote without credential" is "$(val remote)" owner/demo
check "no credential in any call" hasnt "$(cat "$FAKE_LOG")" s3cret
check "dirty count" is "$(val dirty)" "$(git -C "$R" status --porcelain | wc -l | tr -d ' ')"
check "idle at start" is "$(val state)" idle
check "flow: change and others" is "$(val flow)" "ch1, 1 other"
check "beads" is "$(val beads)" "2 ready, 3 done"
check "plan" is "$(val plan)" $'ch1 1/3\n1.2 Two'
check "prompt text appears nowhere" hasnt "$(cat "$FAKE_LOG"; grep -r SECRETPROMPT "$H/tmp" "$H/.local" 2>/dev/null)" SECRETPROMPT
hook start clear; check "second start reuses the panel" is "$(panels)" 1
fresh; change ch1; mkdir -p "$R/openspec/changes/other"; hook start
check "no store: opens, change found, no beads" is "$(panels):$(val flow):$(val beads)" "1:ch1, 1 other:"
fresh; hook start; check "only archived changes: no open change" is "$(val flow)" ""
fresh; mkdir -p "$H/plain"; CWD="$H/plain" hook start
check "outside a repository" is "$(val agent):$(val dir):$(val state):$(val repo)" "claude:~/plain:idle:"
fresh; NOWAIT=1 hook start; NOWAIT=1 hook start; settle; check "two starts at once: one panel" is "$(panels)" 1
fresh; change ch1; mkdir -p "$R/sub"; CWD="$R/sub" hook start; check "plan from the worktree's root" has "$(val plan)" "ch1 1/3"
fresh; for u in 'git@host:own/nam.git=own/nam' 'ssh://git@host:22/g/own/nam=own/nam' 'https://tok@host/name.git=' 'https://u:p/w@host/name='; do
  git -C "$R" remote set-url origin "${u%=*}"; hook start; check "remote ${u%=*}" is "$(val remote)" "${u##*=}"; done

fresh store; change ch1; bead e1 epic open "" change:ch1; sed '1a\
case "$*" in *closed* | *--all*) exit 1 ;; esac
' "$STUBS/bd" > "$H/stubs/bd"; hook start; check "bd fails halfway: no beads line" is "$(val flow):$(val beads)" "ch1:"

echo "C. the others fill and never open"
fresh; for v in prompt stop; do hook $v; done; hook start compact
check "no panel opened" is "$(panels):$(grep -c 'block new' "$FAKE_LOG")" "0:0"
fresh; hook start; hook prompt; check "working at the prompt" is "$(val state)" working
S1="$(val since)"; check "since is a time" test "${#S1}" -eq 5
hook start compact; check "a compaction keeps the state" is "$(val state)" working
hook stop; check "idle at the stop" is "$(val state)" idle
fresh; NOWAIT=1 hook start; NOWAIT=1 hook prompt; settle; check "prompt right after start is not lost" is "$(val state)" working
fresh; change ch1; hook start; git -C "$R" checkout -q main; hook prompt
check "branch switch clears change and plan" is "$(val branch):$(val flow):$(val plan)" "main:1 open:"
fresh; change ch1; mkdir -p "$H/.local/state/flow/demo"; jq -cn --arg b "$A" '{block:$b}' > "$H/.local/state/flow/demo/ch1.json"; hook start
git -C "$R" checkout -q main; hook prompt; check "on main the pane's lock names no change" is "$(val flow):$(val plan)" "1 open:"

echo "D. only the agent in the pane"
fresh; hook start; : > "$FAKE_LOG"
printf '8000 9000 ?? codex\n9000 9001 ttys001 claude\n9001 1 ttys001 -zsh\n' > "$FAKE_PS"; hook start startup codex
check "reviewer without a terminal: no Rex" is "$(grep -c rex "$FAKE_LOG")" 0
printf '8000 9000 ttys009 codex\n9000 9001 ttys001 claude\n9001 1 ttys001 -zsh\n' > "$FAKE_PS"; hook start startup codex
check "nested agent with a terminal: no Rex" is "$(grep -c rex "$FAKE_LOG")" 0
daemon() {
  D="/x y/app-server-daemon/releases/1/bin/codex"
  printf '7000 7001 ?? %s\n7001 1 ?? %s\n6000 6001 ttys002 /opt/homebrew/bin/codex\n6001 1 ttys002 -zsh\n' "$D" "$D" > "$FAKE_PS"
  echo "$D app-server --managed-daemon" > "$FAKE_PS.cmd.7000"
  echo "codex REX_BLOCK=$A REX_SERVER=unix:///a%20b PWD=$R" > "$FAKE_PS.env.6000"; printf 'p6000\nfcwd\nn%s\n' "$R" > "$FAKE_PS.cwd.6000"
}
fresh; daemon; REX_BLOCK="$B" hook start startup codex
check "daemon: panel beside the client's pane" is "$(panels):$(awk '{print $3}' "$FAKE_OV/panels"):$(val agent)" "1:$A:codex"
fresh; daemon; echo "codex REX_BLOCK=$A PWD=$R" > "$FAKE_PS.env.6000"; export REX_SESSION=old REX_SERVER=unix:///old
hook start startup codex; check "daemon: its own Rex session and server are not used" is "$(panels):$(grep -c 'unix:///old' "$FAKE_LOG")" "1:0"; unset REX_SESSION REX_SERVER
fresh; daemon; OUT="$(cd "$R" && jq -cn '{session_id:"s1"}' | OV hook start --host codex 2>&1)"; settle
check "daemon: no cwd in the payload, no panel" is "$(grep -c 'block new' "$FAKE_LOG")" 0
fresh; daemon; unset REX_BLOCK; hook start startup codex; check "daemon started outside Rex" is "$(panels)" 1
fresh; daemon; echo '5000 1 ttys003 codex' >> "$FAKE_PS"; cp "$FAKE_PS.env.6000" "$FAKE_PS.env.5000"; cp "$FAKE_PS.cwd.6000" "$FAKE_PS.cwd.5000"
hook start startup codex; check "two clients in one directory: nothing" is "$(panels)" 0
fresh; daemon; echo "codex REX_BLOCK=block:x;y PWD=$R" > "$FAKE_PS.env.6000"; hook start startup codex; check "malformed pane id: nothing" is "$(panels)" 0
fresh; daemon; TR="$H/t.jsonl"; echo '{"payload":{"originator":"codex_vscode","thread_source":"user"}}' > "$TR"; hook start startup codex
check "thread of another client: nothing" is "$(panels)" 0; TR=""

echo "E. Claude Code's own sources"
fresh; MS="$H/.claude/mods-status/s1"; mkdir -p "$MS"
echo 'cache cold' > "$MS/cache-keeper.txt"; echo own > "$MS/session-panel.txt"; : > "$MS/empty.txt"
echo old > "$MS/old.txt"; perl -e 'my $t = time - 4*3600; utime $t, $t, $ARGV[0]' "$MS/old.txt"
hook start; check "live lines: fresh ones of other mods" is "$(val live)" "cache-keeper cache cold"
mv "$MS" "$MS.gone"; hook prompt; check "no status lines: cleared" is "$(val live)" ""
SID='../../x' hook start; check "bad session id: still opens" is "$RC:$(panels)" "0:1"
# Claude Code's used_percentage counts against its compaction window, not the size it names.
sl() { jq -cn 'def cw($t; $s): {context_window_size:$s,used_percentage:77,current_usage:{input_tokens:2,output_tokens:9000,cache_creation_input_tokens:1000,cache_read_input_tokens:($t - 1002)}}; '"$1" | OV statusline 2>&1; settle; }
OUT="$(sl '{session_id:"s1",context_window:cw(34000; 200000),rate_limits:{seven_day:{used_percentage:42,resets_at:1798326047}}}')"
check "status line: ctx, week, silent" is "$OUT:$(val ctx):$(val ctx_note):$(val week)" ":17%:of 200k:42%"
: > "$FAKE_LOG"; sl '{session_id:"s1",context_window:cw(36000; 200000)}' >/dev/null
check "no limits: ctx set, week not sent" is "$(val ctx):$(val week):$(grep -c '"week"' "$FAKE_LOG")" "18%:42%:0"
sl '{session_id:"s1",context_window:{context_window_size:200000,used_percentage:77,current_usage:null}}' >/dev/null; check "null usage: ctx kept" is "$(val ctx)" "18%"
sl '{session_id:"s1",context_window:{context_window_size:200000,used_percentage:77,current_usage:{input_tokens:"x"}}}' >/dev/null; check "usage of another shape: ctx kept" is "$(val ctx)" "18%"
sl '{session_id:"s1",context_window:cw(38000; 200000),rate_limits:"soon"}' >/dev/null; check "limits of another shape: ctx still set" is "$(val ctx)" "19%"
SID=s2 hook start clear; check "a new session starts empty" is "$(val ctx):$(val week):$(val live):$(val decisions)" ":::"
fresh; NOWAIT=1 hook start; sl '{session_id:"s1",context_window:cw(34000; 200000)}' >/dev/null; check "status line while the panel opens" is "$(val ctx)" "17%"
fresh; sl '{session_id:"s1",context_window:cw(34000; 200000)}' >/dev/null; check "status line opens nothing" is "$(panels)" 0

fresh; hook start; sl '{session_id:"s1",context_window:cw(248422; 1000000)}' >/dev/null; check "ctx is a share of the size shown" is "$(val ctx) $(val ctx_note)" "25% of 1M"

echo "F. Codex: context and limit from the transcript"
fresh; daemon; TR="$H/t.jsonl"
tc() { jq -cn --argjson t "$1" --argjson i "$2" '{type:"event_msg",payload:{type:"token_count",info:(if $i then {total_token_usage:{total_tokens:9999999},last_token_usage:{total_tokens:$t},model_context_window:400000} else null end),rate_limits:{primary:{used_percent:2.0,window_minutes:10080,resets_at:1798326047}}}}'; }
{ echo '{"payload":{"originator":"codex-tui","thread_source":"user"}}'; tc 1 true; tc 40000 true; tc 0 false; echo broken; echo '{"payload":"a \"token_count\""}'; echo '"token_count"'; } > "$TR"
hook start startup codex; check "ctx and week" is "$(val ctx):$(val ctx_note):$(val week)" "10%:of 400k:2%"
mkfifo "$H/pipe"; TR="$H/pipe"; hook stop "" codex; check "a pipe as transcript does not hang" is "$(val state):$(val ctx)" "idle:10%"; TR=""

echo "G. values are clean"
fresh; change ch1; printf -- '- [ ] a\033[31mb\xc2\x9bc\n' > "$R/openspec/changes/ch1/tasks.md"; hook start
check "no ESC, no CSI" is "$(val plan)" $'ch1 0/1\na[31mbc'
printf -- '- [ ] %s\n' "$(printf 'ä%.0s' $(seq 1 3000))" > "$R/openspec/changes/ch1/tasks.md"; hook prompt
check "cut to 2000 characters" is "$(jq '.v.plan | length' "$FAKE_OV/overview-aaaaaa.json")" 2000
printf '#!/bin/sh\ntouch "%s/ran"\n' "$H" > "$H/fsm"; chmod 755 "$H/fsm"; git -C "$R" config core.fsmonitor "$H/fsm"
git -C "$R" status --porcelain >/dev/null; check "control: git status runs the repository's fsmonitor" test -e "$H/ran"; rm -f "${H:?}/ran"
hook start; check "the hook does not run it" is "$(val dirty):$([ -e "$H/ran" ] && echo ran)" "1:"
fresh; echo a > "$R/f"; git -C "$R" add f; git -C "$R" -c user.email=t@t -c user.name=t -c commit.gpgsign=false commit -q -m f
mkdir -p "$R/.git/hooks"; printf '#!/bin/sh\ntouch "%s/ran"\n' "$H" > "$R/.git/hooks/post-index-change"; chmod 755 "$R/.git/hooks/post-index-change"
touch -t 202001010000 "$R/f"; I="$(cksum < "$R/.git/index")"; hook start
check "the index is not written, its hook not run" is "$(cksum < "$R/.git/index"):$([ -e "$H/ran" ] && echo ran)" "$I:"
fresh; git init -q --bare "$H/bare"; CWD="$H/bare" hook start; check "a bare repository is no repository" is "$(val repo):$(val dirty)" ":"

echo "H. the key"
fresh; hook start
OUT="$(OV toggle 2>&1)"; check "toggle closes" is "$OUT:$(panels)" ":0"
OV toggle; check "toggle opens for the pane" is "$(awk '{print $3}' "$FAKE_OV/panels")" "$A"
ID="$(awk '{print $1}' "$FAKE_OV/panels")"; REX_BLOCK="$ID" OV toggle; check "toggle on the panel itself closes it" is "$(panels)" 0
# The Rex server runs the key with its own bare PATH and no REX_BIN_DIR.
APP="$H/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS"
mkdir -p "$APP" "$H/.local/bin"; mv "$H/stubs/rex" "$APP/rex"; ln -s "$(command -v jq)" "$H/.local/bin/jq"
PATH=/usr/bin:/bin:/usr/sbin:/sbin OV toggle; check "toggle finds rex and jq without a PATH" is "$(panels)" 1

echo "I. the hooks call it, with and without a store"
for st in "" store; do
  fresh $st; pay | "$H/.agenticapps/bin/flow-session-start" --host claude >/dev/null 2>&1; settle; check "start (${st:-no store})" is "$(panels):$(val state)" "1:idle"
  OUT="$(pay | "$H/.agenticapps/bin/flow-session-prompt" --host claude 2>&1)"; settle; check "prompt (${st:-no store}): silent" is "$OUT:$(val state)" ":working"
  OUT="$(pay | "$H/.agenticapps/bin/flow-session-stop" --host claude 2>&1)"; RC=$?; settle; check "stop (${st:-no store}): silent, exit 0" is "$RC:$OUT:$(val state)" "0::idle"
done
OUT="$(echo '{' | "$H/.agenticapps/bin/flow-session-stop" --host claude 2>&1)"; check "stop with a broken payload" is "$?:$OUT" "0:"
fresh; rm "${H:?}/.agenticapps/bin/flow-overview"; OUT="$(pay | "$H/.agenticapps/bin/flow-session-start" --host claude 2>&1)"; check "script not published: silent" is "$?:$OUT" "0:"
check "no hook puts the payload in a here-string, which can be a temporary file" is "$(cat "$SRC"/flow-session-* | grep -c '<<<"$input"')" 0

echo "J. the binder"
BIND="$OVS/bind-flow-overview.sh"
newbind() { fresh; rm "${H:?}/.agenticapps/bin/flow-overview"; PD="$H/.config/rex/plugins/agent-overview" PL="$H/.config/rex/plugins/agent-overview/init.lua"; }
there() { local f; for f in "$@"; do [ -e "$f" ] && printf 'x'; done; }
newbind; OUT="$("$BIND" --check 2>&1)"; check "check: all missing, nothing written" is "$(grep -c missing <<<"$OUT"):$(there "$H/.agenticapps/bin/flow-overview" "$H/.config")" "3:"
OUT="$(PATH="$NOREX" "$BIND" 2>&1)"; RC=$?; check "no Rex: says so, no plugin, exit 0" is "$RC:$(grep -c 'left out' <<<"$OUT"):$(there "$PL")" "0:1:"
newbind; mkdir -p "$PD"; echo '-- mine' > "$PL"; echo keep > "$PD/agent-overview"
"$BIND" >/dev/null 2>&1; OUT="$("$BIND" 2>&1)"
check "installed twice: current, one backup" is "$(cmp -s "$OVS/init.lua" "$PL" && echo same):$(find "$PD" -name 'init.lua.pre-flow.*' | wc -l | tr -d ' '):$(cat "$PL.pre-flow.1")" "same:1:-- mine"
check "prints the declaration, leaves init.lua alone" is "$(grep -c 'rex.plugin{' <<<"$OUT"):$(there "$H/.config/rex/init.lua")" "1:"
check "script published" test -x "$H/.agenticapps/bin/flow-overview"
echo 'rex.plugin{ name = "dev.factiv.overview", module = "plugins.agent-overview" }' > "$H/.config/rex/init.lua"
OUT="$("$BIND" --check 2>&1)"; check "check: all present" is "$(grep -c present <<<"$OUT")" 3
echo '-- edited' >> "$PL"; OUT="$("$BIND" --check 2>&1)"; check "check: different" has "$OUT" different
OUT="$("$BIND" --remove 2>&1)"
check "remove: script and plugin gone, lines named" is "$(there "$H/.agenticapps/bin/flow-overview" "$PL"):$(grep -cF 'plugins.agent-overview' <<<"$OUT"):$(cat "$PD/agent-overview")" ":1:keep"
echo '-- foreign' > "$PL"; OUT="$("$BIND" --remove 2>&1)"; check "remove: a foreign plugin stays" is "$(cat "$PL"):$(grep -c 'not ours' <<<"$OUT")" "-- foreign:1"
newbind; mkdir -p "$PD" "$H/dot"; echo '-- x' > "$H/dot/i.lua"; ln -s "$H/dot/i.lua" "$PL"; "$BIND" >/dev/null 2>&1
check "a symlink is written through" is "$([ -L "$PL" ] && cmp -s "$OVS/init.lua" "$H/dot/i.lua" && echo yes)" yes
newbind; check "two arguments: refused" is "$("$BIND" --remove --check >/dev/null 2>&1; echo $?)" 2
mkdir -p "$PD"; { echo 'rex.plugin{ module = "plugins.agent-overview" }'; seq 1 60000; } > "$H/.config/rex/init.lua"
check "declaration found at the top of a long file" is "$("$BIND" --check | grep -c 'declaration present')" 1
ln -s init.lua "$PL"; perl -e 'alarm 10; exec @ARGV' "$BIND" >/dev/null 2>&1; check "a circular link ends with an error" is "$?" 1

echo "K. the plugin: newest wins, values survive"
LUA="$(command -v luajit || command -v lua || true)"; [ -n "$LUA" ] || [ -z "${CI:-}" ] || bad "CI runs without lua"
if [ -z "$LUA" ]; then echo "  SKIP  no lua on PATH"; else
  OUT="$("$LUA" - "$OVS/init.lua" <<'L' 2>&1
local on, closed = {}, false
local P = { on = {}, methods = {} }
rex = { block_type = function() return P end, tui = { style = function() return function(s) return s end end },
        text = {}, on = function(e, f) on[e] = f end }
dofile(arg[1])
local function blk() return { options = { agent_block = "a" }, state = {}, redraw = function() end, close = function() closed = true end } end
local function shown(b)
  local out = {}
  P.draw(b, { width = 60, height = 40, print = function(_, x, _, ...) for _, s in ipairs{...} do out[#out + 1] = s end return x end })
  return table.concat(out, " ")
end
local b = blk()
local function set(p, t) P.methods.set.run(p, t) end
set(b, { at = "10.5", state = "idle", repo = "r1" }); set(b, { at = "9.5", state = "working", beads = "7 ready" })
print(shown(b):find("idle") and not shown(b):find("working") and "newest" or "stale")
set(b, { at = "11", repo = "", state = "", beads = "" }); set(b, { at = "10.9", repo = "old" })
print(shown(b):find("old") and "stale" or "cleared")
set(b, { at = "12", repo = "kept" }); local c = blk(); print(shown(c):find("kept") and "kept" or "lost")
if on.block_closed then on.block_closed({}, { block_id = "a" }) end
print(shown(blk()):find("kept") and "leaked" or "evicted")
P.on.block_closed(c, { block_id = "a" }); print(closed and "closes" or "stays")
L
)"; check "plugin" is "$(tr '\n' ' ' <<<"$OUT")" "newest cleared kept evicted closes "
fi

echo "L. decisions from where the workflow records them"
G() { git -C "$R" -c user.email=t@t -c user.name=t -c commit.gpgsign=false "$@"; }
note() { jq --arg i "$1" --arg n "$2" --arg u "${3:-2026-01-01}" 'map(if .id == $i then .notes = $n | .updated_at = $u else . end)' "$FAKE_BD_DB" > "$H/b" && mv "$H/b" "$FAKE_BD_DB"; }
# decs - record 1 on main, which the remote has too; then change ch1 with its epic e1
decs() {
  fresh store; mkdir -p "$R/adrs"; echo '# ADR-0001: Old' > "$R/adrs/0001-old.md"; G add -A; G commit -q -m old
  G update-ref refs/remotes/origin/main HEAD; change ch1; bead e1 epic open "" change:ch1; DES="$R/openspec/changes/ch1/design.md"
}
dec() { val decisions | tr '\n' '|'; }
decs; printf '# Design\n\n## D1 - Use a queue\n' > "$DES"; printf -- '---\n# no title\n---\n\n# ADR-0002: Queue\n' > "$R/adrs/0002-q.md"
bead t1 task open e1 ""; note t1 'Decision (Donald): keep one queue'
hook start; ALL="$(dec)"; check "all three sources, in order" is "$ALL" "D1 Use a queue|ADR-0002: Queue|keep one queue|"
G add -A; G commit -q -m new; hook prompt; check "a committed record too" is "$(dec)" "$ALL"
G checkout -q main; hook prompt; check "on main: none" is "$(dec)" "|"
G checkout -q ch1; daemon; hook start startup codex; check "the same for Codex" is "$(val agent):$(dec)" "codex:$ALL"
decs; note e1 $'Decision: from the epic\nPath x. Decisions (Ann, 4 Dec): use (a): not b\na decision: none\nSubDecision: no\nDecision:\nDecision (x): '
hook start; check "notes: epic, mid-line, case, whole word, empty" is "$(dec)" "from the epic|use (a): not b|"
decs; printf '## D1. One\n### D2: Two\n### Decision 3: Three\n```\n## D4 - Four\n```\n#### D5 \xe2\x80\x94 F\xc3\xbcnf\n## Risks\n##### D6 deep\n## D7\n## Data\n' > "$DES"
hook start; check "headings: forms, fence, level, empty" is "$(dec)" "D1 One|D2 Two|D3 Three|D5 Fünf|"
decs; printf -- '---\n## D9 - front\n---\n````md\n```bash\n## D1 - in\n```\n````\n~~~\n```\n## D2 - in\n~~~\n```x``` is code\n## D3 - out\n## D4 -\n## D5 \xe2\x80\x94 \n## D6 - bad \377\n## D7 - last\n' > "$DES"
hook start; check "headings: nested fences, front matter, bad UTF-8" is "$(dec | LC_ALL=C tr -d '\200-\377')" "D3 out|D6 bad |D7 last|"
decs; note e1 $'Decision: one queue  \r\nDecision: two'; bead d1 decision closed e1 ""; bead d2 decision closed e1 ""; jq 'map(if .id == "d1" then .title = null | .close_reason = "why" elif .id == "d2" then .title = "  " else . end)' "$FAKE_BD_DB" > "$H/b"; mv "$H/b" "$FAKE_BD_DB"
hook start; check "beads: trailing space, no title" is "$(dec)" "why|one queue|two|"
OV --beads; check "--beads without arguments: exit 0" is "$?" 0
decs; for i in 1 2 3 4 5 6; do echo "## D$i - d"; done > "$DES"; for i in b a; do echo "# R$i" > "$R/adrs/0003-$i.md"; done
for i in 2 1 0; do bead "t$i" task closed e1 ""; done; note t2 'Decision: n2' 2026-01-02; note t1 'Decision: n1' 2026-01-02; note t0 'Decision: n0' 2026-01-03
hook start; check "last eight; records by path, beads by time and id" is "$(dec)$(val beads)" "D4 d|D5 d|D6 d|Ra|Rb|n1|n2|n0|0 ready, 3 done"
decs; printf 'Decision: %s\n' "$(printf 'ä%.0s' $(seq 1 300))" > "$H/long"; note e1 "$(cat "$H/long")"; hook start; check "cut to 200 characters" is "$(jq '.v.decisions | length' "$FAKE_OV/overview-aaaaaa.json")" 200
decs; for i in d1 d2 d3 d4; do bead $i decision closed e1 ""; done; jq 'map(if .id == "d1" then .title = "Queue?" | .close_reason = "yes,\none" elif .id == "d2" then .status = "open" elif .id == "d3" then .title = "Said twice" | .close_reason = "x" | .notes = "Decision: once" else . end)' "$FAKE_BD_DB" > "$H/b"; mv "$H/b" "$FAKE_BD_DB"
hook start; check "decision beads: reason, open, own note, no reason" is "$(dec)" "Queue?: yes, one|once|d4|"
decs; G checkout -q main; echo '# ADR-0002: Upstream' > "$R/adrs/0002-up.md"; G add -A; G commit -q -m up; G update-ref refs/remotes/origin/main HEAD; G checkout -q ch1; G merge -q main -m m
echo '# ADR-0001: Edited' > "$R/adrs/0001-old.md"; echo '# gone' > "$R/adrs/0003-gone.md"; G add -A; G commit -q -m x; rm "$R/adrs/0003-gone.md"
mkdir -p "$R/docs/decisions/sub"; echo '# index' > "$R/docs/decisions/README.md"; echo '# deep' > "$R/docs/decisions/sub/a.md"; echo 'no title' > "$R/docs/decisions/1.md"; echo '# Größe' > "$R/docs/decisions/2 ö.md"
hook start; check "records: only new ones, still there, with a title" is "$(dec)" "Größe|"
decs; echo '## D1 - Kept' > "$DES"; echo '# New' > "$R/adrs/2.md"; G update-ref -d refs/remotes/origin/main; hook start; check "no remote default branch: no record" is "$(dec)" "D1 Kept|"
G update-ref refs/remotes/origin/trunk main; G symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/trunk; hook prompt; check "the default branch has another name" is "$(dec)" "D1 Kept|New|"
decs; mkdir -p "$H/out"; echo '## D1 - Secret' > "$H/out/design.md"; echo '# Secret' > "$H/out/9.md"; ln -s "$H/out/design.md" "$DES"; ln -s "$H/out" "$R/docs"; mkdir "$H/out/adr"; echo '# Secret' > "$H/out/adr/9.md"; ln -s "$H/out/9.md" "$R/adrs/9.md"
hook start; check "links: nothing read" is "$(dec):$(val flow)" "|:ch1"
rm "$DES"; mv "$R/openspec/changes/ch1" "$H/out/ch1"; echo '## D1 - Secret' > "$H/out/ch1/design.md"; ln -s "$H/out/ch1" "$R/openspec/changes/ch1"; hook prompt; check "a linked change directory: nothing read" is "$(dec)" "|"
decs; mkfifo "$DES"; note e1 'Decision: kept'; hook start; check "a pipe as design does not hang" is "$(dec)" "kept|"
for m in 'exit 1' 'sleep 47'; do decs; echo '## D1 - Kept' > "$DES"; echo '# New' > "$R/adrs/2.md"; printf '#!/bin/sh\n%s\n' "$m" > "$H/stubs/bd"
  hook start; check "bd: $m: files still count" is "$(dec):$(val flow):$(val beads):$(pgrep -fx 'sleep 47' | wc -l | tr -d ' ')" "D1 Kept|New|:ch1::0"; done
fresh store; mkdir -p "$H/.claude/plugins/store"; echo '{"decisions:s1":{"value":[{"text":"mod"}]}}' > "$H/.claude/plugins/store/session-panel_x.json"; hook start; check "the mod's store is not read" is "$(dec)" "|"

echo; echo "flow-overview: $pass passed, $fail failed"; [ "$fail" -eq 0 ]
