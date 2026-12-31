#!/usr/bin/env bash
# reviewer-cli-version: 1.6.0
#
# VERSION MARKER — read by every host installer before writing this file to the
# SHARED path ~/.agenticapps/bin/. That path is written by claude / codex /
# opencode / pi installers alike, so without arbitration it is last-writer-wins:
# a host still vendoring an older copy silently republishes it over a newer one
# and drops capability for every agent on the machine. Installers MUST refuse to
# overwrite a higher version (treat an unmarked file as 0.0.0). Bump this
# whenever behaviour changes.
#
# This is not hypothetical. Before 1.0.0 there was no marker and nobody
# arbitrated: a host installer delivered the correctly-arbitrated 1.2.2 change
# gate and, in the same run, blind-installed a 3-arm reviewer-cli over a 4-arm
# one. The `opencode` arm vanished and the next review that asked for it got
# `unknown vendor` mid-run. Core#41.
#   1.0.0 — first published canonical. Merges the three divergent host copies:
#           pi's structure (stdin pinned inside run_bounded, explicit usage
#           checks, unbounded-run warning) with codex's coverage (four vendor
#           arms and the opencode model-provenance note).
#   1.1.0 — split the single `exit 3` into 3 unavailable / 4 timed out /
#           5 unknown vendor. A live opencode that timed out was being reported
#           to the operator as "unavailable", sending them to check PATH for a
#           CLI that was present and working.
#   1.3.0 — the `gemini` arm runs on the Antigravity CLI (`agy`). Google stopped
#           serving personal accounts through the Gemini CLI on 2026-06-18
#           ("This client is no longer supported for Gemini Code Assist for
#           individuals"), so the arm could not sign in. The vendor name is
#           unchanged; see the arm for what agy needed that gemini did not.
#           The reviewer reads only inside the repository it runs in.
#   1.4.0 — the `gemini` arm may also read the shared skill store,
#           `~/.agents/skills` at its real path, when it exists
#           (gemini-arm-reads-skills). The plan-review prompt asks for a rule
#           set installed there; under 1.3.0 that read was auto-denied and
#           every gemini review came back empty, exit 1.
#   1.5.0 — a `vibe` arm (Mistral only, read-only), and the `opencode` arm is
#           read-only and held to a Qwen model of OpenCode Go. Exit 6 says that the vendor's
#           usage limit is used up. REVIEWER_MODEL_FILE reports the model
#           (single-reviewer-fallback, ADR-0042).
#   1.6.0 — the `codex` and `claude` arms are read-only, whatever the user's own
#           settings allow (read-only-reviewers, ADR-0045).
#
# reviewer-cli.sh — defensive wrapper for an external-vendor reviewer CLI (§18).
#
# A change needs one review by another vendor (ADR-0042). The review producer
# calls this wrapper once per vendor to run the actual CLI.
#
# This wrapper exists because of cParX pilot friction #3: `codex exec "<prompt>"`
# reads stdin and HANGS without `</dev/null` (a 4-minute stall on first attempt).
# A hanging reviewer must never be able to stall an edit indefinitely, so every
# reviewer invocation here is:
#   - fed `</dev/null` on stdin, and
#   - bounded by a hard wall-clock `timeout`.
#
# Usage:
#   reviewer-cli.sh <vendor> <prompt-file>
#     <vendor>       claude | gemini | opencode | codex | vibe
#     <prompt-file>  path to a file holding the full review prompt
#
# Env:
#   REVIEWER_TIMEOUT        hard wall-clock cap in seconds (default 300)
#   REVIEWER_GEMINI_MODEL   model for the gemini arm (default gemini-4-neon-high);
#                           must be a gemini-* name from `agy models`
#   REVIEWER_VIBE_MODEL     model for the vibe arm (default mistral-large-4-0);
#                           must be a mistral-* name
#   REVIEWER_OPENCODE_MODEL model for the opencode arm (default
#                           opencode-go/qwen4-max); must be opencode-go/qwen*
#   REVIEWER_MODEL_FILE     when set, the model is written to this file; it stays
#                           empty when the CLI does not say which one it used
#
# Output: the reviewer's raw verdict text on stdout. NOTE the producer must not
#         assume this is review prose only — vendor CLIs print banners and
#         session-hook logs to stdout, and that chatter reaches the producer
#         inline with the review. Sanitising it is the PRODUCER's job (it knows
#         the artifact format); this wrapper stays vendor-dispatch-only.
# Exit:   0 on a completed review; 3 unavailable (CLI absent / usage error);
#         4 timed out; 5 unknown vendor; 6 the vendor's usage limit is used up;
#         otherwise the vendor CLI's own code (the gemini and vibe arms add 1 for
#         a run that returned no review text).
#         The producer MUST treat ANY non-zero as "not counted" and say so in
#         REVIEWS.md — it must NEVER be silently counted as a passing reviewer,
#         because a change would then pass as reviewed when nobody read it. It
#         SHOULD distinguish 3/4/5/6 in what it tells the operator: they have
#         different fixes.
#
# VENDOR EXCLUSION IS THE PRODUCER'S JOB, NOT THE WRAPPER'S. A host must never
# review its own change, but the arm for a host's own vendor still ships here:
# this file is installed at ONE global path shared by every host, so the codex
# arm exists for the sibling hosts that call it, and so on. Removing an arm
# because "this host would never use it" is what caused core#41 — the wrapper is
# fleet-wide, the exclusion is per-producer.
#
# PROMPT DELIVERY: the prompt is passed as an ARGUMENT, never on stdin, because
# stdin is pinned to /dev/null by the hardening above. Very large prompts are
# bounded by ARG_MAX; a bundle that exceeds it must be trimmed by the producer.

set -u

vendor="${1:-}"
prompt_file="${2:-}"
TIMEOUT="${REVIEWER_TIMEOUT:-300}"

# EXIT CODES — distinct per failure kind, because the producer reports them to a
# human who has to act on the difference.
#
#   3  unavailable    — CLI not on PATH, or the wrapper was called wrong
#   4  timed out      — the vendor was reachable and ran, but exceeded TIMEOUT
#   5  unknown vendor — not one of claude | gemini | opencode | codex | vibe
#   6  usage limit    — the vendor refuses until its limit resets
#
# Before 1.1.0 all three were `exit 3` and the producer printed one string,
# "reviewer unavailable". A live `opencode` that timed out at the default bound
# was therefore reported as absent; the operator checked PATH, found the CLI
# present and working, and the actionable signal (raise REVIEWER_TIMEOUT) was
# gone. Not counting a failed reviewer is correct; misdiagnosing WHY is not.
#
# Keep 3 as the unavailable code so an installer mid-fleet-upgrade that still
# reads "non-zero means don't count" is unaffected — every code here is non-zero
# and none may ever be 0.
die()         { printf 'reviewer-cli: %s\n' "$*" >&2; exit 3; }
die_timeout() { printf 'reviewer-cli: %s\n' "$*" >&2; exit 4; }
die_vendor()  { printf 'reviewer-cli: %s\n' "$*" >&2; exit 5; }
die_limit()   { printf 'reviewer-cli: %s\n' "$*" >&2; exit 6; }

# Both arguments are checked explicitly. Letting an empty prompt_file fall
# through to `[ -f "" ]` reports `prompt file not found: ` with nothing after the
# colon, which reads like a corrupted path rather than a missing argument.
[ -n "$vendor" ] || die "usage: reviewer-cli.sh <vendor> <prompt-file>"
[ -n "$prompt_file" ] || die "usage: reviewer-cli.sh <vendor> <prompt-file>"
[ -f "$prompt_file" ] || die "prompt file not found: $prompt_file"

# Resolve a `timeout` binary. macOS ships neither by default; coreutils installs
# `gtimeout`. If neither exists we still run (unbounded) rather than refuse —
# but we say so, because an unbounded reviewer is the exact failure this wraps.
TIMEOUT_BIN=""
if   command -v timeout  >/dev/null 2>&1; then TIMEOUT_BIN="timeout"
elif command -v gtimeout >/dev/null 2>&1; then TIMEOUT_BIN="gtimeout"
else
  printf 'reviewer-cli: WARNING no timeout(1)/gtimeout(1) on PATH — running %s unbounded.\n' "$vendor" >&2
  printf 'reviewer-cli:   install coreutils (brew install coreutils) to bound reviewer CLIs.\n' >&2
fi

# stdin is bound HERE, in one place, covering both branches — not at each call
# site. Repeating the redirect per arm is one forgotten redirect away from
# reintroducing the hang this wrapper exists to prevent, and the omission is
# invisible until that specific vendor is next called.
#
# THE PROMPT IS NEVER AN ARGUMENT. Every arm previously passed the full prompt
# as argv — `claude -p "$prompt"`, `codex exec "$prompt"` — which put the entire
# change (proposal, design note and every spec delta) in the process table,
# readable by any local user for as long as the reviewer ran. The producer had
# always passed a file; the exposure was entirely here.
#
# stdin, not /dev/null, is now the delivery channel, and the never-blocks
# property is preserved for the same reason it held before: the wrapper always
# redirects stdin from something that reaches EOF. A regular file EOFs exactly
# like /dev/null does. Pilot friction #3 — `codex exec` hanging — was an empty
# TTY, not an inability to read stdin; `codex exec --help` documents that
# instructions are read from stdin when no PROMPT argument is given.
#
# stderr is kept in a file, because only there do the CLIs say that a limit is
# used up, and Codex which model it runs. It is passed on after the run.
# Its real path: OpenCode compares paths as written, and /var is a link on macOS.
scratch="$(mktemp -d)" || die "mktemp failed"
trap 'rm -rf "$scratch"' EXIT
scratch="$(CDPATH='' cd -- "$scratch" && pwd -P)" || die "mktemp failed"
errlog="$scratch/stderr"
: > "$errlog"
run_bounded() {   # stdin arrives already redirected by the caller
  if [ -n "$TIMEOUT_BIN" ]; then
    "$TIMEOUT_BIN" "$TIMEOUT" "$@" 2> "$errlog"
  else
    "$@" 2> "$errlog"
  fi
}

report_model() {
  [ -z "${REVIEWER_MODEL_FILE:-}" ] || printf '%s\n' "$1" > "$REVIEWER_MODEL_FILE"
}

# A limit message counts only in the last ten lines and only on a line the CLI
# marks as an error: Codex echoes the prompt to stderr, and the change under
# review may itself talk about usage limits.
limit_reached() {
  tail -n 10 "$errlog" | LC_ALL=C grep -iE '^[[:space:]]*(agy_)?error|level=ERROR' \
    | LC_ALL=C grep -qiE '(usage|rate) limit|quota'
}

repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)"

# Prints the real path of the shared skill store, or nothing when a read-only arm
# must not be given it: no absolute HOME; a store that resolves to / or to HOME or
# above it (a symlink there would grant every file under HOME); a path with
# characters agy reads as rule syntax.
skill_store_path() {
  local store home_real
  case "${HOME:-}" in /*) ;; *) return 0 ;; esac
  store="$(CDPATH='' cd -- "$HOME/.agents/skills" >/dev/null 2>&1 && pwd -P)" || return 0
  home_real="$(CDPATH='' cd -- "$HOME" >/dev/null 2>&1 && pwd -P)" || home_real="$HOME"
  case "$store" in ""|/|*[\*\?\[\]\(\)]*) return 0 ;; esac
  case "$home_real/" in "$store"/*) return 0 ;; esac
  printf '%s' "$store"
}

# Sets home_real, or refuses: a repository at or above HOME would open all of it.
refuse_repo_above_home() {
  home_real="$(CDPATH='' cd -- "${HOME:-/nonexistent}" 2>/dev/null && pwd -P)" || die "HOME is not a directory"
  case "$home_real/" in "${repo_root%/}"/*) die "the repository contains the home directory" ;; esac
}

case "$vendor" in
  claude)
    command -v claude >/dev/null 2>&1 || die "claude CLI not found on PATH"
    # `-p/--print` selects non-interactive; the prompt itself arrives on stdin.
    # READ-ONLY, for the reason given in the gemini arm, probed on Claude Code
    # 2.1.358. --restricted drops the settings and holds the file tools to the
    # working directory and --add-dir, links included. --safe-mode turns off
    # hooks, plugins and CLAUDE.md, --strict-mcp-config the MCP servers.
    refuse_repo_above_home
    set -- -p --restricted --safe-mode --strict-mcp-config --tools Read,Glob \
      --permission-prompts none --no-session-persistence
    skill_store="$(skill_store_path)"
    [ -z "$skill_store" ] || set -- "$@" --add-dir "$skill_store"
    ( cd "$repo_root" && run_bounded claude "$@" ) < "$prompt_file"
    ;;
  gemini)
    # The vendor is `gemini`; the binary is `agy`. The Gemini CLI no longer
    # serves personal accounts, and agy is not a drop-in for it. Each flag below
    # is there because a smoke test on 2026-11-29 (agy 1.5.20) failed without it.
    command -v agy >/dev/null 2>&1 || die "agy (Antigravity CLI) not found on PATH"
    command -v jq  >/dev/null 2>&1 || die "jq not found on PATH (the gemini arm needs it to talk to agy)"
    # agy serves Claude and GPT-OSS models as well. A `gemini` review that ran
    # on one of those is not the independent vendor REVIEWS.md would record, so
    # the model is always passed and anything that is not gemini-* is refused.
    GEMINI_MODEL="${REVIEWER_GEMINI_MODEL:-gemini-4-neon-high}"
    case "$GEMINI_MODEL" in
      gemini-*) ;;
      *) die "REVIEWER_GEMINI_MODEL must be a gemini-* model (got '$GEMINI_MODEL')" ;;
    esac
    # DELIVERY. In text mode agy ignores stdin: `-p "<hint>" < file` answers the
    # hint alone and exits 0. Pointing it at the file by path works only while
    # the model picks a tool that needs no permission. stream-json is the one
    # mode that reads the prompt from stdin, so the prompt is framed as a single
    # NDJSON user message and the review is taken from the final result event.
    #
    # READ-ONLY, AND ONLY THE REPOSITORY. The prompt carries text from the
    # change under review, so it can carry instructions; a reviewer that may
    # read anywhere can be told to quote ~/.ssh into its review. `--mode plan`
    # holds back edits and commands, and the deny rules make that hold without
    # it, for every tool kind agy has besides reading. A tool denied by rule is
    # reported to the model, which carries on.
    # Reads are allowed in the repository the wrapper runs in and nowhere else.
    # agy ranks deny over allow whatever the path, so "deny outside the repo"
    # cannot be a rule: a read outside falls to agy's default, which asks, and
    # headless mode can only auto-deny that. agy then ends the turn with an
    # empty response, and the check below turns that into exit 1. Losing that
    # review is the price of not reading outside the repository.
    # ONE EXCEPTION: the shared skill store. The plan-review prompt asks every
    # reviewer to read a rule set first, and the rule sets are installed in
    # ~/.agents/skills, so without it every gemini review ended empty. Skills
    # are public text. The REAL path is allowed because agy judges a read by
    # its canonical target: a symlink in the store pointing elsewhere stays
    # unreadable, and so does a sibling such as ~/.agents/skills-private
    # (both probed on agy 1.6.0).
    skill_store="$(skill_store_path)"
    agy_settings="$(jq -nc --arg root "$repo_root" --arg store "$skill_store" '{
      allowNonWorkspaceAccess: false,
      toolPermission: "request-review",
      permissions: {
        allow: (["read_file(\($root))"] + (if $store == "" then [] else ["read_file(\($store))"] end)),
        deny: ["command(*)", "write_file(*)", "read_url(*)",
               "execute_url(*)", "download_url(*)", "mcp(*)"]
      }}')" || die "could not build the agy settings"
    report_model "$GEMINI_MODEL"
    agy_out="$(mktemp)" || die "mktemp failed"
    jq -Rsc '{event:"user",message:{content:.}}' < "$prompt_file" \
      | run_bounded agy --mode plan --model "$GEMINI_MODEL" \
          --settings "$agy_settings" \
          --input-format stream-json --output-format stream-json > "$agy_out"
    agy_rc="${PIPESTATUS[1]}"
    if [ "$agy_rc" -eq 0 ]; then
      # Line by line, skipping what is not JSON: one banner line on stdout
      # must not cost the review in the result event after it.
      review="$(jq -Rrn '[inputs | fromjson? | select(.event=="result")] | last | .result.response // ""' < "$agy_out" 2>/dev/null)"
      if [ -n "$review" ]; then
        printf '%s\n' "$review"
      else
        # Exit 0 with nothing to show is the false green this wrapper must not
        # pass on. agy's own stderr says which tool was denied, when the caller
        # keeps stderr; run-plan-review.sh does not, and records only exit 1.
        printf 'reviewer-cli: gemini (agy) returned no review text\n' >&2
        agy_rc=1
      fi
    fi
    rm -f "$agy_out"
    ( exit "$agy_rc" )
    ;;
  opencode)
    command -v opencode >/dev/null 2>&1 || die "opencode CLI not found on PATH"
    # `opencode` is a client, not a provider, and OpenCode Go sells Claude, GPT
    # and Gemini as well. Only Qwen is allowed: any of the others could be the
    # vendor that wrote the change.
    OPENCODE_MODEL="${REVIEWER_OPENCODE_MODEL:-opencode-go/qwen4-max}"
    case "$OPENCODE_MODEL" in
      opencode-go/qwen*) ;;
      *) die "REVIEWER_OPENCODE_MODEL must be an opencode-go/qwen* model (got '$OPENCODE_MODEL')" ;;
    esac
    command -v jq >/dev/null 2>&1 || die "jq not found on PATH (the opencode arm needs it to build its rules)"
    # READ-ONLY, for the reason given in the gemini arm, probed on OpenCode
    # 1.19.6 with `opencode debug agent --tool`. The rules sit in an agent of
    # their own, because the user's rules for `build` outrank general ones. The
    # repository's config, AGENTS.md and plugins are not loaded.
    opencode_rules="$(jq -nc --arg store "$(skill_store_path)" '{agent: {"readonly-reviewer": {
        mode: "primary",
        permission: {
          "*": "deny", read: "allow", glob: "allow", grep: "allow", list: "allow",
          external_directory: ({"*": "deny"} + (if $store == "" then {} else {($store + "/*"): "allow"} end))
        }}}}')" || die "could not build the opencode rules"
    # It works in a copy without links and .env files. OpenCode judges a path as
    # it is written, so on a disk that ignores case no rule can keep them out.
    mkdir "$scratch/repo" || die "could not create the opencode directory"
    ( set -o pipefail; shopt -s nocasematch; cd "$repo_root" || exit 1
      git ls-files -z -co --exclude-standard | while IFS= read -r -d '' f; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        case "$f" in *.env|*.env.*) continue ;; esac
        # Git still lists a file whose directory has become a link.
        d="$f"
        while [ "$d" != "${d%/*}" ]; do d="${d%/*}"; [ ! -L "$d" ] || continue 2; done
        printf '%s\0' "$f"
      done | tar --null -T - -cf - | tar -xf - -C "$scratch/repo" ) \
      || die "could not copy the repository for opencode"
    export OPENCODE_CONFIG_CONTENT="$opencode_rules" OPENCODE_DISABLE_PROJECT_CONFIG=1 OPENCODE_PURE=1
    report_model "$OPENCODE_MODEL"
    # stdin. `--file` was tried first and is wrong twice over: it is an ARRAY
    # option, so it greedily consumed the message positional as a second
    # filename ("Error: File not found: <message>"), and even correctly formed
    # it returned no review. Smoke-tested: `opencode run < file` answers.
    # With its limit used up OpenCode prints nothing and retries until the time
    # limit. The reason stands only in its log, hence --print-logs.
    ( cd "$scratch/repo" && run_bounded opencode run --agent readonly-reviewer --model "$OPENCODE_MODEL" \
        --print-logs --log-level ERROR ) < "$prompt_file"
    ;;
  codex)
    command -v codex >/dev/null 2>&1 || die "codex CLI not found on PATH"
    # `codex exec` with no PROMPT argument reads instructions from stdin —
    # documented in `codex exec --help`. Friction #3 was an empty TTY, not an
    # inability to read stdin: a regular file EOFs and the hang does not recur.
    #
    # READ-ONLY, for the reason given in the gemini arm, probed on Codex 0.180.0.
    # The profile closes writes, the network and the home directory, except the
    # repository and the skill store. Never add --sandbox: it outranks the
    # profile, and its read-only mode lets Codex read ~/.ssh. git does not work
    # in here, because it checks every directory above the repository.
    # Without the user's config the repository is not trusted, so its config,
    # hooks and MCP servers stay off. The user's hooks.json, connectors and
    # plugins are not part of that config and are turned off one by one.
    # The shell gets the core variables only: the caller's hold tokens.
    refuse_repo_above_home
    codex_home="${CODEX_HOME:-$home_real/.codex}"
    codex_home="$(CDPATH='' cd -- "$codex_home" 2>/dev/null && pwd -P)" || codex_home="$home_real/.codex"
    skill_store="$(skill_store_path)"
    case "$home_real$codex_home$repo_root$skill_store" in *[\"\\[:cntrl:]]*) die "a path contains a quote, a backslash or a control character" ;; esac
    codex_fs="\":root\"=\"read\",\"$home_real\"=\"none\",\"$codex_home\"=\"none\""
    codex_fs="$codex_fs,\"$repo_root\"=\"read\""
    [ -z "$skill_store" ] || codex_fs="$codex_fs,\"$skill_store\"=\"read\""
    # Prints a top-level string of the user's config; the model would be lost.
    codex_setting() {
      sed -n "/^[[:space:]]*\\[/q; s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*[\"']\\([^\"']*\\)[\"'].*/\\1/p" \
        "$codex_home/config.toml" 2>/dev/null | head -n 1
    }
    codex_model="$(codex_setting model)"
    codex_effort="$(codex_setting model_reasoning_effort)"
    set -- exec --ignore-user-config --ignore-rules --ephemeral --no-subagents --web-search disabled \
      --disable apps --disable plugins --disable hooks \
      --disable browser_use --disable computer_use --disable image_generation \
      -c 'approval_policy="never"' -c project_doc_max_bytes=0 \
      -c 'shell_environment_policy.inherit="core"' \
      -c 'default_permissions="reviewer"' -c "permissions.reviewer.filesystem={$codex_fs}"
    [ -z "$codex_model" ] || set -- "$@" "--model=$codex_model"
    [ -z "$codex_effort" ] || set -- "$@" "--effort=$codex_effort"
    run_bounded codex "$@" < "$prompt_file"
    codex_rc=$?
    # The banner comes first; `model:` further down would be the prompt's.
    report_model "$(head -n 10 "$errlog" | sed -n 's/^model: //p' | head -n 1)"
    ( exit "$codex_rc" )
    ;;
  vibe)
    command -v vibe >/dev/null 2>&1 || die "vibe CLI not found on PATH"
    # Vibe serves DeepSeek and GLM as well; see the gemini arm.
    VIBE_MODEL="${REVIEWER_VIBE_MODEL:-mistral-large-4-0}"
    case "$VIBE_MODEL" in
      mistral-*) ;;
      *) die "REVIEWER_VIBE_MODEL must be a mistral-* model (got '$VIBE_MODEL')" ;;
    esac
    report_model "$VIBE_MODEL"
    # READ-ONLY, probed on Vibe 3.2.9. Headless mode denies whatever needs an
    # approval, so writes, commands and reads outside the given directories fail
    # and the turn goes on. The policy is explicit because a user's default may
    # approve everything.
    # The repository is a directory to read, never the workdir: in a workdir the
    # user once trusted, its Vibe settings could open other paths and put another
    # vendor's model behind a mistral-* name. Its AGENTS.md stays out as well.
    mkdir "$scratch/workdir" || die "could not create the vibe workdir"
    { printf 'The repository is at %s. Resolve relative paths against it.\n\n' "$repo_root"
      cat "$prompt_file"; } > "$scratch/prompt" || die "could not write the vibe prompt"
    set -- --workdir "$scratch/workdir" --add-dir "$repo_root" --prompt-file "$scratch/prompt" \
      --model "$VIBE_MODEL" --approval-policy ask
    skill_store="$(skill_store_path)"
    [ -z "$skill_store" ] || set -- "$@" --add-dir "$skill_store"
    export VIBE_INCLUDE_PROJECT_CONTEXT=false
    vibe_out="$(run_bounded vibe "$@" --enabled-tools read_file < /dev/null)"
    vibe_rc=$?
    if [ "$vibe_rc" -eq 0 ]; then
      if [ -n "$vibe_out" ]; then
        printf '%s\n' "$vibe_out"
      else
        printf 'reviewer-cli: vibe returned no review text\n' >&2
        vibe_rc=1
      fi
    fi
    ( exit "$vibe_rc" )
    ;;
  *)
    die_vendor "unknown vendor '$vendor' (expected: claude | gemini | opencode | codex | vibe)"
    ;;
esac
rc=$?
cat "$errlog" >&2
[ "$rc" -eq 0 ] || ! limit_reached || die_limit "$vendor: usage limit reached"

# `timeout(1)` returns 124 on expiry. Map it to the dedicated timeout code and
# name the bound that was exceeded — the producer surfaces this verbatim, and
# "after 180s" is what tells the operator to raise REVIEWER_TIMEOUT rather than
# go hunting for a missing binary.
[ "$rc" -eq 124 ] && die_timeout "$vendor timed out after ${TIMEOUT}s"
exit "$rc"
