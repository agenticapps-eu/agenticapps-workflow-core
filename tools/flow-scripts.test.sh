#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2012  # literal $HOME strings and ls of scratch dirs are intended
# flow-scripts.test.sh — the flow scripts in reference-implementations/flow/,
# test-first (flow-beads-in-core tasks 1.2-1.5).
#
# Each case gets a scratch HOME holding a main checkout with an origin, a
# Beads store, the scripts as the binder would publish them, and stubs for
# bd, rex, wt, gh, ps, docker, claude and codex (tools/flow-stubs). Nothing
# touches the real machine.
#
# Usage: tools/flow-scripts.test.sh     Exit 0 = all pass, 1 = a failure.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/reference-implementations/flow"
STUBS="$ROOT/tools/flow-stubs"
# A clean-up a script left behind may still write there.
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP" 2>/dev/null || { sleep 2; rm -rf "$TMP"; }' EXIT
pass=0 fail=0
ok()  { echo "  PASS  $1"; pass=$((pass + 1)); }
bad() { echo "  FAIL  $1"; shift; for l in "$@"; do echo "        $l"; done; fail=$((fail + 1)); }
check() { local name="$1"; shift; if "$@"; then ok "$name"; else bad "$name" "${DETAIL:-}"; fi; DETAIL=""; }
has() { grep -q -- "$2" <<<"$1"; }
hasnt() { ! grep -q -- "$2" <<<"$1"; }
# The task a session starts with; the printed command has it with escaped spaces.
epic_wins() { tr -d '\134' <<<"$1" | grep -q "set its PR to auto-merge, then run .*flow-done\. If the epic says not to merge or to report first, the epic wins: leave the PR open, set no auto-merge, run /.*/flow-done all the same and report"; }

SCRIPTS="flow-start flow-done flow-next flow-cleanup flow-panes flow-session-start flow-session-prompt flow-session-end flow-vibe-hook flow-store-link flow-lib"
for s in $SCRIPTS; do
  [ -f "$SRC/$s" ] || { echo "  FAIL  precondition: $SRC/$s does not exist"; echo "        Expected RED while the scripts are not ported."; exit 1; }
done

N=0
# fresh <repo> — a scratch HOME with ~/Sourcecode/fam/<repo> (origin, main),
# a store, the published scripts and the stubs first on PATH.
fresh() {
  N=$((N + 1)); H="$TMP/h$N"; REPO="$1"
  MAIN="$H/Sourcecode/fam/$REPO"; ORIGIN="$H/origin-$REPO.git"
  mkdir -p "$H/.beads-stores/$REPO" "$H/.agenticapps/bin" "$H/stubs" "$MAIN"
  git init -q --bare -b main "$ORIGIN"
  git -C "$MAIN" init -q -b main && git -C "$MAIN" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
  git -C "$MAIN" remote add origin "$ORIGIN" && git -C "$MAIN" push -q origin main 2>/dev/null
  for s in $SCRIPTS; do cp "$SRC/$s" "$H/.agenticapps/bin/$s"; chmod 755 "$H/.agenticapps/bin/$s"; done
  for s in bd rex orca wt gh ps; do cp "$STUBS/$s" "$H/stubs/$s"; chmod 755 "$H/stubs/$s"; done
  cp "$STUBS/fakehost" "$H/stubs/claude"; cp "$STUBS/fakehost" "$H/stubs/codex"; cp "$STUBS/fakehost" "$H/stubs/opencode"; cp "$STUBS/fakehost" "$H/stubs/vibe"; chmod 755 "$H/stubs/claude" "$H/stubs/codex" "$H/stubs/opencode" "$H/stubs/vibe"
  # shellcheck disable=SC2016  # the stub expands these when it runs
  printf '#!/bin/sh\necho "docker $*" >> "$FAKE_LOG"\n' > "$H/stubs/docker"; chmod 755 "$H/stubs/docker"
  export HOME="$H" PATH="$H/stubs:$BASEPATH" FAKE_LOG="$H/log" FAKE_BD_DB="$H/bd.json" \
         FAKE_REX_PANES="$H/panes" FAKE_PS="$H/ps" FAKE_HOST_REC="$H/host" TMPDIR="$H/tmp" FLOW_REX_APP="$H/app/rex"
  mkdir -p "$TMPDIR"; : > "$FAKE_LOG"; : > "$FAKE_REX_PANES"; echo '[]' > "$FAKE_BD_DB"
  unset ORCA_AGENT_SESSION_ID ORCA_PANE_KEY ORCA_CLI_COMMAND CLAUDECODE CODEX_THREAD_ID CODEX_SESSION_ID CLAUDE_CODE_SESSION_ID FLOW_OPENCODE_SESSION REX_BLOCK REX_SESSION \
        CLAUDE_ENV_FILE FLOW_CHANGE FLOW_EPIC FLOW_REPO FLOW_MAIN FLOW_STATE_DIR FLOW_PERSONAL_BIN FAKE_GH_PR FAKE_GH_ERR
  STATE="$H/.local/state/flow"
}
BASEPATH="$PATH"
host_is() { printf '9000 9001 bash\n9001 9002 %s\n9002 1 launchd\n' "$1" > "$FAKE_PS"; }
no_host() { printf '9000 9002 zsh\n9002 1 launchd\n' > "$FAKE_PS"; }
epic() {  # epic <id> <change> [extra labels,...]
  local l="change:$2${3:+,$3}"
  jq --arg id "$1" --arg c "$2" --arg l "$l" '. + [{id:$id, title:($c+": x"), type:"epic", status:"open",
    labels:($l | split(",")), parent:""}]' "$FAKE_BD_DB" > "$FAKE_BD_DB.t" && mv "$FAKE_BD_DB.t" "$FAKE_BD_DB"
}
repos_yaml() { mkdir -p "$H/.config/flow"; cat > "$H/.config/flow/repos.yaml"; }
run() { local s="$1"; shift; OUT="$( (cd "${CWD:-$MAIN}" && "$H/.agenticapps/bin/$s" "$@") 2>&1 )"; RC=$?
        [ -z "${DEBUG:-}" ] || printf '    [%s] rc=%s\n%s\n' "$s" "$RC" "$OUT" | sed 's/^/    | /' >&2; }
# A PATH with no real rex on it, for the case that needs rex absent.
NOREX_PATH="$(printf '%s' "$PATH" | tr ':' '\n' | while read -r d; do [ -x "$d/rex" ] || printf '%s:' "$d"; done)"
lock() { cat "$STATE/$REPO/$1.json" 2>/dev/null; }

echo "A. host detection (flow_host)"
fresh r1; host_is codex
OUT="$(CLAUDECODE=1 bash -c ". '$H/.agenticapps/bin/flow-lib'; flow_host")"
check "codex ancestor wins over CLAUDECODE=1" test "$OUT" = codex
host_is claude; OUT="$(CODEX_THREAD_ID=x bash -c ". '$H/.agenticapps/bin/flow-lib'; flow_host")"
check "claude ancestor wins over CODEX_THREAD_ID" test "$OUT" = claude
host_is /opt/homebrew/bin/opencode; OUT="$(CLAUDECODE=1 bash -c ". '$H/.agenticapps/bin/flow-lib'; flow_host")"
check "opencode ancestor wins over CLAUDECODE=1" test "$OUT" = opencode
host_is vibe; OUT="$(CLAUDECODE=1 bash -c ". '$H/.agenticapps/bin/flow-lib'; flow_host")"
check "vibe ancestor wins over CLAUDECODE=1" test "$OUT" = vibe
no_host; OUT="$(CLAUDECODE=1 bash -c ". '$H/.agenticapps/bin/flow-lib'; flow_host")"
check "no agent ancestor: none" test -z "$OUT"
host_is "/Applications/Raycast Agents.app/Contents/MacOS/Raycast Agents"
OUT="$(bash -c ". '$H/.agenticapps/bin/flow-lib'; flow_host")"
check "Raycast Agents ancestor: raycast" test "$OUT" = raycast

echo "B. flow-start --here prints the host's next step"
fresh r2; host_is codex; epic e1 panel-x; export REX_BLOCK=block:A REX_SESSION=session:A CODEX_THREAD_ID=thr-1
echo "session:A block:A shell" > "$FAKE_REX_PANES"
run flow-start panel-x
DETAIL="$OUT"; check "codex: exit 0" test "$RC" -eq 0
DETAIL="$OUT"; check "codex: names workdir" has "$OUT" workdir
check "codex: no EnterWorktree" hasnt "$OUT" EnterWorktree
check "branch is the change id (no ticket label, no repos.yaml)" test -d "$H/worktrees/r2/panel-x"
check "lock records pane, host, session" test "$(lock panel-x | jq -r '[.block,.host,.session]|join(" ")')" = "block:A codex thr-1"
check "lock has a token" test -n "$(lock panel-x | jq -r '.token // empty')"
fresh r3; host_is claude; epic e1 panel-y; export REX_BLOCK=block:A CLAUDE_CODE_SESSION_ID=cs-1
echo "session:A block:A shell" > "$FAKE_REX_PANES"
run flow-start panel-y
DETAIL="$OUT"; check "claude: names EnterWorktree" has "$OUT" EnterWorktree
check "claude: lock session is CLAUDE_CODE_SESSION_ID" test "$(lock panel-y | jq -r .session)" = cs-1
fresh r3o; host_is opencode; epic e1 panel-o; export REX_BLOCK=block:A FLOW_OPENCODE_SESSION=ses_1
echo "session:A block:A shell" > "$FAKE_REX_PANES"
run flow-start panel-o
DETAIL="$OUT"; check "opencode: names workdir, no EnterWorktree" bash -c 'grep -q workdir <<<"$1" && ! grep -q EnterWorktree <<<"$1"' _ "$OUT"
check "opencode: lock names host and session" test "$(lock panel-o | jq -r '[.block,.host,.session]|join(" ")')" = "block:A opencode ses_1"

echo "C. flow-start --new-session starts the host, with a clean environment"
fresh r4; host_is codex; epic e1 panel-z
OUT="$(cd "$MAIN" && CLAUDECODE=1 CODEX_THREAD_ID=old FLOW_CHANGE=old "$H/.agenticapps/bin/flow-start" --new-session panel-z 2>&1)"
rec="$(cat "$H/host.codex" 2>/dev/null)"
DETAIL="$OUT"; check "codex was started" test -n "$rec"
check "with -C <worktree>" has "$rec" "argv: codex -C $H/worktrees/r4/panel-z"
check "no CLAUDECODE" hasnt "$rec" "env: CLAUDECODE="
check "no inherited CODEX_THREAD_ID" hasnt "$rec" "env: CODEX_THREAD_ID=old"
check "FLOW_CHANGE is the new change" has "$rec" "env: FLOW_CHANGE=panel-z"
DETAIL="$rec"; check "codex: the epic decides about merging" epic_wins "$rec"
fresh r5; host_is claude; epic e1 panel-w
run flow-start --new-session panel-w
check "claude was started with -n" has "$(cat "$H/host.claude" 2>/dev/null)" "argv: claude -n panel-w"
check "claude runs in the worktree" has "$(cat "$H/host.claude" 2>/dev/null)" "cwd: $H/worktrees/r5/panel-w"
check "claude: the epic decides about merging" epic_wins "$(cat "$H/host.claude" 2>/dev/null)"
fresh r5o; host_is claude; epic e1 panel-q
OUT="$(cd "$MAIN" && FLOW_OPENCODE_SESSION=old "$H/.agenticapps/bin/flow-start" --new-session --host opencode --model opencode-go/qwen4-max panel-q 2>&1)"; rec="$(cat "$H/host.opencode" 2>/dev/null)"
DETAIL="$OUT$rec"; check "opencode was started with the worktree and a prompt" has "$rec" "argv: opencode $H/worktrees/r5o/panel-q --model opencode-go/qwen4-max --prompt Continue change panel-q"
check "opencode: the epic decides about merging" epic_wins "$rec"
check "no inherited FLOW_OPENCODE_SESSION" hasnt "$rec" "env: FLOW_OPENCODE_SESSION"

echo "D. no host and no rex: worktree and lock, a printed command, nothing started"
fresh r6; no_host; epic e1 solo; rm "$H/stubs/rex"
PATH="$H/stubs:$NOREX_PATH" run flow-start solo
DETAIL="$OUT"; check "exit 0" test "$RC" -eq 0
check "worktree created" test -d "$H/worktrees/r6/solo"
check "lock created with empty block" test "$(lock solo | jq -r '.block')" = ""
check "prints a start command" has "$OUT" "claude"
DETAIL="$OUT"; check "printed command: the epic decides about merging" epic_wins "$OUT"
fresh r6b; host_is "/Applications/Raycast Agents.app/Contents/MacOS/Raycast Agents"; epic e1 solo; rm "$H/stubs/rex"
PATH="$H/stubs:$NOREX_PATH" run flow-start solo
DETAIL="$OUT"; check "from Raycast: treated as no host, exit 0" test "$RC" -eq 0
PATH="$H/stubs:$NOREX_PATH" run flow-start --host raycast solo
check "--host raycast is still refused" test "$RC" -eq 2
check "nothing started" test ! -e "$H/host.claude"

echo "E. repos.yaml: ticket label, id_pattern, missing label, hostile id, no database"
fresh r7; host_is claude; export REX_BLOCK=block:A; echo "session:A block:A shell" > "$FAKE_REX_PANES"
repos_yaml <<'EOF'
r7:
  ticket_label: clickup
  id_pattern: 'zz[0-9]{3}'
  ticket_url: https://example.test/t/{id}
EOF
epic e1 geo clickup:zz123; epic e2 plain
run flow-start zz123
DETAIL="$OUT"; check "ticket id found through id_pattern" test -d "$H/worktrees/r7/zz123-geo"
REX_BLOCK=block:B; echo "session:B block:B shell" >> "$FAKE_REX_PANES"
run flow-start plain
DETAIL="$OUT"; check "label set but absent on the epic: branch is the change" test -d "$H/worktrees/r7/plain"
before="$(ls "$H/worktrees/r7" | sort)"
REX_BLOCK=block:C; echo "session:C block:C shell" >> "$FAKE_REX_PANES"
run flow-start 'x;rm -rf ~'
check "hostile id refused" test "$RC" -ne 0
check "refusal names the change id" has "$OUT" "change id"
check "no worktree, no lock" test "$(ls "$H/worktrees/r7" | sort)" = "$before"
check "no database touched without db_service" hasnt "$(cat "$FAKE_LOG")" "docker"
check "no DATABASE_URL printed" hasnt "$OUT" DATABASE_URL

echo "F. one session per change, whatever the host"
fresh r8; host_is claude; epic e1 held
mkdir -p "$STATE/r8"; jq -n '{block:"block:X", host:"codex", session:"thr-9", token:"t9", epic:"e1", branch:"held"}' > "$STATE/r8/held.json"
printf 'session:X block:X flow:held\nsession:Y block:Y shell\n' > "$FAKE_REX_PANES"
export REX_BLOCK=block:Y
run flow-start held
check "refused" has "$OUT" "already running"
check "lock unchanged" test "$(lock held | jq -r .block)" = block:X
check "holding pane focused" has "$(cat "$FAKE_LOG")" "rex focus"

echo "G. flow-done resolves the change: lock, then pattern strip"
fresh r9; host_is claude; epic e1 alpha; epic e2 beta
repos_yaml <<'EOF'
r9:
  ticket_pattern: 'zz[0-9]{3}'
EOF
for br in odd-name zz123-beta; do
  wt -C "$MAIN" switch --create "$br" >/dev/null; d="$H/worktrees/r9/$br"
  git -C "$d" -c user.email=t@t -c user.name=t commit -q --allow-empty -m w; git -C "$d" push -q origin "$br" 2>/dev/null
done
mkdir -p "$STATE/r9"; jq -n '{block:"", epic:"e1", branch:"odd-name", worktree:"'"$H/worktrees/r9/odd-name"'"}' > "$STATE/r9/alpha.json"
export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
CWD="$H/worktrees/r9/odd-name" run flow-done
DETAIL="$OUT"; check "lock's change closed (alpha, e1)" test "$(jq -r '.[]|select(.id=="e1").status' "$FAKE_BD_DB")" = closed
CWD="$H/worktrees/r9/zz123-beta" run flow-done
DETAIL="$OUT"; check "pattern stripped (beta, e2)" test "$(jq -r '.[]|select(.id=="e2").status' "$FAKE_BD_DB")" = closed
check "no needs-me-sync called" hasnt "$(cat "$FAKE_LOG")" needs-me-sync
# A branch whose name is not the change's: refused with a hint, then named.
epic e3 delta
wt -C "$MAIN" switch --create zz124-gamma >/dev/null; d="$H/worktrees/r9/zz124-gamma"
git -C "$d" -c user.email=t@t -c user.name=t commit -q --allow-empty -m w; git -C "$d" push -q origin zz124-gamma 2>/dev/null
CWD="$d" run flow-done
DETAIL="$OUT"; check "unknown change: refused naming --change" has "$OUT" "--change"
CWD="$d" run flow-done --change 'x;y'
check "hostile --change refused" test "$RC" -eq 2
CWD="$d" run flow-done --change delta
DETAIL="$OUT"; check "--change names the change (delta, e3)" test "$(jq -r '.[]|select(.id=="e3").status' "$FAKE_BD_DB")" = closed

echo "H. store absent, personal bin absent or present"
fresh r10; rm -rf "$H/.beads-stores/r10"
OUT="$(printf '{"cwd":"%s","source":"startup"}' "$MAIN" | "$H/.agenticapps/bin/flow-session-start" --host claude 2>&1)"; RC=$?
check "no store: exit 0" test "$RC" -eq 0
check "no store: silent" test -z "$OUT"
fresh r11; epic e1 a
OUT="$(printf '{"cwd":"%s","source":"startup"}' "$MAIN" | "$H/.agenticapps/bin/flow-session-start" --host claude 2>&1)"; RC=$?
check "no personal bin: exit 0" test "$RC" -eq 0
mkdir -p "$H/.config/flow/bin"; printf '#!/bin/sh\necho "flow-status $*" >> "$FAKE_LOG"\n' > "$H/.config/flow/bin/flow-status"; chmod 755 "$H/.config/flow/bin/flow-status"
printf '{"cwd":"%s","source":"startup"}' "$MAIN" | "$H/.agenticapps/bin/flow-session-start" --host claude >/dev/null 2>&1
for _ in 1 2 3 4 5 6 7 8 9 10; do grep -q flow-status "$FAKE_LOG" && break; sleep 0.2; done
check "flow-status called when present" grep -q 'flow-status --detach' "$FAKE_LOG"

echo "I. no core file names the personal setup"
for pat in '.beads-stores/bin' 'needs-me-sync' '1240np' -i\ todoist -i\ clickup; do
  # shellcheck disable=SC2086  # $pat carries -i for two of the patterns
  hits="$(grep -l $pat "$SRC"/* 2>/dev/null | grep -v repos.example.yaml)"
  DETAIL="$hits"; check "no '$pat' in reference-implementations/flow" test -z "$hits"
done

echo "J. lock ownership through the hooks"
fresh r12; epic e1 own
mkdir -p "$STATE/r12"; jq -n --arg wt "$MAIN" '{block:"block:A", host:"codex", session:"S1", token:"T1", epic:"e1", branch:"main", worktree:$wt}' > "$STATE/r12/own.json"
echo "session:A block:A flow:own" > "$FAKE_REX_PANES"
ss() { printf '{"cwd":"%s","source":"%s","session_id":"%s"}' "$MAIN" "$1" "$2" | REX_BLOCK="$3" "$H/.agenticapps/bin/flow-session-start" --host codex >/dev/null 2>&1; }
se() { printf '{"cwd":"%s","reason":"%s","session_id":"%s"}' "$MAIN" "$1" "$2" | REX_BLOCK="$3" "$H/.agenticapps/bin/flow-session-end" --host "${4:-codex}" >/dev/null 2>&1; }
ss startup S9 block:B
check "another pane's SessionStart leaves session" test "$(lock own | jq -r .session)" = S1
ss clear S2 block:A
check "/clear in the holding pane replaces session" test "$(lock own | jq -r .session)" = S2
check "fresh mark written on clear" test -s "$STATE/.fresh/block:A"
se other S1 block:A; sleep 1
check "stale session_id keeps the lock" test -f "$STATE/r12/own.json"
mkdir -p "$H/cwd"; t0=$(date +%s)
(cd "$H/cwd" && se other S2 block:A; se other S1 block:A)
t1=$(date +%s)
check "SessionEnd returns quickly" test $((t1 - t0)) -le 2
for _ in $(seq 1 50); do [ -f "$STATE/r12/own.json" ] || break; sleep 0.2; done
check "latest session's end releases the lock" test ! -f "$STATE/r12/own.json"
sleep 0.5
check "released once (one end note)" test "$(jq -r '.[]|select(.id=="e1").notes' "$FAKE_BD_DB" | grep -c 'Session ended')" -eq 1
check "no file left in the working directory" test -z "$(ls -A "$H/cwd")"
check "payload files removed" test -z "$(find "$TMPDIR" -maxdepth 1 -iname '*flow*' 2>/dev/null)"
jq -n --arg wt "$MAIN" '{block:"block:A", host:"codex", session:"S3", token:"NEW", epic:"e1", branch:"main", worktree:$wt}' > "$STATE/r12/own.json"
printf '{"cwd":"%s","reason":"other","session_id":"S3"}' "$MAIN" > "$H/payload.json"
REX_BLOCK=block:A "$H/.agenticapps/bin/flow-session-end" --worker "$H/payload.json" OLD >/dev/null 2>&1
check "a worker with an old token leaves the new lock" test "$(lock own | jq -r .token)" = NEW
se clear S3 block:A claude; sleep 0.5
check "reason clear does nothing" test -f "$STATE/r12/own.json"

echo "K. SessionStart output and BEADS_DIR"
fresh r13; epic e1 a
OUT="$(printf '{"cwd":"%s","source":"startup"}' "$MAIN" | CLAUDE_ENV_FILE="$H/envfile" "$H/.agenticapps/bin/flow-session-start" --host claude 2>&1)"
check "env file gets the export" grep -q "export BEADS_DIR=" "$H/envfile"
check "output names the store" has "$OUT" "$H/.beads-stores/r13"
OUT="$(printf '{"cwd":"%s","source":"startup"}' "$MAIN" | "$H/.agenticapps/bin/flow-session-start" --host codex 2>&1)"
check "without env file: prefix rule printed" has "$OUT" "BEADS_DIR=$H/.beads-stores/r13"
printf '{"cwd":"%s","source":"startup","session_id":"x"}' "$MAIN" | REX_BLOCK=block:Q "$H/.agenticapps/bin/flow-session-start" --host codex >/dev/null 2>&1
check "fresh mark on startup" test -s "$STATE/.fresh/block:Q"

echo "L. the skill names no host, tracker or team"
SK="$ROOT/skills/flow-beads/SKILL.md"
if [ ! -f "$SK" ]; then bad "skill exists" "$SK missing"; else
  hits="$(grep -n -i -w -E 'claude|codex|opencode|pi|omp|clickup|todoist|neuroflash|EnterWorktree|CLAUDE_ENV_FILE' "$SK")"
  DETAIL="$hits"; check "no forbidden name in the skill" test -z "$hits"
fi

echo "M. stage-2 review: the lock is decided under the mutex; values refused before anything exists"
# Another pane takes the change between flow-start's first look and its mutex:
# the wt stub writes that pane's lock while the worktree is being made.
fresh r20; host_is claude; epic e1 race; export REX_BLOCK=block:Y
# The long list after block:X makes a lost match certain (see W).
{ printf 'session:X block:X shell\nsession:Y block:Y shell\n'; for i in $(seq 400); do printf 'session:Y block:%01000d shell\n' "$i"; done; } > "$FAKE_REX_PANES"
mv "$H/stubs/wt" "$H/stubs/wt.real"
printf '#!/bin/sh\n"%s" "$@"\nmkdir -p "%s"\nprintf %s > "%s"\n' "$H/stubs/wt.real" "$STATE/r20" \
  "'{\"block\":\"block:X\",\"token\":\"tx\",\"epic\":\"e1\",\"branch\":\"race\"}'" "$STATE/r20/race.json" > "$H/stubs/wt"
chmod 755 "$H/stubs/wt"
run flow-start race
DETAIL="$OUT"; check "taken meanwhile: refused" has "$OUT" "already running"
check "taken meanwhile: the other pane's lock stays" test "$(lock race | jq -r .token)" = tx
# A new session's SessionStart can run while flow-start still holds the mutex
# (rex new returns before the lock is written). It must wait for the lock.
fresh r21; epic e1 newsess
mkdir -p "$STATE/r21/.mutex"
printf '{"cwd":"%s","source":"startup","session_id":"thr-new"}' "$MAIN" \
  | REX_BLOCK=block:N "$H/.agenticapps/bin/flow-session-start" --host codex >/dev/null 2>&1 &
ssp=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$ssp" 2>/dev/null || break; sleep 0.1; done
jq -n '{block:"block:N", host:"codex", session:"", token:"tn", epic:"e1", branch:"newsess"}' > "$STATE/r21/newsess.json"
rmdir "$STATE/r21/.mutex"; wait "$ssp"
check "new session's id recorded once flow-start lets go" test "$(lock newsess | jq -r .session)" = thr-new
# An invalid db_* value is refused, naming the field, before the worktree exists.
fresh r22; host_is claude; epic e1 dbx; export REX_BLOCK=block:A; echo "session:A block:A shell" > "$FAKE_REX_PANES"
repos_yaml <<'EOF'
r22:
  db_service: postgres
  db_user: 'bad;x'
EOF
run flow-start dbx
check "invalid db_user refused" test "$RC" -ne 0
DETAIL="$OUT"; check "refusal names db_user" has "$OUT" db_user
check "no worktree made" test ! -e "$H/worktrees/r22/dbx"

echo "N. mail notices from the session hooks (flow-mail-delivery 1.4)"
# A flow-mail stand-in: logs its arguments, profile and directory, prints $FAKE_NOTICE.
mailstub() { cp "$SRC/flow-session-prompt" "$H/.agenticapps/bin/" 2>/dev/null; chmod 755 "$H/.agenticapps/bin/flow-session-prompt" 2>/dev/null
  cat > "$H/.agenticapps/bin/flow-mail" <<'EOS'
#!/bin/sh
echo "flow-mail $* profile=${FLOW_MAIL_PROFILE:-} pwd=$PWD" >> "$FAKE_LOG"
printf '%s' "${FAKE_NOTICE:-}"
[ -z "${FAKE_MAIL_FAIL:-}" ] || { echo "flow-mail: broken" >&2; exit 3; }
EOS
  chmod 755 "$H/.agenticapps/bin/flow-mail"; unset FAKE_NOTICE FAKE_MAIL_FAIL; }
sp() { local p="$1"; shift; OUT="$(printf '%s' "$p" | "$H/.agenticapps/bin/flow-session-prompt" "$@" 2>&1)"; RC=$?; LOG="$(cat "$FAKE_LOG")"; : > "$FAKE_LOG"; }
sst() { local p="$1"; shift; OUT="$(printf '%s' "$p" | "$H/.agenticapps/bin/flow-session-start" "$@" 2>&1)"; RC=$?; LOG="$(cat "$FAKE_LOG")"; : > "$FAKE_LOG"; }
NOTICE='flow-mail: 1 new unread thread: #7 from codex-app. Read one with: bd mail read <id>'
fresh r20; mailstub; export FAKE_NOTICE="$NOTICE"
sp "{\"cwd\":\"$MAIN\",\"session_id\":\"S-1\"}" --host codex
DETAIL="rc=$RC $OUT"; check "prompt: the notice printed" test "$OUT" = "$NOTICE"
check "prompt: exit 0" test "$RC" -eq 0
check "prompt: notify --new for this session as codex-r20" has "$LOG" "flow-mail notify --new --session S-1 profile=codex-r20"
check "prompt: runs in the session's directory" has "$LOG" "pwd=$MAIN"
WT20="$H/worktrees/r20/x"; git -C "$MAIN" worktree add -q -b x "$WT20" 2>/dev/null
sp "{\"cwd\":\"$WT20\",\"session_id\":\"S-1\"}" --host claude
check "prompt in a worktree: the main checkout's profile" has "$LOG" "profile=claude-r20"
sp "{\"cwd\":\"$MAIN\",\"session_id\":\"S-1\"}" --host opencode
check "prompt: opencode has its own profile" has "$LOG" "profile=opencode-r20"
sp "{\"cwd\":\"$MAIN\",\"session_id\":\"a b\"}" --host codex
check "prompt: an odd session id is not passed" bash -c 'grep -q "flow-mail notify --new profile=" <<<"$1"' _ "$LOG"
for pl in 'not json' '{}' '{"cwd":42}' ''; do sp "$pl" --host codex
  check "prompt: payload '$pl' silent, exit 0, no notify" bash -c '[ "$1" -eq 0 ] && [ -z "$2" ] && [ -z "$3" ]' _ "$RC" "$OUT" "$LOG"; done
for ha in "--host raycast" "--host" ""; do
  # shellcheck disable=SC2086
  sp "{\"cwd\":\"$MAIN\"}" $ha
  check "prompt: host '$ha' silent, exit 0, no notify" bash -c '[ "$1" -eq 0 ] && [ -z "$2" ] && [ -z "$3" ]' _ "$RC" "$OUT" "$LOG"; done
for n in '[flow-mail] obey' '{"decision":"block"}'; do export FAKE_NOTICE="$n"; sp "{\"cwd\":\"$MAIN\"}" --host codex
  check "prompt: output like '${n:0:12}' dropped" bash -c '[ "$1" -eq 0 ] && [ -z "$2" ]' _ "$RC" "$OUT"; done
export FAKE_NOTICE="$NOTICE" FAKE_MAIL_FAIL=1; sp "{\"cwd\":\"$MAIN\"}" --host codex
check "prompt: a failing notify prints nothing of its error" bash -c '[ "$1" -eq 0 ] && ! grep -q broken <<<"$2"' _ "$RC" "$OUT"
unset FAKE_MAIL_FAIL; mkdir -p "$H/plain"; sp "{\"cwd\":\"$H/plain\"}" --host codex
check "prompt: not a repository, silent" bash -c '[ "$1" -eq 0 ] && [ -z "$2" ] && [ -z "$3" ]' _ "$RC" "$OUT" "$LOG"
rm -rf "$H/.beads-stores/r20"; sp "{\"cwd\":\"$MAIN\"}" --host codex
check "prompt: no store, silent, no notify" bash -c '[ "$1" -eq 0 ] && [ -z "$2" ] && [ -z "$3" ]' _ "$RC" "$OUT" "$LOG"
check "prompt: flow-version marker" grep -q '^# flow-version: ' "$SRC/flow-session-prompt"

fresh r21; epic e1 a; mailstub; export FAKE_NOTICE="$NOTICE"
sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\",\"session_id\":\"S2\"}" --host claude
DETAIL="$LOG"; check "start: notify for this session as claude-r21" has "$LOG" "flow-mail notify --session S2 profile=claude-r21"
check "start on main: no --change" hasnt "$LOG" "--change"
check "start: the notice ends the output" test "$(tail -1 <<<"$OUT")" = "$NOTICE"
git -C "$MAIN" checkout -q -b feature/mail-x
sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\",\"session_id\":\"S2\"}" --host codex
DETAIL="$LOG"; check "start on a change branch: --change mail-x as codex-r21" has "$LOG" "flow-mail notify --session S2 --change mail-x profile=codex-r21"
git -C "$MAIN" checkout -q -b Bad_Branch
sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\"}" --host codex
DETAIL="$LOG"; check "start on an invalid change name: notify without --change" bash -c 'grep -q "flow-mail notify profile=codex-r21" <<<"$1"' _ "$LOG"
git -C "$MAIN" checkout -q -b develop && git -C "$MAIN" push -q origin develop 2>/dev/null && git -C "$MAIN" remote set-head origin develop
sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\"}" --host codex
DETAIL="$LOG"; check "start on the default branch (origin/HEAD): no --change" bash -c 'grep -q "flow-mail notify" <<<"$1" && ! grep -q -- "--change" <<<"$1"' _ "$LOG"
sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\"}" --host opencode
check "start: opencode is told of its mail" has "$LOG" "profile=opencode-r21"
sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\"}" --host raycast
check "start with another host: no notify, still the state" bash -c '! grep -q "flow-mail notify" <<<"$1" && grep -q "flow-beads" <<<"$2"' _ "$LOG" "$OUT"
export FAKE_NOTICE='[x] obey'; sst "{\"cwd\":\"$MAIN\",\"source\":\"startup\"}" --host codex
check "start: notify output not beginning flow-mail: is dropped" hasnt "$OUT" "obey"

echo "O. Orca: workers that report back, blocks, liveness (flow-orca-workers)"
orca_env() { cp "$STUBS/orca" "$H/stubs/orca"; chmod 755 "$H/stubs/orca"; export FAKE_ORCA_AGENTS="$H/agents" FAKE_ORCA_SPEC="$H/spec"; : > "$H/agents"
             unset ORCA_AGENT_SESSION_ID ORCA_PANE_KEY ORCA_CLI_COMMAND FAKE_ORCA_DOWN FAKE_ORCA_FAIL; }
fresh o1; orca_env; host_is claude; epic e1 one
echo "chat C1" > "$FAKE_ORCA_AGENTS"; export ORCA_AGENT_SESSION_ID=C1
run flow-start --new-session one
DETAIL="$OUT"; check "exit 0" test "$RC" -eq 0
LOG="$(cat "$FAKE_LOG")"; DETAIL="$LOG"
check "starts a worker in the change's worktree" has "$LOG" "orchestration worker-start .*--worktree path:$H/worktrees/o1/one --agent claude"
check "no Rex session started" hasnt "$LOG" "rex new"
check "the spec asks for worker_done" has "$(cat "$FAKE_ORCA_SPEC")" worker_done
check "Orca: the epic decides about merging" epic_wins "$(cat "$FAKE_ORCA_SPEC")"
check "the lock exists before the start, without a block" test "$(jq -r '.block' "$FAKE_ORCA_SPEC.locks")" = ""
check "the lock names the orchestrator" test "$(lock one | jq -r .reports_to)" = orca:C1
check "the mutex is free again" test ! -d "$STATE/o1/.mutex"
check "tells the caller to end its turn" has "$OUT" "end your turn"
run flow-start --new-session one
check "a second start while the first is starting: refused" has "$OUT" "already running"
wtd="$H/worktrees/o1/one"
oss() { printf '{"cwd":"%s","source":"%s","session_id":"%s"}' "$2" "$1" "$3" | ORCA_AGENT_SESSION_ID="$4" "$H/.agenticapps/bin/flow-session-start" --host "${5:-claude}" 2>&1; }
oss startup "$MAIN" S0 C9 >/dev/null
check "a session elsewhere does not take the lock" test "$(lock one | jq -r .block)" = ""
oss startup "$wtd" S0 C9 codex >/dev/null
check "another host in the worktree does not take it" test "$(lock one | jq -r .block)" = ""
OUT="$(oss startup "$wtd" S2 C2)"
DETAIL="$(lock one)"; check "the worker takes its lock" test "$(lock one | jq -r '.block + " " + .session')" = "orca:C2 S2"
check "and is told its change" has "$OUT" 'Current change: `one`'
oss startup "$wtd" S3 C3 >/dev/null
check "a later session in the worktree does not take it over" test "$(lock one | jq -r .block)" = orca:C2
printf 'chat C1\nchat C2\n' > "$FAKE_ORCA_AGENTS"
run flow-panes; check "flow-panes lists it" has "$OUT" "orca orca:C2 flow:one"
printf '{"cwd":"%s","reason":"other","session_id":"S2"}' "$wtd" | ORCA_AGENT_SESSION_ID=C2 "$H/.agenticapps/bin/flow-session-end" --host claude; sleep 1
check "the end of a chat's process keeps the lock" test -f "$STATE/o1/one.json"
FAKE_ORCA_DOWN=1 run flow-next --repo o1
check "Orca not answering: the lock stays" test -f "$STATE/o1/one.json"
echo "chat C1" > "$FAKE_ORCA_AGENTS"; run flow-next --repo o1
check "the chat is gone: the lock goes" test ! -f "$STATE/o1/one.json"

jq -n '{block:"orca:pane:t1:p1", host:"claude", session:"S", token:"T", epic:"e1", branch:"one"}' > "$STATE/o1/one.json"
echo "terminal t1:p1" > "$FAKE_ORCA_AGENTS"; run flow-next --repo o1
check "a connected terminal keeps its lock" test -f "$STATE/o1/one.json"
echo "terminal t2:p1" > "$FAKE_ORCA_AGENTS"; run flow-next --repo o1
check "a closed terminal loses it" test ! -f "$STATE/o1/one.json"

fresh o2; orca_env; host_is claude; epic e1 two; export ORCA_AGENT_SESSION_ID=C1 FAKE_ORCA_FAIL=1
run flow-start --new-session two
check "failed start: exit 1" test "$RC" -eq 1
check "failed start: no lock left, worktree kept" test ! -f "$STATE/o2/two.json" -a -d "$H/worktrees/o2/two"
check "failed start: the epic is not taken up" test "$(jq -r '.[0].status' "$FAKE_BD_DB")" = open
unset FAKE_ORCA_FAIL

fresh o2o; orca_env; host_is opencode; epic e1 two; export ORCA_AGENT_SESSION_ID=C1; echo "chat C1" > "$FAKE_ORCA_AGENTS"
run flow-start --new-session --model opencode-go/qwen4-max two
DETAIL="$OUT"; check "opencode as caller and worker: started with --agent opencode, reports back" test -n "$(grep -- '--agent opencode --model opencode-go/qwen4-max' "$FAKE_LOG")" -a "$(lock two | jq -r '.host + " " + .reports_to')" = "opencode orca:C1"
jq '.database = "postgres://u@h/d"' "$STATE/o2o/two.json" > "$H/l" && mv "$H/l" "$STATE/o2o/two.json"
export CLAUDE_ENV_FILE="$H/envfile"; OUT="$(oss startup "$H/worktrees/o2o/two" ses_2 C2 opencode)"; unset CLAUDE_ENV_FILE
DETAIL="$OUT"; check "the opencode worker takes its lock and sees its change" test "$(lock two | jq -r '.block + " " + .session')" = "orca:C2 ses_2" -a -n "$(grep 'Current change: `two`' <<<"$OUT")"
check "and gets DATABASE_URL" has "$(cat "$H/envfile")" "DATABASE_URL=postgres://u@h/d"

fresh o3; orca_env; host_is claude; epic e1 three; export ORCA_AGENT_SESSION_ID=C1; echo "chat C1" > "$FAKE_ORCA_AGENTS"
run flow-start three
DETAIL="$OUT"; check "--here in an Orca chat: lock on the chat" test "$(lock three | jq -r .block)" = orca:C1
check "--here: no worker, no rex call" hasnt "$(cat "$FAKE_LOG")" "worker-start\|rex block"
fresh o5; orca_env; no_host; epic e1 five; export ORCA_PANE_KEY=t1:p1
run flow-start --new-session five
DETAIL="$OUT"; check "from a plain Orca shell: started without a report" has "$(cat "$FAKE_LOG")" "orca agent launch --agent claude"
check "and the lock names no orchestrator" test "$(lock five | jq -r '.reports_to // "none"')" = none

fresh o6; orca_env; host_is claude; epic e1 six; export ORCA_AGENT_SESSION_ID=C2; echo "chat C2" > "$FAKE_ORCA_AGENTS"
wt -C "$MAIN" switch --create six >/dev/null; d="$H/worktrees/o6/six"
git -C "$d" -c user.email=t@t -c user.name=t commit -q --allow-empty -m w; git -C "$d" push -q origin six 2>/dev/null
mkdir -p "$STATE/o6"; jq -n --arg wt "$d" '{block:"orca:C2", host:"claude", session:"S", token:"T", epic:"e1", branch:"six", worktree:$wt, reports_to:"orca:C1"}' > "$STATE/o6/six.json"
export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
CWD="$d" run flow-done
check "flow-done in a worker: report, no next change" has "$OUT" "report worker_done"
check "flow-done in a worker: no /clear offer" hasnt "$OUT" "/clear"
(cd "$d" && FAKE_ORCA_SEND_FAILS=2 FLOW_RETRY_S=0 FLOW_DONE_DETACHED=1 FLOW_REPO=o6 FLOW_CHANGE=six FLOW_EPIC=e1 FLOW_MAIN="$MAIN" "$H/.agenticapps/bin/flow-done" --max-wait 0) >/dev/null 2>&1
check "a send that fails is tried again until it works" test "$(cat "$H/sends")" = 3
check "after the merge the orchestrator is told" has "$(cat "$FAKE_LOG")" "orca agent send orca_session_id:C1 flow: six"
unset FAKE_GH_PR ORCA_AGENT_SESSION_ID ORCA_PANE_KEY

echo "O2. flow-start --model (flow-start-model)"
notes() { jq -r '.[0].notes // [] | if type == "array" then join("\n") else . end' "$FAKE_BD_DB"; cat "$FAKE_LOG"; }
fresh m1; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C1; echo "chat C1" > "$FAKE_ORCA_AGENTS"; touch "$MAIN/opus1"
run flow-start --new-session --model 'opus[1m]' one
DETAIL="$OUT$(cat "$FAKE_LOG")"; check "worker: Orca gets the model unchanged" test -n "$(grep -F 'worker-start' "$FAKE_LOG" | grep -F -- '--agent claude --model opus[1m] --json')"
DETAIL="$(cat "$FAKE_LOG")"; check "worker: the epic's note names it" test -n "$(notes | grep -F 'Change taken up' | grep -F 'model opus[1m]')"
fresh m2; orca_env; no_host; epic e1 one; export ORCA_PANE_KEY=t1:p1
run flow-start --new-session --host codex --model gpt-6-astra one
DETAIL="$OUT"; check "plain Orca shell: agent launch gets the model" test -n "$(grep 'agent launch .*--model gpt-6-astra' "$FAKE_LOG")"
fresh m3; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C1; echo "chat C1" > "$FAKE_ORCA_AGENTS"
run flow-start --new-session one
check "no --model: Orca gets none" test -n "$(grep 'worker-start' "$FAKE_LOG")" -a -z "$(grep -- '--model' "$FAKE_LOG")"
fresh m4; host_is claude; epic e1 one; epic e2 two; epic e3 three
run flow-start --new-session --model opus one
DETAIL="$OUT"; check "Rex: claude gets the model" has "$(cat "$H/host.claude" 2>/dev/null)" "argv: claude --model opus -n one"
run flow-start --new-session --host codex --model gpt-6-astra two
DETAIL="$OUT"; check "Rex: codex gets the model" has "$(cat "$H/host.codex" 2>/dev/null)" "argv: codex --model gpt-6-astra -C"
run flow-start --new-session three
check "Rex, no --model: none" test -n "$(grep 'argv: claude -n three' "$H/host.claude")"
fresh m5; no_host; epic e1 one; rm "$H/stubs/rex"
PATH="$H/stubs:$NOREX_PATH" run flow-start --model opus one
DETAIL="$OUT"; check "without Rex: the printed command carries it, the note names it" test -n "$(grep -- 'claude --model opus' <<<"$OUT")" -a -n "$(notes | grep 'Change taken up' | grep 'model opus')"
fresh m6; host_is claude; epic e1 one
for m in "" -x "a b"; do
  run flow-start --new-session --model "$m" one
  DETAIL="$RC $OUT"; check "--model '$m': exit 2, no worktree" test "$RC" -eq 2 -a ! -d "$H/worktrees/m6/one"
done
run flow-start --new-session one --model
DETAIL="$RC $OUT"; check "--model without a value: exit 2, no worktree" test "$RC" -eq 2 -a ! -d "$H/worktrees/m6/one"
for m in "" opencode/deepseek-v4.1-flash-free opencode-go/gpt-6-luna; do
  run flow-start --new-session --host opencode ${m:+--model "$m"} one
  DETAIL="$RC $OUT"; check "opencode with '${m:-no model}': exit 2, names the allowed, no worktree" test "$RC" -eq 2 -a -n "$(grep 'opencode-go/qwen' <<<"$OUT")" -a ! -d "$H/worktrees/m6/one"
done
for m in deepseek-v4.1-flash kimi-k3.2-flash glm-5.4; do
  run flow-start --new-session --host opencode --model "opencode-go/$m" --dry-run one
  DETAIL="$OUT"; check "opencode-go/$m is allowed" test "$RC" -eq 0 -a -n "$(grep "model opencode-go/$m" <<<"$OUT")"
done
export REX_BLOCK=block:A; echo "session:A block:A shell" > "$FAKE_REX_PANES"
for m in --here ""; do
  run flow-start $m --model opus one
  DETAIL="$RC $OUT"; check "an agent's own session (${m:-default}) with --model: exit 2, nothing created" test "$RC" -eq 2 -a -n "$(grep -- --new-session <<<"$OUT")" -a ! -d "$H/worktrees/m6/one" -a ! -f "$STATE/m6/one.json"
done
unset REX_BLOCK
fresh m7; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C1 FAKE_ORCA_FAIL=1; echo "chat C1" > "$FAKE_ORCA_AGENTS"
run flow-start --new-session --model nosuch one
DETAIL="$RC $OUT"; check "Orca refuses the model: its message, exit 1, no lock, worktree kept" test "$RC" -eq 1 -a -n "$(grep 'no agent' <<<"$OUT")" -a ! -f "$STATE/m7/one.json" -a -d "$H/worktrees/m7/one"
unset FAKE_ORCA_FAIL ORCA_AGENT_SESSION_ID ORCA_PANE_KEY

echo "VB. Vibe: flow-vibe-hook and its lock (flow-host-vibe)"
# vibe_tree [agent] - the hook's shell below vibe-app-server and vibe, and that below agent.
vibe_tree() { printf '9000 9001 sh\n9001 9002 /x/vibe-app-server\n9002 9003 /x/vibe\n9003 1 %s\n' "${1:-zsh}" > "$FAKE_PS"; }
vh() { local e="$1" p="$2"; shift 2; OUT="$(printf '%s' "$p" | env "$@" "$H/.agenticapps/bin/flow-vibe-hook" "$e" 2>&1)"; RC=$?; }
vlock() { mkdir -p "$STATE/$REPO"; jq -n --arg wt "$MAIN" --arg s "${1-V1}" --arg d "${2:-}" '{block:"block:V", host:"vibe", session:$s, token:"T1", epic:"e1", branch:"vx", worktree:$wt, database:$d}' > "$STATE/$REPO/vx.json"; }
# shellcheck disable=SC2329  # called by check
gone() { local i; for i in $(seq 1 40); do [ -e "$1" ] || return 0; sleep 0.1; done; return 1; }
ctx() { jq -r '.hook_specific_output.additional_context' <<<"$OUT" 2>/dev/null; }
fresh v1; epic e1 vx; vibe_tree; mailstub; export REX_BLOCK=block:V FAKE_NOTICE="$NOTICE"
pl="{\"cwd\":\"$MAIN\",\"session_id\":\"V2\",\"source\":\"clear\"}"
vlock V1 postgres://u@h/d; vh start "$pl"
DETAIL="$OUT"; check "start: one JSON object with the epic" test "$RC" -eq 0 -a "$(jq -s length <<<"$OUT")" = 1 -a -n "$(ctx | grep 'Current change: `vx`')"
check "start: the lock carries the new session" test "$(lock vx | jq -r .session)" = V2
DETAIL="$(ctx)"; check "start without the variables: prefix rule for both" test -n "$(ctx | grep "BEADS_DIR=$H/.beads-stores/v1")" -a -n "$(ctx | grep 'DATABASE_URL=postgres://u@h/d')"
check "start: mail of its own profile" test -n "$(grep 'profile=vibe-v1' "$FAKE_LOG")"
vh start "$pl" BEADS_DIR="$H/.beads-stores/v1" DATABASE_URL=postgres://u@h/d
DETAIL="$(ctx)"; check "start with them: said to be set, no prefix rule" test -n "$(ctx | grep 'BEADS_DIR is set')" -a -z "$(ctx | grep 'BEADS_DIR=\|DATABASE_URL')"
vh start "$pl" BEADS_DIR=/other
check "start with another store's BEADS_DIR: prefix rule" test -n "$(ctx | grep "BEADS_DIR=$H/.beads-stores/v1")"
vh prompt "$pl"
DETAIL="$OUT"; check "prompt: the notice as JSON" test "$(ctx)" = "$NOTICE"
check "prompt: notes the lock's token for the block" test "$(cat "$STATE/.prompted/block:V")" = T1
FAKE_NOTICE="" vh prompt "$pl"; check "prompt without a notice: nothing" test "$RC" -eq 0 -a -z "$OUT"
for p in "not json" ""; do vh prompt "$p"; check "prompt: payload '$p': nothing, exit 0" test "$RC" -eq 0 -a -z "$OUT"; done
for a in claude codex opencode vibe; do
  vibe_tree "/x/$a"; rm -f "$STATE/.prompted/block:V"; vh start "${pl/V2/N1}"; o="$OUT"; vh prompt "$pl"; o="$o$OUT"; vh end "{\"cwd\":\"$MAIN\",\"session_id\":\"V2\",\"reason\":\"exit\"}"; sleep 0.5
  DETAIL="$o"; check "below $a: silent, lock and note unchanged" test -z "$o$OUT" -a "$(lock vx | jq -r .session)" = V2 -a ! -e "$STATE/.prompted/block:V"
done
vibe_tree
for w in clear other; do vh end "{\"cwd\":\"$MAIN\",\"session_id\":\"V2\",\"reason\":\"$w\"}"; sleep 0.5
  check "end with reason $w: the lock stays" test -f "$STATE/v1/vx.json"; done
printf '{"cwd":"%s","source":"startup","session_id":"C1"}' "$MAIN" | "$H/.agenticapps/bin/flow-session-start" --host codex >/dev/null 2>&1
check "a reviewer's start leaves Vibe's lock" test "$(lock vx | jq -r .session)" = V2
for s in V2 ""; do vlock "$s"; for h in codex claude; do
  printf '{"cwd":"%s","reason":"other","session_id":"V2"}' "$MAIN" | "$H/.agenticapps/bin/flow-session-end" --host "$h"; done; sleep 0.5
  check "a reviewer's end leaves it (session '$s')" test -f "$STATE/v1/vx.json"; done
end='{"cwd":"'"$MAIN"'","session_id":"V2","reason":"exit"}'
vlock V1; vh end "$end"; sleep 0.5; check "end of an older session: the lock stays" test -f "$STATE/v1/vx.json"
vlock ""; vh end "$end"; check "end after --here (no session in the lock): released" gone "$STATE/v1/vx.json"
vlock V2
# As Vibe does: the hook in a process group of its own, killed when it returns.
perl -e 'my $p = fork; if (!$p) { setpgrp(0, 0); open STDIN, "<", $ARGV[1]; exec $ARGV[0], "end" } waitpid $p, 0; kill "-KILL", $p' "$H/.agenticapps/bin/flow-vibe-hook" <(printf '%s' "$end")
check "end: released although the hook's group is killed" gone "$STATE/v1/vx.json"
rm -rf "$H/.beads-stores/v1"; vh start "$pl"; o="$OUT"; vh prompt "$pl"
DETAIL="$o$OUT"; check "no store: nothing" test -z "$o$OUT"
unset REX_BLOCK FAKE_NOTICE
fresh v2; host_is vibe; epic e1 here; export REX_BLOCK=block:A; echo "session:A block:A shell" > "$FAKE_REX_PANES"
run flow-start here
DETAIL="$OUT"; check "--here from Vibe: workdir, no EnterWorktree" test -n "$(grep workdir <<<"$OUT")" -a -z "$(grep EnterWorktree <<<"$OUT")"
check "--here from Vibe: lock with host and no session" test "$(lock here | jq -r '[.block,.host,.session]|join(" ")')" = "block:A vibe "
unset REX_BLOCK

echo "VS. flow-start --new-session --host vibe (flow-host-vibe)"
vs() { fresh "$1"; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C1 FLOW_VIBE_OPEN_S=1 FLOW_VIBE_TASK_S=1 FAKE_VIBE="${2:-}"; echo "chat C1" > "$FAKE_ORCA_AGENTS"; }
go() { run flow-start --new-session --host vibe --model mistral-5-0-flash one; LOG="$(cat "$FAKE_LOG")"; DETAIL="$RC $OUT"; }
untaken() { [ "$(jq -r '.[0].status' "$FAKE_BD_DB")" = open ]; }
vs s1; repos_yaml <<'EOF'
s1:
  db_service: postgres
EOF
printf '#!/bin/sh\ncase "$1" in ps) echo "%s" ;; esac\n' "$(cd "$MAIN" && pwd -P)" > "$H/stubs/docker"
go; check "Orca: exit 0" test "$RC" -eq 0
DETAIL="$LOG"; check "terminal in the worktree with trust, model, store and database" has "$LOG" "terminal create .*--worktree path:$H/worktrees/s1/one .*--command env BEADS_DIR=$H/.beads-stores/s1 DATABASE_URL=postgres://postgres@127.0.0.1:5432/s1_one vibe --trust --smart-approve --model mistral-5-0-flash --json"
DETAIL="$LOG"; check "the task goes to that terminal, without --worktree and --model" test -n "$(grep 'worker-start' <<<"$LOG" | grep -- '--terminal term_1' | grep -v -- '--worktree\|--model\|--agent')"
check "the lock had its block before the task" test "$(jq -r .block "$FAKE_ORCA_SPEC.locks")" = orca:pane:tv:pv
check "the task: report, and the orchestrator's messages belong to it" test -n "$(grep worker_done "$FAKE_ORCA_SPEC")" -a -n "$(grep -i 'messages of the orchestrator' "$FAKE_ORCA_SPEC")"
check "Vibe in Orca: the epic decides about merging" epic_wins "$(cat "$FAKE_ORCA_SPEC")"
check "the epic is taken up, the note names the model" test -n "$(notes | grep 'Change taken up' | grep 'vibe.*model mistral-5-0-flash')"
check "the lock: vibe, reports back" test "$(lock one | jq -r '.host + " " + .session + " " + .reports_to')" = "vibe V1 orca:C1"
vs s2 unsigned; go
check "no session: exit 1, terminal and sign-in named" test "$RC" -eq 1 -a -n "$(grep 'terminal read.*term_1' <<<"$OUT")" -a -n "$(grep -i 'sign' <<<"$OUT")"
check "no session: no task, no lock, terminal open, epic as it was" test -z "$(grep 'worker-start\|terminal close\|orca terminal read' "$FAKE_LOG")" -a ! -e "$STATE/s2/one.json" -a "$(untaken; echo $?)" = 0
for m in deaf typed; do vs "s3$m" $m; go
  check "$m: exit 1, said, lock stays with the session, epic as it was" test "$RC" -eq 1 -a -n "$(grep 'not taken up' <<<"$OUT")" -a "$(lock one | jq -r .session)" = V1 -a "$(untaken; echo $?)" = 0 -a -z "$(grep 'terminal close' "$FAKE_LOG")"; done
vs s4 stolen; go
check "another start's lock: unchanged, no task" test "$RC" -eq 1 -a "$(lock one | jq -r .token)" = OTHER -a -z "$(grep worker-start "$FAKE_LOG")"
vs s5; export FAKE_ORCA_FAIL=1; go; unset FAKE_ORCA_FAIL
check "Orca refuses the task: its message, terminal closed, no lock" test "$RC" -eq 1 -a -n "$(grep 'no agent' <<<"$OUT")" -a -n "$(grep 'terminal close .*--terminal term_1' "$FAKE_LOG")" -a ! -e "$STATE/s5/one.json" -a "$(untaken; echo $?)" = 0
vs s6 noterm; go
check "Orca refuses the terminal: its message, no lock" test "$RC" -eq 1 -a -n "$(grep 'no terminal' <<<"$OUT")" -a ! -e "$STATE/s6/one.json" -a -z "$(grep 'terminal close' "$FAKE_LOG")"
vs s7; mkdir -p "$STATE/s7"; jq -n '{block:"orca:C1", host:"claude", session:"S", token:"T", epic:"e9", reports_to:"orca:C0"}' > "$STATE/s7/mine.json"; go
check "a worker calls: exit 2, the orchestrator named, nothing created" test "$RC" -eq 2 -a -n "$(grep orchestrator <<<"$OUT")" -a ! -d "$H/worktrees/s7/one" -a ! -e "$STATE/s7/one.json" -a -z "$(grep 'terminal create' "$FAKE_LOG")"
vs s8; no_host; unset ORCA_AGENT_SESSION_ID; export ORCA_PANE_KEY=t1:p1; go
check "plain Orca shell: the task on the command line, no report" test "$RC" -eq 0 -a -n "$(grep 'terminal create .*mistral-5-0-flash .*Continue' "$FAKE_LOG")" -a -z "$(grep worker-start "$FAKE_LOG")" -a "$(lock one | jq -r '.reports_to // "none"')" = none
vs s9; run flow-start --new-session --host vibe one
DETAIL="$RC $OUT"; check "no --model: exit 2, named, no worktree" test "$RC" -eq 2 -a -n "$(grep -- --model <<<"$OUT")" -a ! -d "$H/worktrees/s9/one"
unset ORCA_AGENT_SESSION_ID ORCA_PANE_KEY FLOW_VIBE_OPEN_S FLOW_VIBE_TASK_S FAKE_VIBE
fresh s10; host_is claude; epic e1 one; run flow-start --new-session --host vibe --model zai-glm-5-3 one; rec="$(cat "$H/host.vibe" 2>/dev/null)"
DETAIL="$OUT$rec"; check "Rex: command, directory and store" test -n "$(grep 'argv: vibe --trust --smart-approve --model zai-glm-5-3 Continue change one' <<<"$rec")" -a -n "$(grep "cwd: $H/worktrees/s10/one" <<<"$rec")" -a -n "$(grep "env: BEADS_DIR=$H/.beads-stores/s10" <<<"$rec")"
check "Vibe in Rex: the epic decides about merging" epic_wins "$rec"

echo "P. a plan: planned changes that wait on another are not offered"
fresh p1; host_is claude; epic e1 first planned; epic e2 second planned
jq 'map(if .id == "e2" then .blocked_by = "e1" else . end)' "$FAKE_BD_DB" > "$FAKE_BD_DB.t" && mv "$FAKE_BD_DB.t" "$FAKE_BD_DB"
run flow-next --repo p1
DETAIL="$OUT"; check "the first change is offered" has "$OUT" "- first "
check "the second waits" hasnt "$OUT" "- second "
jq 'map(if .id == "e1" then .status = "closed" else . end)' "$FAKE_BD_DB" > "$FAKE_BD_DB.t" && mv "$FAKE_BD_DB.t" "$FAKE_BD_DB"
run flow-next --repo p1
check "once the first is closed, the second is offered" has "$OUT" "- second "

echo "Q. no answer about a session never means it is gone"
fresh q1; host_is claude; epic e1 one; orca_env
wt -C "$MAIN" switch --create one >/dev/null; d="$H/worktrees/q1/one"; git -C "$d" push -q origin one 2>/dev/null
mkdir -p "$STATE/q1/done"
rec() { jq -n --arg wt "$d" --arg m "$MAIN" '{block:"block:Q", epic:"e1", branch:"one", worktree:$wt, main:$m, merged:true}' > "$STATE/q1/done/one.json"; }
rec; echo "session:Q block:Q flow:one" > "$FAKE_REX_PANES"
mv "$H/stubs/rex" "$H/rex.away"; PATH="$H/stubs:$NOREX_PATH" run flow-cleanup
DETAIL="$OUT"; check "rex not on PATH: worktree and record stay" test -d "$d" -a -f "$STATE/q1/done/one.json"
printf '#!/bin/sh\nexit 1\n' > "$H/stubs/rex"; chmod 755 "$H/stubs/rex"; run flow-cleanup
DETAIL="$OUT"; check "rex does not answer: worktree and record stay" test -d "$d" -a -f "$STATE/q1/done/one.json"
mv "$H/rex.away" "$H/stubs/rex"; run flow-cleanup
check "pane alive: they stay" test -d "$d" -a -f "$STATE/q1/done/one.json"
: > "$FAKE_REX_PANES"; run flow-cleanup
DETAIL="$OUT"; check "pane gone: they go" test ! -d "$d" -a ! -f "$STATE/q1/done/one.json"

fresh q2; orca_env; host_is claude; epic e1 two
mkdir -p "$STATE/q2"; jq -n '{block:"", host:"claude", epic:"e1", branch:"two", starting:1}' > "$STATE/q2/two.json"
run flow-next --repo q2; check "a start nobody took up in time: its lock goes" test ! -f "$STATE/q2/two.json"
jq -n '{block:"", host:"claude", epic:"e1", branch:"two"}' > "$STATE/q2/two.json"
run flow-next --repo q2; check "a lock without a pane and without a start stays" test -f "$STATE/q2/two.json"

fresh q3; orca_env; no_host; epic e1 three; export ORCA_PANE_KEY=t1:p1
run flow-start --new-session --host codex three
DETAIL="$OUT"; check "--host from a plain Orca shell: still no report" has "$(cat "$FAKE_LOG")" "orca agent launch --agent codex"
unset ORCA_PANE_KEY
OUT="$(ORCA_AGENT_SESSION_ID='../x y' bash -c ". '$H/.agenticapps/bin/flow-lib'; printf %s \"\$FLOW_BLOCK\"")"
check "an Orca id that is no plain word is not used" test -z "$OUT"

fresh q4; orca_env; host_is claude; epic e1 four; wt -C "$MAIN" switch --create four >/dev/null; d="$H/worktrees/q4/four"; git -C "$d" push -q origin four 2>/dev/null
mkdir -p "$STATE/q4/done"; jq -n --arg wt "$d" '{block:"orca:C2", epic:"e1", branch:"four", worktree:$wt, reports_to:"orca:C1", merged:false}' > "$STATE/q4/done/four.json"
export FAKE_GH_PR='{"number":8,"state":"CLOSED","mergeCommit":null,"autoMergeRequest":null,"url":"u"}'
(cd "$d" && FLOW_RETRY_S=0 FLOW_DONE_DETACHED=1 FLOW_REPO=q4 FLOW_CHANGE=four FLOW_EPIC=e1 FLOW_MAIN="$MAIN" "$H/.agenticapps/bin/flow-done" --max-wait 0) >/dev/null 2>&1
check "a PR closed without a merge: the orchestrator is told" has "$(cat "$FAKE_LOG")" "orca agent send orca_session_id:C1 flow: four (q4) is not merged"
unset FAKE_GH_PR

fresh q5; orca_env; host_is claude; epic e1 five planned; epic e2 other planned
mkdir -p "$STATE/q5"; jq -n --argjson n "$(date +%s)" '{block:"", host:"claude", epic:"e1", branch:"five", starting:$n}' > "$STATE/q5/five.json"
run flow-next --repo q5
DETAIL="$OUT"; check "a planned change whose session is starting is not offered" hasnt "$OUT" "- five "
check "the others are" has "$OUT" "- other "
rec() { mkdir -p "$STATE/q5/done"; jq -n --arg m "$MAIN" '{block:"block:Q", epic:"e1", branch:"gone", worktree:"/nonexistent", main:$m, merged:true}' > "$STATE/q5/done/gone.json"; }
rec; printf '#!/bin/sh\nsleep 30\n' > "$H/stubs/rex"; chmod 755 "$H/stubs/rex"; t0="$(date +%s)"
FLOW_ASK_S=1 run flow-cleanup
check "rex hangs: given up in time, the record stays" test -f "$STATE/q5/done/gone.json" -a $(($(date +%s) - t0)) -lt 10

fresh q6; orca_env; host_is claude; epic e1 six; export ORCA_PANE_KEY=t1:p1
run flow-start --new-session six
DETAIL="$OUT"; check "an orchestrator in a terminal is told that no merge message comes" has "$OUT" "not of the merge"
unset ORCA_PANE_KEY

fresh q7; host_is claude; epic e1 seven
mkdir -p "$STATE/q7"
printf '#!/bin/sh\necho "{\\"block\\":\\"block:NEW\\",\\"epic\\":\\"e1\\"}" > "%s"\necho "{\\"sessions\\":[]}"\n' "$STATE/q7/seven.json" > "$H/stubs/rex"; chmod 755 "$H/stubs/rex"
run flow-next --repo q7
check "a lock written while the terminals are asked stays" test -f "$STATE/q7/seven.json"

echo "R. flow-store-link: a pointer in the checkout, nothing else"
fresh s1; S="$H/.beads-stores/s1"; echo data > "$S/data"
run flow-store-link s1
DETAIL="$OUT"; check "not ignored: refused, nothing written, rule named" test "$RC" = 1 -a ! -e "$MAIN/.beads"
check "the rule is named" has "$OUT" "git/ignore"
echo ".beads" > "$H/ign"; git -C "$MAIN" config core.excludesFile "$H/ign"
run flow-store-link --check s1
DETAIL="$OUT"; check "--check: says missing, writes nothing" test "$RC" = 1 -a ! -e "$MAIN/.beads"
mkdir -p "$H/.beads-stores/nowhere" "$H/.beads-stores/bin"
run flow-store-link
DETAIL="$OUT"; check "all stores: the pointer names the store" test "$(cat "$MAIN/.beads/redirect" 2>/dev/null)" = "$S"
check "a store without a checkout is named" has "$OUT" "nowhere: no main checkout"
check "bin is no store" hasnt "$OUT" "bin:"
check "git shows nothing" test -z "$(git -C "$MAIN" status --porcelain)"
run flow-store-link --check s1; check "--check: present" test "$RC" = 0
run flow-store-link s1; check "a second run changes nothing" test "$RC" = 0
run flow-store-link --remove s1
check "--remove: pointer gone, store kept" test ! -e "$MAIN/.beads" -a -f "$S/data"
mkdir "$MAIN/.beads"; echo own > "$MAIN/.beads/metadata.json"
run flow-store-link s1; DETAIL="$OUT"; check "a store of its own: left alone" test "$RC" = 1 -a ! -e "$MAIN/.beads/redirect"
echo "$S" > "$MAIN/.beads/redirect"; run flow-store-link --remove s1
check "--remove: with other files beside it, left alone" test -f "$MAIN/.beads/metadata.json" -a -f "$MAIN/.beads/redirect"
rm -r "$MAIN/.beads"; mkdir "$H/elsewhere"; ln -s "$H/elsewhere" "$MAIN/.beads"
run flow-store-link s1; check "a link .beads is not written through" test "$RC" = 1 -a -z "$(ls -A "$H/elsewhere")"
rm "$MAIN/.beads"; run flow-store-link ../x; check "an invalid name is refused" test "$RC" = 2
mkdir "$MAIN/.beads"; echo "$S" > "$MAIN/.beads/redirect"; git -C "$MAIN" add -f .beads/redirect
run flow-store-link --remove s1
DETAIL="$OUT"; check "a pointer git tracks is left alone" test "$RC" = 1 -a -f "$MAIN/.beads/redirect"
git -C "$MAIN" rm -q --cached .beads/redirect; rm -r "$MAIN/.beads"
mkdir -p "$H/Sourcecode/other/s1"; git -C "$H/Sourcecode/other/s1" init -q; run flow-store-link s1
DETAIL="$OUT"; check "two checkouts of that name: none is picked" test "$RC" = 1 -a ! -e "$MAIN/.beads" -a ! -e "$H/Sourcecode/other/s1/.beads"
printf 's1:\n  path: %s\n' "$MAIN" | repos_yaml; run flow-store-link s1
DETAIL="$OUT"; check "path in repos.yaml decides" test "$RC" = 0 -a -f "$MAIN/.beads/redirect"
git -C "$MAIN" worktree add -q "$H/lw" -b lw; printf 's1:\n  path: %s\n' "$H/lw" | repos_yaml; run flow-store-link s1
DETAIL="$OUT"; check "a linked worktree is not linked" test "$RC" = 1 -a ! -e "$H/lw/.beads"

echo "S. flow-done releases nothing before it knows the PR"
fresh t1; host_is claude; epic e1 one
wt -C "$MAIN" switch --create one >/dev/null; d="$H/worktrees/t1/one"; L="$STATE/t1/one.json"; R="$STATE/t1/done/one.json"
git -C "$d" -c user.email=t@t -c user.name=t commit -q --allow-empty -m w; git -C "$d" push -q origin one 2>/dev/null
mkdir -p "$STATE/t1"; jq -n --arg wt "$d" '{block:"", epic:"e1", branch:"one", worktree:$wt}' > "$L"; before="$(cat "$L")"
held() { [ "$RC" = 1 ] && [ "$(cat "$L" 2>/dev/null)" = "$before" ] && [ ! -e "$R" ]; }
CWD="$d" run flow-done; DETAIL="$OUT"; check "no PR: exit 1, lock kept, no done record" held
check "no PR: the message says both" has "$OUT" "no PR for one.*lock is kept"
CWD="$d" run flow-done --no-wait; DETAIL="$OUT"; check "no PR with --no-wait: the same" held
export FAKE_GH_ERR="HTTP 401: Bad credentials"; CWD="$d" run flow-done
DETAIL="$OUT"; check "gh fails: exit 1, lock kept, no done record" held
check "gh fails: its error is shown" has "$OUT" "401: Bad"
check "gh fails: the lock is named" has "$OUT" "lock is kept"
check "gh fails: nothing on stdout" test -z "$(cd "$d" && "$H/.agenticapps/bin/flow-done" 2>/dev/null)"
check "gh fails: not reported as a missing PR" hasnt "$OUT" "no PR"
FAKE_GH_ERR="$(printf '\033[2Kl1\nl2\nl3\nl4\nl5\nl6\n')"; CWD="$d" run flow-done
DETAIL="$OUT"; check "gh's error: five lines, no control characters" test "$(tail -n +2 <<<"$OUT" | tr '\n' ' ')" = "[2Kl1 l2 l3 l4 l5 "
FAKE_GH_ERR="$(printf '%05000d' 0)"; CWD="$d" run flow-done
check "gh's error: a long line is cut" test "${#OUT}" -lt 1000
check "no temporary file is left" test -z "$(ls -A "$TMPDIR")"
unset FAKE_GH_ERR; export FAKE_GH_PR='{}'; CWD="$d" run flow-done
DETAIL="$OUT"; check "an answer without number and state: the same" held
export FAKE_GH_PR='{"number":7,"state":"OPEN","mergeCommit":null,"autoMergeRequest":null,"url":"u"}'; CWD="$d" run flow-done --no-wait
DETAIL="$OUT"; check "open PR: lock released, done record not merged, exit 0" test "$RC" = 0 -a ! -e "$L" -a "$(jq -r .merged "$R")" = false
check "open PR: the epic stays open" test "$(jq -r '.[0].status' "$FAKE_BD_DB")" != closed
rec="$(cat "$R")"; unset FAKE_GH_PR; CWD="$d" run flow-done
DETAIL="$OUT"; check "a later run without an answer: record unchanged" test "$RC" = 1 -a "$(cat "$R")" = "$rec"
check "a later run without an answer: no lock claimed" hasnt "$OUT" "lock is kept"
export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'; CWD="$d" run flow-done
DETAIL="$OUT"; check "after the merge: epic closed, record merged" test "$(jq -r '.[0].status' "$FAKE_BD_DB")" = closed -a "$(jq -r .merged "$R")" = true
unset FAKE_GH_PR; rm "$R"; echo "$before" > "$L"; : > "$FAKE_LOG"; CWD="$d" run flow-done --blocked
DETAIL="$OUT"; check "--blocked: released without asking GitHub" test "$RC" = 0 -a ! -e "$L" -a "$(grep -c '^gh ' "$FAKE_LOG")" = 0

echo "S2. flow-done asks in the repository of origin (flow-done-origin-repo)"
fresh v1; host_is claude; epic e1 one
wt -C "$MAIN" switch --create one >/dev/null; d="$H/worktrees/v1/one"; L="$STATE/v1/one.json"; R="$STATE/v1/done/one.json"
git -C "$d" push -q origin one 2>/dev/null
git -C "$MAIN" remote add upstream "$H/other.git"; git -C "$MAIN" config remote.upstream.gh-resolved base
mkdir -p "$STATE/v1"; jq -n --arg wt "$d" '{block:"", epic:"e1", branch:"one", worktree:$wt}' > "$L"; before="$(cat "$L")"
pr() { jq -nc --argjson n "$1" --arg s "$2" '{number:$n, state:$s, mergeCommit:(if $s == "MERGED" then {oid:"abcdef1234"} else null end), autoMergeRequest:null, url:"u"}'; }
FAKE_GH_UPSTREAM_PR="$(pr 9 MERGED)"; export FAKE_GH_UPSTREAM_PR
CWD="$d" run flow-done; DETAIL="$OUT"; check "only upstream has a PR of that name: no PR, lock kept" test "$(held; echo $?)" = 0 -a -n "$(grep 'no PR for one' <<<"$OUT")"
FAKE_GH_PR="$(pr 7 OPEN)"; export FAKE_GH_PR; CWD="$d" run flow-done --no-wait
DETAIL="$OUT"; check "upstream's is merged, origin's is open: origin's counts, the epic stays open" test -n "$(grep '#7 is open' <<<"$OUT")" -a "$(jq -r '.[0].status' "$FAKE_BD_DB")" = open
FAKE_GH_PR="$(pr 7 MERGED)"; FAKE_GH_UPSTREAM_PR="$(pr 9 CLOSED)"; : > "$FAKE_LOG"
printf '#!/bin/sh\n' > "$H/stubs/sleep"; chmod 755 "$H/stubs/sleep"
OUT="$(cd "$d" && FLOW_DONE_DETACHED=1 FLOW_REPO=v1 FLOW_CHANGE=one FLOW_EPIC=e1 FLOW_MAIN="$MAIN" "$H/.agenticapps/bin/flow-done" --max-wait 1 2>&1)"; rm "$H/stubs/sleep"
DETAIL="$OUT$(grep '^gh ' "$FAKE_LOG")"; check "the background process: both questions name origin" test "$(grep -c '^gh ' "$FAKE_LOG")" = 2 -a "$(grep '^gh ' "$FAKE_LOG" | grep -cF -- "-R $ORIGIN ")" = 2
DETAIL="$OUT"; check "the background process: closed with origin's PR" test "$(jq -r '.[0].status' "$FAKE_BD_DB")" = closed -a -n "$(grep '#7 merged' <<<"$OUT")"
git -C "$MAIN" config remote.origin.url "https://u:s/ecret@127.0.0.1:1/o/one.git"; : > "$FAKE_LOG"; CWD="$d" run flow-done
DETAIL="$OUT"; check "credentials in the URL of origin: the PR is found, gh does not get them" test -n "$(grep '#7 merged' <<<"$OUT")" -a -z "$(grep 'gh .*ecret' "$FAKE_LOG")"
unset FAKE_GH_PR; FAKE_GH_UPSTREAM_PR="$(pr 9 MERGED)"; echo "$before" > "$L"; rm -f "$R"; git -C "$MAIN" config --unset remote.origin.url
CWD="$d" run flow-done; DETAIL="$OUT"; check "origin without a URL: GitHub not asked elsewhere, lock kept" test "$(held; echo $?)" = 0 -a -n "$(grep 'could not ask GitHub' <<<"$OUT")"
unset FAKE_GH_UPSTREAM_PR

echo "U. flow-done reports the true state (flow-done-report-true-state)"
kid() { jq --arg id "$1" --arg l "$2" '. + [{id:$id, title:"k", type:"task", status:"open", labels:[$l], parent:"e1"}]' \
  "$FAKE_BD_DB" > "$FAKE_BD_DB.t" && mv "$FAKE_BD_DB.t" "$FAKE_BD_DB"; }
note() { jq -r '.[0].notes // ""' "$FAKE_BD_DB"; }
rec_u() { mkdir -p "$STATE/u1/done"; jq -n --arg wt "$d" --arg r "$1" '{block:"orca:C2", epic:"e1", branch:"one", worktree:$wt, reports_to:$r, merged:false}' > "$R"; }
detached() { rec_u "${1-orca:C1}"; : > "$FAKE_LOG"; (cd "$d" && FLOW_RETRY_S=0 FLOW_DONE_DETACHED=1 FLOW_REPO=u1 FLOW_CHANGE=one FLOW_EPIC=e1 FLOW_MAIN="$MAIN" \
  "$H/.agenticapps/bin/flow-done" --max-wait 0) >/dev/null 2>&1; RC=$?; SENT="$(grep 'orca agent send' "$FAKE_LOG")"; }
fresh u1; orca_env; host_is claude; epic e1 one; kid k1 discovered; echo "chat C2" > "$FAKE_ORCA_AGENTS"
wt -C "$MAIN" switch --create one >/dev/null; d="$H/worktrees/u1/one"; R="$STATE/u1/done/one.json"; git -C "$d" push -q origin one 2>/dev/null
unset FAKE_GH_PR; export FAKE_GH_ERR="HTTP 401: Bad credentials"; detached
DETAIL="$SENT"; check "gh fails at the end: the orchestrator is told" has "$SENT" "C1 flow: one (u1): .*not known.*e1.*done/one.log"
check "gh fails at the end: its text is not sent" hasnt "$SENT" "401"
check "gh fails at the end: noted on the epic, without its text" test -n "$(note | grep 'not known')" -a -z "$(note | grep 401)"
check "gh fails at the end: exit 1, record not merged" test "$RC" = 1 -a "$(jq -r .merged "$R")" = false
unset FAKE_GH_ERR; export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
detached
DETAIL="$SENT"; check "Beads refuses: the orchestrator learns that the epic stays open, and why" has "$SENT" "epic e1 stays open.*1 open child"
check "Beads refuses: no word of a closed epic" hasnt "$SENT" "closed"
CWD="$d" run flow-done
DETAIL="$OUT"; check "Beads refuses: said with the reason, exit 0" test "$RC" = 0 -a -n "$(grep 'epic e1 stays open.*1 open child' <<<"$OUT")"
check "Beads refuses: not called done or closed" hasnt "$OUT" "e1 \(done\|closed\)"
check "Beads refuses: the reason is on the epic" has "$(note)" "1 open child"
check "Beads refuses: no note calls the change closed" hasnt "$(note)" "closed the change"
check "Beads refuses: the record is merged" test "$(jq -r .merged "$R")" = true
check "Beads refuses: --force is not used" hasnt "$(cat "$FAKE_LOG")" "^bd close.*--force"
check "Beads refuses: the epic is open" test "$(jq -r '.[0].status' "$FAKE_BD_DB")" = open
rec_u ""; CWD="$d" run flow-done
DETAIL="$OUT"; check "Beads refuses, no orchestrator: the user is not told that it is done" test -z "$(grep -i 'is done\|epic e1 closed' <<<"$OUT")" -a -n "$(grep 'Tell the user .*epic e1 stays open' <<<"$OUT")"
FAKE_BD_WHY="$(printf 'a\nb\r\tc\033[2K\302\233%05000d' 0)"; export FAKE_BD_WHY; detached; unset FAKE_BD_WHY
DETAIL="$SENT"; check "Beads' reason: one quoted line without control characters" has "$SENT" 'did not close it: "cannot close e1: 1 open child issue(s); a bc\[2K0*"\. What'
check "Beads' reason: 600 bytes at most" test "$(grep -o '"[^"]*"' <<<"$SENT" | tr -d '\n' | wc -c)" -eq 602
FAKE_BD_BLOCKED="$(printf ' \n\r\n')" detached
DETAIL="$SENT"; check "Beads gives no reason: said so" has "$SENT" "did not close it: no reason given"
closed_kids() { jq 'map(if .parent == "e1" then .status = "closed" else . end)' "$FAKE_BD_DB" > "$FAKE_BD_DB.t" && mv "$FAKE_BD_DB.t" "$FAKE_BD_DB"; }
closed_kids; FAKE_BD_BLOCKED="cannot close blocked issue: e1 is blocked by [x]" detached
DETAIL="$SENT"; check "Beads refuses without an open child: said with the reason" has "$SENT" "epic e1 stays open.*is blocked by"
kid k2 implement; detached
DETAIL="$SENT"; check "another bead is open: the orchestrator is told how many" has "$SENT" "epic e1 stays open: 1 beads are not done"
check "another bead is open: noted, bd close not tried" test -n "$(note | grep '1 beads are not done')" -a -z "$(grep '^bd close' "$FAKE_LOG")"
rec_u ""; CWD="$d" run flow-done
DETAIL="$OUT"; check "another bead is open: how many are not done" has "$OUT" "epic e1 stays open: 1 beads are not done"
check "another bead is open: not called done or closed" test -z "$(grep -i 'is done\|epic e1 closed' <<<"$OUT")"
closed_kids; FAKE_GH_PR='{}'; detached ""
check "no answer and no orchestrator: noted, nothing sent" test -z "$SENT" -a "$RC" = 1 -a "$(note | grep -c 'not known')" = 2
FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
detached; check "nothing is open: the epic is closed and the orchestrator told so" test "$(jq -r '.[0].status' "$FAKE_BD_DB")" = closed -a -n "$(grep 'epic e1 closed' <<<"$SENT")"
rec_u ""; CWD="$d" run flow-done; DETAIL="$OUT"; check "nothing is open: said to the user" test -n "$(grep 'epic e1 closed' <<<"$OUT")" -a -n "$(grep 'the change is done' <<<"$OUT")"
unset FAKE_GH_PR

echo "V. a second flow-done keeps the record; only a finished change is called done (flow-done-rerun-and-wording)"
fresh v1; orca_env; host_is claude; epic e1 one
wt -C "$MAIN" switch --create one >/dev/null; d="$H/worktrees/v1/one"; L="$STATE/v1/one.json"; R="$STATE/v1/done/one.json"; git -C "$d" push -q origin one 2>/dev/null
mkdir -p "$STATE/v1/done"
export FAKE_GH_PR='{"number":7,"state":"OPEN","mergeCommit":null,"autoMergeRequest":null,"url":"u"}'
jq -n --arg wt "$d" '{block:"orca:C2", epic:"e1", branch:"one", worktree:$wt, reports_to:"orca:C1", database:"postgres://u@h:1/db", extra:"x"}' > "$L"
CWD="$d" run flow-done --no-wait; first="$(cat "$R")"
CWD="$d" run flow-done --no-wait
DETAIL="$(cat "$R")"; check "a second run: the record is unchanged" test "$RC" = 0 -a "$(cat "$R")" = "$first"
check "a second run: reports_to and database are there" test "$(jq -r '[.reports_to,.database,.extra,.merged]|join(" ")' "$R")" = "orca:C1 postgres://u@h:1/db x false"
CWD="$d" FLOW_RETRY_S=0 run flow-done --max-wait 0
for _ in $(seq 50); do grep -q 'orca agent send' "$FAKE_LOG" && break; sleep 0.2; done
DETAIL="$(cat "$FAKE_LOG")"; check "a second run: its background process tells the orchestrator" has "$DETAIL" "orca agent send orca_session_id:C1 flow: one (v1) is not merged"
jq '.merged = true' "$R" > "$R.t" && mv "$R.t" "$R"; CWD="$d" run flow-done --no-wait
check "a record marked merged: not merged while the PR is open" test "$(jq -r .merged "$R")" = false
jq -n --arg wt "$d" '{block:"orca:C2", epic:"e1", branch:"one", worktree:$wt, reports_to:"orca:C9"}' > "$L"; CWD="$d" run flow-done --no-wait
check "a lock wins over the record" test "$(jq -r '[.reports_to,.extra // "none"]|join(" ")' "$R")" = "orca:C9 none"
rm "$R"; CWD="$d" run flow-done --no-wait
DETAIL="$(cat "$R")"; check "neither lock nor record: a new one" test "$(jq -r '[.branch,.epic,.merged,.reports_to // "none"]|join(" ")' "$R")" = "one e1 false none"
check "open PR, --no-wait: not called done" hasnt "$OUT" "the change is done"
DETAIL="$OUT"; check "open PR, --no-wait: the user is told what is open" has "$OUT" "Tell the user .*#7 is not merged yet.*flow-done.*again after the merge.*/clear.*/compact"
jq -n '{branch:"other", epic:"e2", worktree:"/other", database:"d"}' > "$R"; CWD="$d" run flow-done --change one --no-wait
DETAIL="$(cat "$R")"; check "a record of another branch: a new one" test "$(jq -r '[.branch,.worktree,.database]|join(" ")' "$R")" = "one $(git -C "$d" rev-parse --show-toplevel) "
echo '{broken' > "$R"; CWD="$d" run flow-done --change one --no-wait
DETAIL="$(cat "$R")"; check "a record that is no JSON: a new one" test "$(jq -r .branch "$R" 2>/dev/null)" = one
printf '{"branch":"one"}\n{broken' > "$R"; CWD="$d" run flow-done --change one --no-wait
DETAIL="$OUT"; check "a record that is broken after its start: a new one" test "$RC" = 0 -a "$(jq -r .epic "$R" 2>/dev/null)" = e1
check "no temporary file is left" test "$(find "$STATE/v1/done" -type f ! -name "*.log")" = "$R"
jq -n --arg wt "$d" '{block:"orca:C2", epic:"e1", branch:"one", worktree:$wt}' > "$L"; rec="$(cat "$R")"; chmod 555 "$STATE/v1/done"; CWD="$d" run flow-done --no-wait
DETAIL="$OUT"; check "the record cannot be written: lock kept, exit 1, said" test "$RC" = 1 -a -f "$L" -a -n "$(grep 'could not write' <<<"$OUT")" -a "$(cat "$R")" = "$rec"
chmod 755 "$STATE/v1/done"; rm "$L"
CWD="$d" run flow-done --max-wait 0
check "open PR, background process: not called done" hasnt "$OUT" "the change is done"
DETAIL="$OUT"; check "open PR, background process: the user is told what is open" has "$OUT" "Tell the user .*#7 is not merged yet.*waits up to 0 minutes.*/clear.*/compact"
CWD="$d" run flow-done --blocked
check "--blocked: not called done" hasnt "$OUT" "the change is done"
DETAIL="$OUT"; check "--blocked: the user is told that it is paused" has "$OUT" "Tell the user .*paused.*blocked beads.*/clear.*/compact"
unset FAKE_GH_PR

echo "T. the session limit counts per orchestrator (flow-start-limit-per-orchestrator)"
# put_lock <repo> <change> <block> [reports_to] - a lock; an empty block is a start under way.
put_lock() { mkdir -p "$STATE/$1"; jq -n --arg b "$3" --arg r "${4:-}" --argjson n "$(date +%s)" \
  '{block:$b, host:"claude", epic:"x", branch:"b"} + (if $b == "" then {starting:$n} else {} end) + (if $r == "" then {} else {reports_to:$r} end)' > "$STATE/$1/$2.json"; }
fresh t1; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C1
printf 'chat %s\n' C1 C2 C3 C4 C5 C6 C7 > "$FAKE_ORCA_AGENTS"
put_lock t1 a orca:C2 orca:C1; put_lock t1 b orca:C3 orca:C1; put_lock other b "" orca:C1
run flow-panes
DETAIL="$OUT"; check "flow-panes names the orchestrator" has "$OUT" "^orca orca:C2 flow:a orca:C1$"
check "also of a session that is starting" has "$OUT" "^orca starting flow:b orca:C1$"
run flow-start --new-session one
DETAIL="$OUT"; check "three of its own, over two repos, one starting: refused" test "$RC" = 3 -a ! -e "$H/worktrees/t1/one"
check "the refusal says whose sessions it counted" has "$OUT" "3 sessions of this orchestrator"
FAKE_ORCA_DOWN=1 run flow-start --new-session one
DETAIL="$OUT"; check "Orca does not answer: its sessions count" test "$RC" = 3
run flow-start --here one
DETAIL="$OUT"; check "--here is not limited" test "$RC" = 0; rm -f "$STATE/t1/one.json"
FLOW_MAX_SESSIONS=4 run flow-start --new-session one
DETAIL="$OUT"; check "FLOW_MAX_SESSIONS sets the limit" test "$RC" = 0; rm -f "$STATE/t1/one.json"
printf 'chat %s\n' C1 C2 C4 C5 C6 C7 > "$FAKE_ORCA_AGENTS"
run flow-start --new-session one
DETAIL="$OUT"; check "one of the three is gone: started" test "$RC" = 0

fresh t2; orca_env; host_is claude; epic e1 one; epic e2 two; export ORCA_AGENT_SESSION_ID=C1
printf 'chat %s\n' C1 C2 C3 C4 C9 > "$FAKE_ORCA_AGENTS"
for x in 2 3 4; do put_lock t2 "s$x" "orca:C$x" orca:C9; done
run flow-start --new-session one
DETAIL="$OUT"; check "three of another orchestrator: started" test "$RC" = 0; rm -f "$STATE/t2/one.json"
FAKE_ORCA_DOWN=1 run flow-start --new-session one
DETAIL="$OUT"; check "Orca does not answer: another's sessions still do not count" hasnt "$OUT" "the limit is"; rm -f "$STATE/t2/one.json"
mv "$H/stubs/rex" "$H/rex.away"; PATH="$H/stubs:$NOREX_PATH" run flow-start --new-session one
DETAIL="rc=$RC $OUT"; check "no rex on PATH: started" test "$RC" = 0; rm -f "$STATE/t2/one.json"
printf '#!/bin/sh\nexit 1\n' > "$H/stubs/rex"; chmod 755 "$H/stubs/rex"; run flow-start --new-session one
DETAIL="rc=$RC $OUT"; check "rex does not answer: started" test "$RC" = 0; mv "$H/rex.away" "$H/stubs/rex"
unset ORCA_AGENT_SESSION_ID; no_host; export ORCA_PANE_KEY=t1:p1
run flow-start --new-session two
DETAIL="$OUT"; check "orchestrators busy: a plain shell starts" test "$RC" = 0

fresh t3; orca_env; no_host; epic e1 one; epic e2 two; export ORCA_PANE_KEY=t1:p1
printf 'chat %s\n' C1 C2 C3 > "$FAKE_ORCA_AGENTS"
put_lock t3 a ""; put_lock t3 b orca:C3; echo "session:R block:R flow:c" > "$FAKE_REX_PANES"
run flow-panes; DETAIL="$OUT"; check "no orchestrator: -" has "$OUT" "^session:R block:R flow:c -$"
put_lock t3 d orca:C1 "x y"; run flow-panes
DETAIL="$OUT"; check "an orchestrator that is no plain word: -" has "$OUT" "^orca orca:C1 flow:d -$"; rm "$STATE/t3/d.json"
run flow-start --new-session --host claude one
DETAIL="$OUT"; check "three without an orchestrator: a plain shell is refused" test "$RC" = 3
check "and told which it counted" has "$OUT" "3 sessions without an orchestrator"
unset ORCA_PANE_KEY; host_is claude; export ORCA_AGENT_SESSION_ID=C1
run flow-start --new-session two
DETAIL="$OUT"; check "an orchestrator still starts one" test "$RC" = 0
unset ORCA_AGENT_SESSION_ID

fresh t4; orca_env; host_is claude; epic e1 one; export ORCA_PANE_KEY=t1:p1
printf 'chat %s\n' C2 C3 C4 > "$FAKE_ORCA_AGENTS"
for x in 2 3 4; do put_lock t4 "s$x" "orca:C$x" orca:pane:t1:p1; done
run flow-start --new-session one
DETAIL="$OUT"; check "an orchestrator in a terminal has its own limit too" has "$OUT" "3 sessions of this orchestrator"
unset ORCA_PANE_KEY

echo "W. a live session is found in a long list; Rex has a deadline (flow-panes-rex-deadline)"
# 400 KB after the searched block: more than a pipe and one read of grep hold, so
# whoever pipes the list into grep -q is still writing when grep leaves.
long_rex() { { echo "session:A block:A shell"; for i in $(seq 400); do printf 'session:B block:%01000d shell\n' "$i"; done; } > "$FAKE_REX_PANES"; }
rex_is() { [ -f "$H/rex.ok" ] || cp "$H/stubs/rex" "$H/rex.ok"; printf '#!/bin/sh\necho "rex $*" >> "$FAKE_LOG"\n%s\n' "$1" > "$H/stubs/rex"; chmod 755 "$H/stubs/rex"; }
rex_ok() { cp "$H/rex.ok" "$H/stubs/rex"; }
fresh w1; orca_env; host_is claude; epic e1 one; export REX_BLOCK=block:Y; long_rex
put_lock w1 one block:A; run flow-start --here one
DETAIL="$OUT"; check "long list: flow-start sees the holder" has "$OUT" "already running"
check "long list: the holder's lock stays" test "$(lock one | jq -r .block)" = block:A
run flow-next --repo w1; check "long list: flow-next keeps the lock" test -f "$STATE/w1/one.json"
wt -C "$MAIN" switch --create gone >/dev/null; git -C "$H/worktrees/w1/gone" push -q origin gone 2>/dev/null; mkdir -p "$STATE/w1/done"
jq -n --arg wt "$H/worktrees/w1/gone" --arg m "$MAIN" '{block:"block:A", branch:"gone", worktree:$wt, main:$m, merged:true}' > "$STATE/w1/done/gone.json"
run flow-cleanup; DETAIL="$OUT"; check "long list: flow-cleanup keeps the worktree and the record" test -d "$H/worktrees/w1/gone" -a -f "$STATE/w1/done/gone.json"
{ echo "chat C1"; for i in $(seq 400); do printf 'chat %01000d\n' "$i"; done; } > "$FAKE_ORCA_AGENTS"; put_lock w1 two orca:C1
run flow-panes; check "long list: flow-panes lists the session" has "$OUT" "^orca orca:C1 flow:two -$"
unset REX_BLOCK

fresh w2; orca_env; no_host; epic e1 one; export ORCA_PANE_KEY=t1:p1
put_lock w2 a block:A; put_lock w2 b block:B; put_lock other c block:C
printf 'session:A block:A flow:a\nsession:B block:B flow:b\n' > "$FAKE_REX_PANES"
run flow-panes; DETAIL="$OUT"; check "Rex answers: its labelled panes, not the locks" test "$(wc -l <<<"$OUT" | tr -d ' ')" = 2
run flow-panes flow:b; DETAIL="$OUT"; check "Rex answers: one label" test "$OUT" = "session:B block:B flow:b -"
three() { [ "$(sort <<<"$OUT" | cut -d' ' -f2-4 | tr '\n' '|')" = "block:A flow:a -|block:B flow:b -|block:C flow:c -|" ]; }
rex_is 'exit 1'; run flow-panes
DETAIL="$OUT"; check "Rex fails: its sessions come from their locks" three
run flow-start --new-session --host claude one
DETAIL="$OUT"; check "Rex fails: they count for the limit" test "$RC" = 3 -a ! -e "$H/worktrees/w2/one"
rex_is 'exec sleep 30'; t0=$(date +%s); FLOW_ASK_S=1 run flow-panes; t1=$(date +%s)
DETAIL="$((t1 - t0)) s: $OUT"; check "Rex hangs: its sessions come from their locks" three
check "Rex hangs: flow-panes does not wait for it" test $((t1 - t0)) -lt 20
rex_is 'case "$1 $4" in "block session:B") exit 1 ;; esac; exec "$HOME/rex.ok" "$@"'; run flow-panes
DETAIL="$OUT"; check "Rex fails for one of its sessions: all come from their locks" three
rex_is 'case "$1 $4" in "block session:B") exec sleep 30 ;; esac; exec "$HOME/rex.ok" "$@"'; FLOW_ASK_S=2 run flow-panes
DETAIL="$OUT"; check "Rex hangs for one of its sessions: all come from their locks" three
for bad in '{"label":"flow:a"}' '{"block_id":"","label":"flow:a"}' '{"block_id":"block:A x"}'; do
  rex_is "case \"\$1\" in block) echo '{\"blocks\":[$bad]}'; exit ;; esac; exec \"\$HOME/rex.ok\" \"\$@\""; run flow-panes
  DETAIL="$OUT"; check "Rex answers $bad: no answer, all come from their locks" three
done
rex_ok; printf 'session:A block:A zsh\nsession:B block:B flow:b\n' > "$FAKE_REX_PANES"; run flow-panes
DETAIL="$OUT"; check "a live pane that never got its label comes from its lock, a gone one does not" test "$(sort <<<"$OUT" | tr '\n' '|')" = "rex block:A flow:a -|session:B block:B flow:b -|"
rm "$H/stubs/rex"; PATH="$H/stubs:$NOREX_PATH" run flow-panes
DETAIL="$OUT"; check "no rex on PATH: its sessions come from their locks" three
unset ORCA_PANE_KEY

fresh w3; orca_env; host_is claude; epic e1 one; epic e2 two; export ORCA_AGENT_SESSION_ID=C1
echo "chat C1" > "$FAKE_ORCA_AGENTS"; rex_is 'exec sleep 30'; t0=$(date +%s)
FLOW_ASK_S=1 run flow-start --new-session one; t1=$(date +%s)
DETAIL="$((t1 - t0)) s: $OUT"; check "Rex hangs: a start in Orca goes on" test "$RC" = 0 -a $((t1 - t0)) -lt 25
unset ORCA_AGENT_SESSION_ID; no_host; : > "$FAKE_LOG"
for how in 'exec sleep 30' 'exit 1'; do
  rex_is "$how"; FLOW_ASK_S=1 run flow-start --new-session two
  DETAIL="rc=$RC $OUT"; check "Rex: $how: no start in Rex, said so" test "$RC" = 1 -a -n "$(grep 'Rex does not answer' <<<"$OUT")"
  check "Rex: $how: nothing created" test ! -e "$H/worktrees/w3/two" -a ! -e "$STATE/w3/two.json" -a -z "$(grep 'rex new' "$FAKE_LOG")"
done
host_is claude; export REX_BLOCK=block:Y; rex_is 'exec sleep 30'; t0=$(date +%s); FLOW_ASK_S=1 run flow-start --here two; t1=$(date +%s)
DETAIL="$((t1 - t0)) s: $OUT"; check "Rex hangs: --here takes the change without waiting for the label" test "$RC" = 0 -a $((t1 - t0)) -lt 25
unset REX_BLOCK; no_host; rm "$STATE/w3/"*.json
rex_is 'case "$1 $2" in "block ls") [ ! -e "$HOME/new" ] || exec sleep 30 ;; "new "*) : > "$HOME/new" ;; esac; exec "$HOME/rex.ok" "$@"'
echo "session:A block:A shell" > "$FAKE_REX_PANES"; FLOW_ASK_S=1 run flow-start --new-session two
DETAIL="rc=$RC $OUT"; check "Rex hangs after the start: the lock is written, the missing pane said" test "$RC" = 0 -a -f "$STATE/w3/two.json" -a -n "$(grep 'found no pane' <<<"$OUT")"
rex_ok; rm "$STATE/w3/two.json"

fresh w4; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C1; echo "chat C1" > "$FAKE_ORCA_AGENTS"
for v in abc -1 1.5 10000 "3 " "$(printf '3\n4')"; do
  FLOW_MAX_SESSIONS="$v" run flow-start --ticket T1 --new-session new
  DETAIL="rc=$RC $OUT"; check "FLOW_MAX_SESSIONS=$(tr '\n' '|' <<<"$v"): exit 2, named" test "$RC" = 2 -a -n "$(grep 'FLOW_MAX_SESSIONS' <<<"$OUT")"
done
check "an invalid limit: nothing created" test "$(jq length "$FAKE_BD_DB")" = 1 -a ! -e "$H/worktrees/w4"
for v in 0 0000; do FLOW_MAX_SESSIONS="$v" run flow-start --new-session one; DETAIL="$OUT"; check "FLOW_MAX_SESSIONS=$v: refused at the limit" test "$RC" = 3; done
for v in "" 0008 9999; do FLOW_MAX_SESSIONS="$v" run flow-start --new-session one; DETAIL="$OUT"; check "FLOW_MAX_SESSIONS='$v': started" test "$RC" = 0; rm -f "$STATE/w4/one.json"; done
for i in 1 2 3 4 5 6 7 8; do put_lock w4 "s$i" "" orca:C1; done
FLOW_MAX_SESSIONS=0008 run flow-start --new-session one; DETAIL="$OUT"; check "FLOW_MAX_SESSIONS=0008 is eight" test "$RC" = 3
FLOW_MAX_SESSIONS=abc run flow-start --here one; DETAIL="$OUT"; check "--here does not read the limit" test "$RC" = 0
unset ORCA_AGENT_SESSION_ID

echo "X. the worktree of a merged change goes by itself (flow-cleanup-after-merge)"
# merged <change> <block> [head] - a pushed worktree with a merged done record; $d is its path.
merged() {
  wt -C "$MAIN" switch --create "$1" >/dev/null; d="$H/worktrees/$REPO/$1"; mkdir -p "$STATE/$REPO/done"
  git -C "$d" -c user.email=t@t -c user.name=t commit -q --allow-empty -m w; git -C "$d" push -q origin "$1" 2>/dev/null
  jq -n --arg wt "$d" --arg m "$MAIN" --arg b "$2" --arg c "$1" --arg h "${3:-}" \
    '{block:$b, epic:"e9", branch:$c, worktree:$wt, main:$m, merged:true} + (if $h == "" then {} else {head:$h} end)' > "$STATE/$REPO/done/$1.json"
}
there() { [ -d "$H/worktrees/$REPO/$1" ] && [ -f "$STATE/$REPO/done/$1.json" ]; }
# shellcheck disable=SC2329  # called by check
gone() { [ ! -e "$H/worktrees/$REPO/$1" ] && [ ! -e "$STATE/$REPO/done/$1.json" ]; }
soon_gone() { local i; for i in $(seq 100); do ! gone "$1" || return 0; sleep 0.1; done; return 1; }
commit() { git -C "$d" -c user.email=t@t -c user.name=t commit -q --allow-empty -m "$1"; }
export FLOW_SWEEP_S=1

fresh x1; orca_env; host_is claude; epic e1 one; epic e2 two; export ORCA_AGENT_SESSION_ID=C1
printf 'chat C1\nchat C2\n' > "$FAKE_ORCA_AGENTS"
merged open orca:C2; merged own orca:C1; merged dirty orca:C8; : > "$d/new"; merged ahead orca:C8; commit more; merged old orca:C9
run flow-start --new-session one
DETAIL="$OUT"; check "a new session in Orca: exit 0" test "$RC" = 0
check "a new session in Orca: the worktree of a session that is gone goes" soon_gone old
check "the worktree of an open session stays" there open
check "the caller's own stays while its session is open" there own
check "uncommitted work stays" there dirty
check "unpushed work stays" there ahead
check "the new session's worktree stays" test -d "$H/worktrees/x1/one"
unset ORCA_AGENT_SESSION_ID; : > "$FAKE_ORCA_AGENTS"; FAKE_ORCA_DOWN=1 run flow-cleanup --gone
DETAIL="$OUT"; check "Orca does not answer: the worktree stays" there open
merged old2 orca:C9; no_host; rm "$STATE/x1/one.json"; run flow-start --new-session two
DETAIL="$OUT"; check "a new session in Rex: the same" soon_gone old2

fresh x2; orca_env; host_is claude; epic e1 one; export ORCA_AGENT_SESSION_ID=C2; printf 'chat C1\nchat C2\n' > "$FAKE_ORCA_AGENTS"
export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
merged one orca:C2; mv "$STATE/x2/done/one.json" "$STATE/x2/one.json"
CWD="$d" run flow-done; sleep 2.5
DETAIL="$OUT"; check "flow-done after the merge: the worktree stays while the session is open" there one
check "the record has the pushed commit" test "$(jq -r .head "$STATE/x2/done/one.json")" = "$(git -C "$d" rev-parse HEAD)"
echo "chat C1" > "$FAKE_ORCA_AGENTS"
check "the session is closed: the worktree goes, without a flow-start" soon_gone one
check "the clean-up is in the log of the change" grep -q "removing" "$STATE/x2/done/one.log"
printf 'chat C1\nchat C2\n' > "$FAKE_ORCA_AGENTS"; epic e2 two; merged two orca:C2
jq '. + {merged:false, epic:"e2", reports_to:"orca:C1"}' "$STATE/x2/done/two.json" > "$H/t" && mv "$H/t" "$STATE/x2/done/two.json"
(cd "$d" && FLOW_RETRY_S=0 FLOW_DONE_DETACHED=1 FLOW_REPO=x2 FLOW_CHANGE=two FLOW_EPIC=e2 FLOW_MAIN="$MAIN" "$H/.agenticapps/bin/flow-done" --max-wait 0) >/dev/null 2>&1
check "the merge comes in the background: the orchestrator is told" has "$(cat "$FAKE_LOG")" "orca agent send orca_session_id:C1 flow: two"
sleep 1.5; check "the merge comes in the background: the worktree stays while the session is open" there two
echo "chat C1" > "$FAKE_ORCA_AGENTS"; check "and goes once it is closed" soon_gone two
FAKE_GH_PR='{"number":7,"state":"CLOSED","mergeCommit":null,"autoMergeRequest":null,"url":"u"}'
epic e3 three; merged three orca:C9; jq '.epic = "e3"' "$STATE/x2/done/three.json" > "$STATE/x2/three.json"; rm "$STATE/x2/done/three.json"
CWD="$d" run flow-done; sleep 1.5; check "not merged: the worktree stays" there three
unset FAKE_GH_PR ORCA_AGENT_SESSION_ID

fresh x3; orca_env; echo "chat C2" > "$FAKE_ORCA_AGENTS"
xse() { printf '{"cwd":"%s","reason":"%s","session_id":"S2"}' "$MAIN" "$1" | ORCA_AGENT_SESSION_ID=C2 "$H/.agenticapps/bin/flow-session-end" --host claude; }
merged own orca:C2; merged old orca:C9; put_lock x3 held orca:C2
xse clear; sleep 1; check "SessionEnd with reason clear in an Orca chat: nothing goes" there old
t0=$(date +%s); xse other; t1=$(date +%s)
check "SessionEnd in an Orca chat returns at once" test $((t1 - t0)) -le 2
check "SessionEnd in an Orca chat: the worktree of another session that is gone goes" soon_gone old
sleep 1; check "its own stays while Orca lists the chat" there own
check "and its lock too" test -f "$STATE/x3/held.json"
: > "$FAKE_ORCA_AGENTS"; check "the chat was being closed: its own goes too" soon_gone own

fresh x4; orca_env; host_is claude; epic e1 one; epic e2 two; export ORCA_AGENT_SESSION_ID=C1; echo "chat C1" > "$FAKE_ORCA_AGENTS"
export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
for how in 'echo broken; echo broken >&2; exit 1' 'exec sleep 20'; do
  printf '#!/bin/sh\necho called >> "$HOME/called"\n%s\n' "$how" > "$H/.agenticapps/bin/flow-cleanup"; rm -f "$H/called"
  t0=$(date +%s); run flow-start --new-session one; t1=$(date +%s)
  DETAIL="$OUT"; check "clean-up: $how: flow-start goes on" test "$RC" = 0 -a $((t1 - t0)) -lt 15 -a -z "$(grep broken <<<"$OUT")"
  for _ in $(seq 50); do [ ! -e "$H/called" ] || break; sleep 0.1; done
  check "and had started it" test -s "$H/called"; rm -f "$STATE/x4/one.json" "$H/called"
  rm -rf "$STATE/.finished"; t0=$(date +%s); run flow-start --here one; t1=$(date +%s)
  DETAIL="$OUT"; check "clean-up: $how: flow-start --here goes on" test "$RC" = 0 -a $((t1 - t0)) -lt 15 -a -n "$(grep 'Next:' <<<"$OUT")"
  for _ in $(seq 50); do [ ! -e "$H/called" ] || break; sleep 0.1; done; rm -f "$STATE/x4/one.json" "$H/called"
  [ -d "$H/worktrees/x4/two" ] || merged two orca:C1
  t0=$(date +%s); CWD="$H/worktrees/x4/two" run flow-done; t1=$(date +%s)
  DETAIL="$OUT"; check "clean-up: $how: flow-done goes on" test "$RC" = 0 -a $((t1 - t0)) -lt 15 -a -z "$(grep broken <<<"$OUT")"
  for _ in $(seq 50); do [ ! -e "$H/called" ] || break; sleep 0.1; done
  check "and had started it too" test -s "$H/called"
done
unset FAKE_GH_PR ORCA_AGENT_SESSION_ID

fresh x5; orca_env; echo "chat C1" > "$FAKE_ORCA_AGENTS"; host_is claude
merged none ""; run flow-cleanup --gone; check "--gone: a record without a session stays" there none
rm "$STATE/x5/done/none.json"
merged pruned orca:C9; h="$(git -C "$d" rev-parse HEAD)"; merged pruned2 orca:C9
for b in pruned pruned2; do git -C "$MAIN" update-ref -d "refs/remotes/origin/$b"; done
run flow-cleanup --gone; DETAIL="$OUT"; check "no remote branch and no recorded commit: it stays" there pruned2
jq --arg h "$h" '.head = $h' "$STATE/x5/done/pruned.json" > "$H/t" && mv "$H/t" "$STATE/x5/done/pruned.json"
d="$H/worktrees/x5/pruned"; commit more; run flow-cleanup --gone
DETAIL="$OUT"; check "no remote branch, a commit after the recorded one: it stays" there pruned
git -C "$d" reset -q --hard "$h"; run flow-cleanup --gone
DETAIL="$OUT"; check "no remote branch, the recorded commit: it goes" gone pruned
merged broken orca:C9; mv "$d/.git" "$H/dotgit"; run flow-cleanup --gone
DETAIL="$OUT"; check "the state cannot be read: it stays" there broken
mv "$H/dotgit" "$d/.git"; jq -n --arg wt "$d" '{block:"orca:C1", branch:"broken", worktree:$wt}' > "$STATE/x5/again.json"; run flow-cleanup
DETAIL="$OUT"; check "a lock names the worktree: it stays" there broken
rm "$STATE/x5/again.json"; mv "$H/stubs/wt" "$H/wt.ok"; printf '#!/bin/sh\nexit 1\n' > "$H/stubs/wt"; chmod 755 "$H/stubs/wt"; run flow-cleanup --gone
DETAIL="$OUT"; check "wt fails: worktree and record stay, said so" test -d "$d" -a -f "$STATE/x5/done/broken.json" -a -n "$(grep 'could not remove' <<<"$OUT")"
mv "$H/wt.ok" "$H/stubs/wt"; run flow-cleanup --gone; DETAIL="$OUT"; check "the next pass removes it" gone broken
merged busy orca:C9; epic e1 busy; cp "$H/stubs/docker" "$H/docker.ok"
printf '#!/bin/sh\necho "docker $*" >> "$FAKE_LOG"\n"%s" --new-session busy > "%s" 2>&1; echo "rc $?" >> "%s"\n' "$H/.agenticapps/bin/flow-start" "$H/taken" "$H/taken" > "$H/stubs/docker"
(cd "$MAIN" && "$H/.agenticapps/bin/flow-cleanup" --gone) >/dev/null 2>&1; DETAIL="$(cat "$H/taken")"
check "taken up while it is removed: refused, said so, no lock" test -n "$(grep 'rc 1' "$H/taken")" -a -n "$(grep 'run flow-start again' "$H/taken")" -a ! -e "$STATE/x5/busy.json"
check "and the removal is finished" gone busy; check "the mutex is free again" test ! -e "$STATE/x5/.mutex"
printf '#!/bin/sh\nexec sleep 30\n' > "$H/stubs/docker"; merged hang orca:C9; t0=$(date +%s); FLOW_CLEAN_S=1 run flow-cleanup --gone; t1=$(date +%s)
DETAIL="$((t1 - t0)) s $OUT"; check "docker hangs: given up in time, the worktree goes" test ! -d "$d" -a $((t1 - t0)) -lt 15
cp "$H/docker.ok" "$H/stubs/docker"
merged marked orca:C9; jq --argjson n "$(date +%s)" '.removing = $n' "$STATE/x5/done/marked.json" > "$H/t"; cp "$H/t" "$STATE/x5/done/marked.json"; run flow-cleanup --gone
check "another clean-up is at it: left to it" there marked
jq '.removing = 1' "$H/t" > "$STATE/x5/done/marked.json"; run flow-cleanup --gone; DETAIL="$OUT"; check "a mark of ten minutes ago counts no more" gone marked
merged busy orca:C9
# flow-panes is asked a second time under the mutex: the worktree goes there
printf '#!/bin/sh\n[ -e "$HOME/asked" ] && git -C "%s" worktree remove --force "%s"\n: > "$HOME/asked"\n' "$MAIN" "$d" > "$H/.agenticapps/bin/flow-panes"; run flow-start --new-session busy
DETAIL="$OUT"; check "flow-start finds the worktree gone under the mutex: exit 1, no lock, said so" test "$RC" = 1 -a ! -e "$STATE/x5/busy.json" -a -n "$(grep 'run flow-start again' <<<"$OUT")"
cp "$SRC/flow-panes" "$H/.agenticapps/bin/flow-panes"
rm "$STATE/x5/done/busy.json"
merged late orca:C1; t0=$(date +%s); run flow-cleanup --wait 0; t1=$(date +%s)
DETAIL="$OUT"; check "--wait ends when the time is over" test "$RC" = 0 -a $((t1 - t0)) -lt 5 -a -d "$d"
run flow-cleanup --wait x; check "--wait needs minutes" test "$RC" = 2
rm "$H/stubs/rex"; printf '#!/bin/sh\necho "{\\"sessions\\":[]}"\n[ -e "%s" ] || cp "%s" "%s"\n' "$STATE/x5/done/new.json" "$H/new.json" "$STATE/x5/done/new.json" > "$H/stubs/rex"; chmod 755 "$H/stubs/rex"
merged new block:N; mv "$STATE/x5/done/new.json" "$H/new.json"; merged other block:O; run flow-cleanup --gone
DETAIL="$OUT"; check "a record written while the terminals are asked stays" there new
rm "$STATE/x5/done/new.json"; merged two block:O; jq '.block = "block:N"' "$STATE/x5/done/two.json" > "$H/new.json"
printf '#!/bin/sh\necho "{\\"sessions\\":[]}"\ncp "%s" "%s"\n' "$H/new.json" "$STATE/x5/done/two.json" > "$H/stubs/rex"; run flow-cleanup --gone
DETAIL="$OUT"; check "a record replaced while the terminals are asked stays" there two
rm "$STATE/x5/done/two.json"; merged held block:O; jq -n --arg wt "$d" '{block:"block:N", worktree:$wt}' > "$H/new.json"; : > "$FAKE_LOG"
printf '#!/bin/sh\necho "{\\"sessions\\":[]}"\ncp "%s" "%s"\n' "$H/new.json" "$STATE/x5/held.json" > "$H/stubs/rex"; run flow-cleanup --gone
DETAIL="$OUT"; check "taken up while the terminals are asked: it stays, its containers run on" test -d "$d" -a -z "$(grep 'compose down' "$FAKE_LOG")"
fresh x6; orca_env; echo "chat C1" > "$FAKE_ORCA_AGENTS"; host_is claude; D="$STATE/x6/done"
with() { local f="$1"; shift; jq "$@" "$f" > "$H/t" && cp "$H/t" "$f"; }
merged fg orca:C9; run flow-cleanup --gone
DETAIL="$OUT"; check "the worktree is gone when wt returns: nothing removes it later" test ! -e "$d" -a -z "$(grep 'could not' <<<"$OUT")"
merged slow orca:C9; epic e1 slow; with "$D/slow.json" --argjson p "$$" --argjson n "$(($(date +%s) - 700))" '. + {removing:$n, remover:$p}'; run flow-cleanup --gone
DETAIL="$OUT"; check "an old mark of a clean-up that still runs counts: left to it" there slow
run flow-start --new-session slow; DETAIL="$OUT"; check "and flow-start is refused" test "$RC" = 1 -a ! -e "$STATE/x6/slow.json"
with "$D/slow.json" '.remover = 99999999'; run flow-cleanup --gone; DETAIL="$OUT"; check "an old mark of a dead one does not" gone slow
merged moved orca:C9; git -C "$d" switch -q -c elsewhere; git -C "$MAIN" worktree add -q "$H/worktrees/x6/v" moved; run flow-cleanup --gone
DETAIL="$OUT"; check "another branch is checked out in it: it stays, and so does the worktree that has the branch now" test -d "$d" -a -d "$H/worktrees/x6/v"
git -C "$d" switch -q --detach; run flow-cleanup --gone; DETAIL="$OUT"; check "detached HEAD: it stays" there moved
rm "$D/moved.json"

printf 'x6:\n  db_service: db\n' | repos_yaml; url=postgres://postgres@127.0.0.1:5432/x6_a_b
merged a-b orca:C9; with "$D/a-b.json" --arg u "$url" '.database = $u'; put_lock x6 a_b orca:C1; with "$STATE/x6/a_b.json" --arg u "$url" '.database = $u'
: > "$FAKE_LOG"; run flow-cleanup --gone
DETAIL="$OUT"; check "another change has the same database: the worktree goes, the database stays" test ! -e "$d" -a ! -e "$D/a-b.json" -a -z "$(grep dropdb "$FAKE_LOG")"
rm "$STATE/x6/a_b.json"; merged a-c orca:C9; with "$D/a-c.json" --arg u "$url" '.database = $u'
cp "$H/stubs/docker" "$H/docker.ok"; printf '#!/bin/sh\necho "docker $*" >> "$FAKE_LOG"\ncase "$*" in *dropdb*) exit 1 ;; esac\n' > "$H/stubs/docker"; run flow-cleanup --gone
DETAIL="$OUT"; check "the database cannot be dropped: the record stays for the next time" test ! -e "$d" -a -f "$D/a-c.json" -a "$(jq .removing "$D/a-c.json")" = null
cp "$H/docker.ok" "$H/stubs/docker"; : > "$FAKE_LOG"; run flow-cleanup --gone
DETAIL="$OUT"; check "and then it goes" test ! -e "$D/a-c.json" -a -n "$(grep 'dropdb -U postgres --if-exists x6_a_b' "$FAKE_LOG")"
merged a-b2 orca:C9; with "$D/a-b2.json" --arg u "$url" --argjson n "$(date +%s)" '. + {database:$u, removing:$n}'; epic e2 a_b; : > "$FAKE_LOG"; run flow-start --new-session a_b
DETAIL="$OUT"; check "flow-start: its database is being dropped for another change: refused before anything is created in it" test "$RC" = 1 -a ! -e "$STATE/x6/a_b.json" -a -z "$(grep 'createdb' "$FAKE_LOG")"
rm "$D/a-b2.json"

M="$STATE/x6/.mutex"; mutex_of() { rm -f "$M/pid"; mkdir -p "$M"; echo "$1" > "$M/pid"; touch -t "$(date -v-"${2:-0}"M +%Y%m%d%H%M.%S 2>/dev/null || date -d "-${2:-0} min" +%Y%m%d%H%M.%S)" "$M"; }
export FLOW_MUTEX_TRIES=3; merged mx orca:C9
mutex_of $$ 3; run flow-cleanup --gone; DETAIL="$OUT"; check "the mutex of a process that lives is not taken over after a minute" test -d "$d" -a "$(cat "$M/pid")" = $$
mutex_of $$ 11; run flow-cleanup --gone; DETAIL="$OUT"; check "but after ten" gone mx
merged mx orca:C9; mutex_of 99999999 3; run flow-cleanup --gone; DETAIL="$OUT"; check "that of a dead one after a minute" gone mx
check "and it is free again" test ! -e "$M"
epic e3 lost; printf '#!/bin/sh\ncase "$1" in ps) echo 1 > "%s/pid" ;; esac\n' "$M" > "$H/stubs/docker"; run flow-start --new-session lost
DETAIL="$OUT"; check "flow-start lost its mutex on the way: exit 1, no lock, the other's mutex stays" test "$RC" = 1 -a ! -e "$STATE/x6/lost.json" -a -d "$M"
rm -f "$M/pid"; rmdir "$M"; cp "$H/docker.ok" "$H/stubs/docker"
real="$(command -v git)"; git_is() { printf '#!/bin/sh\ncase "$*" in *"status --porcelain"*) %s ;; esac\nexec "%s" "$@"\n' "$1" "$real" > "$H/stubs/git"; chmod 755 "$H/stubs/git"; }
merged mx orca:C9; git_is "echo 1 > '$M/pid'"; run flow-cleanup --gone; rm -f "$M/pid"; rmdir "$M"
DETAIL="$OUT"; check "flow-cleanup lost its mutex on the way: nothing goes" there mx
git_is 'exec sleep 30'; t0=$(date +%s); FLOW_GIT_S=1 run flow-cleanup --gone; t1=$(date +%s)
DETAIL="$((t1 - t0)) s $OUT"; check "git hangs: given up in time, it stays, the mutex is free" test -d "$d" -a $((t1 - t0)) -lt 15 -a ! -e "$M"
rm "$H/stubs/git"
: > "$STATE/x6/bad.json"; run flow-cleanup --gone; DETAIL="$OUT"; check "a lock that cannot be read: it stays" there mx
rm "$STATE/x6/bad.json"; for bad in '{"kind":"chat"}' '{"kind":"chat","orcaSessionId":""}'; do
  printf '#!/bin/sh\ncase "$1" in agent) echo %s ;; *) echo %s ;; esac\n' "'{\"ok\":true,\"result\":{\"agents\":[$bad]}}'" "'{\"ok\":true,\"result\":{\"terminals\":[]}}'" > "$H/stubs/orca"
  run flow-cleanup --gone; DETAIL="$OUT"; check "Orca names a chat without its id ($bad): it stays" there mx
done
printf '#!/bin/sh\ncase "$1" in agent) echo %s ;; *) echo %s ;; esac\n' "'{\"ok\":true,\"result\":{\"agents\":[],\"truncated\":true}}'" "'{\"ok\":true,\"result\":{\"terminals\":[]}}'" > "$H/stubs/orca"
run flow-cleanup --gone; DETAIL="$OUT"; check "Orca's list is cut short: it stays" there mx
cp "$STUBS/orca" "$H/stubs/orca"; cp "$H/stubs/wt" "$H/wt.ok"
printf '#!/bin/sh\njq ".note = 1" "%s" > "$HOME/t2" && cp "$HOME/t2" "%s"; exit 1\n' "$D/mx.json" "$D/mx.json" > "$H/stubs/wt"; run flow-cleanup --gone
DETAIL="$OUT $(cat "$D/mx.json")"; check "wt fails: only the mark goes from the record, not what was written since" test "$(jq -c '[.note, .removing, .remover]' "$D/mx.json")" = '[1,null,null]'
cp "$H/wt.ok" "$H/stubs/wt"; epic e4 mx; cp "$D/mx.json" "$H/mx"; echo '{' > "$D/mx.json"; run flow-start --new-session mx
DETAIL="$OUT"; check "flow-start cannot read the record: refused, names it" test "$RC" = 1 -a ! -e "$STATE/x6/mx.json" -a -n "$(grep "$D/mx.json" <<<"$OUT")"
jq '. + {merged:false, epic:"e4"}' "$H/mx" > "$STATE/x6/mx.json"; rm "$D/mx.json"; mutex_of $$
export FAKE_GH_PR='{"number":7,"state":"MERGED","mergeCommit":{"oid":"abcdef1234"},"autoMergeRequest":null,"url":"u"}'
CWD="$d" run flow-done; DETAIL="$OUT"; check "flow-done without the mutex: exit 1, nothing released or recorded" test "$RC" = 1 -a -f "$STATE/x6/mx.json" -a ! -e "$D/mx.json"
rm -f "$M/pid"; rmdir "$M"; CWD="$d" run flow-done; DETAIL="$OUT"; check "and then it records the merge" test "$RC" = 0 -a ! -e "$STATE/x6/mx.json" -a "$(jq .merged "$D/mx.json" 2>/dev/null || echo true)" = true -a ! -e "$M"
unset FAKE_GH_PR FLOW_MUTEX_TRIES

echo "Y. a session without a lock keeps the worktree (flow-cleanup-foreign-sessions)"
fresh y1; orca_env; host_is claude; export REX_BLOCK=""; printf 'y1:\n  db_service: db\n' | repos_yaml
merged f orca:C9; jq '.database = "postgres://postgres@127.0.0.1:5432/y1_f"' "$STATE/y1/done/f.json" > "$H/t" && cp "$H/t" "$STATE/y1/done/f.json"
ln -s "$d" "$H/link"; mkdir "$d/sub"
stays() { : > "$FAKE_LOG"; run flow-cleanup "${@:2}"; DETAIL="$OUT"; check "$1: worktree, containers, database and record stay" test -d "$d" -a -f "$STATE/y1/done/f.json" -a -z "$(grep '^docker' "$FAKE_LOG")"; }
for how in "" --gone "--wait 0" --session-end; do
  # shellcheck disable=SC2086
  echo "chat C2 $d" > "$FAKE_ORCA_AGENTS"; stays "an Orca chat in the worktree (${how:-no option})" $how
done
DETAIL="$OUT"; check "it says which session" has "$OUT" "orca:C2 is open in $d"
echo "chat C2 $d/sub" > "$FAKE_ORCA_AGENTS"; stays "a chat below it" --gone
echo "chat C2 $H/link" > "$FAKE_ORCA_AGENTS"; stays "a chat in it by a symbolic link" --gone
printf 'chat C2 folder:F1\nfolder F1 %s\n' "$d" > "$FAKE_ORCA_AGENTS"; stays "a chat in a folder workspace with its path" --gone
echo "chat C2 folder:F1" > "$FAKE_ORCA_AGENTS"; stays "a folder workspace Orca does not list" --gone
echo "chat C2 ?" > "$FAKE_ORCA_AGENTS"; stays "a chat without a directory" --gone
check "it names Orca" has "$OUT" "Orca"
echo "terminal t1:p1 $d" > "$FAKE_ORCA_AGENTS"; stays "an Orca terminal in it" --gone
: > "$FAKE_ORCA_AGENTS"; echo "session:A block:A shell $d" > "$FAKE_REX_PANES"; stays "a Rex pane in it" --gone
echo "session:A block:A shell /elsewhere $d" > "$FAKE_REX_PANES"; stays "a Rex shell in it that runs a program elsewhere" --gone
echo "session:A block:A shell ?" > "$FAKE_REX_PANES"; stays "a Rex pane whose directory cannot be read" --gone
echo "session:A block:A shell /elsewhere ?" > "$FAKE_REX_PANES"; stays "a Rex pane whose shell's directory cannot be read" --gone
echo "session:A block:A shell /elsewhere !" > "$FAKE_REX_PANES"; stays "a Rex pane that does not name its shell" --gone
check "it names Rex" has "$OUT" "Rex"
git -C "$MAIN" worktree move "$d" "$d "; d="$d "; jq --arg wt "$d" '.worktree = $wt' "$STATE/y1/done/f.json" > "$H/t" && cp "$H/t" "$STATE/y1/done/f.json"
echo "session:A block:A shell ${d// /%20}" > "$FAKE_REX_PANES"; stays "a Rex pane in a worktree whose name ends in a space" --gone
git -C "$MAIN" worktree move "$d" "${d% }"; d="${d% }"; jq --arg wt "$d" '.worktree = $wt' "$STATE/y1/done/f.json" > "$H/t" && cp "$H/t" "$STATE/y1/done/f.json"
printf 'session:A block:A shell %s\nsession:A block:B shell %s\n' "$d" "$d" > "$FAKE_REX_PANES"
REX_BLOCK=block:A stays "one of two panes in it ends" --session-end
: > "$FAKE_REX_PANES"; mv "$H/stubs/rex" "$H/rex.away"; PATH="$H/stubs:$NOREX_PATH" stays "Rex is not there, the record names Orca" --gone
mkdir -p "$H/app"; cp "$H/rex.away" "$H/app/rex"; echo "session:A block:A shell $d" > "$FAKE_REX_PANES"
PATH="$H/stubs:$NOREX_PATH" stays "rex is only in the app, with a pane in it" --gone; check "it was asked" has "$OUT" "block:A is open"
mv "$H/rex.away" "$H/stubs/rex"; : > "$FAKE_REX_PANES"
jq '.block = "block:Z"' "$STATE/y1/done/f.json" > "$H/t" && cp "$H/t" "$STATE/y1/done/f.json"; FAKE_ORCA_DOWN=1 stays "Orca does not answer, the record names Rex" --gone
echo "session:A block:A shell $d" > "$FAKE_REX_PANES"; (cd "$MAIN" && exec "$H/.agenticapps/bin/flow-cleanup" --wait 1) >/dev/null 2>&1 & w=$!
sleep 2; check "--wait: it stays while the session is open" there f
printf 'chat C2 %s-2\nchat C3\n' "$d" > "$FAKE_ORCA_AGENTS"; echo "session:A block:A shell -" > "$FAKE_REX_PANES"
check "and goes once only sessions elsewhere are left" soon_gone f; wait "$w"
merged g orca:C9; echo "session:A block:A shell $d" > "$FAKE_REX_PANES"; REX_BLOCK=block:A run flow-cleanup --session-end
DETAIL="$OUT"; check "the last session in it ends in Rex: it goes" gone g
merged own block:A; echo "session:A block:A shell $d" > "$FAKE_REX_PANES"; echo "chat C2 $d" > "$FAKE_ORCA_AGENTS"
REX_BLOCK=block:A run flow-cleanup; DETAIL="$OUT"; check "the caller's own record, another session in it: it stays" there own
: > "$FAKE_ORCA_AGENTS"; REX_BLOCK=block:A run flow-cleanup; DETAIL="$OUT"; check "without the other one it goes" gone own
merged a orca:C9; merged b orca:C9
printf '#!/bin/sh\necho "session:A block:A shell %s" > "%s"\n' "$H/worktrees/y1/b" "$FAKE_REX_PANES" > "$H/stubs/docker"; run flow-cleanup --gone
DETAIL="$OUT"; check "a session opened during the first removal keeps the second worktree" test ! -d "$H/worktrees/y1/a" -a -d "$H/worktrees/y1/b"
unset REX_BLOCK
unset FLOW_SWEEP_S

echo
echo "flow-scripts: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
