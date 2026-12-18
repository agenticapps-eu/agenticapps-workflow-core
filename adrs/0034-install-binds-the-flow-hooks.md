# ADR-0034: The installer binds the flow hooks, through a binder

**Status:** Proposed
**Date:** 2026-12-18
**Linear:** —
**Change:** `flow-beads-in-core`
**Amends:** the "writes no host configuration" requirement of
`workflow-installation`

## Context

Flow keeps a session's state in a Beads store outside the repository. Two
moments in the session need it, and the session cannot act at either of them.
At the start, the session has to see its change's epic before it reads
anything else. At the end, it has to release its lock even when it was killed.
Only a host's SessionStart and SessionEnd hooks run at those moments.

Until now the hooks existed only in Donald's Claude settings, written by hand.
Codex, trusted in seven of the ten repositories with a store, had none, so a
Codex session there could take up a change a Claude session held. The installer
has refused to write host configuration since the per-host gate hook was
removed. That hook enforced nothing the commit and CI did not enforce again.

## Decision

`install.sh` calls `reference-implementations/flow/bind-flow.sh` once with the
requested hosts. The binder may write exactly two groups per host: one
SessionStart and one SessionEnd, whose commands run
`$HOME/.agenticapps/bin/flow-session-*`. It writes them into
`~/.claude/settings.json` and `~/.codex/hooks.json`, and nothing else. It owns
a group only when the group is non-empty and every command in it equals one of
its own command strings exactly. It appends and never reorders, because Codex
keys hook trust by position. Without `jq` it writes nothing and the install
still succeeds. It backs a file up before
its first write and writes atomically. It never touches trust state:
`config.toml`, `[hooks.state]`, bypass flags. For opencode, pi and omp it
reports "no flow adapter".

To undo it, run `bind-flow.sh --remove --host <h>`, or restore from the
`.pre-flow.<n>` backup. `bind-flow.sh --check` reports the state.

This is the one exception. The reason it is allowed and the gate hook was not:
these hooks enforce nothing. They carry state into and out of a session, and no
git or CI surface runs at those moments.

## Rejected alternatives

- **Document the entries and let each operator add them** (option 2). This is
  the state that left Codex without flow. A manual step per host and per
  machine fails silently, and nothing reports that it was missed.
- **Have the hosts load flow from a plugin or extension each.** That means one
  packaging per host, and a copy of the same hook logic per host, the byte-copy
  ADR-0024 forbids.
- **Mark ownership with a `_source` key only.** Measured to load in Codex
  0.172.0, unmeasured in Claude. The exact command string is a marker both
  hosts already carry.

## Consequences

- The installer's closing line names the files it wrote.
- After a Codex bind, the hooks run only once Donald trusts them in `/hooks`.
- A foreign tool that appends after the flow groups and is then removed by
  `--remove` moves position, and Codex asks for its trust again. The binder
  says so when it happens.
