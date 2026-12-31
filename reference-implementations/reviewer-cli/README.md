# reviewer-cli — reference implementation

The defensive wrapper the §18 change-gate's review *producer* calls once per
vendor. The gate **consumes** review evidence; this is what **produces** it.

`reviewer-cli.sh` is installed at one shared path,
`~/.agenticapps/bin/reviewer-cli.sh`, written by the claude / codex / opencode /
pi installers alike. Vendor it. Do not maintain a host copy — a private fork of a
file at a shared path is not a fork, it is a race.

**Change behaviour here only alongside a matching harness row.** The gate earned
that rule the hard way and this artifact is one directory over.

## Contract

| | |
|---|---|
| Invocation | `reviewer-cli.sh <vendor> <prompt-file>` |
| Vendors | `claude` · `gemini` · `opencode` · `codex` · `vibe` |
| Prompt delivery | a file or stdin, never an argument |
| Output | the reviewer's raw verdict text on stdout |

## Exit codes

| Code | Meaning |
|---|---|
| `0` | review completed |
| `3` | usage error, missing prompt file, refused model, or CLI absent |
| `4` | timed out |
| `5` | unknown vendor |
| `6` | the vendor's usage limit is used up |
| other | the vendor CLI's own exit code, passed through |

A non-zero vendor never counts, and the producer records the reason in `REVIEWS.md`.

Exit `6` is a best effort: the wrapper looks for a limit message on the error lines
among the last ten lines of a failed run's stderr. OpenCode names its limit only in its
log and retries until the time limit, so it takes that long to drop out.

## Environment

| Var | Meaning |
|---|---|
| `REVIEWER_TIMEOUT` | hard wall-clock cap in seconds (default `300`) |
| `REVIEWER_GEMINI_MODEL` | model for the `gemini` arm (default `gemini-4-neon-high`); must be a `gemini-*` name from `agy models` |
| `REVIEWER_VIBE_MODEL` | model for the `vibe` arm (default `mistral-large-4-0`); must be `mistral-*` |
| `REVIEWER_OPENCODE_MODEL` | model for the `opencode` arm (default `opencode-go/qwen4-max`); must be `opencode-go/qwen*` |
| `REVIEWER_MODEL_FILE` | when set, the model is written to this file; empty when the CLI does not name it |

## The `gemini` arm runs on `agy`

Since 2026-06-18 the Gemini CLI refuses personal Google accounts, so from 1.3.0
the `gemini` vendor is served by the Antigravity CLI. The vendor name did not
change, and neither did anything that counts reviews by it. The arm needs `agy`
and `jq` on PATH. It always passes a `gemini-*` model, because `agy` also serves
other vendors' models, and it runs read-only: plan mode, with commands and
writes denied by rule. A run that returns no review text exits `1`.

## The `vibe` arm

Headless Vibe with `read_file` as its only tool. It reads the repository and the skill
store; writes, commands and other reads are denied, probed on Vibe 3.2.9. It works in an
empty directory and gets the repository as a directory to read, so Vibe settings and
`AGENTS.md` in the repository under review have no effect, even if you trust it.
`~/.vibe` settings are not changed.

## The `opencode` arm

Needs `jq` and `tar`, and runs only in a git repository. OpenCode works in a temporary copy
of the repository's files, committed or not, without ignored files, links and `.env`
files. It may read, search and list there and in the skill store, nothing else. The
repository's own OpenCode config, `AGENTS.md` and plugins are not loaded.

## The `codex` arm

Codex runs in a sandbox the wrapper sets, not in the one from `~/.codex/config.toml`: no
writes, no network, and in the home directory only the repository and the skill store can
be read. Of the environment it sees only basic variables, no tokens. Its MCP servers, connectors, plugins, hooks and web search are off. A config or hook in the
repository has no effect, even if you trust it, and its `AGENTS.md` is not loaded, though
Codex may open it like any other file. The model and
the reasoning effort still come from your config. `git` does not work in there. Files
outside the home directory stay readable. Probed on Codex 0.180.0.

## The `claude` arm

Claude gets `Read` and `Glob`, for the repository and the skill store. Settings, hooks,
plugins, MCP servers and `CLAUDE.md` are not loaded, so it runs on the account's default
model. Probed on Claude Code 2.1.358.

Neither arm changes anything in `~/.codex` or `~/.claude`. Settings an administrator
installs for the whole machine still apply.

## The two properties this wrapper exists for

1. **stdin pinned to `/dev/null`.** `codex exec "<prompt>"` reads stdin and
   **hangs** without it — a 4-minute stall on first attempt in the cParX pilot.
2. **A hard `timeout`**, with a `gtimeout` fallback for macOS/BSD. If neither
   binary is present the wrapper still runs, unbounded, and **warns** — refusing
   outright would brick review on a machine missing coreutils, and silence would
   reproduce the hang it exists to prevent.

Both are enforced inside `run_bounded`, in **one place**, covering both branches.
Repeating `</dev/null` at each call site — as two of the three pre-1.0.0 host
copies did — is one forgotten redirect away from reintroducing the hang, and the
omission is invisible until that specific vendor is next called. The harness
scores stdin pinning **per arm** for exactly this reason.

## Vendor exclusion is the producer's job, not the wrapper's

A host must never review its own change. That exclusion belongs to the producer
skill, which picks the vendor set. **Every** arm still ships here, including the
host's own: this file lives at one global path shared by every host, so the
`codex` arm exists for the sibling hosts that call it.

Dropping an arm because "this host would never use it" is the direct cause of
[#41](https://github.com/agenticapps-eu/agenticapps-workflow-core/issues/41).

## `opencode` is a client, not a provider

OpenCode Go also sells Claude, GPT and Gemini. The arm passes a Qwen model and refuses
everything else, so the review never comes from the vendor that wrote the change.

## Vendoring into a host

1. Copy `reviewer-cli.sh` to the host's `bin/`. Do not edit it — a private
   change here is a fork at a shared path, which is how #41 happened.
2. **Copy `tools/reviewer-cli-conformance.sh` too**, and run it in CI. Keep the
   two in sync: a stale harness certifies a stale wrapper.
3. **Teach the host's installer to honour `# reviewer-cli-version:`.** Every
   host writes the same shared path, so without arbitration it is
   last-writer-wins. Installers MUST compare the incoming marker against the
   installed one and **refuse to downgrade** (treat an unmarked file as
   `0.0.0`). This is the same rule as the change gate's `# gate-version:` — the
   gate has had it since 1.2.0, this file did not, and the difference is the
   entire content of #41.

   **Refusing to downgrade is necessary and not sufficient.** The compare and the
   write must be serialised, or two installers each deciding correctly against
   the same observed state still let the later writer win regardless of version.
   Do not hand-roll that: call
   [`install-shared-artifact.sh`](../shared-install/), which holds a lock across
   the whole read-compare-write and renames the file into place.
4. Run the harness. Report the result in the host's adoption PR.

```bash
tools/reviewer-cli-conformance.sh --family                 # every host copy + the shared install
tools/reviewer-cli-conformance.sh path/to/reviewer-cli.sh  # one copy
```

If a host genuinely needs different behaviour, change it **here** and add a
harness row, then re-vendor. That is the point of this directory.

## Why this is published

Three divergent copies existed at one shared path with no arbitration:

| host | lines | vendor arms |
|---|---|---|
| `codex-workflow` | 95 | claude, gemini, **opencode**, codex |
| `pi-agentic-apps-workflow` | 85 | claude, gemini, codex |
| `opencode-workflow` | 72 | gemini, codex |
| `claude-workflow` | — | ships none |

On 2026-07-25 a host installer delivered the correctly-arbitrated `1.2.2` change
gate and, **in the same run**, blind-installed a 3-arm wrapper over the 4-arm
one. The next review that asked for `opencode` got:

```
reviewer-cli: unknown vendor 'opencode' (expected: gemini | codex | claude)
```

Not a gate bypass — a producer excluding its own host still had two vendors, and
§18's floor still held. But it is a silent capability loss that
surfaces mid-review as `unknown vendor`, gets recorded as "reviewer unavailable",
and moves on with one fewer opinion. That is a quiet degradation of the exact
evidence §18 exists to compel.

The canonical below is a **merge**, not a pick: `pi`'s structure (stdin pinned
inside `run_bounded`, explicit usage checks, the unbounded-run warning) with
`codex`'s coverage (four arms and the model-provenance note). Neither copy was
simply better than the other.
