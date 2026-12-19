#!/usr/bin/env bash
# reviewer-cli-version: 1.4.0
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
#
# reviewer-cli.sh — defensive wrapper for an external-vendor reviewer CLI (§18).
#
# The §18 change-gate requires the active change to carry independent multi-AI
# review (>= 1 counted external vendor; 2 preferred) in REVIEWS.md before any code edit.
# The review *producer* — each host's `openspec-change-review` skill — calls
# this wrapper once per vendor to run the actual CLI.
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
#     <vendor>       claude | gemini | opencode | codex
#                    (>= 1 counted vendor required by §18; 2 preferred)
#     <prompt-file>  path to a file holding the full review prompt
#
# Env:
#   REVIEWER_TIMEOUT        hard wall-clock cap in seconds (default 300)
#   REVIEWER_GEMINI_MODEL   model for the gemini arm (default gemini-4-neon-high);
#                           must be a gemini-* name from `agy models`
#
# Output: the reviewer's raw verdict text on stdout. NOTE the producer must not
#         assume this is review prose only — vendor CLIs print banners and
#         session-hook logs to stdout, and that chatter reaches the producer
#         inline with the review. Sanitising it is the PRODUCER's job (it knows
#         the artifact format); this wrapper stays vendor-dispatch-only.
# Exit:   0 on a completed review; 3 unavailable (CLI absent / usage error);
#         4 timed out; 5 unknown vendor; otherwise the vendor CLI's own code
#         (the gemini arm adds 1 for a run that returned no review text).
#         The producer MUST treat ANY non-zero as "not counted" and say so in
#         REVIEWS.md — it must NEVER be silently counted as a passing reviewer,
#         because that would let one reachable vendor satisfy a rule whose whole
#         purpose is two independent ones. It SHOULD distinguish 3/4/5 in what it
#         tells the operator: they have different fixes.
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
#   5  unknown vendor — not one of claude | gemini | opencode | codex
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
run_bounded() {   # stdin arrives already redirected by the caller
  if [ -n "$TIMEOUT_BIN" ]; then
    "$TIMEOUT_BIN" "$TIMEOUT" "$@"
  else
    "$@"
  fi
}


case "$vendor" in
  claude)
    command -v claude >/dev/null 2>&1 || die "claude CLI not found on PATH"
    # `-p/--print` selects non-interactive; the prompt itself arrives on stdin.
    run_bounded claude -p < "$prompt_file"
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
    repo_root="$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)"
    # Refused, leaving the repository the only root: no absolute HOME; a store
    # that resolves to / or to HOME or above it (a symlink there would grant
    # every file under HOME); a path with characters agy reads as rule syntax.
    skill_store=""
    case "${HOME:-}" in
      /*) skill_store="$(CDPATH='' cd -- "$HOME/.agents/skills" >/dev/null 2>&1 && pwd -P)" || skill_store=""
          home_real="$(CDPATH='' cd -- "$HOME" >/dev/null 2>&1 && pwd -P)" || home_real="$HOME"
          case "$skill_store" in
            ""|/|*[\*\?\[\]\(\)]*) skill_store="" ;;
          esac
          case "$home_real/" in "$skill_store"/*) skill_store="" ;; esac ;;
    esac
    agy_settings="$(jq -nc --arg root "$repo_root" --arg store "$skill_store" '{
      allowNonWorkspaceAccess: false,
      toolPermission: "request-review",
      permissions: {
        allow: (["read_file(\($root))"] + (if $store == "" then [] else ["read_file(\($store))"] end)),
        deny: ["command(*)", "write_file(*)", "read_url(*)",
               "execute_url(*)", "download_url(*)", "mcp(*)"]
      }}')" || die "could not build the agy settings"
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
    # `opencode` is a client, not a provider — the producer records the MODEL it
    # resolved to (e.g. glm-5.2), not just the CLI name, so "distinct vendor" is
    # judged on the model behind the client. Without this, two arms pointed at
    # the same underlying model would count as two independent reviewers and
    # §18's threshold would be satisfied by one opinion wearing two names.
    # stdin. `--file` was tried first and is wrong twice over: it is an ARRAY
    # option, so it greedily consumed the message positional as a second
    # filename ("Error: File not found: <message>"), and even correctly formed
    # it returned no review. Smoke-tested: `opencode run < file` answers.
    run_bounded opencode run < "$prompt_file"
    ;;
  codex)
    command -v codex >/dev/null 2>&1 || die "codex CLI not found on PATH"
    # `codex exec` with no PROMPT argument reads instructions from stdin —
    # documented in `codex exec --help`. Friction #3 was an empty TTY, not an
    # inability to read stdin: a regular file EOFs and the hang does not recur.
    run_bounded codex exec < "$prompt_file"
    ;;
  *)
    die_vendor "unknown vendor '$vendor' (expected: claude | gemini | opencode | codex)"
    ;;
esac
rc=$?

# `timeout(1)` returns 124 on expiry. Map it to the dedicated timeout code and
# name the bound that was exceeded — the producer surfaces this verbatim, and
# "after 180s" is what tells the operator to raise REVIEWER_TIMEOUT rather than
# go hunting for a missing binary.
[ "$rc" -eq 124 ] && die_timeout "$vendor timed out after ${TIMEOUT}s"
exit "$rc"
