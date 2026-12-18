# Design — flow-beads-in-core

## Measured facts this design rests on

Codex: codex-cli 0.172.0 is installed (0.179.0 is available). The facts below
were measured on 2026-12-18 in a scratch `CODEX_HOME` with a throwaway hook and
`--dangerously-bypass-hook-trust`. Nothing was written to `~/.codex`.

| Question | Answer |
|---|---|
| Which variable marks a Codex shell | `CODEX_THREAD_ID` (with `CODEX_SESSION_ID`, `CODEX_VERSION`) in the agent's shell commands. Its value equals the hook payload's `session_id`. |
| Do those reach hooks | **No.** A hook process has no `CODEX_*` variable of Codex's own. |
| Does `CLAUDECODE` mean Claude | **No.** A Codex started from inside a Claude pane inherits `CLAUDECODE=1`, and so do its shell commands and hooks. The reverse leak (`CODEX_THREAD_ID` into a Claude started from Codex) follows from the same inheritance. |
| Does `REX_BLOCK` reach hooks | Yes, inherited from the pane, for both events. |
| Does `/clear` fire SessionEnd | **No.** It fires SessionStart with `source: "clear"` and a new `session_id`, lazily, at the next prompt. |
| What fires on exit | SessionEnd once for **every** thread the process held, the cleared one included. `reason` is always `"other"`. |
| Does `_source` in `hooks.json` break loading | No. Groups that carry it load and run. |
| Does `$HOME` in a hook command expand | Yes, on both hosts: existing entries in both files (`nyx`, flow) use it and run. |
| How is hook trust keyed | In `config.toml` by position: `[hooks.state."<file>:<event>:<group>:<handler>"]` with a `trusted_hash`. |
| Are hooks on without a config change | Yes: `hooks.json` loaded in the scratch home with no feature flag. |
| Is a worktree of a trusted repo trusted | Yes. No trust prompt appeared in an interactive session. |
| SessionEnd timeout | 1 s by default, 3 s at most (doc). |
| SessionStart output | Plain stdout is added as context on both hosts. Above about 2,500 tokens Codex spills it to a file and shows head and tail (doc). The largest real output today is 4,926 bytes (about 1,250 tokens). |

The Codex doc also says that SessionEnd fires for a conversation that has sat
idle and closed in every client for 30 minutes. A thread replaced by `/clear`
can therefore end while the pane is still working on the change.

Still unmeasured, and measured in task 2.9 before the PR: whether a child that
the SessionEnd hook detaches survives the host's exit, on each host.

## Host detection: one function, one rule

`flow-lib` is a sourced file, published like the scripts. `flow_host` walks
the parent process chain from the script upward (`ps -o ppid=,comm=`) and
returns the first of `codex` or `claude` it meets. It returns nothing when it
reaches init. Environment variables leak both ways, so no variable decides.
A `--host` argument overrides the walk.

Hooks get `--host` written into their command by the binder, because the host
is known at bind time.

| | claude | codex | none |
|---|---|---|---|
| `flow-start` default | `--here` when `REX_BLOCK` is set, else `--new-session` | same | `--new-session` |
| next step printed by `--here` | `EnterWorktree({path: …})` | "run every command with workdir `<path>`" | — (`--here` refused) |
| `--new-session` starts | `claude -n <change> "<prompt>"` in the worktree | `codex -C <wt> "<prompt>"` | `claude`, or `codex` with `--host codex` |
| child environment | `env -u CLAUDECODE -u CODEX_THREAD_ID -u CODEX_SESSION_ID -u FLOW_CHANGE -u FLOW_EPIC`, then the new `FLOW_*` | same | same |
| `BEADS_DIR` | exported via `CLAUDE_ENV_FILE` | printed prefix rule | printed prefix rule |

Without `rex`, `flow-start` creates the worktree and the lock (with an empty
`block`) and prints the command that would start the session, starting
nothing.

## Lock ownership (both reviewers, HIGH)

A lock is `~/.local/state/flow/<repo>/<change>.json`:

```
{block, host, session, token, epic, branch, worktree, database, started}
```

- `token` is random (`openssl rand -hex 8`, falling back to `$RANDOM$$`) and
  is new on every acquisition.
- `flow-start` takes the lock under the repo mutex (`mkdir
  $STATE/<repo>/.mutex`, with a 10 s wait and stale removal after 60 s). It
  records `block=$REX_BLOCK`, its host, and `session`, which is the caller's
  session id: `CODEX_THREAD_ID` or `CLAUDE_CODE_SESSION_ID`, or empty for
  `--new-session`.
- **flow-session-start** finds the lock **by `block == $REX_BLOCK`**, not by
  `cwd`, because a `--here` Codex session stays in the main checkout. When one
  is found, it replaces `session` with its payload's `session_id` under the
  mutex. A session in another pane never matches, so it cannot take over a
  lock.
- **flow-session-end** finds the lock the same way. It acts only when
  `session` equals the ending `session_id`, or when `session` is empty and the
  host is `claude` (that host filters `/clear` by `reason`). It captures the
  lock's `token`, writes the payload to a `mktemp` file (mode 0600), and
  detaches the worker with `nohup … </dev/null >/dev/null 2>&1 &`. Then it
  exits.
- **The worker** takes the mutex and re-reads the lock. It releases the lock
  only if the token is still the one captured; otherwise it does nothing. It
  removes the payload file on every path (`trap … EXIT`). It stops the shared
  database only while holding the mutex and only when no lock in that repo
  remains. Because `flow-start` takes the database under the same mutex, the
  stop cannot interleave with a start. Duplicate SessionEnd events serialise on
  the mutex, and every one after the first finds the token gone.

## repos.yaml

The file is optional. Without it, every field takes its default. The parser
stays flat: one `repo:` line with indented `key: value` lines under it. It
splits on the first colon and trims spaces and one level of quotes.

| field | default | Donald's value (neuroflash repos) |
|---|---|---|
| `path` | `~/Sourcecode/*/<repo>` | as today |
| `ticket_label` | none | `clickup` |
| `ticket_pattern` | `id_pattern` if set, else none | `1240np[0-9a-z]{5}` |
| `ticket_url` | none | `https://app.clickup.com/t/{id}` |
| `db_service` | none (no database) | `postgres` |
| `db_port` | `5432` | `5432` |
| `db_user` | `postgres` | `agent` |
| `db_prefix` | `<repo>_` | `agent_` |

Validation, before any value reaches a command. An invalid value is refused
with the field named, and nothing is created.

- A change id must match `^[a-z0-9][a-z0-9._-]{0,62}$`. A ticket id must
  match `ticket_pattern` (ERE, anchored) when one is set, and
  `^[A-Za-z0-9_-]+$` otherwise.
- `db_*` values must match `^[A-Za-z0-9_.-]+$`, and `db_port` must be digits.
- Every value is passed as an argument or a `jq --arg`. Nothing is `eval`ed or
  interpolated into a shell string, and payload JSON is read only through
  `jq`. `DATABASE_URL` carries no password.

Branch: `<ticket>-<change>` when the epic carries the `ticket_label` label,
otherwise `<change>`, also in a repo that sets `ticket_label`. `flow-done`
resolves the change in this order: the lock with this branch, then the done
record, then the branch with `^<ticket_pattern>-` removed (`sed -E`, only when
a pattern is set), then the branch as it is.

## Personal scripts

The core scripts call one personal script, `flow-status --detach`, and only
when `$FLOW_PERSONAL_BIN/flow-status` is executable. The default is
`~/.config/flow/bin`, beside `repos.yaml`. No core file names
`~/.beads-stores/bin`. The Phase 3 migration moves `flow-status` there. Nothing
in core calls `needs-me-sync`.

## Scripts that keep their current behaviour

`flow-next`, `flow-cleanup`, `flow-panes` and `flow-done` keep the behaviour of
the personal versions measured on 2026-12-18. The differences are the paths, the
fields above, the lock schema, and the removal of Todoist. `flow-panes` lists
Rex panes labelled `flow:*`. It is host-independent, because the label is set
by `flow-start` whichever host runs in the pane. `repos.example.yaml` is
documentation in the repository and is not published.

## The binder

Exact entries. `<h>` is `claude` or `codex`; `T` is 30, except Codex
SessionEnd, where it is 3:

```json
claude: {"hooks":[{"type":"command","command":"$HOME/.agenticapps/bin/flow-session-start --host claude","timeout":30}]}
codex:  {"_source":"agenticapps-flow","hooks":[{"type":"command","command":"$HOME/.agenticapps/bin/flow-session-end --host codex","timeout":3}]}
```

| rule | how |
|---|---|
| ownership | a group is ours when `hooks` is non-empty and every handler is `type: command` with a `command` **equal** to one of the two owned strings for that host and event. No prefix match. |
| append only | our group goes at the **end** of the event's array. No foreign group moves and no Codex trust key changes. |
| idempotent | an identical group of ours is left alone. A differing one is replaced at its own index. A second group of ours is removed. |
| missing or empty file | the parent directory is created, and a missing or 0-byte file counts as `{}`. A missing `hooks` or event array is created. |
| incompatible JSON | when `hooks` is not an object or an event is not an array, the binder reports it, leaves the file untouched, and exits 1. Unparseable JSON is handled the same way. |
| symlinked file | the write goes to the resolved target. The link and the target's mode are kept, and the backup is 0600. |
| backup | before the first write to a file in a run: `<target>.pre-flow.<n>`. |
| `--check` | per host: present, missing, or different. It writes nothing. `install.sh --check` calls it for `claude` and `codex`. |
| `--remove` | deletes only our groups. For `~/.codex/hooks.json` only, when a foreign group followed ours, it says that group's trust position moved. |
| trust | never touches `config.toml`, `[hooks.state]` or a bypass. After a Codex write it prints "Codex runs these after you trust them in /hooks". |
| foreign flow entries | a group whose command contains `flow-session-` and is not ours is reported as "another flow hook runs alongside". |
| publishing | the binder publishes the seven scripts and `flow-lib` through the shared installer on every run, whatever the hosts, before writing JSON. Hosts without an adapter (`opencode`, `pi`, `omp`) get scripts but no host configuration. |
| tools | `bd`, `gh`, `wt` and `rex` are reported when missing. Without `jq` the binder publishes, writes no JSON, says "flow hooks not bound: jq is missing", and exits 0. Flow is an addition, and Tier 1 stays git and bash. |
| concurrency | one writer is assumed. The atomic rename means a concurrent writer loses its edit but never sees a torn file. JSONC is not supported, and such a file is reported as unparseable. |

## Install

```
FLOWBIND="$ROOT/reference-implementations/flow/bind-flow.sh"
"$FLOWBIND" $hostargs || skip "the flow hooks were not bound"   # in install_hosts
"$FLOWBIND" --check --host claude --host codex                  # in do_check
```

The closing line becomes "host configuration: only the flow hooks bind-flow.sh
listed above". The binder prints each file it wrote, or "no host configuration
written". A binder failure is a skipped step, so `install.sh` exits 1, as the
`workflow-installation` spec requires of any requested step that was not done.
The count: 216, plus 3 (variable, install call, check call), plus 0 for the
replaced closing line, makes 219. The budget becomes 219.

## Transition (Phase 3, not this diff)

The personal flow hooks are removed **before** `install.sh` binds the core
ones, so the two sets never run together. Codex needs no line in
`~/.codex/AGENTS.md`. `install.sh` binds the skill into `~/.codex/skills`, and
the SessionStart hook names it, so the skill is the instruction.

## Alternatives rejected

- **Hooks named in the skill, wired by hand** (option 2). Every new host and
  every new machine has to repeat a manual step, and nothing reports when it
  was missed. That is how Codex ended up with nothing. Donald chose option 1.
- **Publishing the scripts through `ARTIFACTS`.** That adds eight executable
  lines to a full budget. The binder already runs for every host request, and
  it calls the same arbitrating helper.
- **Detecting the host from environment variables.** Both leak into the
  other host's children, so the answer depends on which was started first.
- **Keeping a list of session ids and treating the latest as owner.** A session
  in another pane could make itself the latest. Keying to the pane and keeping
  one id cannot be taken over.
- **Marking entries only with `_source`.** That is proven for Codex and
  unproven for Claude. The exact command strings mark the entries on both
  hosts.
