# ADR-0038: A flow lock may name an Orca session, matched once by worktree

**Status:** Accepted
**Date:** 2026-12-27
**Linear:** -
**Change:** `flow-orca-workers`

## Context

A flow lock belongs to a Rex pane and is found by `REX_BLOCK`, never by working
directory. Orca hands a session it starts no environment, starts it before the
start call returns, and keeps a chat alive across the end of its process.

## Decision

The block of a lock is a Rex pane or an Orca session. A session that Orca was
just asked for takes its lock by worktree, once, within three minutes, while the
lock has no block. A chat's lock ends with `flow-done` or when Orca no longer
lists the chat, not with SessionEnd.

## Rejected alternatives

- **Hold the mutex until the start returns**, as in Rex. The new session's hook
  waits for the mutex and the start for the hook.
- **Let Orca create the worktree.** `flow-start` names worktrees after ticket and
  change, and branches, databases and cleanup build on that.
- **Orca's task list as the record of a plan.** Beads already is, in every
  terminal and for every host.

## Consequences

- A second session opened in the worktree within those three minutes, before the
  worker's hook has run, could take the lock.
- A chat closed without `flow-done` keeps its lock until the next `flow-next`.
