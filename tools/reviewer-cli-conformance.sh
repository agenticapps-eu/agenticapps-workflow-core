#!/usr/bin/env bash
# reviewer-cli-conformance.sh — scores a reviewer-cli.sh implementation against
# the contract in reference-implementations/reviewer-cli/README.md.
#
# §18 requires the change-gate be "demonstrable by direct script invocation with
# simulated payloads". The wrapper the gate's review *producer* depends on
# deserves the same bar: a reviewer-cli that silently lost a vendor arm degrades
# the evidence §18 exists to compel, and reports nothing while doing it.
#
# Usage: tools/reviewer-cli-conformance.sh <path-to-reviewer-cli> [...]
#        tools/reviewer-cli-conformance.sh --family    # score every host copy
#
# Exit 0 = every scored copy conforms, 1 = at least one row failed.
# Read-only with respect to the repo and the host clones: every vendor CLI is
# stubbed on PATH in a mktemp dir removed on exit. No real reviewer is invoked.
#
# Sections:
#   A. Argument handling — usage and lookup errors must be exit 3, never a
#      partial run.
#   B. Vendor arms — every vendor in the canonical set must be dispatchable.
#      This is the section that would have caught core#41: a copy missing the
#      `opencode` arm fails here and nowhere else.
#   C. Hardening — the two properties this wrapper exists for. Both are scored
#      per-arm, because the pre-1.0.0 copies pinned stdin at each call site and
#      an arm added later could miss the redirect invisibly.
#   D. Timeout contract — REVIEWER_TIMEOUT honoured, 124 mapped to a die.
#   F-H. What the gemini, vibe and opencode arms pass to their CLI.
#   I. A used-up limit is told apart from a timeout; the model is reported.
#   J. The codex and claude arms are read-only, whatever the user's settings say.

set -uo pipefail

pass=0
fail=0

# ── target screening (capability: conformance-harness-reporting) ─────────────
# This harness's explicit-path handling was already correct — it scored a
# missing target as a failure row rather than skipping it, and is the reference
# the other harnesses were fixed against. What it lacked was a REASON: every
# unscoreable target was reported as "file not found", including directories,
# empty files and unreadable ones.
harness_screen_target() { # $1 = path; sets REASON, returns 1 if unscoreable
  REASON=""
  if [ -L "$1" ] && [ ! -e "$1" ]; then REASON="not a regular file (dangling symlink)"; return 1; fi
  if [ ! -e "$1" ]; then REASON="not found"; return 1; fi
  if [ ! -f "$1" ]; then REASON="not a regular file"; return 1; fi
  if [ ! -s "$1" ]; then REASON="empty"; return 1; fi
  if [ ! -r "$1" ]; then REASON="unreadable"; return 1; fi
  return 0
}

harness_safe_label() { # $1 = path
  printf '%s' "$1" | LC_ALL=C tr -c '[:print:]' '?'
}

WORK=""

# Used to bound the harness's own invocations of the wrapper under test. Distinct
# from the wrapper's REVIEWER_TIMEOUT, which is what section D scores.
HARNESS_TIMEOUT_BIN=""
if   command -v timeout  >/dev/null 2>&1; then HARNESS_TIMEOUT_BIN="timeout"
elif command -v gtimeout >/dev/null 2>&1; then HARNESS_TIMEOUT_BIN="gtimeout"
fi
cleanup() { [ -n "$WORK" ] && rm -rf "$WORK"; }
trap cleanup EXIT

# Every vendor the canonical wrapper must dispatch. A copy that cannot reach one
# of these is not "smaller", it is broken for whichever sibling host calls it —
# the wrapper lives at one shared path and vendor exclusion belongs to the
# producer, not here.
VENDORS="claude gemini opencode codex vibe"

# ── fixture ──────────────────────────────────────────────────────────────────
# Stubs every vendor CLI. Each stub records how it was invoked so the rows can
# assert on stdin and argv rather than on the wrapper's stdout alone.
make_fixture() {
  local d v
  d="$(mktemp -d)"
  mkdir -p "$d/stub"
  for v in $VENDORS; do
    cat > "$d/stub/$v" <<'STUB'
#!/usr/bin/env bash
# Records what this vendor was actually handed, on both channels.
#   stdin — must never carry the CALLER's payload (isolation)
#   argv  — must never carry the prompt's CONTENT (the 1.2.0 property)
[ -n "${ARGV_WITNESS:-}" ] && printf '%s\n' "$@" > "$ARGV_WITNESS"
seen="$(cat 2>/dev/null | head -c 200)"
[ -n "${STDIN_WITNESS:-}" ] && printf '%s' "$seen" > "$STDIN_WITNESS"
[ -n "${ENV_WITNESS:-}" ] && { env | grep '^OPENCODE_'; printf 'CWD=%s\n' "$PWD"; find . -mindepth 1 | sed 's/^/HAS=/'; } > "$ENV_WITNESS"
printf 'VERDICT ok\n'
STUB
    chmod +x "$d/stub/$v"
  done
  # The gemini arm runs on the Antigravity CLI (`agy`), which speaks NDJSON on
  # both channels in print mode. The stub answers in that shape; AGY_EMPTY makes
  # it return the empty response agy gives when a tool call was auto-denied.
  cat > "$d/stub/agy" <<'STUB'
#!/usr/bin/env bash
[ -n "${ARGV_WITNESS:-}" ] && printf '%s\n' "$@" > "$ARGV_WITNESS"
seen="$(cat 2>/dev/null | head -c 200)"
[ -n "${STDIN_WITNESS:-}" ] && printf '%s' "$seen" > "$STDIN_WITNESS"
[ -n "${AGY_BANNER:-}" ] && printf 'Loaded cached credentials.\n'
printf '{"event":"init","init":{"model":"stub"}}\n'
if [ -n "${AGY_EMPTY:-}" ]; then
  printf '{"event":"result","result":{"status":"SUCCESS","response":""}}\n'
else
  printf '{"event":"result","result":{"status":"SUCCESS","response":"VERDICT ok"}}\n'
fi
STUB
  chmod +x "$d/stub/agy"
  # The retired Gemini CLI. It stays resolvable so a wrapper that still calls
  # it is caught by section F rather than by an accident of this machine's PATH.
  cat > "$d/stub/gemini" <<'STUB'
#!/usr/bin/env bash
: > "$(dirname "$0")/../gemini.called"
cat >/dev/null 2>&1
printf 'VERDICT ok\n'
STUB
  chmod +x "$d/stub/gemini"
  # Vibe reads the prompt from a file it is given by path, with stdin closed.
  # The stub records what is in that file, so "the prompt arrived" is provable.
  cat > "$d/stub/vibe" <<'STUB'
#!/usr/bin/env bash
[ -n "${ARGV_WITNESS:-}" ] && printf '%s\n' "$@" > "$ARGV_WITNESS"
seen="$(cat 2>/dev/null | head -c 200)"
[ -n "${STDIN_WITNESS:-}" ] && printf '%s' "$seen" > "$STDIN_WITNESS"
[ -n "${ENV_WITNESS:-}" ] && env | grep '^VIBE_' > "$ENV_WITNESS"
while [ $# -gt 0 ]; do
  [ "$1" = "--workdir" ] && [ -n "${ENV_WITNESS:-}" ] && printf 'WORKDIR_FILES=%s\n' "$(find "$2" -mindepth 1 | wc -l | tr -d ' ')" >> "$ENV_WITNESS"
  [ "$1" = "--prompt-file" ] && [ -n "${PROMPT_WITNESS:-}" ] && cat "$2" > "$PROMPT_WITNESS"
  shift
done
[ -n "${VIBE_EMPTY:-}" ] || printf 'VERDICT ok\n'
STUB
  chmod +x "$d/stub/vibe"
  printf 'review this change\n' > "$d/prompt.txt"
  printf '%s' "$d"
}

# The harness must survive scoring a BROKEN copy — that is its whole job. A
# wrapper that fails to pin stdin lets the vendor stub inherit the harness's own
# stdin and read from it forever, hanging the run. So the harness pins its own
# invocations here (these rows score exit codes, not pinning) and bounds them.
# Pinning is scored separately by run_row_stdin_pinned, which feeds a FINITE
# payload down the pipe: an unpinned wrapper reads it and fails the row instead
# of blocking.
bounded_cli() { # run the wrapper under a wall-clock cap if one is available
  if [ -n "$HARNESS_TIMEOUT_BIN" ]; then
    "$HARNESS_TIMEOUT_BIN" 20 bash "$CLI" "$@"
  else
    bash "$CLI" "$@"
  fi
}

run_row() { # $1=desc $2=expected-exit $3...=argv for the wrapper
  local desc="$1" want="$2"; shift 2
  local got
  got="$(
    PATH="$FX/stub:$PATH" STDIN_WITNESS="$FX/stdin.witness" \
      bounded_cli "$@" >/dev/null 2>&1 </dev/null
    printf '%s' "$?"
  )"
  if [ "$got" = "$want" ]; then
    echo "  PASS  $desc (exit $got)"; pass=$((pass + 1))
  else
    echo "  FAIL  $desc — expected $want, got $got"; fail=$((fail + 1))
  fi
}

# Asserts the wrapper's stderr carries a given substring. An exit code says a
# failure happened; only the message says WHICH failure, and the message is what
# the producer relays to a human. 1.1.0 exists because "reviewer unavailable" was
# printed for a timeout — a correct non-zero exit paired with a wrong diagnosis.
run_row_stderr_matches() { # $1=desc $2=expected-substring $3...=argv
  local desc="$1" want="$2"; shift 2
  local err
  err="$(
    PATH="$FX/stub:$PATH" STDIN_WITNESS="$FX/stdin.witness" \
      bounded_cli "$@" 2>&1 >/dev/null </dev/null
  )"
  case "$err" in
    *"$want"*) echo "  PASS  $desc"; pass=$((pass + 1)) ;;
    *) echo "  FAIL  $desc — stderr lacked '$want'; got: $err"; fail=$((fail + 1)) ;;
  esac
}

# Asserts the wrapper dispatched AND that the CALLER'S ambient stdin never
# reaches the vendor.
#
# At 1.1.0 this row read "stdin is pinned to /dev/null", because the prompt
# travelled in argv and stdin had no job but to reach EOF. At 1.2.0 the prompt
# travels ON stdin — the argv exposure is the defect being fixed — so "the
# vendor read nothing" is no longer the property. What survives, and is what
# the row was really protecting, is ISOLATION: whatever the wrapper's own
# caller happens to have on stdin must not be handed to a third-party CLI.
#
# The never-blocks guarantee is unchanged and still structural: every arm
# redirects stdin from something that reaches EOF — a regular file rather than
# /dev/null. A wrapper that forgot a redirect on one arm would leak the
# caller's payload, which this row sees.
run_row_stdin_isolated() { # $1=vendor
  local v="$1" out
  : > "$FX/stdin.witness"
  out="$(
    printf 'LEAKED PAYLOAD\n' | PATH="$FX/stub:$PATH" STDIN_WITNESS="$FX/stdin.witness" \
      bounded_cli "$v" "$FX/prompt.txt" 2>/dev/null
  )"
  local witness; witness="$(cat "$FX/stdin.witness" 2>/dev/null)"
  if [ "$out" != "VERDICT ok" ]; then
    echo "  FAIL  $v: arm did not dispatch (got '${out:-<empty>}')"; fail=$((fail + 1))
  elif printf '%s' "$witness" | grep -q 'LEAKED PAYLOAD'; then
    echo "  FAIL  $v: caller's stdin REACHED the vendor — '$witness'"; fail=$((fail + 1))
  else
    echo "  PASS  $v: dispatches; caller stdin isolated from the vendor"; pass=$((pass + 1))
  fi
}

# The 1.2.0 property proper: no change content in argv. A vendor CLI's argv is
# world-readable in the process table for as long as it runs, and the prompt is
# the entire change.
run_row_no_argv_leak() { # $1=vendor
  local v="$1"
  : > "$FX/argv.witness"
  PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" \
    bounded_cli "$v" "$FX/prompt.txt" >/dev/null 2>&1 </dev/null
  if grep -q 'review this change' "$FX/argv.witness" 2>/dev/null; then
    echo "  FAIL  $v: prompt CONTENT appeared in the vendor's argv"; fail=$((fail + 1))
  else
    echo "  PASS  $v: prompt content never enters argv"; pass=$((pass + 1))
  fi
}

score_one() {
  CLI="$1"
  # $2 is a stable logical label from roster mode; without it the heading
  # printed a resolved absolute path, carrying $HOME into CI logs and making
  # two sweeps on different machines undiffable.
  echo "═══ ${2:-$(harness_safe_label "$CLI")}"
  if ! harness_screen_target "$CLI"; then
    echo "  UNSCOREABLE  ${2:-$(harness_safe_label "$CLI")} — $REASON"
    fail=$((fail + 1)); return
  fi
  FX="$(make_fixture)"; WORK="$FX"

  echo "  ── A. Argument handling ──"
  # 1.1.0 splits the old single `exit 3` into three codes. Usage and lookup
  # failures stay 3 (unavailable); an unknown vendor is 5. Asserted separately
  # because the producer reports them differently — see row group D.
  run_row "no arguments -> 3"              3
  run_row "vendor without prompt file -> 3" 3 claude
  run_row "missing prompt file -> 3"       3 claude "$FX/nope.txt"
  run_row "unknown vendor -> 5"            5 nosuchvendor "$FX/prompt.txt"

  echo "  ── B. Vendor arms ──"
  local v
  for v in $VENDORS; do
    run_row "$v arm is dispatchable" 0 "$v" "$FX/prompt.txt"
  done

  echo "  ── C. Hardening (stdin isolated, no argv leak, per arm) ──"
  for v in $VENDORS; do run_row_stdin_isolated "$v"; done
  for v in $VENDORS; do run_row_no_argv_leak "$v"; done

  echo "  ── D. Timeout contract ──"
  # A vendor CLI that outlives the cap must surface as the wrapper's die (3),
  # not as a raw 124 the producer would have to know to interpret.
  cat > "$FX/stub/codex" <<'SLOW'
#!/usr/bin/env bash
sleep 10
SLOW
  chmod +x "$FX/stub/codex"
  if command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1; then
    # 4, not 3. A timeout means the vendor was REACHABLE and ran — the operator
    # needs to raise REVIEWER_TIMEOUT, not go looking for a missing binary.
    # Reporting it as 3 sent someone to check PATH for a working opencode.
    REVIEWER_TIMEOUT=1 run_row "REVIEWER_TIMEOUT honoured; 124 -> die_timeout 4" 4 codex "$FX/prompt.txt"
    # The timeout code must be distinguishable from unavailable, not merely
    # non-zero: the whole point of 1.1.0 is that the producer can tell them apart.
    REVIEWER_TIMEOUT=1 run_row_stderr_matches "timeout message names the bound" \
      'timed out after 1s' codex "$FX/prompt.txt"
  else
    echo "  SKIP  timeout contract (no timeout(1)/gtimeout(1) on PATH)"
  fi

  echo "  ── E. Version marker ──"
  if grep -qE '^# reviewer-cli-version: [0-9]+\.[0-9]+\.[0-9]+' "$CLI"; then
    echo "  PASS  carries # reviewer-cli-version:"; pass=$((pass + 1))
  else
    echo "  FAIL  no # reviewer-cli-version: marker — installers treat this as 0.0.0"
    fail=$((fail + 1))
  fi

  echo "  ── F. The gemini arm runs on agy, read-only, on a Gemini model ──"
  # Google stopped serving personal accounts through the Gemini CLI on
  # 2026-06-18. The vendor is still `gemini`; the binary behind it is `agy`.
  local argv stdin_seen got
  : > "$FX/argv.witness"; : > "$FX/stdin.witness"; rm -f "$FX/gemini.called"
  PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" STDIN_WITNESS="$FX/stdin.witness" \
    bounded_cli gemini "$FX/prompt.txt" >/dev/null 2>&1 </dev/null
  argv="$(tr '\n' ' ' < "$FX/argv.witness")"
  stdin_seen="$(cat "$FX/stdin.witness")"
  f_row() { # $1=desc $2=0|1 (1 = pass)
    if [ "$2" = "1" ]; then echo "  PASS  $1"; pass=$((pass + 1))
    else echo "  FAIL  $1 — argv: ${argv:-<agy not called>}"; fail=$((fail + 1)); fi
  }
  [ -n "$argv" ] && [ ! -e "$FX/gemini.called" ]; f_row "gemini: calls agy, never the retired gemini binary" "$((! $?))"
  case "$argv" in *"--mode plan "*) f_row "gemini: runs in plan mode" 1 ;; *) f_row "gemini: runs in plan mode" 0 ;; esac
  case "$argv" in *"--model gemini-"*) f_row "gemini: pins a gemini-* model" 1 ;; *) f_row "gemini: pins a gemini-* model" 0 ;; esac
  case "$argv" in
    *dangerously-skip-permissions*) f_row "gemini: denies commands and writes, never skips permissions" 0 ;;
    *'"deny":['*'"command(*)"'*'"write_file(*)"'*) f_row "gemini: denies commands and writes, never skips permissions" 1 ;;
    *) f_row "gemini: denies commands and writes, never skips permissions" 0 ;;
  esac
  # The prompt carries text from the change under review, so it can carry
  # instructions. A reviewer that may read anywhere can be told to quote
  # ~/.ssh into its review. Reads stay inside the repository the wrapper runs
  # in, found from a subdirectory too, and every other tool is denied.
  local repo settings
  mkdir -p "$FX/repo/sub"; git -C "$FX/repo" init -q 2>/dev/null
  repo="$(cd "$FX/repo" && pwd -P)"
  # gemini_settings <home> — run the arm from a subdirectory with HOME=<home>;
  # sets $settings to the JSON passed after --settings.
  gemini_settings() {
    : > "$FX/argv.witness"
    ( CLI="$(cd "$(dirname "$CLI")" && pwd -P)/$(basename "$CLI")" # may be relative
      cd "$FX/repo/sub" && HOME="$1" PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" \
        bounded_cli gemini "$FX/prompt.txt" >/dev/null 2>&1 </dev/null )
    settings="$(awk 'p { print; exit } $0 == "--settings" { p = 1 }' "$FX/argv.witness")"
  }
  # No skill store in HOME: the repository is the only readable place.
  mkdir -p "$FX/home-bare"
  gemini_settings "$FX/home-bare"
  got="$(printf '%s' "$settings" | jq -c '.permissions.allow' 2>/dev/null)"
  [ "$got" = "[\"read_file($repo)\"]" ]; f_row "gemini: without a skill store, reads only inside the repository, from a subdirectory too (allow: ${got:-none})" "$((! $?))"
  # With a store: the review prompt asks for a rule set installed there, and a
  # read agy cannot allow ends the turn with no review. The store is reached
  # through a symlink here so the row proves the REAL path is what is allowed —
  # agy judges a read by its canonical target.
  local store
  mkdir -p "$FX/real-store" "$FX/home-store/.agents"
  ln -s "$FX/real-store" "$FX/home-store/.agents/skills"
  store="$(cd "$FX/real-store" && pwd -P)"
  gemini_settings "$FX/home-store"
  got="$(printf '%s' "$settings" | jq -c '.permissions.allow' 2>/dev/null)"
  [ "$got" = "[\"read_file($repo)\",\"read_file($store)\"]" ]; f_row "gemini: with a skill store, also reads its real path and nothing else (allow: ${got:-none})" "$((! $?))"
  # The deny side must hold with and without a store, not only in one branch.
  gemini_settings "$FX/home-bare"
  printf '%s' "$settings" | jq -e '.allowNonWorkspaceAccess == false
      and ((.permissions.deny // []) | contains(["command(*)","write_file(*)","read_url(*)","execute_url(*)","download_url(*)","mcp(*)"]))' >/dev/null 2>&1
  f_row "gemini: without a skill store, the deny rules are unchanged" "$((! $?))"
  # A store that resolves to HOME itself (or anything containing it) would
  # grant every file under HOME. Refused: the repository stays the only root.
  mkdir -p "$FX/home-loop/.agents"
  ln -s "$FX/home-loop" "$FX/home-loop/.agents/skills"
  gemini_settings "$FX/home-loop"
  got="$(printf '%s' "$settings" | jq -c '.permissions.allow' 2>/dev/null)"
  [ "$got" = "[\"read_file($repo)\"]" ]; f_row "gemini: a store that resolves to HOME or above is not allowed (allow: ${got:-none})" "$((! $?))"
  # A path agy would parse as part of the rule is refused rather than quoted.
  mkdir -p "$FX/odd(store)*" "$FX/home-odd/.agents"
  ln -s "$FX/odd(store)*" "$FX/home-odd/.agents/skills"
  gemini_settings "$FX/home-odd"
  got="$(printf '%s' "$settings" | jq -c '.permissions.allow' 2>/dev/null)"
  [ "$got" = "[\"read_file($repo)\"]" ]; f_row "gemini: a store path with rule characters is not allowed (allow: ${got:-none})" "$((! $?))"
  # An unset HOME, or CDPATH set, must not break the lookup or the run.
  : > "$FX/argv.witness"
  ( CLI="$(cd "$(dirname "$CLI")" && pwd -P)/$(basename "$CLI")"
    cd "$FX/repo/sub" && env -u HOME PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" \
      bash "$CLI" gemini "$FX/prompt.txt" >/dev/null 2>"$FX/nohome.err" </dev/null )
  settings="$(awk 'p { print; exit } $0 == "--settings" { p = 1 }' "$FX/argv.witness")"
  got="$(printf '%s' "$settings" | jq -c '.permissions.allow' 2>/dev/null)"
  [ "$got" = "[\"read_file($repo)\"]" ] && ! grep -q 'unbound' "$FX/nohome.err"
  f_row "gemini: with HOME unset, the repository only and no shell error (allow: ${got:-none})" "$((! $?))"
  ( CLI="$(cd "$(dirname "$CLI")" && pwd -P)/$(basename "$CLI")"
    cd "$FX/repo/sub" && CDPATH="$FX" HOME="$FX/home-store" PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" \
      bounded_cli gemini "$FX/prompt.txt" >/dev/null 2>&1 </dev/null )
  settings="$(awk 'p { print; exit } $0 == "--settings" { p = 1 }' "$FX/argv.witness")"
  got="$(printf '%s' "$settings" | jq -c '.permissions.allow' 2>/dev/null)"
  [ "$got" = "[\"read_file($repo)\",\"read_file($store)\"]" ]; f_row "gemini: CDPATH does not change the store path (allow: ${got:-none})" "$((! $?))"
  printf '%s' "$settings" | jq -e '
      .allowNonWorkspaceAccess == false
      and ((.permissions.deny // []) | contains(["command(*)","write_file(*)","read_url(*)","execute_url(*)","download_url(*)","mcp(*)"]))' >/dev/null 2>&1 \
    && case "$settings" in *'read_file(*)'*) false ;; esac
  f_row "gemini: denies commands, writes, web, browser, downloads and MCP; no access outside the workspace" "$((! $?))"
  case "$stdin_seen" in *"review this change"*) f_row "gemini: the prompt reaches agy on stdin" 1 ;; *) f_row "gemini: the prompt reaches agy on stdin" 0 ;; esac
  # Text mode ignores stdin and still exits 0, so the stream-json flags are
  # what makes the row above mean anything against the real CLI.
  case "$argv" in *"--input-format stream-json "*"--output-format stream-json"*) f_row "gemini: speaks stream-json both ways" 1 ;; *) f_row "gemini: speaks stream-json both ways" 0 ;; esac
  # Vendor CLIs print banners to stdout. One plain-text line must not cost
  # the review that follows it.
  got="$(PATH="$FX/stub:$PATH" AGY_BANNER=1 bounded_cli gemini "$FX/prompt.txt" 2>/dev/null </dev/null)"
  [ "$got" = "VERDICT ok" ]; f_row "gemini: a non-JSON line before the result keeps the review" "$((! $?))"
  # agy exits 0 with an empty response when a tool call is auto-denied. A
  # reviewer that said nothing must not look like a completed review.
  got="$(PATH="$FX/stub:$PATH" AGY_EMPTY=1 bounded_cli gemini "$FX/prompt.txt" >/dev/null 2>&1 </dev/null; printf '%s' "$?")"
  [ "$got" = "1" ]; f_row "gemini: an empty response is exit 1, not a completed review (got $got)" "$((! $?))"
  # agy also serves non-Google models. A `gemini` review on one of those would
  # be counted as an independent vendor it is not.
  : > "$FX/argv.witness"
  got="$(PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" REVIEWER_GEMINI_MODEL=claude-opus-5-5-high \
    bounded_cli gemini "$FX/prompt.txt" >/dev/null 2>&1 </dev/null; printf '%s' "$?")"
  [ "$got" = "3" ] && [ ! -s "$FX/argv.witness" ]; f_row "gemini: a non-gemini model is refused before agy runs (got $got)" "$((! $?))"

  echo "  ── G. The vibe arm: headless, read-only, on a Mistral model ──"
  # score_arm <vendor> <home> — run an arm from a subdirectory of the fixture
  # repository with a relative prompt path; sets $argv, $got (exit) and $out.
  local out
  score_arm() {
    : > "$FX/argv.witness"; : > "$FX/stdin.witness"; rm -f "$FX/prompt.witness" "$FX/model" "$FX/env.witness"
    cp "$FX/prompt.txt" "$FX/repo/sub/p.txt"
    out="$( CLI="$(cd "$(dirname "$CLI")" && pwd -P)/$(basename "$CLI")"
      cd "$FX/repo/sub" && HOME="$2" PATH="$FX/stub:$PATH" ARGV_WITNESS="$FX/argv.witness" \
        STDIN_WITNESS="$FX/stdin.witness" PROMPT_WITNESS="$FX/prompt.witness" ENV_WITNESS="$FX/env.witness" REVIEWER_MODEL_FILE="$FX/model" \
        bounded_cli "$1" p.txt 2>/dev/null )"; got=$?
    argv="$(tr '\n' ' ' < "$FX/argv.witness")"
  }
  score_arm vibe "$FX/home-store"
  grep -q 'review this change' "$FX/prompt.witness" 2>/dev/null; f_row "vibe: the prompt arrives as a file, from a relative path too" "$((! $?))"
  [ ! -s "$FX/stdin.witness" ] && [ -n "$argv" ]; f_row "vibe: stdin is closed" "$((! $?))"
# A repository Vibe already trusts would configure its own reviewer, so it is
  # never the workdir: it is added as a directory to read.
  local workdir
  workdir="$(awk 'p { print; exit } $0 == "--workdir" { p = 1 }' "$FX/argv.witness")"
  [ -n "$workdir" ] && case "$workdir/" in "$repo"/*) false ;; esac && grep -qx 'WORKDIR_FILES=0' "$FX/env.witness"
  f_row "vibe: works in an empty directory outside the repository" "$((! $?))"
  [ -n "$workdir" ] && [ ! -e "$workdir" ]; f_row "vibe: that directory is gone after the run" "$((! $?))"
  case "$argv" in *"--add-dir $repo "*) f_row "vibe: may read the repository root, from a subdirectory too" 1 ;; *) f_row "vibe: may read the repository root, from a subdirectory too" 0 ;; esac
  grep -qx 'VIBE_INCLUDE_PROJECT_CONTEXT=false' "$FX/env.witness"; f_row "vibe: the repository's AGENTS.md is not loaded" "$((! $?))"
  grep -qF "$repo" "$FX/prompt.witness" 2>/dev/null; f_row "vibe: the prompt says where the repository is" "$((! $?))"
  case "$argv" in *"--model mistral-"*) f_row "vibe: pins a mistral-* model" 1 ;; *) f_row "vibe: pins a mistral-* model" 0 ;; esac
  [ "$(grep -c '^--enabled-tools$' "$FX/argv.witness")" = 1 ] && case "$argv" in *"--approval-policy ask "*"--enabled-tools read_file"*) ;; *) false ;; esac
  f_row "vibe: read_file is the only tool, and approval is never automatic" "$((! $?))"
  [ -n "$argv" ] && ! grep -qE '^--(trust|yolo|auto-approve|smart-approve)$' "$FX/argv.witness"
  f_row "vibe: the folder is not trusted and nothing is auto-approved" "$((! $?))"
  case "$argv" in *"--add-dir $store "*) f_row "vibe: may read the skill store at its real path" 1 ;; *) f_row "vibe: may read the skill store at its real path" 0 ;; esac
  score_arm vibe "$FX/home-loop"
  [ "$(grep -A1 '^--add-dir$' "$FX/argv.witness" | grep -v '^--')" = "$repo" ]; f_row "vibe: a store that resolves to HOME is not allowed" "$((! $?))"
  VIBE_EMPTY=1 score_arm vibe "$FX/home-bare"
  [ "$got" = 1 ]; f_row "vibe: an empty response is exit 1 (got $got)" "$((! $?))"
  REVIEWER_VIBE_MODEL=zai-glm-5-3 score_arm vibe "$FX/home-bare"
  [ "$got" = 3 ] && [ -z "$argv" ]; f_row "vibe: a non-Mistral model is refused before Vibe runs (got $got)" "$((! $?))"
  REVIEWER_VIBE_MODEL=mistral-5-0-flash score_arm vibe "$FX/home-bare"
  case "$argv" in *"--model mistral-5-0-flash "*) f_row "vibe: another Mistral model can be chosen" 1 ;; *) f_row "vibe: another Mistral model can be chosen" 0 ;; esac

  echo "  ── H. The opencode arm runs a Qwen model of OpenCode Go ──"
  score_arm opencode "$FX/home-bare"
  case "$argv" in *"--model opencode-go/qwen"*) f_row "opencode: pins a Qwen model of OpenCode Go" 1 ;; *) f_row "opencode: pins a Qwen model of OpenCode Go" 0 ;; esac
  # The prompt carries the change under review, so it can carry instructions.
  local policy agent
  mkdir -p "$FX/repo/dir"; echo x > "$FX/repo/dir/new file.txt"; echo KEY=x > "$FX/repo/dir/.ENV"
  # A tracked file whose directory has since become a link out of the repository.
  mkdir "$FX/repo/was" "$FX/away"; echo x > "$FX/repo/was/secret"; echo x > "$FX/away/secret"
  git -C "$FX/repo" add was; rm -r "$FX/repo/was"; ln -s "$FX/away" "$FX/repo/was"
  echo KEY=x > "$FX/repo/a.env.local"; ln -s "$FX/prompt.txt" "$FX/repo/dir/link"
  score_arm opencode "$FX/home-store"
  agent="$(awk 'p { print; exit } $0 == "--agent" { p = 1 }' "$FX/argv.witness")"
  policy="$(sed -n 's/^OPENCODE_CONFIG_CONTENT=//p' "$FX/env.witness" | jq -c --arg a "$agent" '.agent[$a].permission')"
  # An agent of its own: rules in the user's `build` agent outrank general ones.
  [ -n "$agent" ] && [ "$agent" != build ] && printf '%s' "$policy" | jq -e '
      (keys_unsorted[0] == "*") and .["*"] == "deny"
      and ([to_entries[] | select(.value != "deny") | .key] | sort) == ["external_directory","glob","grep","list","read"]' >/dev/null 2>&1
  f_row "opencode: runs as its own agent, which may only read, search and list" "$((! $?))"
  printf '%s' "$policy" | jq -e --arg s "$store/*" '.external_directory == {"*":"deny",($s):"allow"}' >/dev/null 2>&1
  f_row "opencode: outside its directory, reads the skill store at its real path only" "$((! $?))"
  grep -qx 'OPENCODE_DISABLE_PROJECT_CONFIG=1' "$FX/env.witness" && grep -qx 'OPENCODE_PURE=1' "$FX/env.witness"
  f_row "opencode: the repository's config, AGENTS.md and plugins are not loaded" "$((! $?))"
  grep -qxF 'HAS=./dir/new file.txt' "$FX/env.witness"; f_row "opencode: gets the repository's files, uncommitted ones too" "$((! $?))"
  grep -q '^CWD=' "$FX/env.witness" && ! grep -qE '^HAS=.*(link|secret|\.ENV|\.env\.local)$' "$FX/env.witness"
  f_row "opencode: gets no links and no .env files, in any case" "$((! $?))"
  got="$(sed -n 's/^CWD=//p' "$FX/env.witness")"
  case "$got" in "$(cd "${TMPDIR:-/tmp}" && pwd -P)"/*) f_row "opencode: its directory is given by its real path" 1 ;; *) f_row "opencode: its directory is given by its real path" 0 ;; esac
  [ -n "$got" ] && [ ! -e "$got" ]; f_row "opencode: its copy is gone after the run" "$((! $?))"
  git -C "$FX/repo" rm -qf --cached was/secret
  rm -rf "$FX/repo/dir" "$FX/repo/was" "$FX/repo/a.env.local"
  score_arm opencode "$FX/home-loop"
  sed -n 's/^OPENCODE_CONFIG_CONTENT=//p' "$FX/env.witness" | jq -e '[.agent[].permission.external_directory] == [{"*":"deny"}]' >/dev/null 2>&1
  f_row "opencode: a store that resolves to HOME is not allowed" "$((! $?))"
  REVIEWER_OPENCODE_MODEL=opencode-go/qwen3.8-max score_arm opencode "$FX/home-bare"
  case "$argv" in *"--model opencode-go/qwen3.8-max "*) f_row "opencode: another Qwen model can be chosen" 1 ;; *) f_row "opencode: another Qwen model can be chosen" 0 ;; esac
  local m
  for m in opencode-go/gpt-6-luna opencode/qwen-free qwen4-max; do
    REVIEWER_OPENCODE_MODEL="$m" score_arm opencode "$FX/home-bare"
    [ "$got" = 3 ] && [ -z "$argv" ]; f_row "opencode: $m is refused before OpenCode runs (got $got)" "$((! $?))"
  done

  echo "  ── I. A used-up limit is exit 6, and the model is reported ──"
  # fail_stub <binary> <exit> — a vendor that writes $FX/err to stderr and fails.
  fail_stub() { printf '#!/usr/bin/env bash\ncat "%s" >&2\nexit %s\n' "$FX/err" "$2" > "$FX/stub/$1"; chmod +x "$FX/stub/$1"; }
  limit_row() { # $1=desc $2=vendor $3=expected exit
    score_arm "$2" "$FX/home-bare"
    [ "$got" = "$3" ]; f_row "$1 (got $got)" "$((! $?))"
  }
  # Both texts are real, from 2026-12-30.
  printf 'Error: x\nerror: Individual quota reached. Resets in 104h25m42s.\n' > "$FX/err"
  fail_stub agy 1; limit_row "gemini: a used-up quota is exit 6" gemini 6
  printf 'timestamp=2026-12-30T10:31:31Z level=ERROR message="stream error" error.error="AI_APICallError: OpenCode Go usage limit reached (weekly, resets in 4d 13h)."\n' > "$FX/err"
  # OpenCode does not exit: it retries until the time limit, which is 124.
  fail_stub opencode 124; limit_row "opencode: a used-up limit behind a timeout is exit 6" opencode 6
  grep -q -- '--print-logs --log-level ERROR' "$CLI"
  f_row "opencode: its error log is on stderr, the only place that names the limit" "$((! $?))"
  printf 'user\nThe usage limit reached by a vendor must be named.\n' > "$FX/err"
  fail_stub codex 124; limit_row "codex: a prompt that mentions a usage limit stays a timeout" codex 4
  { printf 'ERROR: usage limit reached\n'; seq 1 12; } > "$FX/err"
  fail_stub codex 124; limit_row "codex: an old error line above the last ten stays a timeout" codex 4
  printf '#!/usr/bin/env bash\ncat >/dev/null\nprintf "OpenAI Codex v0\\n--------\\nmodel: gpt-6.1-sol\\n--------\\nuser\\nmodel: forged\\nERROR: usage limit reached\\n" >&2\necho "VERDICT ok"\n' > "$FX/stub/codex"
  score_arm codex "$FX/home-bare"
  [ "$got" = 0 ] && [ "$out" = "VERDICT ok" ]; f_row "codex: a limit message does not fail a completed review (got $got)" "$((! $?))"
  [ "$(cat "$FX/model" 2>/dev/null)" = "gpt-6.1-sol" ]; f_row "codex: the model comes from its banner" "$((! $?))"
  score_arm vibe "$FX/home-bare"
  case "$(cat "$FX/model" 2>/dev/null)" in mistral-*) f_row "vibe: reports the model it passed" 1 ;; *) f_row "vibe: reports the model it passed" 0 ;; esac

  echo "  ── J. The codex and claude arms are read-only ──"
  local home fs cfg
  unset CODEX_HOME
  home="$(cd "$FX/home-store" && pwd -P)"
  mkdir -p "$home/.codex"
  printf 'model = "gpt-test"\nmodel_reasoning_effort = "low"\nsandbox_mode = "danger-full-access"\n[profiles.x]\nmodel = "other"\n' > "$home/.codex/config.toml"
  # A real stub again: section I left one that fails on purpose.
  cp "$FX/stub/claude" "$FX/stub/codex"
  score_arm codex "$home"
  # codex_filesystem — the filesystem table of the profile that is selected.
  codex_filesystem() { sed -n 's/^permissions\.reviewer\.filesystem=//p' "$FX/argv.witness"; }
  fs="$(codex_filesystem)"
  grep -qx 'default_permissions="reviewer"' "$FX/argv.witness" \
    && [ "$fs" = "{\":root\"=\"read\",\"$home\"=\"none\",\"$home/.codex\"=\"none\",\"$repo\"=\"read\",\"$store\"=\"read\"}" ]
  f_row "codex: writes nowhere; of HOME it reads only the repository and the skill store" "$((! $?))"
  # --sandbox outranks the profile and would open HOME again.
  [ -n "$argv" ] && ! grep -qE '^(-s|--sandbox|--add-dir|--enable|--subagents|--trust|--approve-for-me|--dangerously.*)' "$FX/argv.witness"
  f_row "codex: no option overrides the profile" "$((! $?))"
  got=1
  for cfg in --ignore-user-config --ignore-rules --ephemeral --no-subagents 'approval_policy="never"' project_doc_max_bytes=0 'shell_environment_policy.inherit="core"'; do
    grep -qxF -- "$cfg" "$FX/argv.witness" || got=0
  done
  f_row "codex: no user config, rules, AGENTS.md or environment secrets reach it" "$got"
  got=1
  for cfg in apps plugins hooks browser_use computer_use image_generation; do
    grep -A1 -x -- --disable "$FX/argv.witness" | grep -qx "$cfg" || got=0
  done
  case "$argv" in *"--web-search disabled "*) ;; *) got=0 ;; esac
  f_row "codex: connectors, plugins, hooks and web are off" "$got"
  case "$argv" in *"--model=gpt-test "*"--effort=low"*) f_row "codex: keeps the user's model and effort" 1 ;; *) f_row "codex: keeps the user's model and effort" 0 ;; esac
  score_arm codex "$FX/home-bare"
  [ "$got" = 0 ] && [ -n "$argv" ] && ! grep -qE '^--(model|effort)' "$FX/argv.witness"
  f_row "codex: without a user config it runs on Codex's default (got $got)" "$((! $?))"
  mkdir -p "$FX/codex-home"
  CODEX_HOME="$FX/codex-home" score_arm codex "$FX/home-bare"
  fs="$(codex_filesystem)"
  case "$fs" in *"\"$(cd "$FX/codex-home" && pwd -P)\"=\"none\""*) f_row "codex: a CODEX_HOME outside HOME is closed too" 1 ;; *) f_row "codex: a CODEX_HOME outside HOME is closed too" 0 ;; esac
  # Inside the repository it would be readable again without a rule of its own.
  mkdir -p "$FX/repo/ch"
  CODEX_HOME="$FX/repo/ch" score_arm codex "$FX"
  case "$(codex_filesystem)" in *"\"$repo/ch\"=\"none\""*) f_row "codex: a CODEX_HOME inside the repository is closed too" 1 ;; *) f_row "codex: a CODEX_HOME inside the repository is closed too" 0 ;; esac
  mkdir -p "$FX/odd
home"
  score_arm codex "$FX/odd
home"
  [ "$got" = 3 ] && [ -z "$argv" ]; f_row "codex: a path that would break the profile is refused (got $got)" "$((! $?))"
  score_arm codex "$FX/repo/sub"
  [ "$got" = 3 ] && [ -z "$argv" ]; f_row "codex: a repository that contains HOME is refused (got $got)" "$((! $?))"

  score_arm claude "$FX/home-store"
  got=1
  for cfg in -p --restricted --safe-mode --strict-mcp-config --no-session-persistence; do
    grep -qx -- "$cfg" "$FX/argv.witness" || got=0
  done
  f_row "claude: loads no settings, hooks, plugins, MCP servers or CLAUDE.md" "$got"
  [ "$(grep -A1 -x -- --tools "$FX/argv.witness" | tail -n 1)" = Read,Glob ] \
    && case "$argv" in *"--permission-prompts none "*) ;; *) false ;; esac \
    && ! grep -qiE '^--(allowed-?tools|mcp-config|settings|permission-mode|dangerously.*|plugin-.*)' "$FX/argv.witness"
  f_row "claude: Read and Glob are the only tools, and nothing is approved" "$((! $?))"
  grep -qxF "CWD=$repo" "$FX/env.witness"; f_row "claude: works in the repository root, from a subdirectory too" "$((! $?))"
  [ "$(grep -A1 -x -- --add-dir "$FX/argv.witness" | tail -n 1)" = "$store" ]; f_row "claude: may read the skill store at its real path" "$((! $?))"
  score_arm claude "$FX/home-loop"
  [ -n "$argv" ] && ! grep -qx -- --add-dir "$FX/argv.witness"; f_row "claude: a store that resolves to HOME is not allowed" "$((! $?))"
  score_arm claude "$FX/repo/sub"
  [ "$got" = 3 ] && [ -z "$argv" ]; f_row "claude: a repository that contains HOME is refused (got $got)" "$((! $?))"

  rm -rf "$FX"; WORK=""
}

# ── entry ────────────────────────────────────────────────────────────────────
USAGE="usage: $0 <path-to-reviewer-cli> [...]  |  --family"

FAMILY_MODE=0
if [ "${1:-}" = "--family" ]; then FAMILY_MODE=1; shift; fi

# A roster flag with explicit paths used to discard the paths silently — the
# same defect this harness exists to close, reached through argument parsing.
if [ "$FAMILY_MODE" = "1" ] && [ "$#" -gt 0 ]; then
  echo "$USAGE" >&2
  echo "--family cannot be combined with explicit target paths (got: $(harness_safe_label "$1"))" >&2
  exit 2
fi

if [ "$FAMILY_MODE" = "1" ]; then
  # `root`, the family directory, was resolved here until 2026-08-12. It existed
  # only to build the four host-repository paths; neither remaining entry is a
  # sibling of this repository.
  # label|path. The canonical goes first so a run reads as "the bar, then the
  # copy". Entries are named by a stable logical label throughout.
  #
  # WHAT TWO ENTRIES PROVE, which is not what six proved.
  #
  # `core` is this repository's reference implementation and `shared-install`
  # the copy install.sh publishes to ~/.agenticapps/bin/. The sweep measures
  # PUBLISH DRIFT — shipped bytes against installed bytes — not coverage of a
  # fleet of independent implementations. `scored 2 of 2` must not be read as
  # the latter; there is no such fleet left to cover.
  #
  # claude-workflow, codex-workflow, opencode-workflow and
  # pi-agentic-apps-workflow were removed on 2026-08-12: archived on GitHub
  # 2026-08-05, checkouts deleted 2026-08-12. Removing them took this harness
  # from 57 assertions to 38 — lost coverage of implementations that no longer
  # exist, which is not coverage at all.
  ROSTER="core|$(dirname "$0")/../reference-implementations/reviewer-cli/reviewer-cli.sh
shared-install|$HOME/.agenticapps/bin/reviewer-cli.sh"

  roster_total=0 roster_scored=0 roster_unscored=""
  # The absence filter runs AFTER the argument-count check, never before it.
  while IFS='|' read -r label path; do
    [ -n "$label" ] || continue
    roster_total=$((roster_total + 1))
    if harness_screen_target "$path"; then
      p0="$pass"; f0="$fail"
      score_one "$path" "$label"
      # An entry counts as scored only if it contributed a scored row —
      # otherwise `scored 6 of 6` is reachable with a scored total of zero.
      if [ $((pass - p0 + fail - f0)) -gt 0 ]; then
        roster_scored=$((roster_scored + 1))
      else
        roster_unscored="$roster_unscored  $label — reached but produced no scored row"$'\n'
      fi
    else
      # An absent entry is reported with its screening reason. The
      # pin-and-resolve distinction that stood here until 2026-08-12 — not
      # vendored, resolvable from a pin, not attempted — went with the four host
      # repositories that were its only possible subject. This harness
      # implemented the reporting half only; it never fetched anything.
      roster_unscored="$roster_unscored  $label — $REASON"$'\n'
    fi
  done <<< "$ROSTER"

  echo
  # Emitted on every roster run, complete ones included: a line that appears
  # only when something is wrong becomes the signal, and its absence then has
  # to be noticed to mean anything.
  echo "═══ COVERAGE: scored $roster_scored of $roster_total roster entries"
  [ -n "$roster_unscored" ] && printf '%s' "$roster_unscored"
else
  [ "$#" -ge 1 ] || { echo "$USAGE" >&2; exit 2; }
  for target in "$@"; do score_one "$target"; done
fi

echo
echo "═══ TOTAL: $pass passed, $fail failed"
# Backstop, folded into the one place the exit code is computed.
if [ $((pass + fail)) -eq 0 ]; then
  echo "openspec-conformance: certified NOTHING — no row reached a verdict" >&2
  exit 1
fi
[ "$fail" -eq 0 ]
